import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'sync_engine.dart';
import 'vault_crypto.dart';

/// Holds the *sync key* (random 256-bit AES key) in the OS keystore.
/// The same key is stored in Drive only in wrapped form (passphrase + recovery key),
/// so Google never sees anything but ciphertext.
class SyncKeyStore {
  static const _kKey = 'my_arc_sync_key_b64';
  static const _kConfig = 'my_arc_sync_vault_config';
  final FlutterSecureStorage _s;
  SyncKeyStore({FlutterSecureStorage? storage}) : _s = storage ?? const FlutterSecureStorage();

  Future<SecretKey?> loadKey() async {
    final b64 = await _s.read(key: _kKey);
    return b64 == null ? null : SecretKey(base64Decode(b64));
  }

  Future<VaultConfig?> loadConfig() async {
    final raw = await _s.read(key: _kConfig);
    if (raw == null) return null;
    return VaultConfig.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
  }

  Future<void> save(SecretKey key, VaultConfig config) async {
    await _s.write(key: _kKey, value: base64Encode(await key.extractBytes()));
    await _s.write(key: _kConfig, value: jsonEncode(config.toJson()));
  }

  Future<void> clear() async {
    await _s.delete(key: _kKey);
    await _s.delete(key: _kConfig);
  }
}

/// Encrypts the WHOLE snapshot (AES-256-GCM) into the file stored in Drive.
class SyncEnvelope {
  static Future<Map<String, dynamic>> seal(
    Map<String, dynamic> snapshot,
    SecretKey key,
    VaultConfig config,
  ) async {
    final p = await VaultCrypto.encryptText(jsonEncode(snapshot), key);
    return {
      'format': 'my_arc_sync',
      'schema': SyncEngine.schemaVersion,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      'vault': config.toJson(),
      'payload': {'c': p.ciphertextB64, 'n': p.nonceB64, 'm': p.macB64},
    };
  }

  static int schemaOf(Map<String, dynamic> env) => (env['schema'] as num?)?.toInt() ?? 0;

  static VaultConfig configOf(Map<String, dynamic> env) =>
      VaultConfig.fromJson(Map<String, dynamic>.from(env['vault'] as Map));

  /// Returns null if the key cannot decrypt (wrong key / tampered file).
  static Future<Map<String, dynamic>?> open(Map<String, dynamic> env, SecretKey key) async {
    try {
      final p = Map<String, dynamic>.from(env['payload'] as Map);
      final text = await VaultCrypto.decryptText(
        EncryptedPayload(
          ciphertextB64: p['c'] as String,
          nonceB64: p['n'] as String,
          macB64: p['m'] as String,
        ),
        key,
      );
      return Map<String, dynamic>.from(jsonDecode(text) as Map);
    } catch (_) {
      return null;
    }
  }
}

enum SyncStatus { ok, needsCreate, needsUnlock, signInRequired, error }

class SyncResult {
  final SyncStatus status;
  final String message;
  const SyncResult(this.status, this.message);
}
