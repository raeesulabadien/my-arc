import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/attachment_item.dart';

/// Native OS file picker for uploading PDFs, PPTs, PSDs, images, docs, and backup files
/// across Android, Fedora Linux, Windows, and Web.
class FileUploadService {
  static const _uuid = Uuid();
  static const _maxInlineBytes = 15 * 1024 * 1024; // 15 MB per file (full backup & sync support)

  static Future<AttachmentItem?> pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      withData: true,
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.first;
    final path = kIsWeb ? file.name : (file.path ?? file.name);
    String? b64;
    if (file.bytes != null && file.bytes!.length <= _maxInlineBytes) {
      b64 = base64Encode(file.bytes!);
    }

    return AttachmentItem(
      id: _uuid.v4(),
      label: file.name,
      uri: path,
      type: AttachmentType.file,
      sizeBytes: file.size,
      bytesBase64: b64,
    );
  }

  /// Picks a `.json` or `.myarc` backup file for 1-click full restore & merge.
  static Future<String?> pickBackupJsonFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json', 'myarc'],
      withData: true,
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return null;
    final bytes = result.files.first.bytes;
    if (bytes == null) return null;
    return utf8.decode(bytes);
  }
}
