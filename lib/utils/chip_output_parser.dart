import 'package:classic_code_editor/models/chip_profile.dart';

const Set<String> _allowedNmTypes = {
  'T',
  't',
  'D',
  'd',
  'B',
  'b',
  'R',
  'r',
  'V',
  'W',
};

/// Parses the Berkeley table printed by `size`.
///
/// Returns the first data row under a `text data bss dec hex filename`
/// header, or null when there is no such table.
SectionSizes? parseSizeOutput(String out) {
  final lines = out.split(RegExp(r'\r?\n'));
  var sawHeader = false;
  for (final line in lines) {
    final tokens = line.trim().split(RegExp(r'\s+'));
    if (!sawHeader) {
      if (tokens.length >= 6 &&
          tokens[0] == 'text' &&
          tokens[1] == 'data' &&
          tokens[2] == 'bss' &&
          tokens[3] == 'dec' &&
          tokens[4] == 'hex' &&
          tokens[5] == 'filename') {
        sawHeader = true;
      }
      continue;
    }
    if (line.trim().isEmpty) continue;
    if (tokens.length < 6) continue;
    final text = int.tryParse(tokens[0]);
    final data = int.tryParse(tokens[1]);
    final bss = int.tryParse(tokens[2]);
    if (text == null || data == null || bss == null) continue;
    return SectionSizes(text: text, data: data, bss: bss);
  }
  return null;
}

/// The control character GNU as puts into the names of its local labels.
final RegExp _localLabelMark = RegExp(r'[\x01\x02]');

/// Parses `nm -S --size-sort -l` output.
///
/// Lines are `address size type name[TAB file:line]` with hex address and
/// size. Keeps only types `T t D d B b R r V W`, drops names starting with
/// `.`, the assembler's local labels, drops size 0 and drops lines without a size column. Names may contain
/// spaces. Sorted by size, largest first.
List<ChipSymbol> parseNmOutput(String out) {
  final result = <ChipSymbol>[];
  final lines = out.split(RegExp(r'\r?\n'));
  for (final rawLine in lines) {
    if (rawLine.trim().isEmpty) continue;
    final tabIndex = rawLine.indexOf('\t');
    final left = tabIndex >= 0 ? rawLine.substring(0, tabIndex) : rawLine;
    final right = tabIndex >= 0 ? rawLine.substring(tabIndex + 1).trim() : null;

    final match = RegExp(r'^\s*([0-9a-fA-F]+)\s+([0-9a-fA-F]+)\s+(\S)\s+(.+)$')
        .firstMatch(left);
    if (match == null) continue;
    final address = int.tryParse(match.group(1)!, radix: 16);
    final size = int.tryParse(match.group(2)!, radix: 16);
    final type = match.group(3)!;
    final name = match.group(4)!.trim();
    if (address == null || size == null) continue;
    if (!_allowedNmTypes.contains(type)) continue;
    if (name.isEmpty || name.startsWith('.')) continue;
    // The assembler's own local labels (`L0` + U+0001): nothing the user wrote.
    if (name.contains(_localLabelMark)) continue;
    if (size == 0) continue;

    String? file;
    int? line;
    if (right != null && right.isNotEmpty) {
      final colon = right.lastIndexOf(':');
      if (colon > 0) {
        final parsedLine = int.tryParse(right.substring(colon + 1));
        if (parsedLine != null) {
          file = right.substring(0, colon);
          line = parsedLine;
        } else {
          file = right;
        }
      } else {
        file = right;
      }
    }
    result.add(
      ChipSymbol(name: name, size: size, type: type, file: file, line: line),
    );
  }
  result.sort((a, b) => b.size.compareTo(a.size));
  return result;
}

/// Parses the lines of one or more `.su` files.
///
/// Each line is `file:line:column:function<TAB>bytes<TAB>kind`. The function
/// may contain colons and spaces. Lines that do not match are skipped.
List<StackUsage> parseStackUsage(String out) {
  final result = <StackUsage>[];
  final lines = out.split(RegExp(r'\r?\n'));
  for (final rawLine in lines) {
    if (rawLine.trim().isEmpty) continue;
    final fields = rawLine.split('\t');
    if (fields.length < 3) continue;
    final location = fields[0];
    final bytes = int.tryParse(fields[1].trim());
    final kind = fields[2].trim();
    if (bytes == null || kind.isEmpty) continue;

    final first = location.indexOf(':');
    if (first <= 0) continue;
    final second = location.indexOf(':', first + 1);
    if (second <= first + 1) continue;
    final third = location.indexOf(':', second + 1);
    if (third <= second + 1) continue;

    final file = location.substring(0, first);
    final line = int.tryParse(location.substring(first + 1, second));
    final column = int.tryParse(location.substring(second + 1, third));
    var function = location.substring(third + 1).trim();
    // GCC cuts the name of the code that builds global objects down to the
    // tail of the file name, such as `cpp)`.
    if (function.endsWith(')') && !function.contains('(')) {
      function = 'global constructors';
    }
    if (line == null || column == null || function.isEmpty) continue;

    result.add(
      StackUsage(
        file: file,
        line: line,
        function: function,
        bytes: bytes,
        kind: kind,
      ),
    );
  }
  return result;
}
