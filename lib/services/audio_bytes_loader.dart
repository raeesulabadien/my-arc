import 'dart:typed_data';
import 'package:http/http.dart' as http;

/// Web implementation: reads recorded Blob URL bytes into memory so they can be
/// AES-256-GCM encrypted and restored on any device.
Future<Uint8List?> readRecordedAudioBytes(String pathOrUrl) async {
  if (pathOrUrl.isEmpty) return null;
  try {
    final res = await http.get(Uri.parse(pathOrUrl));
    if (res.statusCode == 200) return res.bodyBytes;
  } catch (_) {}
  return null;
}
