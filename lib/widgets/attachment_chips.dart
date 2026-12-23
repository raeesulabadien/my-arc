import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/attachment_item.dart';
import '../theme/app_theme.dart';
import 'arc_toast.dart';
import 'file_opener_stub.dart' if (dart.library.html) 'file_opener_web.dart' as file_opener;

/// Renders frictionless 1-tap quick-open chips for URLs and uploaded files
/// (PDF, PPT/PPTX, DOC/DOCX, PSD, images) across Android, Fedora Linux, Windows, and Web.
class AttachmentChips extends StatelessWidget {
  final List<AttachmentItem> attachments;
  final void Function(String id)? onRemove;

  const AttachmentChips({
    super.key,
    required this.attachments,
    this.onRemove,
  });

  String _mimeForExt(String ext) {
    return switch (ext) {
      'pdf' => 'application/pdf',
      'ppt' => 'application/vnd.ms-powerpoint',
      'pptx' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'doc' => 'application/msword',
      'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'txt' || 'md' => 'text/plain',
      'psd' => 'image/vnd.adobe.photoshop',
      _ => 'application/octet-stream',
    };
  }

  Future<void> _openAttachment(BuildContext context, AttachmentItem item) async {
    // 1. Web URLs
    if (item.type == AttachmentType.link) {
      final raw = item.uri.startsWith('http') ? item.uri : 'https://${item.uri}';
      final uri = Uri.tryParse(raw);
      if (uri != null && await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    }

    // 2. Uploaded / synced file bytes (works on Web, Android, Fedora Linux & Windows!)
    if (item.bytesBase64 != null && item.bytesBase64!.isNotEmpty) {
      final bytes = base64Decode(item.bytesBase64!);
      final opened = await file_opener.openFileBytes(
        bytes,
        _mimeForExt(item.fileExtension),
        item.label,
      );
      if (opened) return;
    }

    // 3. Fallback: local native path
    if (!kIsWeb && item.uri.isNotEmpty) {
      final fileUri = Uri.file(item.uri);
      if (await canLaunchUrl(fileUri)) {
        await launchUrl(fileUri, mode: LaunchMode.externalApplication);
        return;
      }
    }

    await Clipboard.setData(ClipboardData(text: item.uri));
    if (context.mounted) {
      ArcToast.show(context, 'File data missing — re-upload "${item.label}"',
          icon: Icons.upload_file_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (attachments.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: attachments.map((item) {
        final ext = item.fileExtension;
        final isPpt = ext == 'ppt' || ext == 'pptx';
        final color = item.type == AttachmentType.link
            ? ArcColors.sky
            : item.isPdf
                ? ArcColors.coral
                : isPpt
                    ? ArcColors.amber
                    : item.isPsd
                        ? ArcColors.violet
                        : ArcColors.emerald;
        final icon = item.type == AttachmentType.link
            ? Icons.link_rounded
            : item.isPdf
                ? Icons.picture_as_pdf_rounded
                : isPpt
                    ? Icons.slideshow_rounded
                    : item.isPsd
                        ? Icons.brush_rounded
                        : Icons.insert_drive_file_rounded;

        return InkWell(
          onTap: () => _openAttachment(context, item),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: color.withValues(alpha: 0.30)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 13, color: color),
                const SizedBox(width: 5),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 190),
                  child: Text(
                    item.formattedSize.isNotEmpty
                        ? '${item.label} (${item.formattedSize})'
                        : item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
                if (onRemove != null) ...[
                  const SizedBox(width: 4),
                  GestureDetector(
                    onTap: () => onRemove!(item.id),
                    child: Icon(Icons.close_rounded, size: 13, color: color),
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
