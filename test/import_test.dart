import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:an_gui_cardbox/import/spreadsheet_parser.dart';

void main() {
  test('CSV parser detects header and maps question/answer columns', () {
    const csv =
        '问题,答案\n'
        '第一条,在普速铁路接触网运行和检修工作中\n'
        '第二条,从事普速铁路接触网工作各单位\n';
    final parsed = SpreadsheetParser().parseCsv(
      'deck.csv',
      Uint8List.fromList(utf8.encode(csv)),
    );

    expect(parsed.format, 'csv');
    expect(parsed.primarySheet.headers, ['问题', '答案']);
    expect(parsed.primarySheet.rows.length, 2);
    expect(parsed.primarySheet.rows[0][0], '第一条');
    expect(parsed.primarySheet.rows[0][1], '在普速铁路接触网运行和检修工作中');
  });

  test('CSV parser falls back to generated headers when no header row', () {
    const csv = '第一条,定义\n第二条,解释\n';
    final parsed = SpreadsheetParser().parseCsv(
      'deck.csv',
      Uint8List.fromList(utf8.encode(csv)),
      hasHeader: false,
    );

    expect(parsed.primarySheet.headers, ['列1', '列2']);
    expect(parsed.primarySheet.rows.length, 2);
    expect(parsed.primarySheet.rows[0][0], '第一条');
  });
}
