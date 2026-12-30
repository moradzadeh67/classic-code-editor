/// Parsers for ARM GDB `info types` and `ptype /o` output.
library;

/// The kind of an entry in a parsed struct layout.
enum StructEntryKind {
  /// A member declaration, including a nested struct or union.
  member,

  /// A hole reported by GDB, byte-sized or bit-sized.
  hole,

  /// Padding reported by GDB.
  padding,
}

/// One member, hole or padding entry in a parsed struct layout.
class StructEntry {
  /// Creates a layout entry.
  const StructEntry({
    required this.kind,
    required this.text,
    required this.offset,
    required this.size,
    required this.depth,
    this.isBitField = false,
  });

  /// Whether this entry is a member, a hole or padding.
  final StructEntryKind kind;

  /// The declaration text without its trailing semicolon, or the hole text.
  final String text;

  /// The byte offset of this entry within the outermost struct.
  final int offset;

  /// The size of this entry in bytes.
  final int size;

  /// Nesting depth: 0 for direct members, deeper for nested aggregates.
  final int depth;

  /// Whether this member is a bit field.
  final bool isBitField;
}

/// A parsed struct or class layout with all members at every depth.
class StructLayout {
  /// Creates a parsed layout.
  const StructLayout({
    required this.name,
    required this.size,
    required this.entries,
    this.hasBase = false,
  });

  /// The display name passed to the parser.
  final String name;

  /// The total size of the outermost type in bytes.
  final int size;

  /// All entries in source order, including nested members and holes.
  final List<StructEntry> entries;

  /// Whether the outermost type header declares a base class.
  final bool hasBase;

  /// Whether any entry at any depth is a bit field.
  bool get hasBitFields {
    for (final entry in entries) {
      if (entry.isBitField) return true;
    }
    return false;
  }

  /// Sum of the byte sizes of all hole and padding entries at every depth.
  int get holeBytes {
    var total = 0;
    for (final entry in entries) {
      if (entry.kind == StructEntryKind.hole ||
          entry.kind == StructEntryKind.padding) {
        total += entry.size;
      }
    }
    return total;
  }
}

/// Extracts struct names from the `info types` block for [fileName].
///
/// The block starts at the line `File <fileName>:` and ends at the first empty
/// line. Forward struct declarations, anonymous `typedef struct {...} T;`
/// declarations and bare C++ `X;` declarations are returned without duplicates.
List<String> parseStructNames(String infoTypes, String fileName) {
  final lines = infoTypes.split(RegExp(r'\r?\n'));
  final result = <String>[];
  final seen = <String>{};
  final linePattern = RegExp(r'^\s*\d+:\s*(.*)$');
  final structPattern = RegExp(r'^struct\s+([A-Za-z_]\w*)\s*;$');
  final anonymousTypedefPattern = RegExp(
    r'^typedef\s+struct\s*\{.*\}\s*([A-Za-z_]\w*)\s*;$',
  );
  final barePattern = RegExp(r'^([A-Za-z_]\w*)\s*;$');

  var inBlock = false;
  for (final rawLine in lines) {
    final trimmed = rawLine.trim();
    if (!inBlock) {
      if (trimmed == 'File $fileName:') {
        inBlock = true;
      }
      continue;
    }
    if (trimmed.isEmpty) break;

    final lineMatch = linePattern.firstMatch(rawLine);
    if (lineMatch == null) continue;
    final declaration = lineMatch.group(1)!.trim();

    String? name;
    final structMatch = structPattern.firstMatch(declaration);
    if (structMatch != null) {
      name = 'struct ${structMatch.group(1)!}';
    } else {
      final typedefMatch = anonymousTypedefPattern.firstMatch(declaration);
      if (typedefMatch != null) {
        name = typedefMatch.group(1)!;
      } else {
        final bareMatch = barePattern.firstMatch(declaration);
        if (bareMatch != null) {
          final candidate = bareMatch.group(1)!;
          if (!_nonTypeNames.contains(candidate)) {
            name = candidate;
          }
        }
      }
    }

    if (name != null && seen.add(name)) {
      result.add(name);
    }
  }
  return result;
}

