import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

/// OAuth client configuration.
/// - Android uses native Google Sign-In (Google Play Services matches package name + release SHA-1
///   automatically against your Android OAuth client in Google Cloud — no secret or redirect URI needed).
/// - Desktop (Windows/Linux) injects the Desktop OAuth client id + secret at build time via `--dart-define`.
class GoogleOAuthConfig {
  static const desktopClientId = String.fromEnvironment('GOOGLE_DESKTOP_CLIENT_ID');
  static const desktopClientSecret = String.fromEnvironment('GOOGLE_DESKTOP_CLIENT_SECRET');

  /// Least-privilege scope: only My Arc's own hidden app-data folder (never the user's Drive files).
  static const scopes = <String>[
    'openid',
    'email',
    'profile',
    'https://www.googleapis.com/auth/drive.appdata',
  ];
  static const driveScope = 'https://www.googleapis.com/auth/drive.appdata';

  static bool get isAndroid => !kIsWeb && Platform.isAndroid;

  static bool get isConfigured =>
      isAndroid || (desktopClientId.isNotEmpty && desktopClientSecret.isNotEmpty);
}

class GoogleAuthException implements Exception {
  final String message;
  GoogleAuthException(this.message);
  @override
  String toString() => message;
}

class GoogleAccount {
  final String name;
  final String email;
  final String photoUrl;
  const GoogleAccount({required this.name, required this.email, required this.photoUrl});
}

/// Cross-platform Google sign-in:
/// - Android: native in-app Google account picker (Google Play Services) using device accounts.
/// - Desktop (Windows/Linux): OAuth 2.0 Authorization Code + PKCE (S256) in system browser + loopback 127.0.0.1.
/// Tokens live ONLY in Google Play Services / OS keystore (DPAPI / libsecret), never in SharedPreferences.
class GoogleAuthService {
  static const _authEndpoint = 'https://accounts.google.com/o/oauth2/v2/auth';
  static const _tokenEndpoint = 'https://oauth2.googleapis.com/token';
  static const _revokeEndpoint = 'https://oauth2.googleapis.com/revoke';

  static const _kRefresh = 'my_arc_google_refresh_token';
  static const _kAccess = 'my_arc_google_access_token';
  static const _kExpiry = 'my_arc_google_access_expiry';

  final FlutterSecureStorage _secure;
  GoogleSignIn? _androidSignIn;
  static final _rng = Random.secure();

  GoogleAuthService({FlutterSecureStorage? secure})
      : _secure = secure ?? const FlutterSecureStorage();

  GoogleSignIn get _googleSignIn => _androidSignIn ??= GoogleSignIn(
        scopes: const <String>[
          'email',
          'profile',
          GoogleOAuthConfig.driveScope,
        ],
      );

