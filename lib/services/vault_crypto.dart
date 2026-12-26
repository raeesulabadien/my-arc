import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';

/// Persisted vault metadata (contains ONLY wrapped keys & salts — never plaintext secrets).
class VaultConfig {
  final String passphraseSaltB64;
  final String passphraseWrappedKeyB64;
  final String passphraseNonceB64;
  final String passphraseMacB64;

  final String recoverySaltB64;
  final String recoveryWrappedKeyB64;
  final String recoveryNonceB64;
  final String recoveryMacB64;

  /// PBKDF2-HMAC-SHA256 iteration count. Defaults to 30000 for legacy v1 configs.
  final int kdfIterations;

  /// UTC ISO-8601 timestamp when this vault was created/updated (used for conflict-free sync).
  final String? updatedAt;

  const VaultConfig({
    required this.passphraseSaltB64,
    required this.passphraseWrappedKeyB64,
    required this.passphraseNonceB64,
    required this.passphraseMacB64,
    required this.recoverySaltB64,
    required this.recoveryWrappedKeyB64,
    required this.recoveryNonceB64,
    required this.recoveryMacB64,
    this.kdfIterations = 30000,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'passphraseSaltB64': passphraseSaltB64,
        'passphraseWrappedKeyB64': passphraseWrappedKeyB64,
        'passphraseNonceB64': passphraseNonceB64,
        'passphraseMacB64': passphraseMacB64,
        'recoverySaltB64': recoverySaltB64,
        'recoveryWrappedKeyB64': recoveryWrappedKeyB64,
        'recoveryNonceB64': recoveryNonceB64,
        'recoveryMacB64': recoveryMacB64,
        'kdfIterations': kdfIterations,
        if (updatedAt != null) 'updatedAt': updatedAt,
      };

  factory VaultConfig.fromJson(Map<String, dynamic> json) => VaultConfig(
        passphraseSaltB64: json['passphraseSaltB64'] as String,
        passphraseWrappedKeyB64: json['passphraseWrappedKeyB64'] as String,
        passphraseNonceB64: json['passphraseNonceB64'] as String,
        passphraseMacB64: json['passphraseMacB64'] as String,
        recoverySaltB64: json['recoverySaltB64'] as String,
        recoveryWrappedKeyB64: json['recoveryWrappedKeyB64'] as String,
        recoveryNonceB64: json['recoveryNonceB64'] as String,
        recoveryMacB64: json['recoveryMacB64'] as String,
        kdfIterations: (json['kdfIterations'] as num?)?.toInt() ?? 30000,
        updatedAt: json['updatedAt'] as String?,
      );
}

class EncryptedPayload {
  final String ciphertextB64;
  final String nonceB64;
  final String macB64;

  const EncryptedPayload({
    required this.ciphertextB64,
    required this.nonceB64,
    required this.macB64,
  });
}

class VaultSetupResult {
  final VaultConfig config;
  final SecretKey vaultKey;
  final String recoveryKeyDisplay;

  const VaultSetupResult({
    required this.config,
    required this.vaultKey,
    required this.recoveryKeyDisplay,
  });
}

/// Client-side authenticated encryption engine for My Arc's Private Journal Vault.
/// Uses AES-256-GCM + PBKDF2-HMAC-SHA256 (works identically on Android, Fedora Linux, and Web).
class VaultCrypto {
  /// Strong PBKDF2-HMAC-SHA256 cost for newly created vaults & encrypted sync envelopes.
  static const int defaultIterations = 120000;

  static final _cipher = AesGcm.with256bits();
  static final _rng = Random.secure();

  static List<int> _randomBytes(int length) =>
      List<int>.generate(length, (_) => _rng.nextInt(256));

  static String _generateRecoveryKey() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    String block() => List.generate(4, (_) => chars[_rng.nextInt(chars.length)]).join();
    return 'ARC-${block()}-${block()}-${block()}-${block()}';
  }

