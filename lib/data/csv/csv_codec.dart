import 'dart:convert';
import 'dart:typed_data';

/// One parsed row with the line it starts on, counted from 1. Quoted cells may
/// contain line breaks, so row and line numbers differ.
typedef CsvRow = ({int line, List<String> cells});

enum CsvEncoding { utf8, utf16le, utf16be, windows1251, windows1252 }

/// Reads the byte order mark, or tries UTF-8 and falls back to the common
/// single-byte encoding of the user's language.
CsvEncoding detectEncoding(Uint8List bytes, String languageCode) {
  bool starts(List<int> mark) =>
      bytes.length >= mark.length &&
      [for (var i = 0; i < mark.length; i++) bytes[i] == mark[i]]
          .every((b) => b);
  if (starts([0xEF, 0xBB, 0xBF])) return CsvEncoding.utf8;
  if (starts([0xFF, 0xFE])) return CsvEncoding.utf16le;
  if (starts([0xFE, 0xFF])) return CsvEncoding.utf16be;
  try {
    utf8.decode(bytes);
    return CsvEncoding.utf8;
  } on FormatException {
    return languageCode == 'uk'
        ? CsvEncoding.windows1251
        : CsvEncoding.windows1252;
  }
}

String decodeText(Uint8List bytes, CsvEncoding encoding) {
  final text = switch (encoding) {
    CsvEncoding.utf8 => utf8.decode(bytes, allowMalformed: true),
    CsvEncoding.utf16le => _utf16(bytes, Endian.little),
    CsvEncoding.utf16be => _utf16(bytes, Endian.big),
    CsvEncoding.windows1251 => _singleByte(bytes, _windows1251),
    CsvEncoding.windows1252 => _singleByte(bytes, _windows1252),
  };
  return text.startsWith('\uFEFF') ? text.substring(1) : text;
}

String _utf16(Uint8List bytes, Endian endian) {
  final data = ByteData.sublistView(bytes);
  return String.fromCharCodes([
    for (var i = 0; i + 1 < bytes.length; i += 2) data.getUint16(i, endian),
  ]);
}

String _singleByte(Uint8List bytes, String upper) => String.fromCharCodes([
  for (final b in bytes) b < 0x80 ? b : upper.codeUnitAt(b - 0x80),
]);

const _windows1251 =
    'ЂЃ‚ѓ„…†‡€‰Љ‹ЊЌЋЏђ‘’“”•–—\uFFFD™љ›њќћџ\u00A0ЎўЈ¤Ґ¦§Ё©Є«¬\u00AD®Ї'
    '°±Ііґµ¶·ё№є»јЅѕїАБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ'
    'абвгдежзийклмнопрстуфхцчшщъыьэюя';

const _windows1252 =
    '€\uFFFD‚ƒ„…†‡ˆ‰Š‹Œ\uFFFDŽ\uFFFD\uFFFD‘’“”•–—˜™š›œ\uFFFDžŸ'
    '\u00A0¡¢£¤¥¦§¨©ª«¬\u00AD®¯°±²³´µ¶·¸¹º»¼½¾¿'
    'ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖ×ØÙÚÛÜÝÞß'
    'àáâãäåæçèéêëìíîïðñòóôõö÷øùúûüýþÿ';

/// The candidate that appears most often outside quotes in the first line.
String detectDelimiter(String text) {
  final counts = {',': 0, ';': 0, '\t': 0};
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (c == '"') quoted = !quoted;
    if (quoted) continue;
    if (c == '\n' || c == '\r') break;
    if (counts[c] case final n?) counts[c] = n + 1;
  }
  return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
}

/// Parses RFC 4180 text and tolerates any line ending. Blank lines are
/// skipped. A quote that never closes ends at the end of the text.
List<CsvRow> parseCsv(String text, String delimiter) {
  final rows = <CsvRow>[];
  final cell = StringBuffer();
  var cells = <String>[];
  var line = 1;
  var rowLine = 1;
  var quoted = false;
  var wasQuoted = false;
  final separator = delimiter.codeUnitAt(0);

  void endCell() {
    cells.add(cell.toString());
    cell.clear();
    wasQuoted = false;
  }

  void endRow() {
    final blank = cells.isEmpty && cell.isEmpty && !wasQuoted;
    endCell();
    if (!blank) rows.add((line: rowLine, cells: cells));
    cells = [];
  }

  for (var i = 0; i < text.length; i++) {
    final c = text.codeUnitAt(i);
    final next = i + 1 < text.length ? text.codeUnitAt(i + 1) : -1;
    final newLine = c == 0x0A || (c == 0x0D && next != 0x0A);
    if (quoted) {
      if (c == 0x22 && next == 0x22) {
        cell.writeCharCode(c);
        i++;
      } else if (c == 0x22) {
        quoted = false;
      } else {
        cell.writeCharCode(c);
      }
      if (newLine) line++;
    } else if (c == 0x22 && cell.isEmpty) {
      quoted = wasQuoted = true;
    } else if (c == separator) {
      endCell();
    } else if (newLine) {
      endRow();
      line++;
      rowLine = line;
    } else if (c != 0x0D) {
      cell.writeCharCode(c);
    }
  }
  if (cells.isNotEmpty || cell.isNotEmpty || wasQuoted) endRow();
  return rows;
}

String encodeCsv(Iterable<List<String>> rows) {
  final out = StringBuffer();
  for (final row in rows) {
    for (final (i, cell) in row.indexed) {
      if (i > 0) out.write(',');
      final quote = cell.contains(RegExp('[",\r\n]'));
      out.write(quote ? '"${cell.replaceAll('"', '""')}"' : cell);
    }
    out.write('\r\n');
  }
  return out.toString();
}

/// Spreadsheet programs run cells that start with these characters as
/// formulas. A leading apostrophe makes them plain text, and doubling an
/// existing apostrophe keeps the change reversible.
String neutralizeCell(String text) =>
    text.startsWith(RegExp("[=+\\-@\t\r']")) ? "'$text" : text;

String restoreCell(String text) =>
    text.startsWith("'") ? text.substring(1) : text;
