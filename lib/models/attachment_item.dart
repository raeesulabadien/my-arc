/// Quick-open attachment for a Task or Calendar Event (URL link or uploaded PDF/PSD/doc).
enum AttachmentType { link, file }

class AttachmentItem {
  final String id;
  final String label;
  final String uri; // https://..., local path on Android/Linux, or filename
  final AttachmentType type;
  final int? sizeBytes;
  final String? bytesBase64; // Optional inline data for instant cross-platform access

  const AttachmentItem({
    required this.id,
    required this.label,
    required this.uri,
    required this.type,
    this.sizeBytes,
    this.bytesBase64,
  });

  String get fileExtension {
    final clean = (label.contains('.') ? label : uri).split('?').first;
    final dot = clean.lastIndexOf('.');
    if (dot == -1 || dot == clean.length - 1) return '';
    return clean.substring(dot + 1).toLowerCase();
  }

  bool get isPdf => fileExtension == 'pdf';
  bool get isPsd => fileExtension == 'psd';

  String get formattedSize {
    if (sizeBytes == null || sizeBytes! <= 0) return '';
    if (sizeBytes! < 1024) return '${sizeBytes!} B';
    if (sizeBytes! < 1024 * 1024) return '${(sizeBytes! / 1024).toStringAsFixed(0)} KB';
    return '${(sizeBytes! / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'uri': uri,
        'type': type.name,
        'sizeBytes': sizeBytes,
        'bytesBase64': bytesBase64,
      };

  factory AttachmentItem.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'link';
    return AttachmentItem(
      id: json['id'] as String,
      label: json['label'] as String? ?? 'Attachment',
      uri: json['uri'] as String? ?? '',
      type: AttachmentType.values.firstWhere(
        (t) => t.name == typeName,
        orElse: () => AttachmentType.link,
      ),
      sizeBytes: json['sizeBytes'] as int?,
      bytesBase64: json['bytesBase64'] as String?,
    );
  }
}
