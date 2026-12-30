import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'apkg_database.dart';
import 'import_models.dart';
import 'sqlite_backend.dart';

class ApkgParser {
  Future<ParsedFile> parse(String fileName, Uint8List bytes) async {
    Uint8List? anki2;
    final archive = ZipDecoder().decodeBytes(bytes);
    for (final f in archive) {
      if (f.isFile &&
          (f.name == 'collection.anki2' ||
              f.name.endsWith('/collection.anki2'))) {
        anki2 = f.content;
        break;
      }
    }
    if (anki2 == null) {
      throw const FormatException('Apkg 文件中未找到 collection.anki2');
    }

    final opened = await openApkgDatabase(anki2);
    try {
      final headers = _readFieldNames(opened);
      final notes = _readNotes(opened);
      return ParsedFile(
        format: 'apkg',
        sourceName: fileName,
        sheets: [
          ParsedSheet(
            name: fileName.replaceFirst(
              RegExp(r'\.apkg$', caseSensitive: false),
              '',
            ),
            headers: headers,
            rows: notes,
          ),
        ],
      );
    } finally {
      await opened.close();
    }
  }

  /// Reads note fields (`flds`, separated by U+001F) into rows aligned to the
  /// maximum number of fields.
  List<List<String>> _readNotes(ApkgDatabase opened) {
    final result = opened.db.select('SELECT flds FROM notes ORDER BY id');
    final raw = <List<String>>[];
    for (final row in result) {
      final flds = (row['flds'] as String?) ?? '';
      raw.add(flds.split('\u001f'));
    }
    final maxCols =
        raw.isEmpty
            ? 2
            : raw.fold<int>(0, (m, f) => f.length > m ? f.length : m);
    return raw.map((f) {
      final r = List<String>.filled(maxCols, '');
      for (var i = 0; i < f.length && i < maxCols; i++) {
        r[i] = f[i];
      }
      return r;
    }).toList();
  }

  /// Derives friendly field names from the most common note type in `col.models`.
  List<String> _readFieldNames(ApkgDatabase opened) {
    try {
      final modelsResult = opened.db.select('SELECT models FROM col');
      final midCounts = opened.db.select(
        'SELECT mid, count(*) AS n FROM notes GROUP BY mid ORDER BY n DESC',
      );
      if (modelsResult.isEmpty || midCounts.isEmpty) {
        return _genericFields(opened);
      }

      final modelsJson = modelsResult.first['models'] as String?;
      final topMid = midCounts.first['mid'] as int?;
      if (modelsJson == null || topMid == null) {
        return _genericFields(opened);
      }

      final models = jsonDecode(modelsJson) as Map<String, dynamic>;
      final model = models[topMid.toString()] as Map<String, dynamic>?;
      final flds = model?['flds'] as List?;
      if (flds == null || flds.isEmpty) {
        return _genericFields(opened);
      }

      final sorted = List<Map<String, dynamic>>.from(
        flds.whereType<Map<String, dynamic>>(),
      )..sort(
        (a, b) => (a['ord'] as int? ?? 0).compareTo(b['ord'] as int? ?? 0),
      );
      final names =
          sorted
              .map((f) => (f['name'] as String?)?.trim())
              .where((n) => n != null && n.isNotEmpty)
              .map((n) => n!)
              .toList();
      if (names.isEmpty) return _genericFields(opened);
      return names;
    } catch (_) {
      return _genericFields(opened);
    }
  }

  List<String> _genericFields(ApkgDatabase opened) {
    final result = opened.db.select('SELECT flds FROM notes LIMIT 1');
    final flds = result.isEmpty ? '' : (result.first['flds'] as String?) ?? '';
    final count = flds.isEmpty ? 2 : flds.split('\u001f').length;
    return List.generate(count, (i) => '字段${i + 1}');
  }
}
