import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import 'import_models.dart';

/// Parses CSV / TSV and XLSX files into a [ParsedFile].
class SpreadsheetParser {
  ParsedFile parseCsv(
    String fileName,
    Uint8List bytes, {
    bool hasHeader = true,
  }) {
    var text = _decode(bytes);
    text = _stripBom(text);
    final delimiter = _detectDelimiter(text);
    final rows = _parseDelimited(text, delimiter);
    final (headers, data) = _splitHeaderAndData(rows, hasHeader: hasHeader);
    return ParsedFile(
      format: 'csv',
      sourceName: fileName,
      sheets: [ParsedSheet(name: fileName, headers: headers, rows: data)],
    );
  }

  ParsedFile parseXlsx(
    String fileName,
    Uint8List bytes, {
    bool hasHeader = true,
  }) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final files = <String, Uint8List>{};
    for (final f in archive) {
      if (f.isFile) files[f.name] = f.content;
    }

    final shared = _parseSharedStrings(files['xl/sharedStrings.xml']);
    final sheetsMeta = _parseWorkbookSheets(
      files['xl/workbook.xml'],
      files['xl/_rels/workbook.xml.rels'],
    );

    final sheets = <ParsedSheet>[];
    for (final meta in sheetsMeta) {
      final candidateKeys = <String>[
        meta.target,
        meta.target.startsWith('/') ? meta.target.substring(1) : meta.target,
        'xl/${meta.target.replaceFirst(RegExp(r'^/?xl/'), '')}',
      ];
      final xmlBytes =
          candidateKeys.map((k) => files[k]).whereType<Uint8List>().firstOrNull;
      if (xmlBytes == null) continue;
      final rows = _parseWorksheet(xmlBytes, shared);
      final (headers, data) = _splitHeaderAndData(rows, hasHeader: hasHeader);
      sheets.add(ParsedSheet(name: meta.name, headers: headers, rows: data));
    }

