import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../import/apkg_parser.dart';
import '../import/import_models.dart';
import '../import/spreadsheet_parser.dart';
import '../models.dart';
import '../theme.dart';

class ImportPage extends StatefulWidget {
  final String? initialDeckId;
  const ImportPage({super.key, this.initialDeckId});

  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage> {
  bool _loading = false;
  bool _importing = false;
  String? _error;
  ParsedFile? _parsed;
  int _sheetIndex = 0;
  int _questionCol = 0;
  int _answerCol = 1;
  String? _targetDeckId;
  bool _createNew = true;
  bool _hasHeader = true;
  String _newDeckName = '';
  String? _origName;
  Uint8List? _origBytes;
  final _newDeckCtrl = TextEditingController();

  static const _allowed = ['csv', 'tsv', 'txt', 'xlsx', 'xls', 'apkg'];

  @override
  void initState() {
    super.initState();
    _createNew = widget.initialDeckId == null;
    _targetDeckId = widget.initialDeckId;
  }

  @override
  void dispose() {
    _newDeckCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('导入卡片'),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('正在解析文件…', style: TextStyle(color: AppColors.ink2)),
          ],
        ),
      );
    }
    if (_parsed == null) {
      return _buildLanding();
    }
    return _buildPreview();
  }

  Widget _buildLanding() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppColors.accentSoft,
                borderRadius: BorderRadius.circular(26),
              ),
              child: const Icon(
                Icons.file_upload_outlined,
                size: 38,
                color: AppColors.accentDark,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              '导入卡片',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '支持电子表格（CSV / XLSX）与 Anki 卡包（Apkg）',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.ink2),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _pickFile,
                icon: const Icon(Icons.folder_open_rounded),
                label: const Text('选择文件'),
              ),
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.danger),
                ),
              ),
            const SizedBox(height: 22),
            const _FormatHint(
              icon: Icons.table_chart_outlined,
              title: '电子表格',
              desc: '第一行为表头，需包含「问题」「答案」两列（列名可自定义，导入时可重新指定）。',
            ),
            const SizedBox(height: 12),
            const _FormatHint(
              icon: Icons.style_outlined,
              title: 'Anki Apkg',
              desc: '读取卡包内的笔记字段，自动匹配第一个字段为问题、第二个字段为答案，支持挖空 {{c1::…}}。',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreview() {
    final parsed = _parsed!;
    final sheet = parsed.sheets[_sheetIndex];
    final state = context.read<AppState>();
    final deckOptions = state.decks;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.insert_drive_file_outlined,
                      color: AppColors.accentDark,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      parsed.sourceName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${sheet.rows.length} 条',
                    style: const TextStyle(
                      color: AppColors.ink2,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '格式：${parsed.format.toUpperCase()}',
                style: const TextStyle(color: AppColors.ink2, fontSize: 12.5),
              ),
            ],
          ),
        ),
        if (parsed.sheets.length > 1) ...[
          const SizedBox(height: 12),
          _label('工作表'),
          DropdownButtonFormField<int>(
            value: _sheetIndex,
            decoration: const InputDecoration(),
            items: [
              for (var i = 0; i < parsed.sheets.length; i++)
                DropdownMenuItem(
                  value: i,
                  child: Text(
                    '${parsed.sheets[i].name}（${parsed.sheets[i].rows.length} 条）',
                  ),
                ),
            ],
            onChanged:
                (v) => setState(() {
                  _sheetIndex = v ?? 0;
                  _autoDetectColumns();
                }),
          ),
        ],
        if (parsed.format != 'apkg') ...[
          const SizedBox(height: 4),
          SwitchListTile(
            value: _hasHeader,
            title: const Text('首行为表头'),
            contentPadding: EdgeInsets.zero,
            onChanged: (v) => _parse(_origName!, _origBytes!, hasHeader: v),
          ),
        ],
        const SizedBox(height: 12),
        _label('问题（正面）列'),
        DropdownButtonFormField<int>(
          value: _questionCol,
          decoration: const InputDecoration(),
          items: [
            for (var i = 0; i < sheet.columnCount; i++)
              DropdownMenuItem(value: i, child: Text(sheet.headers[i])),
          ],
          onChanged: (v) => setState(() => _questionCol = v ?? 0),
        ),
        const SizedBox(height: 12),
        _label('答案（背面）列'),
        DropdownButtonFormField<int>(
          value: _answerCol,
          decoration: const InputDecoration(),
          items: [
            for (var i = 0; i < sheet.columnCount; i++)
              DropdownMenuItem(value: i, child: Text(sheet.headers[i])),
          ],
          onChanged: (v) => setState(() => _answerCol = v ?? 0),
        ),
        const SizedBox(height: 16),
        _label('预览（前 3 条）'),
        const SizedBox(height: 8),
        for (var i = 0; i < sheet.rows.length && i < 3; i++)
          _PreviewTile(
            question: _cell(sheet, i, _questionCol),
            answer: _cell(sheet, i, _answerCol),
          ),
        const SizedBox(height: 16),
        _label('导入到'),
        RadioListTile<bool>(
          value: _createNew,
          groupValue: true,
          title: const Text('新建卡片盒'),
          onChanged: (_) => setState(() => _createNew = true),
          contentPadding: EdgeInsets.zero,
        ),
        if (_createNew)
          TextField(
            controller: _newDeckCtrl,
            decoration: InputDecoration(
              labelText: '卡片盒名称',
              hintText: '例如：$_newDeckName',
            ),
          ),
        RadioListTile<bool>(
          value: !_createNew,
          groupValue: true,
          title: const Text('导入到已有卡片盒'),
          onChanged:
              (_) => setState(() {
                _createNew = false;
                if (deckOptions.isNotEmpty) {
                  _targetDeckId = deckOptions.first.id;
                }
              }),
          contentPadding: EdgeInsets.zero,
        ),
        if (!_createNew)
          DropdownButtonFormField<String>(
            value: _targetDeckId ?? deckOptions.first.id,
            decoration: const InputDecoration(),
            items: [
              for (final d in deckOptions)
                DropdownMenuItem(
                  value: d.id,
                  child: Text('${d.icon} ${d.name}（${d.cards.length} 张）'),
                ),
            ],
            onChanged: (v) => setState(() => _targetDeckId = v),
          ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.darkBtn,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _importing ? null : () => _doImport(deckOptions),
            child:
                _importing
                    ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                    : Text('导入 ${sheet.rows.length} 张卡片'),
          ),
        ),
      ],
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: AppColors.ink2,
      ),
    ),
  );

  String _cell(ParsedSheet sheet, int row, int col) {
    if (col < 0 || col >= sheet.columnCount) {
      return '';
    }
    final r = sheet.rows[row];
    return col < r.length ? r[col] : '';
  }

  Future<void> _pickFile() async {
    setState(() => _error = null);
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: _allowed,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null) {
      setState(() => _error = '无法读取该文件内容');
      return;
    }
    await _parse(file.name, bytes);
  }

  Future<void> _parse(
    String fileName,
    Uint8List bytes, {
    bool? hasHeader,
  }) async {
    setState(() {
      _loading = true;
      _error = null;
      _parsed = null;
    });
    _origName = fileName;
    _origBytes = bytes;
    if (hasHeader != null) _hasHeader = hasHeader;
    final useHeader = _hasHeader;
    try {
      final ext = fileName.split('.').last.toLowerCase();
      ParsedFile parsed;
      if (ext == 'apkg') {
        parsed = await ApkgParser().parse(fileName, bytes);
      } else if (ext == 'xlsx') {
        parsed = SpreadsheetParser().parseXlsx(
          fileName,
          bytes,
          hasHeader: useHeader,
        );
      } else if (ext == 'xls') {
        throw const FormatException('暂不支持旧版 .xls，请在 Excel/WPS 中另存为 .xlsx 后重试');
      } else {
        parsed = SpreadsheetParser().parseCsv(
          fileName,
          bytes,
          hasHeader: useHeader,
        );
      }
      _newDeckName = fileName.replaceFirst(RegExp(r'\.[^.]+$'), '');
      _newDeckCtrl.text = _newDeckName;
      setState(() {
        _parsed = parsed;
        _sheetIndex = 0;
        _createNew = true;
        _autoDetectColumns();
      });
    } catch (e) {
      setState(
        () =>
            _error =
                '解析失败：${e.toString().replaceFirst('FormatException: ', '')}',
      );
    } finally {
      setState(() => _loading = false);
    }
  }

  void _autoDetectColumns() {
    final sheet = _parsed?.sheets[_sheetIndex];
    if (sheet == null) return;
    int q = 0;
    int a = sheet.columnCount > 1 ? 1 : 0;
    for (var i = 0; i < sheet.headers.length; i++) {
      final h = sheet.headers[i];
      if (RegExp(
        r'问题|题目|正面|提问|front|question',
        caseSensitive: false,
      ).hasMatch(h)) {
        q = i;
      }
      if (RegExp(
        r'答案|背面|解答|反面|back|answer',
        caseSensitive: false,
      ).hasMatch(h)) {
        a = i;
      }
    }
    _questionCol = q;
    _answerCol = a;
  }

  Future<void> _doImport(List<Deck> deckOptions) async {
    final parsed = _parsed;
    if (parsed == null) return;
    final sheet = parsed.sheets[_sheetIndex];
    if (sheet.rows.isEmpty) {
      setState(() => _error = '没有可导入的数据');
      return;
    }

    setState(() => _importing = true);
    final state = context.read<AppState>();
    final ts = DateTime.now().millisecondsSinceEpoch;

    String deckId;
    if (_createNew) {
      final name =
          _newDeckCtrl.text.trim().isEmpty
              ? _newDeckName
              : _newDeckCtrl.text.trim();
      final deck = state.addDeck(name, '📥', '由 ${parsed.sourceName} 导入');
      deckId = deck.id;
    } else {
      deckId = _targetDeckId ?? deckOptions.first.id;
    }

    final deck = state.deckById(deckId)!;
    final groupRef = deck.groups.isNotEmpty ? deck.groups.first.id : '';
    final cards = <FlashCard>[];
    for (var i = 0; i < sheet.rows.length; i++) {
      final q = _cell(sheet, i, _questionCol);
      final a = _cell(sheet, i, _answerCol);
      cards.add(_buildCard(deckId, groupRef, q, a, i, ts));
    }

    state.addCards(deckId, cards);
    setState(() => _importing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已导入 ${cards.length} 张卡片到「${deck.name}」')),
    );
    Navigator.pop(context);
  }

  FlashCard _buildCard(
    String deckId,
    String groupRef,
    String q,
    String a,
    int idx,
    int ts,
  ) {
    var question = q.trim();
    var answer = a.trim();
    final ranges = <ClozeRange>[];

    final cloze = RegExp(r'\{\{c\d+::([^}]+)\}\}');
    if (cloze.hasMatch(question)) {
      final buffer = StringBuffer();
      var last = 0;
      for (final m in cloze.allMatches(question)) {
        buffer.write(question.substring(last, m.start));
        final start = buffer.length;
        buffer.write(m.group(1)!);
        ranges.add(ClozeRange(start, buffer.length));
        last = m.end;
      }
      buffer.write(question.substring(last));
      answer = buffer.toString();
      question = question.replaceAll(cloze, '＿＿');
    }

    if (answer.isEmpty) answer = question.isEmpty ? '' : question;
    final title = question.split('\n').first.trim();
    return FlashCard(
      id: '$deckId-imp-$ts-$idx',
      title: title.isEmpty ? '导入卡 ${idx + 1}' : title,
      question: question,
      answer: answer,
      groupRef: groupRef,
      clozeRanges: ranges,
    );
  }
}

class _FormatHint extends StatelessWidget {
  final IconData icon;
  final String title;
  final String desc;
  const _FormatHint({
    required this.icon,
    required this.title,
    required this.desc,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.accentDark, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  desc,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.5,
                    color: AppColors.ink2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewTile extends StatelessWidget {
  final String question;
  final String answer;
  const _PreviewTile({required this.question, required this.answer});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.chip,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question.isEmpty ? '（空）' : question,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            answer.isEmpty ? '（空）' : answer,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.ink2, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}
