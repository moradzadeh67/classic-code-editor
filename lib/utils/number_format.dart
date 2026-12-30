/// Pure integer formatting, parsing and bit helpers for the debugger's number
/// views and the base converter.
///
/// Every value is a [BigInt] and every calculation uses [BigInt] arithmetic,
/// so 64-bit unsigned values (up to `2^64 - 1`) never overflow a Dart `int`.
///
/// Sizes are 8, 16, 32 or 64 bits, signed or unsigned. Negative signed values
/// are shown in their two's complement bit pattern for HEX, OCT and BIN.
/// A value outside the type's range is reported as an error and is never cut.
library;

/// Width of an integer type in bits.
enum IntegerSize {
  /// 8 bits (`int8_t` / `uint8_t`).
  bits8(8),

  /// 16 bits (`int16_t` / `uint16_t`).
  bits16(16),

  /// 32 bits (`int32_t` / `uint32_t`).
  bits32(32),

  /// 64 bits (`int64_t` / `uint64_t`).
  bits64(64);

  const IntegerSize(this.bits);

  /// The number of bits.
  final int bits;

  /// The unsigned mask of the type: `2^bits - 1`.
  BigInt get mask => (BigInt.one << bits) - BigInt.one;

  /// The smallest signed value: `-2^(bits - 1)`.
  BigInt get minSigned => -(BigInt.one << (bits - 1));

  /// The largest signed value: `2^(bits - 1) - 1`.
  BigInt get maxSigned => (BigInt.one << (bits - 1)) - BigInt.one;

  /// The largest unsigned value: `2^bits - 1`.
  BigInt get maxUnsigned => mask;
}

/// Output base of a number.
enum NumberBase {
  /// Decimal, with a leading `-` for negative signed values.
  dec,

  /// Uppercase hexadecimal with a `0x` prefix, padded to the type's width.
  hex,

  /// Octal with a `0o` prefix, padded to the type's width.
  oct,

  /// Binary with a `0b` prefix, padded to the type's width, grouped in
  /// nibbles of 4 bits separated by `_`.
  bin,
}

/// Result of a number operation: either [value] or [error].
class NumberResult<T> {
  /// A successful result holding [value].
  const NumberResult.ok(T this.value) : error = null;

  /// A failed result holding the short [error] message.
  const NumberResult.error(String this.error) : value = null;

  /// The parsed or formatted value, or `null` when [error] is set.
  final T? value;

  /// A short message describing the failure, or `null` on success.
  final String? error;

  /// Whether the operation succeeded.
  bool get isValid => error == null;
}

/// Formats [value] for the given [size], signedness and [base].
///
/// The value must fit the type: signed values in
/// `[-2^(bits-1), 2^(bits-1) - 1]`, unsigned values in `[0, 2^bits - 1]`.
/// An out-of-range value returns an error and is never cut to the width.
///
/// DEC prints the mathematical value (`165`, `-91`). HEX, OCT and BIN print
/// the unsigned two's complement bit pattern padded to the type's width:
/// HEX to `bits / 4` digits, OCT to `ceil(bits / 3)` digits and BIN to `bits`
/// digits grouped in fours (`0b1010_0101`). The hex digits are uppercase.
NumberResult<String> formatInteger(
  BigInt value, {
  required IntegerSize size,
  required bool signed,
  required NumberBase base,
}) {
  if (!fitsInteger(value, size: size, signed: signed)) {
    return NumberResult.error(_outOfRangeMessage(size, signed));
  }
  final pattern = value & size.mask;
  switch (base) {
    case NumberBase.dec:
      return NumberResult.ok(value.toString());
    case NumberBase.hex:
      final digits = pattern
          .toRadixString(16)
          .toUpperCase()
          .padLeft(size.bits ~/ 4, '0');
      return NumberResult.ok('0x$digits');
    case NumberBase.oct:
      final width = (size.bits + 2) ~/ 3;
      final digits = pattern.toRadixString(8).padLeft(width, '0');
      return NumberResult.ok('0o$digits');
    case NumberBase.bin:
      final bits = pattern.toRadixString(2).padLeft(size.bits, '0');
      final groups = <String>[];
      for (var i = 0; i < bits.length; i += 4) {
        groups.add(bits.substring(i, i + 4));
      }
      return NumberResult.ok('0b${groups.join('_')}');
  }
}

/// Whether [value] fits an integer of [size], signed or unsigned.
bool fitsInteger(
  BigInt value, {
  required IntegerSize size,
  required bool signed,
}) {
  if (signed) {
    return value >= size.minSigned && value <= size.maxSigned;
  }
  return value >= BigInt.zero && value <= size.maxUnsigned;
}

