import 'dart:io';
import 'dart:typed_data';

/// Native Android / Fedora Linux / Windows implementation: reads recorded audio file bytes
/// so they are AES-256-GCM encrypted and backed up 100% cleanly.
Future<Uint8List?> readRecordedAudioBytes(String pathOrUrl) async {
  if (pathOrUrl.isEmpty) return null;
  try {
    final f = File(pathOrUrl);
    if (await f.exists()) {
      return await f.readAsBytes();
    }
  } catch (_) {}
  return null;
}
