/// Minimal RFC 4180 parser: quoted fields, doubled quotes, embedded commas and
/// line breaks. Blank lines are skipped.
List<List<String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var quoted = false;
  var touched = false;

  void endField() {
    row.add(field.toString());
    field.clear();
  }

  void endRow() {
    endField();
    if (touched || row.length > 1) rows.add(row);
    row = <String>[];
    touched = false;
  }

  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        field.write(c);
      }
      continue;
    }
    switch (c) {
      case '"':
        quoted = true;
        touched = true;
      case ',':
        touched = true;
        endField();
      case '\r':
        if (i + 1 < text.length && text[i + 1] == '\n') i++;
        endRow();
      case '\n':
        endRow();
      default:
        touched = true;
        field.write(c);
    }
  }
  if (touched || field.isNotEmpty) endRow();
  return rows;
}
