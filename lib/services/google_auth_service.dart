import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

/// OAuth client configuration. Injected at build time with `--dart-define`
/// so no client ids / secrets are ever committed to the repo. See GOOGLE_SIGNIN_SETUP.md.
class GoogleOAuthConfig {
  /// "Android" type OAuth client (no secret). Used on Android via custom-scheme redirect + PKCE.
  static const androidClientId = String.fromEnvironment('GOOGLE_ANDROID_CLIENT_ID');

  /// "Desktop app" type OAuth client. Google requires a (non-confidential) secret on token exchange.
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

  static String get clientId => isAndroid ? androidClientId : desktopClientId;

  static bool get isConfigured =>
      clientId.isNotEmpty && (isAndroid || desktopClientSecret.isNotEmpty);

  /// Android redirect: reverse-DNS of the client id (required by Google for Android clients).
  static String get androidRedirectUri {
    final id = androidClientId.replaceAll('.apps.googleusercontent.com', '');
    return 'com.googleusercontent.apps.$id:/oauth2redirect';
  }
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

/// Proper Google sign-in: OAuth 2.0 Authorization Code + PKCE (S256) with `state` validation.
/// - Desktop (Windows/Linux): system browser + loopback redirect on 127.0.0.1 (random port).
/// - Android: system browser (Custom Tab) via AppAuth + reverse-client-id redirect.
/// Tokens live ONLY in the OS keystore (Android Keystore / DPAPI / libsecret), never in prefs.
class GoogleAuthService {
  static const _authEndpoint = 'https://accounts.google.com/o/oauth2/v2/auth';
  static const _tokenEndpoint = 'https://oauth2.googleapis.com/token';
  static const _revokeEndpoint = 'https://oauth2.googleapis.com/revoke';

  static const _kRefresh = 'my_arc_google_refresh_token';
  static const _kAccess = 'my_arc_google_access_token';
  static const _kExpiry = 'my_arc_google_access_expiry';

  final FlutterSecureStorage _secure;
  final FlutterAppAuth _appAuth = const FlutterAppAuth();
  static final _rng = Random.secure();

  GoogleAuthService({FlutterSecureStorage? secure})
      : _secure = secure ?? const FlutterSecureStorage();

  Future<bool> hasSession() async {
    try {
      return (await _secure.read(key: _kRefresh)) != null ||
          (await _secure.read(key: _kAccess)) != null;
    } catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------------- sign in

  /// Interactive sign-in. Persists tokens securely and returns the Google profile.
  Future<GoogleAccount> signIn() async {
    if (!GoogleOAuthConfig.isConfigured) {
      throw GoogleAuthException(
          'Google sign-in is not configured in this build (missing OAuth client id).');
    }
    if (GoogleOAuthConfig.isAndroid) {
      await _signInAndroid();
    } else {
      await _signInDesktop();
    }
    final token = await getAccessToken();
    final profile = token == null ? null : await fetchProfile(token);
    if (profile == null) throw GoogleAuthException('Signed in, but could not read Google profile.');
    return profile;
  }

  Future<void> _signInAndroid() async {
    try {
      final res = await _appAuth.authorizeAndExchangeCode(
        AuthorizationTokenRequest(
          GoogleOAuthConfig.androidClientId,
          GoogleOAuthConfig.androidRedirectUri,
          serviceConfiguration: const AuthorizationServiceConfiguration(
            authorizationEndpoint: _authEndpoint,
            tokenEndpoint: _tokenEndpoint,
          ),
          scopes: GoogleOAuthConfig.scopes,
          promptValues: const ['consent'],
          additionalParameters: const {'access_type': 'offline'},
        ),
      );
      if (res.accessToken == null) throw GoogleAuthException('Google returned no access token.');
      if (res.scopes != null && !res.scopes!.contains(GoogleOAuthConfig.driveScope)) {
        throw GoogleAuthException(
            'Drive access was not granted. Please tick the Google Drive permission to enable sync.');
      }
      await _persist(
        accessToken: res.accessToken!,
        refreshToken: res.refreshToken,
        expiresAt: res.accessTokenExpirationDateTime,
      );
    } on GoogleAuthException {
      rethrow;
    } on PlatformException catch (e) {
      final msg = (e.message ?? e.code).trim();
      if (msg.toLowerCase().contains('cancel')) {
        throw GoogleAuthException('Google sign-in was cancelled.');
      }
      throw GoogleAuthException('Google sign-in failed: $msg');
    } catch (e) {
      throw GoogleAuthException('Google sign-in failed: $e');
    }
  }

  Future<void> _signInDesktop() async {
    final verifier = _randomUrlSafe(64);
    final challenge = base64Url.encode(sha256.convert(ascii.encode(verifier)).bytes).replaceAll('=', '');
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

  /// Returns a valid access token, silently refreshing when near expiry. Null = must sign in again.
  Future<String?> getAccessToken() async {
    final access = await _secure.read(key: _kAccess);
    final expiry = DateTime.tryParse(await _secure.read(key: _kExpiry) ?? '');
    if (access != null &&
        expiry != null &&
        expiry.isAfter(DateTime.now().toUtc().add(const Duration(minutes: 2)))) {
      return access;
    }
    return _refresh();
  }

  Future<String?> _refresh() async {
    final refresh = await _secure.read(key: _kRefresh);
    if (refresh == null) return null;
    final http.Response res;
    try {
      res = await http.post(Uri.parse(_tokenEndpoint), body: {
        'client_id': GoogleOAuthConfig.clientId,
        if (!GoogleOAuthConfig.isAndroid) 'client_secret': GoogleOAuthConfig.desktopClientSecret,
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
      value: (expiresAt ?? DateTime.now().add(const Duration(minutes: 55))).toUtc().toIso8601String(),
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
