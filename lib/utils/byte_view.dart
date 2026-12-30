import '../models/debugger_models.dart';

/// Bytes per row of the Bytes dump. Eight divides evenly into words of one,
/// two and four bytes, so no word is split across two rows.
const int kBytesPerRow = 8;

/// One byte of the dump. [value] is null when the engine did not read that
/// byte, which happens only in the last word of a short read.
class ByteCell {
  /// Creates a cell holding [value] (null when unread) and its change mark.
  const ByteCell({required this.value, required this.changed});

  /// The byte value 0..255, or null when it was not read.
  final int? value;

  /// Whether this byte differs from its value at the previous stop.
  final bool changed;
}

/// One word of the dump: `wordSize` cells in address order, shown as a
/// little-endian value (the highest address comes first).
class ByteGroup {
  /// Creates a word from [cells], in address order.
  const ByteGroup({required this.cells});

  /// The cells of this word, lowest address first.
  final List<ByteCell> cells;

  /// True when any byte of this word changed since the previous stop.
  bool get changed => cells.any((cell) => cell.changed);

  /// The word as hex, most significant byte first. Bytes that were not read
  /// show as `??`, so a short word never shows an invented value.
  String get hex =>
      [for (final cell in cells.reversed) hexByte(cell.value)].join();
}

/// One line of the Bytes dump.
class ByteRow {
  /// Creates a row labelled [offsetLabel] with its words and read bytes.
  const ByteRow({
    required this.offsetLabel,
    required this.groups,
    required this.cells,
  });

  /// The offset of the row's first byte relative to the expression, such as
  /// `+0040` or `-0040`.
  final String offsetLabel;

  /// The words of this row, in address order. The last word of a short read
  /// may hold `??` cells.
  final List<ByteGroup> groups;

  /// The bytes actually read in this row, in address order, for the ASCII
  /// column.
  final List<ByteCell> cells;
}

/// Two hex digits for [value], or `??` when it was not read.
String hexByte(int? value) {
  if (value == null) return '??';
  return value.toRadixString(16).toUpperCase().padLeft(2, '0');
}

/// The offset label of a byte [offset] relative to the expression: a sign,
/// then at least four hex digits, such as `+0040` or `-0040`.
String formatByteOffset(int offset) {
  final sign = offset < 0 ? '-' : '+';
  final magnitude = offset
      .abs()
      .toRadixString(16)
      .toUpperCase()
      .padLeft(4, '0');
  return '$sign$magnitude';
}

/// The start address in hex, or `unknown` when the engine gave none.
String formatByteAddress(int? address) {
  if (address == null) return 'unknown';
  return '0x${address.toRadixString(16)}';
}

/// The ASCII column character for [value]: printable ASCII (0x20 to 0x7E)
/// as itself, anything else as `.`.
String asciiChar(int value) {
  return value >= 0x20 && value <= 0x7E ? String.fromCharCode(value) : '.';
}

/// Builds the dump rows of [result] for a word size of [wordSize] (1, 2 or
/// 4), marking the indexes in [changed] (see `BaseDebugger.changedByteIndexes`).
///
/// Rows hold [bytesPerRow] bytes, except the last one. Words that hold no
/// read byte are left out; a partly read word keeps its unread positions as
/// `??`. Returns an empty list when [result] has no bytes.
///
/// Throws an [ArgumentError] for a word size other than 1, 2 or 4.
List<ByteRow> buildByteRows(
  MemoryBytes result, {
  required Set<int> changed,
  required int wordSize,
  int bytesPerRow = kBytesPerRow,
}) {
  if (wordSize != 1 && wordSize != 2 && wordSize != 4) {
    throw ArgumentError.value(wordSize, 'wordSize', 'must be 1, 2 or 4');
  }
  if (bytesPerRow <= 0 || bytesPerRow % wordSize != 0) {
    throw ArgumentError.value(
      bytesPerRow,
      'bytesPerRow',
      'must be a positive multiple of wordSize',
    );
  }
  final bytes = result.bytes;
  final rows = <ByteRow>[];
  for (var start = 0; start < bytes.length; start += bytesPerRow) {
    final end = start + bytesPerRow < bytes.length
        ? start + bytesPerRow
        : bytes.length;
    final cells = <ByteCell>[
      for (var i = start; i < end; i++)
        ByteCell(value: bytes[i], changed: changed.contains(i)),
    ];
    final groups = <ByteGroup>[];
    for (var word = start; word < end; word += wordSize) {
      groups.add(
        ByteGroup(
          cells: [
            for (var k = 0; k < wordSize; k++)
              word + k < end
                  ? cells[word + k - start]
                  : const ByteCell(value: null, changed: false),
          ],
        ),
      );
    }
    rows.add(
      ByteRow(
        offsetLabel: formatByteOffset(result.offset + start),
        groups: groups,
        cells: cells,
      ),
    );
  }
  return rows;
}