  static Future<SecretKey> _deriveWrappingKey(
    String secret,
    List<int> salt, {
    required int iterations,
  }) {
    final kdf = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    return kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(secret.trim())),
      nonce: salt,
    );
  }

  /// Creates a brand-new 256-bit vault key, wraps it with both the user's passphrase
  /// and a generated one-time Recovery Key.
  static Future<VaultSetupResult> createVault(
    String passphrase, {
    int iterations = defaultIterations,
  }) async {
    final rawVaultKey = _randomBytes(32);
    final vaultKey = SecretKey(rawVaultKey);
    final recoveryKey = _generateRecoveryKey();

    final passSalt = _randomBytes(16);
    final passWrapKey =
        await _deriveWrappingKey(passphrase, passSalt, iterations: iterations);
    final passBox = await _cipher.encrypt(
      rawVaultKey,
      secretKey: passWrapKey,
      nonce: _randomBytes(12),
    );

    final recSalt = _randomBytes(16);
    final recWrapKey =
        await _deriveWrappingKey(recoveryKey, recSalt, iterations: iterations);
    final recBox = await _cipher.encrypt(
      rawVaultKey,
      secretKey: recWrapKey,
      nonce: _randomBytes(12),
    );

    final config = VaultConfig(
      passphraseSaltB64: base64Encode(passSalt),
      passphraseWrappedKeyB64: base64Encode(passBox.cipherText),
      passphraseNonceB64: base64Encode(passBox.nonce),
      passphraseMacB64: base64Encode(passBox.mac.bytes),
      recoverySaltB64: base64Encode(recSalt),
      recoveryWrappedKeyB64: base64Encode(recBox.cipherText),
      recoveryNonceB64: base64Encode(recBox.nonce),
      recoveryMacB64: base64Encode(recBox.mac.bytes),
      kdfIterations: iterations,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );

    return VaultSetupResult(
      config: config,
      vaultKey: vaultKey,
      recoveryKeyDisplay: recoveryKey,
    );
  }

  /// Attempts to unlock the vault using either the Master Passphrase or the Recovery Key.
  /// Handles whitespace normalization and legacy iteration fallback (30000 / 120000).
  /// Returns null if invalid.
  static Future<SecretKey?> unlockVault(VaultConfig config, String inputSecret) async {
    final cleanInput = inputSecret.trim();
    if (cleanInput.isEmpty) return null;
    final cleanRecovery = cleanInput.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    final iterationCandidates = <int>[
      config.kdfIterations,
      if (config.kdfIterations != 30000) 30000,
      if (config.kdfIterations != defaultIterations) defaultIterations,
    ];

    for (final iters in iterationCandidates) {
      // 1. Try Master Passphrase
      try {
        final salt = base64Decode(config.passphraseSaltB64);
        final wrapKey = await _deriveWrappingKey(
          cleanInput,
          salt,
          iterations: iters,
        );
        final box = SecretBox(
          base64Decode(config.passphraseWrappedKeyB64),
          nonce: base64Decode(config.passphraseNonceB64),
          mac: Mac(base64Decode(config.passphraseMacB64)),
        );
        final rawKey = await _cipher.decrypt(box, secretKey: wrapKey);
        return SecretKey(rawKey);
      } catch (_) {}

      // 2. Try Recovery Key (case-insensitive, whitespace-stripped)
      try {
        final salt = base64Decode(config.recoverySaltB64);
        final wrapKey = await _deriveWrappingKey(
          cleanRecovery,
          salt,
          iterations: iters,
        );
        final box = SecretBox(
          base64Decode(config.recoveryWrappedKeyB64),
          nonce: base64Decode(config.recoveryNonceB64),
          mac: Mac(base64Decode(config.recoveryMacB64)),
        );
        final rawKey = await _cipher.decrypt(box, secretKey: wrapKey);
        return SecretKey(rawKey);
      } catch (_) {}
    }
    return null;
  }

  static Future<EncryptedPayload> encryptText(String plaintext, SecretKey vaultKey) async {
    final box = await _cipher.encrypt(
      utf8.encode(plaintext),
      secretKey: vaultKey,
      nonce: _randomBytes(12),
    );
    return EncryptedPayload(
      ciphertextB64: base64Encode(box.cipherText),
      nonceB64: base64Encode(box.nonce),
      macB64: base64Encode(box.mac.bytes),
    );
  }

  static Future<String> decryptText(EncryptedPayload payload, SecretKey vaultKey) async {
    final box = SecretBox(
      base64Decode(payload.ciphertextB64),
      nonce: base64Decode(payload.nonceB64),
      mac: Mac(base64Decode(payload.macB64)),
    );
    final clearBytes = await _cipher.decrypt(box, secretKey: vaultKey);
    return utf8.decode(clearBytes);
  }
}
