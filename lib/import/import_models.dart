/// Data structures produced by the file importers and consumed by the import UI.
class ParsedSheet {
  final String name;
  final List<String> headers;
  final List<List<String>> rows;

  const ParsedSheet({
    required this.name,
    required this.headers,
    required this.rows,
  });

  int get columnCount => headers.length;
}

class ParsedFile {
  /// One of: `csv`, `xlsx`, `apkg`.
  final String format;
  final String sourceName;
  final List<ParsedSheet> sheets;

  const ParsedFile({
    required this.format,
    required this.sourceName,
    required this.sheets,
  });

  ParsedSheet get primarySheet => sheets.first;
}