    if (sheets.isEmpty) {
      throw const FormatException('未在 xlsx 中找到工作表');
    }
    return ParsedFile(format: 'xlsx', sourceName: fileName, sheets: sheets);
  }

  // -- CSV helpers --------------------------------------------------------

  String _decode(Uint8List bytes) {
    try {
      return utf8.decode(bytes);
    } catch (_) {
      return latin1.decode(bytes);
    }
  }

  String _stripBom(String s) => s.startsWith('\uFEFF') ? s.substring(1) : s;

  String _detectDelimiter(String text) {
    final firstLine = text.split(RegExp(r'\r?\n')).first;
    final counts = {
      ',': _countOutsideQuotes(firstLine, ','),
      '\t': _countOutsideQuotes(firstLine, '\t'),
      ';': _countOutsideQuotes(firstLine, ';'),
    };
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  int _countOutsideQuotes(String s, String ch) {
    var inQuotes = false;
    var count = 0;
    for (var i = 0; i < s.length; i++) {
      final c = s[i];
      if (c == '"') {
        if (inQuotes && i + 1 < s.length && s[i + 1] == '"') {
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (c == ch && !inQuotes) {
        count++;
      }
    }
    return count;
  }

  List<List<String>> _parseDelimited(String text, String delimiter) {
    final rows = <List<String>>[];
    final row = <String>[];
    final buffer = StringBuffer();
    var inQuotes = false;

    void endCell() {
      row.add(buffer.toString());
      buffer.clear();
    }

    void endRow() {
      endCell();
      rows.add(row.toList());
      row.clear();
    }

    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (inQuotes) {
        if (c == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            buffer.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          buffer.write(c);
        }
      } else if (c == '"') {
        inQuotes = true;
      } else if (c == delimiter) {
        endCell();
      } else if (c == '\r' || c == '\n') {
        if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
        endRow();
      } else {
        buffer.write(c);
      }
    }
    if (buffer.isNotEmpty || row.isNotEmpty) endRow();

    while (rows.isNotEmpty && rows.last.every((c) => c.trim().isEmpty)) {
      rows.removeLast();
    }
    return rows;
  }

  (List<String>, List<List<String>>) _splitHeaderAndData(
    List<List<String>> rows, {
    bool hasHeader = true,
  }) {
    if (rows.isEmpty) return (const ['列1', '列2'], const []);

    final maxCols = rows.fold<int>(0, (m, r) => r.length > m ? r.length : m);

    if (hasHeader) {
      final first = rows.first;
      final headers = List<String>.generate(maxCols, (i) {
        final v = i < first.length ? first[i].trim() : '';
        return v.isEmpty ? '列${i + 1}' : v;
      });
      return (headers, _normalizeRows(rows.sublist(1), maxCols));
    }

    final headers = List<String>.generate(maxCols, (i) => '列${i + 1}');
    return (headers, _normalizeRows(rows, maxCols));
  }

  List<List<String>> _normalizeRows(List<List<String>> rows, int maxCols) {
    return rows.where((r) => r.any((c) => c.trim().isNotEmpty)).map((r) {
      final row = List<String>.filled(maxCols, '');
      for (var i = 0; i < r.length && i < maxCols; i++) {
        row[i] = r[i].trim();
      }
      return row;
    }).toList();
  }

  // -- XLSX helpers -------------------------------------------------------

  List<String> _parseSharedStrings(Uint8List? bytes) {
    if (bytes == null) return const [];
    final doc = XmlDocument.parse(utf8.decode(bytes));
    final result = <String>[];
    for (final si in doc.findAllElements('si')) {
      result.add(si.findAllElements('t').map((t) => t.innerText).join());
    }
    return result;
  }

  List<({String name, String target})> _parseWorkbookSheets(
    Uint8List? workbookBytes,
    Uint8List? relsBytes,
  ) {
    if (workbookBytes == null) return const [];
    final rels = <String, String>{};
    if (relsBytes != null) {
      final relDoc = XmlDocument.parse(utf8.decode(relsBytes));
      for (final rel in relDoc.findAllElements('Relationship')) {
        rels[rel.getAttribute('Id') ?? ''] = rel.getAttribute('Target') ?? '';
      }
    }
    final doc = XmlDocument.parse(utf8.decode(workbookBytes));
    final result = <({String name, String target})>[];
    for (final sheet in doc.findAllElements('sheet')) {
      final name = _attrLocal(sheet, 'name') ?? 'Sheet';
      final rid = _attrLocal(sheet, 'id') ?? '';
      final target = rels[rid] ?? '';
      if (target.isNotEmpty) {
        result.add((name: name, target: target));
      }
    }
    return result;
  }

  String? _attrLocal(XmlElement el, String local) {
    for (final a in el.attributes) {
      if (a.name.local == local) return a.value;
    }
    return null;
  }

  List<List<String>> _parseWorksheet(Uint8List bytes, List<String> shared) {
    final doc = XmlDocument.parse(utf8.decode(bytes));
    final rows = <List<String>>[];

    for (final rowEl in doc.findAllElements('row')) {
      final cells = <(int, String)>[];
      for (final c in rowEl.findAllElements('c')) {
        final ref = c.getAttribute('r') ?? '';
        final col = _colIndex(ref);
        final t = c.getAttribute('t');
        String value;
        if (t == 's') {
          final vEl = _firstChild(c, 'v');
          final idx = int.tryParse(vEl?.innerText ?? '');
          value =
              (idx != null && idx >= 0 && idx < shared.length)
                  ? shared[idx]
                  : '';
        } else if (t == 'inlineStr') {
          final isEl = _firstChild(c, 'is');
          value =
              isEl == null
                  ? ''
                  : isEl
                      .findAllElements('t')
                      .map((tEl) => tEl.innerText)
                      .join();
        } else {
          value = _firstChild(c, 'v')?.innerText ?? '';
        }
        cells.add((col, value));
      }
      if (cells.isEmpty) continue;
      final maxCol = cells.fold<int>(0, (m, e) => e.$1 > m ? e.$1 : m);
      final row = List<String>.filled(maxCol + 1, '');
      for (final (col, value) in cells) {
        row[col] = value;
      }
      rows.add(row);
    }
    return rows;
  }

  XmlElement? _firstChild(XmlElement parent, String tag) {
    for (final child in parent.childElements) {
      if (child.name.local == tag) return child;
    }
    return null;
  }

  int _colIndex(String ref) {
    final letters = ref.replaceAll(RegExp(r'[^A-Za-z]'), '').toUpperCase();
    var index = 0;
    for (var i = 0; i < letters.length; i++) {
      index = index * 26 + (letters.codeUnitAt(i) - 65 + 1);
    }
    return index - 1;
  }
}

extension on Iterable<Uint8List> {
  Uint8List? get firstOrNull {
    final it = iterator;
    return it.moveNext() ? it.current : null;
  }
}
