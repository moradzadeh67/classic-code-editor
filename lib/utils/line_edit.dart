/// Pure text-manipulation helpers for line operations (duplicate, move and
/// delete lines, and the J+H / J+K / J+L caret chords).
library;

/// Offset of the end of the line that holds [caret] (just before its `\n`, or
/// the end of the text on the last line). The text is never changed.
int lineEndOffset({required String text, required int caret}) {
  final offset = caret.clamp(0, text.length);
  final newline = text.indexOf('\n', offset);
  return newline == -1 ? text.length : newline;
}

/// Moves the caret to the code on the line below [caret].
///
/// A line with code gets the caret before its first non-blank character. A
/// blank line is given the indentation of the block it is in (the nearest code
/// above, one level deeper after an opener), and on the last line such a line
/// is added first.
({String text, int caret}) goToNextLine({
  required String text,
  required int caret,
}) {
  final end = lineEndOffset(text: text, caret: caret);
  final isLast = end == text.length;
  final start = isLast ? end : end + 1;
  if (!isLast) {
    final line = text.substring(start, lineEndOffset(text: text, caret: start));
    final code = line.trimLeft();
    if (code.isNotEmpty) {
      return (text: text, caret: start + line.length - code.length);
    }
  }

  var indent = '';
  for (final line in text.substring(0, end).split('\n').reversed) {
    final trimmed = line.trimRight();
    if (trimmed.isEmpty) continue;
    indent = line.substring(0, line.length - line.trimLeft().length);
    if (RegExp(r'[{(\[:]$').hasMatch(trimmed)) indent += '  ';
    break;
  }

  final newText = isLast
      ? '$text\n$indent'
      : text.replaceRange(
          start,
          lineEndOffset(text: text, caret: start),
          indent,
        );
  return (text: newText, caret: (isLast ? end + 1 : start) + indent.length);
}

/// Text and selection after a line operation.
class LineEditResult {
  final String text;
  final int selectionStart;
  final int selectionEnd;

  const LineEditResult({
    required this.text,
    required this.selectionStart,
    required this.selectionEnd,
  });
}

/// Duplicates the current line (or range of selected lines) below it.
LineEditResult duplicateLines({
  required String text,
  required int selectionStart,
  required int selectionEnd,
}) {
  if (text.isEmpty) {
    return LineEditResult(text: '\n', selectionStart: 1, selectionEnd: 1);
  }

  final (:start, :end) = _ordered(text, selectionStart, selectionEnd);
  final lines = text.split('\n');
  final (first: startLine, last: endLine) = _selectedLines(lines, start, end);

  final targetBlock = lines.sublist(startLine, endLine + 1).join('\n');
  final newLines = List<String>.from(lines);
  newLines.insertAll(endLine + 1, lines.sublist(startLine, endLine + 1));

  final newText = newLines.join('\n');
  final addedOffset = targetBlock.length + 1;

  return LineEditResult(
    text: newText,
    selectionStart: (start + addedOffset).clamp(0, newText.length),
    selectionEnd: (end + addedOffset).clamp(0, newText.length),
  );
}

/// Swaps the current line (or the selected lines) with the line above ([up])
/// or below. The selection moves with them; at the edge nothing changes.
LineEditResult moveLines({
  required String text,
  required int selectionStart,
  required int selectionEnd,
  required bool up,
}) {
  final (:start, :end) = _ordered(text, selectionStart, selectionEnd);
  final lines = text.split('\n');
  final (:first, :last) = _selectedLines(lines, start, end);
  if (up ? first == 0 : last == lines.length - 1) {
    return LineEditResult(text: text, selectionStart: start, selectionEnd: end);
  }

  // Moving the block is the same as moving its neighbour to the other side.
  final neighbour = lines.removeAt(up ? first - 1 : last + 1);
  lines.insert(up ? last : first, neighbour);
  final newText = lines.join('\n');
  final delta = up ? -(neighbour.length + 1) : neighbour.length + 1;
  return LineEditResult(
    text: newText,
    selectionStart: (start + delta).clamp(0, newText.length),
    selectionEnd: (end + delta).clamp(0, newText.length),
  );
}

/// Removes the current line (or the selected lines). The caret keeps its
/// column on the line that takes their place.
LineEditResult deleteLines({
  required String text,
  required int selectionStart,
  required int selectionEnd,
}) {
  final (:start, :end) = _ordered(text, selectionStart, selectionEnd);
  final lines = text.split('\n');
  final (:first, :last) = _selectedLines(lines, start, end);
  final column = start - _offsetOfLine(lines, first);
  lines.removeRange(first, last + 1);
  if (lines.isEmpty) {
    return const LineEditResult(text: '', selectionStart: 0, selectionEnd: 0);
  }
  final target = first.clamp(0, lines.length - 1);
  final caret =
      _offsetOfLine(lines, target) + column.clamp(0, lines[target].length);
  return LineEditResult(
    text: lines.join('\n'),
    selectionStart: caret,
    selectionEnd: caret,
  );
}

/// Offset of the first non-blank character of the line that holds [caret]
/// (the end of a blank line). The J+H chord.
int lineCodeStartOffset({required String text, required int caret}) {
  final offset = caret.clamp(0, text.length);
  final start = offset == 0 ? 0 : text.lastIndexOf('\n', offset - 1) + 1;
  final line = text.substring(start, lineEndOffset(text: text, caret: start));
  return start + line.length - line.trimLeft().length;
}

/// The selection clamped to [text], lower end first.
({int start, int end}) _ordered(String text, int from, int to) {
  final a = from.clamp(0, text.length);
  final b = to.clamp(0, text.length);
  return a <= b ? (start: a, end: b) : (start: b, end: a);
}

/// Offset at which line [index] of [lines] begins.
int _offsetOfLine(List<String> lines, int index) =>
    lines.take(index).fold(0, (sum, line) => sum + line.length + 1);

/// First and last line touched by [start]..[end]. A selection that ends at the
/// start of a line does not include that line.
({int first, int last}) _selectedLines(List<String> lines, int start, int end) {
  int lineAt(int offset) {
    var line = 0;
    while (line < lines.length - 1 &&
        _offsetOfLine(lines, line + 1) <= offset) {
      line++;
    }
    return line;
  }

  final first = lineAt(start);
  var last = lineAt(end);
  if (last > first && end == _offsetOfLine(lines, last)) last--;
  return (first: first, last: last);
}
