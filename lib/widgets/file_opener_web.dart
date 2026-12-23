// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:convert';
import 'dart:typed_data';

/// Opens uploaded PDFs/images/text in a new browser tab via synchronous anchor click
/// (bypasses popup blockers), or downloads PPT/PPTX/PSD/DOCX cleanly on Web.
Future<bool> openFileBytes(Uint8List bytes, String mimeType, String filename) async {
  final blob = html.Blob([bytes], mimeType);
  final url = html.Url.createObjectUrlFromBlob(blob);
  final isPreviewable = mimeType == 'application/pdf' ||
      mimeType.startsWith('image/') ||
      mimeType.startsWith('text/');

  final anchor = html.AnchorElement(href: url)
    ..style.display = 'none';
  if (isPreviewable) {
    anchor.target = '_blank';
    anchor.rel = 'noopener noreferrer';
  } else {
    anchor.download = filename;
  }
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  Future.delayed(const Duration(seconds: 30), () => html.Url.revokeObjectUrl(url));
  return true;
}

/// Downloads a `.myarc.json` backup file directly to the user's computer on Web.
Future<bool> saveTextBackupFile(String content, String filename) async {
  final bytes = utf8.encode(content);
  final blob = html.Blob([bytes], 'application/json');
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..download = filename
    ..style.display = 'none';
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  Future.delayed(const Duration(seconds: 10), () => html.Url.revokeObjectUrl(url));
  return true;
}
