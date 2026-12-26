import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/attachment_item.dart';
import '../widgets/arc_toast.dart';

/// Robust cross-platform file & URL attachment service (Android, Windows, Fedora Linux, Web).
/// Safely embeds portable bytes up to 12 MB for seamless encrypted cross-device sync,
/// warns gracefully on oversized files, and cleans/extracts metadata from pasted URLs.
class FileUploadService {
  static const _uuid = Uuid();
  static const int maxInlineBytes = 12 * 1024 * 1024; // 12 MB sync-safe ceiling

  static Future<AttachmentItem?> pickFile({BuildContext? context}) async {
    try {
      final file = await FilePicker.pickFile();
      if (file == null) return null;

      final path = kIsWeb ? file.name : (file.path ?? file.name);
      final size = await file.length() ?? 0;
      String? b64;

      if (size <= maxInlineBytes) {
        final bytes = await file.readAsBytes();
        if (bytes.length <= maxInlineBytes) {
          b64 = base64Encode(bytes);
        }
      } else if (context != null && context.mounted) {
        ArcToast.show(
          context,
          'Linked locally (>12 MB — too large for cloud sync)',
          icon: Icons.info_outline_rounded,
        );
      }

      return AttachmentItem(
        id: _uuid.v4(),
        label: file.name,
        uri: path,
        type: AttachmentType.file,
        sizeBytes: size,
        bytesBase64: b64,
      );
    } catch (_) {
      if (context != null && context.mounted) {
        ArcToast.show(
          context,
          'Could not open file picker on this system',
          icon: Icons.error_outline_rounded,
        );
      }
      return null;
    }
  }

  /// Normalizes a pasted URL, strips common tracking parameters (`utm_*`, `fbclid`),
  /// and derives a clean human-readable title when none is provided.
  static ({String cleanUrl, String suggestedTitle, String domain}) parseWebUrl(
    String rawInput, {
    String? customTitle,
  }) {
    var trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return (cleanUrl: '', suggestedTitle: '', domain: '');
    }
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'https://$trimmed';
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty) {
      return (
        cleanUrl: trimmed,
        suggestedTitle: (customTitle ?? '').trim().isNotEmpty ? customTitle!.trim() : trimmed,
        domain: '',
      );
    }

    // Strip noisy analytics query params (construct fresh Uri because Uri.replace(queryParameters: null) keeps old params!)
    final filteredQuery = Map<String, String>.from(uri.queryParameters)
      ..removeWhere((k, _) {
        final lk = k.toLowerCase();
        return lk.startsWith('utm_') || lk == 'fbclid' || lk == 'gclid' || lk == 'ref';
      });
    final cleanUri = Uri(
      scheme: uri.scheme,
      userInfo: uri.userInfo.isEmpty ? null : uri.userInfo,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: uri.path,
      queryParameters: filteredQuery.isEmpty ? null : filteredQuery,
      fragment: uri.hasFragment ? uri.fragment : null,
    );
    final cleanUrl = cleanUri.toString().replaceAll(RegExp(r'\?$'), '');
    final domain = uri.host.replaceFirst(RegExp(r'^www\.'), '');

    if (customTitle != null && customTitle.trim().isNotEmpty) {
      return (cleanUrl: cleanUrl, suggestedTitle: customTitle.trim(), domain: domain);
    }

    // Build a readable title from the last meaningful URL path segment
    final segments = uri.pathSegments.where((s) => s.trim().isNotEmpty).toList();
    if (segments.isNotEmpty) {
      final slug = Uri.decodeComponent(segments.last)
          .replaceAll(RegExp(r'\.[a-zA-Z0-9]{2,5}$'), '')
          .replaceAll(RegExp(r'[-_]+'), ' ')
          .trim();
      if (slug.length >= 3) {
        final titled = slug[0].toUpperCase() + slug.substring(1);
        return (cleanUrl: cleanUrl, suggestedTitle: '$titled · $domain', domain: domain);
      }
    }
    return (cleanUrl: cleanUrl, suggestedTitle: domain, domain: domain);
  }

  static AttachmentItem buildLinkAttachment(String rawUrl, {String? label}) {
    final parsed = parseWebUrl(rawUrl, customTitle: label);
    return AttachmentItem(
      id: _uuid.v4(),
      label: parsed.suggestedTitle.isNotEmpty ? parsed.suggestedTitle : 'Link',
      uri: parsed.cleanUrl,
      type: AttachmentType.link,
    );
  }

  /// Interactive dialog to attach a clean URL link to any Task, Event, or Note.
  static Future<AttachmentItem?> promptForUrl(BuildContext context) async {
    final urlCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    String? err;
    try {
      final item = await showDialog<AttachmentItem>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setS) => AlertDialog(
            title: const Text('Add Web Link'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: urlCtrl,
                  autofocus: true,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: 'URL',
                    hintText: 'https://article-or-doc.com/...',
                    prefixIcon: const Icon(Icons.link_rounded, size: 18),
                    errorText: err,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Label (optional — auto-detected)',
                    prefixIcon: Icon(Icons.title_rounded, size: 18),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final raw = urlCtrl.text.trim();
                  if (raw.isEmpty || !raw.contains('.')) {
                    setS(() => err = 'Enter a valid URL (e.g. example.com)');
                    return;
                  }
                  Navigator.pop(
                    ctx,
                    buildLinkAttachment(raw, label: titleCtrl.text),
                  );
                },
                child: const Text('Add Link'),
              ),
            ],
          ),
        ),
      );
      return item;
    } finally {
      urlCtrl.dispose();
      titleCtrl.dispose();
    }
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
