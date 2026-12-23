import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/attachment_item.dart';

/// Native OS file picker for uploading PDFs, PPTs, PSDs, images, docs, and backup files
/// across Android, Fedora Linux, Windows, and Web (file_picker 13.6.3+).
class FileUploadService {
  static const _uuid = Uuid();
  static const _maxInlineBytes = 15 * 1024 * 1024; // 15 MB per file

  static Future<AttachmentItem?> pickFile() async {
    final file = await FilePicker.pickFile();
    if (file == null) return null;

    final path = kIsWeb ? file.name : (file.path ?? file.name);
    final size = await file.length() ?? 0;
    String? b64;
    if (size <= _maxInlineBytes) {
      final bytes = await file.readAsBytes();
      if (bytes.length <= _maxInlineBytes) {
        b64 = base64Encode(bytes);
      }
    }

    return AttachmentItem(
      id: _uuid.v4(),
      label: file.name,
      uri: path,
      type: AttachmentType.file,
      sizeBytes: size,
      bytesBase64: b64,
    );
  }

  /// Picks a `.json` or `.myarc` backup file for 1-click full restore & merge.
  static Future<String?> pickBackupJsonFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json', 'myarc'],
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return utf8.decode(bytes);
  }
}