/// Parses GDB `ptype /o` [output] for a type named [name].
///
/// Returns null unless the first `type = ...` header is a struct or class.
StructLayout? parsePtypeLayout(String name, String output) {
  final lines = output.split(RegExp(r'\r?\n'));
  final typePattern = RegExp(r'\btype\s*=\s*([A-Za-z_]\w*)');

  int? headerIndex;
  RegExpMatch? typeMatch;
  for (var i = 0; i < lines.length; i++) {
    final match = typePattern.firstMatch(lines[i]);
    if (match != null) {
      headerIndex = i;
      typeMatch = match;
      break;
    }
  }
  if (headerIndex == null || typeMatch == null) return null;

  final typeKeyword = typeMatch.group(1)!;
  if (typeKeyword != 'struct' && typeKeyword != 'class') return null;

  var header = lines[headerIndex].substring(typeMatch.start);
  final brace = header.indexOf('{');
  if (brace >= 0) {
    header = header.substring(0, brace);
  }
  final hasBase = RegExp(r'\s:\s').hasMatch(header);

  final drafts = <_EntryDraft>[];
  final levels = <_Level>[_Level(depth: 0, offset: 0)];

  for (var i = headerIndex + 1; i < lines.length; i++) {
    final trimmed = lines[i].trim();
    if (trimmed.isEmpty) continue;

    if (trimmed.startsWith('}')) {
      var closeName = trimmed.substring(1).trim();
      if (closeName.endsWith(';')) {
        closeName = closeName
            .substring(0, closeName.length - 1)
            .trimRight()
            .trim();
      }
      if (levels.length > 1) {
        final closing = levels.removeLast();
        final parentEntry = closing.parentEntry;
        if (parentEntry != null && closeName.isNotEmpty) {
          parentEntry.text = '${parentEntry.text} $closeName';
        }
      } else {
        break;
      }
      continue;
    }

    final commentStart = trimmed.indexOf('/*');
    if (commentStart < 0) continue;
    final commentEnd = trimmed.indexOf('*/', commentStart + 2);
    if (commentEnd < 0) continue;

    final comment = trimmed.substring(commentStart + 2, commentEnd).trim();
    final rest = trimmed.substring(commentEnd + 2).trim();
    final current = levels.last;

    final totalMatch = _totalSizePattern.firstMatch(comment);
    if (totalMatch != null) {
      current.totalSize = int.parse(totalMatch.group(1)!);
      continue;
    }

    if (comment.startsWith('XXX')) {
      final holeMatch = _holePattern.firstMatch(comment.substring(3).trim());
      if (holeMatch != null) {
        final amount = int.parse(holeMatch.group(1)!);
        final unit = holeMatch.group(2)!;
        final word = holeMatch.group(3)!;
        drafts.add(
          _EntryDraft(
            kind: word == 'padding'
                ? StructEntryKind.padding
                : StructEntryKind.hole,
            text: '$amount-$unit $word',
            offset: current.lastEnd,
            size: unit == 'byte' ? amount : 0,
            depth: current.depth,
            isBitField: false,
          ),
        );
      }
      continue;
    }

    int? offset;
    int? size;
    var isBitField = false;
    final pipe = comment.indexOf('|');
    if (pipe >= 0) {
      final left = comment.substring(0, pipe).trim();
      final right = comment.substring(pipe + 1).trim();
      final leftMatch = _leftOffsetPattern.firstMatch(left);
      final rightMatch = _sizePattern.firstMatch(right);
      if (leftMatch == null || rightMatch == null) continue;
      offset = int.parse(leftMatch.group(1)!);
      size = int.parse(rightMatch.group(1)!);
      isBitField = left.contains(':');
    } else {
      final sizeOnly = _sizePattern.firstMatch(comment);
      if (sizeOnly == null) continue;
      offset = current.offset;
      size = int.parse(sizeOnly.group(1)!);
    }

    if (rest.isEmpty) continue;
    var declaration = rest;
    if (declaration.endsWith(';')) {
      declaration = declaration
          .substring(0, declaration.length - 1)
          .trimRight();
    }
    declaration = declaration.trim();
    if (declaration.isEmpty) continue;
    if (_isSkippedDeclaration(declaration)) continue;

    if (declaration.endsWith('{')) {
      final openText = declaration
          .substring(0, declaration.length - 1)
          .trimRight();
      final entry = _EntryDraft(
        kind: StructEntryKind.member,
        text: openText,
        offset: offset,
        size: size,
        depth: current.depth,
        isBitField: false,
      );
      drafts.add(entry);
      current.lastEnd = offset + size;
      levels.add(
        _Level(depth: current.depth + 1, offset: offset, parentEntry: entry),
      );
      continue;
    }

    drafts.add(
      _EntryDraft(
        kind: StructEntryKind.member,
        text: declaration,
        offset: offset,
        size: size,
        depth: current.depth,
        isBitField: isBitField,
      ),
    );
    current.lastEnd = offset + size;
  }

  final root = levels.first;
  final entries = drafts
      .map((draft) => draft.toEntry())
      .toList(growable: false);
  return StructLayout(
    name: name,
    size: root.totalSize ?? 0,
    entries: entries,
    hasBase: hasBase,
  );
}

