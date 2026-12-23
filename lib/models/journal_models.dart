import '../models/focus_session.dart';

class JournalPhoto {
  final String id;
  final String name;
  final String bytesBase64;

  const JournalPhoto({
    required this.id,
    required this.name,
    required this.bytesBase64,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'bytesBase64': bytesBase64,
      };

  factory JournalPhoto.fromJson(Map<String, dynamic> json) => JournalPhoto(
        id: json['id'] as String,
        name: json['name'] as String? ?? 'Photo',
        bytesBase64: json['bytesBase64'] as String? ?? '',
      );
}

class JournalVoiceNote {
  final String id;
  final String label;
  final int durationSeconds;
  final String audioPathOrUrl; // Fallback path/URL
  final String audioBytesBase64; // Real encrypted audio bytes (100% portable across devices & reinstalls!)
  final String mimeType; // e.g. 'audio/webm', 'audio/mp4', 'audio/wav'
  final DateTime createdAt;

  const JournalVoiceNote({
    required this.id,
    required this.label,
    required this.durationSeconds,
    this.audioPathOrUrl = '',
    this.audioBytesBase64 = '',
    this.mimeType = 'audio/webm',
    required this.createdAt,
  });

  String get formattedDuration {
    final m = (durationSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (durationSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'durationSeconds': durationSeconds,
        'audioPathOrUrl': audioPathOrUrl,
        'audioBytesBase64': audioBytesBase64,
        'mimeType': mimeType,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  factory JournalVoiceNote.fromJson(Map<String, dynamic> json) => JournalVoiceNote(
        id: json['id'] as String,
        label: json['label'] as String? ?? 'Voice Note',
        durationSeconds: json['durationSeconds'] as int? ?? 0,
        audioPathOrUrl: json['audioPathOrUrl'] as String? ?? '',
        audioBytesBase64: json['audioBytesBase64'] as String? ?? '',
        mimeType: json['mimeType'] as String? ?? 'audio/webm',
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

/// Decrypted in-memory journal entry (ONLY lives in RAM while the vault is unlocked).
class JournalEntry {
  final String id;
  final String dateKey;
  final String title;
  final String body;
  final EnergyTag? energyTag;
  final List<JournalPhoto> photos;
  final List<JournalVoiceNote> voiceNotes;
  final DateTime createdAt;
  final DateTime updatedAt;

  const JournalEntry({
    required this.id,
    required this.dateKey,
    required this.title,
    required this.body,
    this.energyTag,
    this.photos = const [],
    this.voiceNotes = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> contentToJson() => {
        'title': title,
        'body': body,
        'energyTag': energyTag?.name,
        'photos': photos.map((p) => p.toJson()).toList(),
        'voiceNotes': voiceNotes.map((v) => v.toJson()).toList(),
      };

  static JournalEntry fromDecrypted({
    required EncryptedJournalRecord record,
    required Map<String, dynamic> contentJson,
  }) {
    final energyName = contentJson['energyTag'] as String?;
    final rawPhotos = contentJson['photos'] as List<dynamic>? ?? const [];
    final rawVoices = contentJson['voiceNotes'] as List<dynamic>? ?? const [];
    return JournalEntry(
      id: record.id,
      dateKey: record.dateKey,
      title: contentJson['title'] as String? ?? '',
      body: contentJson['body'] as String? ?? '',
      energyTag: energyName != null
          ? EnergyTag.values.firstWhere(
              (e) => e.name == energyName,
              orElse: () => EnergyTag.neutral,
            )
          : null,
      photos: rawPhotos
          .map((e) => JournalPhoto.fromJson(e as Map<String, dynamic>))
          .toList(),
      voiceNotes: rawVoices
          .map((e) => JournalVoiceNote.fromJson(e as Map<String, dynamic>))
          .toList(),
      createdAt: record.createdAt,
      updatedAt: record.updatedAt,
    );
  }
}

/// Stored on disk & synced — 100% AES-256-GCM ciphertext.
class EncryptedJournalRecord {
  final String id;
  final String dateKey;
  final String ciphertextB64;
  final String nonceB64;
  final String macB64;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const EncryptedJournalRecord({
    required this.id,
    required this.dateKey,
    required this.ciphertextB64,
    required this.nonceB64,
    required this.macB64,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'dateKey': dateKey,
        'ciphertextB64': ciphertextB64,
        'nonceB64': nonceB64,
        'macB64': macB64,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'deletedAt': deletedAt?.toUtc().toIso8601String(),
      };

  factory EncryptedJournalRecord.fromJson(Map<String, dynamic> json) =>
      EncryptedJournalRecord(
        id: json['id'] as String,
        dateKey: json['dateKey'] as String,
        ciphertextB64: json['ciphertextB64'] as String,
        nonceB64: json['nonceB64'] as String,
        macB64: json['macB64'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        deletedAt: json['deletedAt'] != null
            ? DateTime.parse(json['deletedAt'] as String)
            : null,
      );
}
