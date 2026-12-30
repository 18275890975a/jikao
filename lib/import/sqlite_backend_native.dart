import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import 'apkg_database.dart';

/// Native (Android/iOS/desktop) backend: writes the Apkg's SQLite file to a
/// temporary file and opens it read-only through `dart:ffi`.
Future<ApkgDatabase> openApkgDatabase(Uint8List bytes) async {
  final dir = Directory.systemTemp;
  final path =
      '${dir.path}${Platform.pathSeparator}ank_${DateTime.now().microsecondsSinceEpoch}.anki2';
  await File(path).writeAsBytes(bytes, flush: true);

  final db = sqlite.sqlite3.open(path, mode: OpenMode.readOnly);
  return ApkgDatabase(
    db: db,
    close: () async {
      db.dispose();
      try {
        await File(path).delete();
      } catch (_) {
        // Best-effort cleanup of the temporary file.
      }
    },
  );
}