  Future<bool> hasSession() async {
    try {
      if (GoogleOAuthConfig.isAndroid) {
        return await _googleSignIn.isSignedIn();
      }
      return (await _secure.read(key: _kRefresh)) != null ||
          (await _secure.read(key: _kAccess)) != null;
    } catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------------- sign in

  /// Interactive sign-in. Returns the Google profile (Name, Email, Photo).
  Future<GoogleAccount> signIn() async {
    if (!GoogleOAuthConfig.isConfigured) {
      throw GoogleAuthException(
          'Google sign-in is not configured in this build (missing OAuth client id).');
    }
    if (GoogleOAuthConfig.isAndroid) {
      return _signInAndroid();
    }
    await _signInDesktop();
    final token = await getAccessToken();
    final profile = token == null ? null : await fetchProfile(token);
    if (profile == null) throw GoogleAuthException('Signed in, but could not read Google profile.');
    return profile;
  }

  Future<GoogleAccount> _signInAndroid() async {
    try {
      final account = await _googleSignIn.signIn();
      if (account == null) {
        throw GoogleAuthException('Google sign-in was cancelled.');
      }
      final granted = await _googleSignIn.requestScopes(
        const <String>[GoogleOAuthConfig.driveScope],
      );
      if (!granted) {
        throw GoogleAuthException(
            'Drive access was not granted. Please allow Google Drive permission to enable sync.');
      }
      final auth = await account.authentication;
      if (auth.accessToken == null || auth.accessToken!.isEmpty) {
        throw GoogleAuthException('Google did not return an access token.');
      }
      return GoogleAccount(
        name: (account.displayName ?? '').trim(),
        email: account.email.trim(),
        photoUrl: (account.photoUrl ?? '').trim(),
      );
    } on GoogleAuthException {
      rethrow;
    } on PlatformException catch (e) {
      final raw = '${e.code}: ${e.message ?? ''}'.trim();
      if (raw.contains('12501') || raw.toLowerCase().contains('cancel')) {
        throw GoogleAuthException('Google sign-in was cancelled.');
      }
      if (raw.contains('10:')) {
        throw GoogleAuthException(
            'Google sign-in config mismatch (code 10). Check Android SHA-1 & package name in Google Cloud.');
      }
      if (raw.contains('7:')) {
        throw GoogleAuthException('Network error during Google sign-in. Check your connection.');
      }
      throw GoogleAuthException('Google sign-in failed ($raw).');
    } catch (e) {
      throw GoogleAuthException('Google sign-in failed: $e');
    }
  }

  Future<void> _signInDesktop() async {
    final verifier = _randomUrlSafe(64);
    final challenge =
        base64Url.encode(sha256.convert(ascii.encode(verifier)).bytes).replaceAll('=', '');
    final state = _randomUrlSafe(32);

    // Loopback only (127.0.0.1) so nothing on the network can read the redirect.
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final redirectUri = 'http://127.0.0.1:${server.port}/oauth2redirect';

    try {
      final authUri = Uri.parse(_authEndpoint).replace(queryParameters: {
        'client_id': GoogleOAuthConfig.desktopClientId,
        'redirect_uri': redirectUri,
        'response_type': 'code',
        'scope': GoogleOAuthConfig.scopes.join(' '),
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
        'state': state,
        'access_type': 'offline',
        'prompt': 'consent',
      });
      if (!await launchUrl(authUri, mode: LaunchMode.externalApplication)) {
        throw GoogleAuthException('Could not open your browser for Google sign-in.');
      }

      final code = await _awaitRedirect(server, state).timeout(
        const Duration(minutes: 3),
        onTimeout: () => throw GoogleAuthException('Google sign-in timed out.'),
      );

      final res = await http.post(Uri.parse(_tokenEndpoint), body: {
        'client_id': GoogleOAuthConfig.desktopClientId,
        'client_secret': GoogleOAuthConfig.desktopClientSecret,
        'code': code,
        'code_verifier': verifier,
        'grant_type': 'authorization_code',
        'redirect_uri': redirectUri,
      });
      if (res.statusCode != 200) {
        throw GoogleAuthException('Google token exchange failed (${res.statusCode}).');
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final granted = (data['scope'] as String? ?? '').split(' ');
      if (!granted.contains(GoogleOAuthConfig.driveScope)) {
        throw GoogleAuthException(
            'Drive access was not granted. Please tick the Google Drive permission to enable sync.');
      }
      await _persistTokenResponse(data);
    } finally {
      await server.close(force: true);
    }
  }

  Future<String> _awaitRedirect(HttpServer server, String expectedState) async {
    await for (final req in server) {
      if (req.uri.path != '/oauth2redirect') {
        req.response.statusCode = 404;
        await req.response.close();
        continue;
      }
      final q = req.uri.queryParameters;
      String? error;
      String? code;
      if (q['state'] != expectedState) {
        error = 'Invalid state';
      } else if (q['error'] != null) {
        error = q['error'];
      } else {
        code = q['code'];
        if (code == null || code.isEmpty) error = 'Missing code';
      }
      req.response
        ..statusCode = 200
        ..headers.contentType = ContentType.html
        ..headers.set('Cache-Control', 'no-store')
        ..write('<!doctype html><meta charset="utf-8"><title>My Arc</title>'
            '<body style="font-family:sans-serif;text-align:center;margin-top:20vh">'
            '<h2>${error == null ? 'Signed in to My Arc' : 'Sign-in failed'}</h2>'
            '<p>You can close this tab and return to the app.</p></body>');
      await req.response.close();
      if (error != null) throw GoogleAuthException('Google sign-in failed: $error');
      return code!;
    }
    throw GoogleAuthException('Google sign-in was cancelled.');
  }

  // ----------------------------------------------------------------- tokens

  /// Returns a valid access token, silently refreshing when near expiry.
  /// Pass [forceRefresh] = true after an HTTP 401 to invalidate any cached token and get a fresh one.
  Future<String?> getAccessToken({bool forceRefresh = false}) async {
    if (GoogleOAuthConfig.isAndroid) {
      try {
        final user =
            _googleSignIn.currentUser ?? await _googleSignIn.signInSilently(suppressErrors: true);
        if (user == null) return null;
        if (forceRefresh) {
          await user.clearAuthCache();
        }
        final auth = await user.authentication;
        return auth.accessToken;
      } catch (_) {
        return null;
      }
    }
    if (!forceRefresh) {
      final access = await _secure.read(key: _kAccess);
      final expiry = DateTime.tryParse(await _secure.read(key: _kExpiry) ?? '');
      if (access != null &&
          expiry != null &&
          expiry.isAfter(DateTime.now().toUtc().add(const Duration(minutes: 2)))) {
        return access;
      }
    }
    return _refreshDesktop();
  }

  Future<String?> _refreshDesktop() async {
    final refresh = await _secure.read(key: _kRefresh);
    if (refresh == null) return null;
    final http.Response res;
    try {
      res = await http.post(Uri.parse(_tokenEndpoint), body: {
        'client_id': GoogleOAuthConfig.desktopClientId,
        'client_secret': GoogleOAuthConfig.desktopClientSecret,
        'refresh_token': refresh,
        'grant_type': 'refresh_token',
      }).timeout(const Duration(seconds: 20));
    } catch (_) {
      return null; // offline: keep session, try again later
    }
    if (res.statusCode == 400 || res.statusCode == 401) {
      // Refresh token revoked/expired -> force a clean re-sign-in.
      await _clear();
      return null;
    }
    if (res.statusCode != 200) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    await _persistTokenResponse(data, keepRefresh: refresh);
    return data['access_token'] as String?;
  }

  Future<void> _persistTokenResponse(Map<String, dynamic> data, {String? keepRefresh}) {
    final secs = (data['expires_in'] as num?)?.toInt() ?? 3600;
    return _persist(
      accessToken: data['access_token'] as String,
      refreshToken: (data['refresh_token'] as String?) ?? keepRefresh,
      expiresAt: DateTime.now().toUtc().add(Duration(seconds: secs)),
    );
  }

  Future<void> _persist({
    required String accessToken,
    String? refreshToken,
    DateTime? expiresAt,
  }) async {
    await _secure.write(key: _kAccess, value: accessToken);
    await _secure.write(
      key: _kExpiry,
      value: (expiresAt ?? DateTime.now().add(const Duration(minutes: 55)))
          .toUtc()
          .toIso8601String(),
    );
    if (refreshToken != null) await _secure.write(key: _kRefresh, value: refreshToken);
  }

  Future<void> _clear() async {
    await _secure.delete(key: _kAccess);
    await _secure.delete(key: _kExpiry);
    await _secure.delete(key: _kRefresh);
  }

  /// Revokes the grant at Google and wipes local tokens.
  Future<void> signOut() async {
    if (GoogleOAuthConfig.isAndroid) {
      try {
        await _googleSignIn.disconnect();
      } catch (_) {
        try {
          await _googleSignIn.signOut();
        } catch (_) {}
      }
      return;
    }
    final token = await _secure.read(key: _kRefresh) ?? await _secure.read(key: _kAccess);
    if (token != null) {
      try {
        await http
            .post(Uri.parse(_revokeEndpoint), body: {'token': token})
            .timeout(const Duration(seconds: 10));
      } catch (_) {/* best effort; local tokens are wiped regardless */}
    }
    await _clear();
  }

  static Future<GoogleAccount?> fetchProfile(String accessToken) async {
    try {
      final res = await http.get(
        Uri.parse('https://openidconnect.googleapis.com/v1/userinfo'),
        headers: {'Authorization': 'Bearer $accessToken'},
      ).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return null;
      final d = jsonDecode(res.body) as Map<String, dynamic>;
      return GoogleAccount(
        name: (d['name'] as String? ?? '').trim(),
        email: (d['email'] as String? ?? '').trim(),
        photoUrl: (d['picture'] as String? ?? '').trim(),
      );
    } catch (_) {
      return null;
    }
  }

  static String _randomUrlSafe(int bytes) =>
      base64Url.encode(List<int>.generate(bytes, (_) => _rng.nextInt(256))).replaceAll('=', '');
}
