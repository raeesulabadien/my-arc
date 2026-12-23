import 'dart:io';
import 'dart:typed_data';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Writes uploaded/synced file bytes to a local cache directory and opens them natively
/// in Android's PDF/PPT viewer, Fedora Linux xdg-open, or Windows default app!
Future<bool> openFileBytes(Uint8List bytes, String mimeType, String filename) async {
  try {
    final dir = await getTemporaryDirectory();
    final safeName = filename.replaceAll(RegExp(r'[^\w.\- ]'), '_');
    final file = File('${dir.path}/my_arc_$safeName');
    await file.writeAsBytes(bytes, flush: true);
    final res = await OpenFilex.open(file.path);
    return res.type == ResultType.done;
  } catch (_) {
    return false;
  }
}

/// Saves a portable `.myarc.json` backup file to the device's Documents directory on Android/Linux/Windows.
Future<bool> saveTextBackupFile(String content, String filename) async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$filename');
    await file.writeAsString(content, flush: true);
    await OpenFilex.open(file.path);
    return true;
  } catch (_) {
    return false;
  }
}
