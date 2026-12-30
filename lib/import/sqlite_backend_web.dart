import 'dart:typed_data';

import 'package:sqlite3/wasm.dart';
import 'package:typed_data/typed_buffers.dart';

import 'apkg_database.dart';

Future<WasmSqlite3>? _cached;

Future<WasmSqlite3> _loadSqlite() {
  return _cached ??= WasmSqlite3.loadFromUrl(Uri.parse('sqlite3.wasm'));
}

/// Web backend: loads `sqlite3.wasm` once, registers an in-memory VFS holding
/// the Apkg's `collection.anki2` bytes, then opens it read-only.
Future<ApkgDatabase> openApkgDatabase(Uint8List bytes) async {
  final sqlite = await _loadSqlite();

  final vfs = InMemoryFileSystem();
  vfs.fileData['/collection.anki2'] = Uint8Buffer()..addAll(bytes);
  sqlite.registerVirtualFileSystem(vfs, makeDefault: true);

  final db = sqlite.open('/collection.anki2', mode: OpenMode.readOnly);
  return ApkgDatabase(
    db: db,
    close: () async {
      db.dispose();
    },
  );
}