/// Parses [input] as an integer of [size], signed or unsigned.
///
/// Accepted forms (surrounding whitespace is ignored, `_` may separate
/// digits of the same literal):
///
/// * decimal: optional `+` or `-` followed by digits (`165`, `-91`);
/// * hexadecimal: `0x` or `0X` followed by hex digits (`0xA5`);
/// * octal: `0o` or `0O` followed by octal digits (`0o245`);
/// * binary: `0b` or `0B` followed by binary digits (`0b1010_0101`).
///
/// A prefixed literal is a **bit pattern**, not a signed magnitude: it must
/// fit the unsigned width (at most `2^bits - 1`), and for a signed type the
/// top bit decides the sign (`0xFF` in signed 8 bit is `-1`, `0x7F` is `127`).
/// A sign is not allowed before a prefixed literal.
///
/// Decimal input must fit the signed or unsigned range of the type. Invalid
/// or out-of-range input returns an error result; nothing is thrown.
NumberResult<BigInt> parseInteger(
  String input, {
  required IntegerSize size,
  required bool signed,
}) {
  final text = input.trim();
  if (text.isEmpty) {
    return const NumberResult.error('Empty input');
  }

  if (text.startsWith('0x') || text.startsWith('0X')) {
    return _parsePrefixed(text.substring(2), 16, r'[0-9a-fA-F]', size, signed);
  }
  if (text.startsWith('0o') || text.startsWith('0O')) {
    return _parsePrefixed(text.substring(2), 8, r'[0-7]', size, signed);
  }
  if (text.startsWith('0b') || text.startsWith('0B')) {
    return _parsePrefixed(text.substring(2), 2, r'[01]', size, signed);
  }

  var sign = BigInt.one;
  var digits = text;
  if (digits.startsWith('-')) {
    sign = -BigInt.one;
    digits = digits.substring(1);
  } else if (digits.startsWith('+')) {
    digits = digits.substring(1);
  }
  if (!_validDigits(digits, '[0-9]')) {
    return const NumberResult.error('Invalid number');
  }
  final value = sign * BigInt.parse(digits.replaceAll('_', ''), radix: 10);
  if (!fitsInteger(value, size: size, signed: signed)) {
    return NumberResult.error(_outOfRangeMessage(size, signed));
  }
  return NumberResult.ok(value);
}

NumberResult<BigInt> _parsePrefixed(
  String body,
  int radix,
  String digitClass,
  IntegerSize size,
  bool signed,
) {
  if (!_validDigits(body, digitClass)) {
    return const NumberResult.error('Invalid number');
  }
  final pattern = BigInt.parse(body.replaceAll('_', ''), radix: radix);
  if (pattern > size.maxUnsigned) {
    return NumberResult.error(
      'Out of range for ${size.bits}-bit ${signed ? 'signed' : 'unsigned'}',
    );
  }
  if (signed && pattern > size.maxSigned) {
    return NumberResult.ok(pattern - (BigInt.one << size.bits));
  }
  return NumberResult.ok(pattern);
}

/// Whether [digits] is one or more [digitClass] characters with single `_`
/// separators between them (never at either end, never doubled).
bool _validDigits(String digits, String digitClass) {
  if (digits.isEmpty) return false;
  return RegExp('^$digitClass(?:_?$digitClass)*\$').hasMatch(digits);
}

String _outOfRangeMessage(IntegerSize size, bool signed) =>
    'Out of range for ${size.bits}-bit ${signed ? 'signed' : 'unsigned'}';

/// Returns the ascending bit indices (0 = least significant bit) of the set
/// bits of [value] in its [size]-bit two's complement pattern.
///
/// Throws an [ArgumentError] when [value] does not fit [size] and [signed].
List<int> setBitIndexes(
  BigInt value, {
  required IntegerSize size,
  required bool signed,
}) {
  final pattern = _requirePattern(value, size, signed);
  return _bitIndexes(pattern);
}

/// Returns the ascending bit indices (0 = least significant bit) where
/// [before] and [after] differ in their [size]-bit two's complement patterns.
///
/// Throws an [ArgumentError] when either value does not fit [size] and
/// [signed].
List<int> changedBitIndexes(
  BigInt before,
  BigInt after, {
  required IntegerSize size,
  required bool signed,
}) {
  final a = _requirePattern(before, size, signed);
  final b = _requirePattern(after, size, signed);
  return _bitIndexes(a ^ b);
}

BigInt _requirePattern(BigInt value, IntegerSize size, bool signed) {
  if (!fitsInteger(value, size: size, signed: signed)) {
    throw ArgumentError.value(value, 'value', _outOfRangeMessage(size, signed));
  }
  return value & size.mask;
}

List<int> _bitIndexes(BigInt pattern) {
  final indexes = <int>[];
  var rest = pattern;
  var bit = 0;
  while (rest > BigInt.zero) {
    if ((rest & BigInt.one) == BigInt.one) {
      indexes.add(bit);
    }
    rest >>= 1;
    bit++;
  }
  return indexes;
}
