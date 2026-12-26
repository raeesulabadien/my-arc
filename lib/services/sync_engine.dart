import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

/// Thrown when Google Drive returns HTTP 401 so the caller can refresh the token once and retry.
class DriveUnauthorizedException implements Exception {
  const DriveUnauthorizedException();
}

/// Conflict-free Last-Write-Wins (LWW) record merge engine + Google Drive `drive.appdata` sync client.
/// Merges offline edits from Android, Windows, and Linux per-UUID using UTC `updatedAt` timestamps
/// so neither device ever overwrites the other's work.
class SyncEngine {
  static const String syncFileName = 'my_arc_sync_v2.json';
  static const int schemaVersion = 3;

  static String? _cachedFileId;
  static String? _lastKnownModifiedTime;

  /// Clears cached Drive file ID & modifiedTime (call on sign-out / account switch).
  static void clearCache() {
    _cachedFileId = null;
    _lastKnownModifiedTime = null;
  }

  static String? get lastKnownModifiedTime => _lastKnownModifiedTime;

  /// Runs an HTTP request with automatic retry on transient socket/network blips.
  /// Uses a fresh [http.Client] per attempt (when no mock client is injected) so stale
  /// pooled sockets after sleep or Wi-Fi switches never trigger repeated ClientSocketException.
  static Future<http.Response> _sendWithRetry(
    Future<http.Response> Function(http.Client c) request, {
    http.Client? client,
    int maxRetries = 2,
  }) async {
    Object? lastError;
    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      final ownsClient = client == null;
      final activeClient = client ?? http.Client();
      try {
        final res = await request(activeClient);
        if (res.statusCode == 401) throw const DriveUnauthorizedException();
        // Retry transient Google Drive 5xx / 429 responses
        final isTransientHttp = res.statusCode == 429 ||
            (res.statusCode >= 500 && res.statusCode <= 599);
        if (isTransientHttp && attempt < maxRetries && ownsClient) {
          await Future<void>.delayed(
            Duration(milliseconds: 700 * (attempt + 1)),
          );
          continue;
        }
        return res;
      } on DriveUnauthorizedException {
        rethrow;
      } catch (e) {
        lastError = e;
        if (!ownsClient || attempt >= maxRetries) rethrow;
        await Future<void>.delayed(
          Duration(milliseconds: 700 * (attempt + 1)),
        );
      } finally {
        if (ownsClient) {
          activeClient.close();
        }
      }
    }
    throw lastError ?? Exception('Drive request failed');
  }

  /// Merges two lists of JSON records by `id`, keeping whichever has the newer effective
  /// timestamp (`max(updatedAt, deletedAt)` so tombstones ALWAYS win over older live records).
  static List<Map<String, dynamic>> mergeById(
    List<Map<String, dynamic>> local,
    List<Map<String, dynamic>> remote,
  ) {
    final merged = <String, Map<String, dynamic>>{};
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

    DateTime effectiveTs(Map<String, dynamic> item) {
      final updated = DateTime.tryParse(item['updatedAt'] as String? ?? '') ?? epoch;
      final deleted = DateTime.tryParse(item['deletedAt'] as String? ?? '') ?? epoch;
      return deleted.isAfter(updated) ? deleted : updated;
    }

    void ingest(List<Map<String, dynamic>> items) {
      for (final item in items) {
        final id = item['id'] as String?;
        if (id == null || id.isEmpty) continue;
        final existing = merged[id];
        if (existing == null) {
          merged[id] = item;
        } else {
          final existingTs = effectiveTs(existing);
          final incomingTs = effectiveTs(item);
          if (incomingTs.isAfter(existingTs)) {
            merged[id] = item;
          } else if (incomingTs.isAtSameMomentAs(existingTs) &&
              item['deletedAt'] != null &&
              existing['deletedAt'] == null) {
            // On exact-millisecond tie, deletion tombstone wins (never resurrect deleted data)
            merged[id] = item;
          }
        }
      }
    }

    ingest(local);
    ingest(remote);
    return merged.values.toList();
  }

  /// Resolves `vaultConfig` + `vaultUpdatedAt` using Last-Write-Wins UTC timestamps so
  /// resetting or recreating the Journal Vault on one device ALWAYS propagates cleanly to all devices.
  static ({dynamic config, String? updatedAt}) _mergeVaultState(
    Map<String, dynamic> local,
    Map<String, dynamic> remote,
  ) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final localCfg = local['vaultConfig'];
    final remoteCfg = remote['vaultConfig'];

    String? extractTs(Map<String, dynamic> snap, dynamic cfg) {
      final top = snap['vaultUpdatedAt'] as String?;
      if (top != null && top.isNotEmpty) return top;
      if (cfg is Map && cfg['updatedAt'] is String) {
        return cfg['updatedAt'] as String;
      }
      return null;
    }

    final lRaw = extractTs(local, localCfg);
    final rRaw = extractTs(remote, remoteCfg);
    final lTs = DateTime.tryParse(lRaw ?? '') ?? epoch;
    final rTs = DateTime.tryParse(rRaw ?? '') ?? epoch;

    if (lRaw == null && rRaw == null) {
      // Legacy snapshots without vaultUpdatedAt: prefer whichever actually has a config
      return (config: localCfg ?? remoteCfg, updatedAt: null);
    }
    if (rTs.isAfter(lTs)) {
      return (config: remoteCfg, updatedAt: rRaw);
    }
    if (lTs.isAfter(rTs)) {
      return (config: localCfg, updatedAt: lRaw);
    }
    return (config: localCfg ?? remoteCfg, updatedAt: lRaw ?? rRaw);
  }

  /// Merges two full My Arc JSON snapshots conflict-free.
  static Map<String, dynamic> mergeSnapshots(
    Map<String, dynamic> local,
    Map<String, dynamic> remote,
  ) {
    List<Map<String, dynamic>> listOf(Map<String, dynamic> src, String key) {
      final raw = src[key] as List<dynamic>? ?? const [];
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }

    // Conflict-free LWW merge for prayer logs per (dateKey, prayerName) using UTC timestamps.
    // Even setting a prayer back to 'none' or 'missed' ALWAYS wins if it is newer!
    final localPrayers = Map<String, dynamic>.from(local['prayerLogs'] as Map? ?? {});
    final remotePrayers = Map<String, dynamic>.from(remote['prayerLogs'] as Map? ?? {});
    final localPrayerTs = (local['prayerUpdatedAt'] as Map? ?? const {})
        .map((k, v) => MapEntry(k.toString(), v.toString()));
    final remotePrayerTs = (remote['prayerUpdatedAt'] as Map? ?? const {})
        .map((k, v) => MapEntry(k.toString(), v.toString()));

    final allDays = <String>{...localPrayers.keys, ...remotePrayers.keys};
    final mergedPrayers = <String, Map<String, String>>{};
    final mergedPrayerTs = <String, String>{};
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

    for (final day in allDays) {
      final lDay = Map<String, dynamic>.from(localPrayers[day] as Map? ?? {});
      final rDay = Map<String, dynamic>.from(remotePrayers[day] as Map? ?? {});
      final allNames = <String>{...lDay.keys, ...rDay.keys};
      mergedPrayers[day] = {};

      for (final prayer in allNames) {
        final tsKey = '$day|$prayer';
        final hasLocal = lDay.containsKey(prayer);
        final hasRemote = rDay.containsKey(prayer);
        final lRawTs = localPrayerTs[tsKey];
        final rRawTs = remotePrayerTs[tsKey];
        final lTs = DateTime.tryParse(lRawTs ?? '') ?? epoch;
        final rTs = DateTime.tryParse(rRawTs ?? '') ?? epoch;

        if (hasLocal && !hasRemote) {
          mergedPrayers[day]![prayer] = lDay[prayer].toString();
          if (lRawTs != null) mergedPrayerTs[tsKey] = lRawTs;
        } else if (!hasLocal && hasRemote) {
          mergedPrayers[day]![prayer] = rDay[prayer].toString();
          if (rRawTs != null) mergedPrayerTs[tsKey] = rRawTs;
        } else if (rTs.isAfter(lTs)) {
          mergedPrayers[day]![prayer] = rDay[prayer].toString();
          if (rRawTs != null) mergedPrayerTs[tsKey] = rRawTs;
        } else {
          // Local is newer or equal -> local wins (prevents cleared prayers resurrecting)
          mergedPrayers[day]![prayer] = lDay[prayer].toString();
          if (lRawTs != null) {
            mergedPrayerTs[tsKey] = lRawTs;
          } else if (rRawTs != null) {
            mergedPrayerTs[tsKey] = rRawTs;
          }
        }
      }
    }

    // Merge projects by id (prefer local edits if same id)
    final mergedProjects = <String, Map<String, dynamic>>{};
    for (final p in [...listOf(remote, 'projects'), ...listOf(local, 'projects')]) {
      final id = p['id'] as String?;
      if (id != null) mergedProjects[id] = p;
    }

    // Merge learned NLP keyword -> project preferences (local edits override remote ties)
    final mergedNlp = <String, String>{
      ...(remote['nlpMemory'] as Map? ?? const {})
          .map((k, v) => MapEntry(k.toString(), v.toString())),
      ...(local['nlpMemory'] as Map? ?? const {})
          .map((k, v) => MapEntry(k.toString(), v.toString())),
    };

    final vault = _mergeVaultState(local, remote);

    return {
      'app': 'My Arc',
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'tasks': mergeById(listOf(local, 'tasks'), listOf(remote, 'tasks')),
      'events': mergeById(listOf(local, 'events'), listOf(remote, 'events')),
      'habits': mergeById(listOf(local, 'habits'), listOf(remote, 'habits')),
      'habitLogs': mergeById(listOf(local, 'habitLogs'), listOf(remote, 'habitLogs')),
      'focusSessions': mergeById(listOf(local, 'focusSessions'), listOf(remote, 'focusSessions')),
      'notes': mergeById(listOf(local, 'notes'), listOf(remote, 'notes')),
      'encryptedJournal': mergeById(
        listOf(local, 'encryptedJournal'),
        listOf(remote, 'encryptedJournal'),
      ),
      'projects': mergedProjects.values.toList(),
      'prayerTimes': local['prayerTimes'] ?? remote['prayerTimes'],
      'prayerLogs': mergedPrayers,
      'prayerUpdatedAt': mergedPrayerTs,
      'nlpMemory': mergedNlp,
      'vaultConfig': vault.config,
      if (vault.updatedAt != null) 'vaultUpdatedAt': vault.updatedAt,
    };
  }

  static Map<String, String> _auth(String t) => {'Authorization': 'Bearer $t'};

  /// Lightweight metadata check (~200 bytes) returning the Drive file's `modifiedTime`,
  /// or null if no remote sync file exists yet. Used for fast foreground auto-polling
  /// without downloading the full encrypted payload when nothing changed.
  static Future<String?> getRemoteModifiedTime(
    String accessToken, {
    http.Client? client,
  }) async {
    final uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
      'q': "name = '$syncFileName' and trashed = false",
      'fields': 'files(id, modifiedTime)',
      'spaces': 'appDataFolder',
    });
    final res = await _sendWithRetry(
      (c) => c.get(uri, headers: _auth(accessToken)).timeout(const Duration(seconds: 15)),
      client: client,
      maxRetries: 1,
    );
    if (res.statusCode != 200) return null;
    final files = (jsonDecode(res.body)['files'] as List<dynamic>? ?? const []);
    if (files.isEmpty) {
      _cachedFileId = null;
      return null;
    }
    _cachedFileId = files.first['id'] as String?;
    return files.first['modifiedTime'] as String?;
  }

  /// Finds the sync file inside the app's hidden Drive `appDataFolder` (invisible to the user's
  /// normal Drive and to every other app).
  static Future<String?> _findDriveFileId(
    String accessToken, {
    bool useCache = true,
    http.Client? client,
  }) async {
    if (useCache && _cachedFileId != null) return _cachedFileId;
    final uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
      'q': "name = '$syncFileName' and trashed = false",
      'fields': 'files(id, name, modifiedTime)',
      'spaces': 'appDataFolder',
    });
    final res = await _sendWithRetry(
      (c) => c.get(uri, headers: _auth(accessToken)).timeout(const Duration(seconds: 25)),
      client: client,
    );
    // Never treat an API failure as "no remote file" - that would overwrite remote data.
    if (res.statusCode != 200) throw Exception('Drive lookup failed (${res.statusCode})');
    final files = (jsonDecode(res.body)['files'] as List<dynamic>? ?? const []);
    if (files.isEmpty) {
      _cachedFileId = null;
      return null;
    }
    _cachedFileId = files.first['id'] as String?;
    _lastKnownModifiedTime = files.first['modifiedTime'] as String? ?? _lastKnownModifiedTime;
    return _cachedFileId;
  }

  /// Downloads the encrypted envelope, or null if none exists yet.
  static Future<Map<String, dynamic>?> fetchRemoteEnvelope(
    String accessToken, {
    http.Client? client,
  }) async {
    var fileId = await _findDriveFileId(accessToken, useCache: true, client: client);
    if (fileId == null) return null;
    final uri = Uri.https('www.googleapis.com', '/drive/v3/files/$fileId', {'alt': 'media'});
    var res = await _sendWithRetry(
      (c) => c.get(uri, headers: _auth(accessToken)).timeout(const Duration(seconds: 45)),
      client: client,
    );
    if (res.statusCode == 404) {
      // Cached file id was deleted remotely — re-query Drive cleanly.
      _cachedFileId = null;
      fileId = await _findDriveFileId(accessToken, useCache: false, client: client);
      if (fileId == null) return null;
      final retryUri = Uri.https('www.googleapis.com', '/drive/v3/files/$fileId', {'alt': 'media'});
      res = await _sendWithRetry(
        (c) => c.get(retryUri, headers: _auth(accessToken)).timeout(const Duration(seconds: 45)),
        client: client,
      );
    }
    if (res.statusCode != 200) throw Exception('Drive download failed (${res.statusCode})');
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! Map<String, dynamic> || decoded['format'] != 'my_arc_sync') {
      throw Exception('Remote sync file is not a My Arc file');
    }
    return decoded;
  }

  /// Creates or updates the encrypted envelope in `appDataFolder` (uses cached fileId for 2x speed).
  static Future<bool> uploadEnvelope(
    String accessToken,
    Map<String, dynamic> envelope, {
    http.Client? client,
  }) async {
    final existingId = await _findDriveFileId(accessToken, useCache: true, client: client);
    final bodyBytes = utf8.encode(jsonEncode(envelope));

    if (existingId != null) {
      final uri = Uri.https('www.googleapis.com', '/upload/drive/v3/files/$existingId', {
        'uploadType': 'media',
        'fields': 'id, modifiedTime',
      });
      final headers = {..._auth(accessToken), 'Content-Type': 'application/json'};
      final res = await _sendWithRetry(
        (c) => c
            .patch(uri, headers: headers, body: bodyBytes)
            .timeout(const Duration(seconds: 45)),
        client: client,
      );
      if (res.statusCode >= 200 && res.statusCode < 300) {
        try {
          final updated = jsonDecode(res.body) as Map<String, dynamic>;
          _lastKnownModifiedTime =
              updated['modifiedTime'] as String? ?? _lastKnownModifiedTime;
        } catch (_) {}
        return true;
      }
      if (res.statusCode != 404) return false;
      _cachedFileId = null; // 404 -> recreate below
    }
    const boundary = 'my_arc_sync_boundary';
    final meta = jsonEncode({
      'name': syncFileName,
      'mimeType': 'application/json',
      'parents': ['appDataFolder'],
    });
    final body = '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '$meta\r\n'
        '--$boundary\r\n'
        'Content-Type: application/json\r\n\r\n'
        '${utf8.decode(bodyBytes)}\r\n'
        '--$boundary--';
    final uri = Uri.https('www.googleapis.com', '/upload/drive/v3/files', {
      'uploadType': 'multipart',
      'fields': 'id, modifiedTime',
    });
    final headers = {..._auth(accessToken), 'Content-Type': 'multipart/related; boundary=$boundary'};
    final res = await _sendWithRetry(
      (c) => c
          .post(uri, headers: headers, body: utf8.encode(body))
          .timeout(const Duration(seconds: 45)),
      client: client,
    );
    if (res.statusCode >= 200 && res.statusCode < 300) {
      try {
        final created = jsonDecode(res.body) as Map<String, dynamic>;
        _cachedFileId = created['id'] as String?;
        _lastKnownModifiedTime =
            created['modifiedTime'] as String? ?? _lastKnownModifiedTime;
      } catch (_) {}
      return true;
    }
    return false;
  }
}