/// The size of direct members sorted by alignment, rounded up to [alignment].
///
/// Returns null when the layout has bit fields or a base class, when
/// [alignment] is not positive, when there are no direct members, or when the
/// sorted size would exceed the parsed struct size.
int? sortedStructSize(StructLayout layout, int alignment) {
  if (alignment <= 0 || layout.hasBase || layout.hasBitFields) return null;

  // A gap before the first member is something gdb does not print (the table
  // pointer of a class with virtual functions): the sum would miss it.
  for (final entry in layout.entries) {
    if (entry.depth == 0 && entry.kind == StructEntryKind.member) {
      if (entry.offset != 0) return null;
      break;
    }
  }

  var sum = 0;
  var memberCount = 0;
  for (final entry in layout.entries) {
    if (entry.depth == 0 && entry.kind == StructEntryKind.member) {
      sum += entry.size;
      memberCount++;
    }
  }
  if (memberCount == 0) return null;

  final rounded = ((sum + alignment - 1) ~/ alignment) * alignment;
  if (rounded > layout.size) return null;
  return rounded;
}

const Set<String> _nonTypeNames = {'struct', 'union', 'enum', 'class'};

final RegExp _totalSizePattern = RegExp(
  r'total\s+size\s*\(bytes\)\s*:\s*(\d+)',
);
final RegExp _holePattern = RegExp(r'^(\d+)-(byte|bit)\s+(hole|padding)$');
final RegExp _leftOffsetPattern = RegExp(r'^(\d+)(?:\s*:\s*\d+)?$');
final RegExp _sizePattern = RegExp(r'^(\d+)$');
final RegExp _staticPrefix = RegExp(r'^static\b');

/// Only static members are skipped. Every other line with a size comment is a
/// data member (methods carry no comment), parentheses or not: dropping a
/// `std::function<void()>` member would make the sorted size wrong.
bool _isSkippedDeclaration(String declaration) =>
    _staticPrefix.hasMatch(declaration);

class _EntryDraft {
  _EntryDraft({
    required this.kind,
    required this.text,
    required this.offset,
    required this.size,
    required this.depth,
    required this.isBitField,
  });

  final StructEntryKind kind;
  String text;
  final int offset;
  final int size;
  final int depth;
  final bool isBitField;

  StructEntry toEntry() => StructEntry(
    kind: kind,
    text: text,
    offset: offset,
    size: size,
    depth: depth,
    isBitField: isBitField,
  );
}

class _Level {
  _Level({required this.depth, required this.offset, this.parentEntry})
    : lastEnd = offset;

  final int depth;
  final int offset;
  final _EntryDraft? parentEntry;
  int lastEnd;
  int? totalSize;
}
