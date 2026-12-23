import 'dart:convert';
import 'package:http/http.dart' as http;

/// Conflict-free Last-Write-Wins (LWW) record merge engine + Google Drive `drive.file` sync client.
/// Merges offline edits from Android and Fedora Linux per-UUID using UTC `updatedAt` timestamps
/// so neither device ever overwrites the other's work.
class SyncEngine {
  static const String syncFileName = 'my_arc_sync_v1.json';

  /// Merges two lists of JSON records by `id`, keeping whichever has the newer `updatedAt`.
  static List<Map<String, dynamic>> mergeById(
    List<Map<String, dynamic>> local,
    List<Map<String, dynamic>> remote,
  ) {
    final merged = <String, Map<String, dynamic>>{};

    void ingest(List<Map<String, dynamic>> items) {
      for (final item in items) {
        final id = item['id'] as String?;
        if (id == null || id.isEmpty) continue;
        final existing = merged[id];
        if (existing == null) {
          merged[id] = item;
        } else {
          final existingTs = DateTime.tryParse(existing['updatedAt'] as String? ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
          final incomingTs = DateTime.tryParse(item['updatedAt'] as String? ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
          if (incomingTs.isAfter(existingTs)) {
            merged[id] = item;
          }
        }
      }
    }

    ingest(local);
    ingest(remote);
    return merged.values.toList();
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

    // Merge prayer logs per dateKey -> prayerName
    final localPrayers = Map<String, dynamic>.from(local['prayerLogs'] as Map? ?? {});
    final remotePrayers = Map<String, dynamic>.from(remote['prayerLogs'] as Map? ?? {});
    final mergedPrayers = <String, Map<String, String>>{};
    for (final src in [localPrayers, remotePrayers]) {
      src.forEach((day, val) {
        mergedPrayers.putIfAbsent(day, () => {});
        (val as Map).forEach((prayer, status) {
          if (status.toString() != 'none' || !mergedPrayers[day]!.containsKey(prayer)) {
            mergedPrayers[day]![prayer.toString()] = status.toString();
          }
        });
      });
    }

    // Merge projects by id
    final mergedProjects = <String, Map<String, dynamic>>{};
    for (final p in [...listOf(remote, 'projects'), ...listOf(local, 'projects')]) {
      final id = p['id'] as String?;
      if (id != null) mergedProjects[id] = p;
    }

    return {
      'app': 'My Arc',
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'tasks': mergeById(listOf(local, 'tasks'), listOf(remote, 'tasks')),
      'events': mergeById(listOf(local, 'events'), listOf(remote, 'events')),
      'habits': mergeById(listOf(local, 'habits'), listOf(remote, 'habits')),
      'habitLogs': mergeById(listOf(local, 'habitLogs'), listOf(remote, 'habitLogs')),
      'focusSessions': mergeById(listOf(local, 'focusSessions'), listOf(remote, 'focusSessions')),
      'encryptedJournal': mergeById(
        listOf(local, 'encryptedJournal'),
        listOf(remote, 'encryptedJournal'),
      ),
      'projects': mergedProjects.values.toList(),
      'prayerTimes': local['prayerTimes'] ?? remote['prayerTimes'],
      'prayerLogs': mergedPrayers,
      'vaultConfig': local['vaultConfig'] ?? remote['vaultConfig'],
    };
  }

  /// Fetches Google User Profile (Name, Email, Photo URL) using a valid OAuth access token.
  static Future<Map<String, String>?> fetchGoogleProfile(String accessToken) async {
    final res = await http.get(
      Uri.parse('https://www.googleapis.com/oauth2/v3/userinfo'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode != 200) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return {
      'name': (data['name'] as String? ?? '').trim(),
      'email': (data['email'] as String? ?? '').trim(),
      'photoUrl': (data['picture'] as String? ?? '').trim(),
    };
  }

  /// Finds existing `my_arc_sync_v1.json` in the user's Google Drive (`drive.file` scope).
  static Future<String?> _findDriveFileId(String accessToken) async {
    final uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
      'q': "name = '$syncFileName' and trashed = false",
      'fields': 'files(id, name, modifiedTime)',
      'spaces': 'drive',
    });
    final res = await http.get(uri, headers: {'Authorization': 'Bearer $accessToken'});
    if (res.statusCode != 200) return null;
    final files = (jsonDecode(res.body)['files'] as List<dynamic>? ?? const []);
    if (files.isEmpty) return null;
    return files.first['id'] as String?;
  }

  /// Downloads the remote snapshot from Google Drive if it exists.
  static Future<Map<String, dynamic>?> downloadDriveSnapshot(String accessToken) async {
    final fileId = await _findDriveFileId(accessToken);
    if (fileId == null) return null;
    final uri = Uri.https('www.googleapis.com', '/drive/v3/files/$fileId', {'alt': 'media'});
    final res = await http.get(uri, headers: {'Authorization': 'Bearer $accessToken'});
    if (res.statusCode != 200) return null;
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// Uploads (creates or updates) the merged JSON snapshot in Google Drive.
  static Future<bool> uploadDriveSnapshot(
    String accessToken,
    Map<String, dynamic> snapshot,
  ) async {
    final existingId = await _findDriveFileId(accessToken);
    final bodyBytes = utf8.encode(jsonEncode(snapshot));

    if (existingId != null) {
      final uri = Uri.https(
        'www.googleapis.com',
        '/upload/drive/v3/files/$existingId',
        {'uploadType': 'media'},
      );
      final res = await http.patch(
        uri,
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
        body: bodyBytes,
      );
      return res.statusCode >= 200 && res.statusCode < 300;
    } else {
      // Multipart upload: metadata + JSON content
      const boundary = 'my_arc_sync_boundary';
      final metaJson = jsonEncode({
        'name': syncFileName,
        'mimeType': 'application/json',
      });
      final multipartBody = '--$boundary\r\n'
          'Content-Type: application/json; charset=UTF-8\r\n\r\n'
          '$metaJson\r\n'
          '--$boundary\r\n'
          'Content-Type: application/json\r\n\r\n'
          '${utf8.decode(bodyBytes)}\r\n'
          '--$boundary--';

      final uri = Uri.https(
        'www.googleapis.com',
        '/upload/drive/v3/files',
        {'uploadType': 'multipart'},
      );
      final res = await http.post(
        uri,
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'multipart/related; boundary=$boundary',
        },
        body: utf8.encode(multipartBody),
      );
      return res.statusCode >= 200 && res.statusCode < 300;
    }
  }
}
