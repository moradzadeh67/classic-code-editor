import 'package:classic_code_editor/utils/number_format.dart';
import 'package:flutter_test/flutter_test.dart';

const b8 = IntegerSize.bits8;
const b16 = IntegerSize.bits16;
const b32 = IntegerSize.bits32;
const b64 = IntegerSize.bits64;

BigInt bi(String text) => BigInt.parse(text);

List<int> range(int count) => [for (var i = 0; i < count; i++) i];

void main() {
  group('IntegerSize limits', () {
    test('min, max signed and max unsigned for each width', () {
      const table = <(IntegerSize, String, String, String)>[
        (b8, '-128', '127', '255'),
        (b16, '-32768', '32767', '65535'),
        (b32, '-2147483648', '2147483647', '4294967295'),
        (
          b64,
          '-9223372036854775808',
          '9223372036854775807',
          '18446744073709551615',
        ),
      ];
      for (final (size, min, max, umax) in table) {
        expect(size.minSigned, bi(min), reason: '${size.bits} min');
        expect(size.maxSigned, bi(max), reason: '${size.bits} max');
        expect(size.maxUnsigned, bi(umax), reason: '${size.bits} umax');
      }
    });
  });

  group('formatInteger', () {
    test('DEC prints the mathematical value', () {
      const table = <(String, IntegerSize, bool, String)>[
        ('165', b8, false, '165'),
        ('-91', b8, true, '-91'),
        ('-32768', b16, true, '-32768'),
        ('4294967295', b32, false, '4294967295'),
        ('-9223372036854775808', b64, true, '-9223372036854775808'),
        ('18446744073709551615', b64, false, '18446744073709551615'),
      ];
      _checkFormat(NumberBase.dec, table);
    });

    test('HEX pads to bits / 4 digits of the two\'s complement pattern', () {
      const table = <(String, IntegerSize, bool, String)>[
        ('165', b8, false, '0xA5'),
        ('5', b8, false, '0x05'),
        ('-1', b8, true, '0xFF'),
        ('-91', b16, true, '0xFFA5'),
        ('165', b32, false, '0x000000A5'),
        ('-91', b32, true, '0xFFFFFFA5'),
        ('-1', b64, true, '0xFFFFFFFFFFFFFFFF'),
        ('-9223372036854775808', b64, true, '0x8000000000000000'),
      ];
      _checkFormat(NumberBase.hex, table);
    });

    test('OCT pads to ceil(bits / 3) digits', () {
      const table = <(String, IntegerSize, bool, String)>[
        ('165', b8, false, '0o245'),
        ('165', b16, false, '0o000245'),
        ('-91', b16, true, '0o177645'),
        ('-91', b32, true, '0o37777777645'),
        ('18446744073709551615', b64, false, '0o1777777777777777777777'),
      ];
      _checkFormat(NumberBase.oct, table);
    });

    test('BIN pads to the width and groups the bits in nibbles', () {
      const table = <(String, IntegerSize, bool, String)>[
        ('165', b8, false, '0b1010_0101'),
        ('-91', b8, true, '0b1010_0101'),
        ('-91', b16, true, '0b1111_1111_1010_0101'),
        ('-91', b32, true, '0b1111_1111_1111_1111_1111_1111_1010_0101'),
        (
          '-9223372036854775808',
          b64,
          true,
          '0b1000_0000_0000_0000_0000_0000_0000_0000_'
              '0000_0000_0000_0000_0000_0000_0000_0000',
        ),
      ];
      _checkFormat(NumberBase.bin, table);
    });
  });

  group('out of range', () {
    test('formatInteger and parseInteger reject, never cut', () {
      const table = <(String, IntegerSize, bool, String)>[
        ('128', b8, true, '8-bit signed'),
        ('-129', b8, true, '8-bit signed'),
        ('32768', b16, true, '16-bit signed'),
        ('-2147483649', b32, true, '32-bit signed'),
        ('9223372036854775808', b64, true, '64-bit signed'),
        ('-1', b8, false, '8-bit unsigned'),
        ('256', b8, false, '8-bit unsigned'),
        ('65536', b16, false, '16-bit unsigned'),
        ('4294967296', b32, false, '32-bit unsigned'),
        ('18446744073709551616', b64, false, '64-bit unsigned'),
      ];
      for (final (value, size, signed, width) in table) {
        final message = 'Out of range for $width';
        final formatted = formatInteger(
          bi(value),
          size: size,
          signed: signed,
          base: NumberBase.hex,
        );
        expect(formatted.value, isNull, reason: value);
        expect(formatted.error, message, reason: value);

        final parsed = parseInteger(value, size: size, signed: signed);
        expect(parsed.value, isNull, reason: value);
        expect(parsed.error, message, reason: value);
      }
    });
  });

  group('parseInteger', () {
    test('decimal: valid values, signs, separators and range limits', () {
      const table = <(String, IntegerSize, bool, String)>[
        ('127', b8, true, '127'),
        ('-128', b8, true, '-128'),
        ('255', b8, false, '255'),
        ('  1_000  ', b16, false, '1000'),
        ('-9_223_372_036_854_775_808', b64, true, '-9223372036854775808'),
        ('18_446_744_073_709_551_615', b64, false, '18446744073709551615'),
      ];
      for (final (text, size, signed, expected) in table) {
        final result = parseInteger(text, size: size, signed: signed);
        expect(result.value, bi(expected), reason: text);
      }
    });

    test('prefixed literals are bit patterns, the top bit is the sign', () {
      const table = <(String, IntegerSize, bool, String)>[
        ('0xA5', b8, false, '165'),
        ('0xA5', b8, true, '-91'),
        ('0Xff', b8, true, '-1'),
        ('0x7F', b8, true, '127'),
        ('0x8000', b16, true, '-32768'),
        ('0xFFFF_FFFF', b32, true, '-1'),
        ('0x80000000', b32, true, '-2147483648'),
        ('0xFFFFFFFFFFFFFFFF', b64, true, '-1'),
        ('0xFFFFFFFFFFFFFFFF', b64, false, '18446744073709551615'),
        ('0x8000000000000000', b64, true, '-9223372036854775808'),
        ('0b1010_0101', b8, true, '-91'),
        ('0B0111_1111', b8, true, '127'),
        ('0b1000_0000_0000_0000', b16, true, '-32768'),
        ('0o245', b8, false, '165'),
        ('0O377', b8, true, '-1'),
        ('0o1777777777777777777777', b64, false, '18446744073709551615'),
      ];
      for (final (text, size, signed, expected) in table) {
        final result = parseInteger(text, size: size, signed: signed);
        expect(result.value, bi(expected), reason: text);
      }
    });

    test('prefixed values out of range are an error, never cut', () {
      final table = <(String, IntegerSize, bool)>[
        ('0x100', b8, false),
        ('0x100', b8, true),
        ('0b1_0000_0000', b8, false),
        ('0o400', b8, false),
        ('0x10000', b16, false),
        ('0x100000000', b32, false),
        ('0x10000000000000000', b64, true),
        ('0b1${'0' * 64}', b64, true),
      ];
      for (final (text, size, signed) in table) {
        final result = parseInteger(text, size: size, signed: signed);
        expect(result.isValid, isFalse, reason: text);
        expect(result.value, isNull, reason: text);
        expect(result.error, contains('Out of range'), reason: text);
      }
    });

    test('malformed input returns an error and never throws', () {
      const texts = [
        '', '   ', 'abc', '+', '-', '--1', '0x', '0b', '0o', '0xG1', //
        '0b102', '0o8', '0x_1', '0x1_', '0x1__0', '1_', '1__0', '_1',
        '12a', '1 2', '-0xFF', '+0xA5', '-0b101',
      ];
      for (final text in texts) {
        final result = parseInteger(text, size: b64, signed: true);
        expect(result.isValid, isFalse, reason: '"$text"');
        expect(result.value, isNull, reason: '"$text"');
        expect(result.error, isNotEmpty, reason: '"$text"');
      }
    });
  });

  group('setBitIndexes and changedBitIndexes', () {
    test('set bits are listed ascending, 0 is the least significant', () {
      final table = <(String, IntegerSize, bool, List<int>)>[
        ('165', b8, false, [0, 2, 5, 7]),
        ('-91', b8, true, [0, 2, 5, 7]),
        ('0', b8, false, []),
        ('9223372036854775808', b64, false, [63]),
        ('-9223372036854775808', b64, true, [63]),
        ('-1', b64, true, range(64)),
      ];
      for (final (text, size, signed, expected) in table) {
        final indexes = setBitIndexes(bi(text), size: size, signed: signed);
        expect(indexes, expected, reason: text);
      }
    });

    test('changed bits are listed for two\'s complement and 64 bit', () {
      final table = <(String, String, IntegerSize, bool, List<int>)>[
        ('0', '0xA5', b8, false, [0, 2, 5, 7]),
        ('0x0F', '0xA5', b8, false, [1, 3, 5, 7]),
        ('-1', '0', b8, true, range(8)),
        ('-1', '127', b8, true, [7]),
        ('0', '18446744073709551615', b64, false, range(64)),
        ('-9223372036854775808', '9223372036854775807', b64, true, range(64)),
      ];
      for (final (before, after, size, signed, expected) in table) {
        final indexes = changedBitIndexes(
          bi(before),
          bi(after),
          size: size,
          signed: signed,
        );
        expect(indexes, expected, reason: '$before -> $after');
      }
    });

    test('values outside the type throw an ArgumentError', () {
      expect(
        () => setBitIndexes(bi('256'), size: b8, signed: false),
        throwsArgumentError,
      );
      expect(
        () => setBitIndexes(bi('-129'), size: b8, signed: true),
        throwsArgumentError,
      );
      expect(
        () => changedBitIndexes(bi('0'), bi('256'), size: b8, signed: false),
        throwsArgumentError,
      );
    });
  });
}

/// Checks that every row of [table] formats to its expected text in [base].
void _checkFormat(
  NumberBase base,
  List<(String, IntegerSize, bool, String)> table,
) {
  for (final (value, size, signed, expected) in table) {
    final result = formatInteger(
      bi(value),
      size: size,
      signed: signed,
      base: base,
    );
    expect(result.error, isNull, reason: '$base $value ${size.bits}');
    expect(result.value, expected, reason: '$base $value ${size.bits}');
  }
}
