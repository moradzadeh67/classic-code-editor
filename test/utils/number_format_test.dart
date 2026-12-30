import 'package:classic_code_editor/utils/number_format.dart';
import 'package:flutter_test/flutter_test.dart';

BigInt bi(String text) => BigInt.parse(text);

String fmt(
  String value, {
  required IntegerSize size,
  required bool signed,
  required NumberBase base,
}) {
  final result = formatInteger(
    bi(value),
    size: size,
    signed: signed,
    base: base,
  );
  expect(result.error, isNull, reason: 'format $value');
  return result.value!;
}

String? fmtError(
  String value, {
  required IntegerSize size,
  required bool signed,
  required NumberBase base,
}) => formatInteger(bi(value), size: size, signed: signed, base: base).error;

void main() {
  group('IntegerSize limits', () {
    test('8 bit', () {
      expect(IntegerSize.bits8.minSigned, bi('-128'));
      expect(IntegerSize.bits8.maxSigned, bi('127'));
      expect(IntegerSize.bits8.maxUnsigned, bi('255'));
    });

    test('16 bit', () {
      expect(IntegerSize.bits16.minSigned, bi('-32768'));
      expect(IntegerSize.bits16.maxSigned, bi('32767'));
      expect(IntegerSize.bits16.maxUnsigned, bi('65535'));
    });

    test('32 bit', () {
      expect(IntegerSize.bits32.minSigned, bi('-2147483648'));
      expect(IntegerSize.bits32.maxSigned, bi('2147483647'));
      expect(IntegerSize.bits32.maxUnsigned, bi('4294967295'));
    });

    test('64 bit', () {
      expect(IntegerSize.bits64.minSigned, bi('-9223372036854775808'));
      expect(IntegerSize.bits64.maxSigned, bi('9223372036854775807'));
      expect(IntegerSize.bits64.maxUnsigned, bi('18446744073709551615'));
    });
  });

  group('formatInteger DEC', () {
    test('8 bit signed and unsigned', () {
      expect(
        fmt(
          '165',
          size: IntegerSize.bits8,
          signed: false,
          base: NumberBase.dec,
        ),
        '165',
      );
      expect(
        fmt('127', size: IntegerSize.bits8, signed: true, base: NumberBase.dec),
        '127',
      );
      expect(
        fmt('-91', size: IntegerSize.bits8, signed: true, base: NumberBase.dec),
        '-91',
      );
      expect(
        fmt(
          '255',
          size: IntegerSize.bits8,
          signed: false,
          base: NumberBase.dec,
        ),
        '255',
      );
    });

    test('16 bit', () {
      expect(
        fmt(
          '-32768',
          size: IntegerSize.bits16,
          signed: true,
          base: NumberBase.dec,
        ),
        '-32768',
      );
      expect(
        fmt(
          '65535',
          size: IntegerSize.bits16,
          signed: false,
          base: NumberBase.dec,
        ),
        '65535',
      );
    });

    test('32 bit', () {
      expect(
        fmt(
          '-2147483648',
          size: IntegerSize.bits32,
          signed: true,
          base: NumberBase.dec,
        ),
        '-2147483648',
      );
      expect(
        fmt(
          '4294967295',
          size: IntegerSize.bits32,
          signed: false,
          base: NumberBase.dec,
        ),
        '4294967295',
      );
    });

    test('64 bit keeps full precision', () {
      expect(
        fmt(
          '-9223372036854775808',
          size: IntegerSize.bits64,
          signed: true,
          base: NumberBase.dec,
        ),
        '-9223372036854775808',
      );
      expect(
        fmt(
          '18446744073709551615',
          size: IntegerSize.bits64,
          signed: false,
          base: NumberBase.dec,
        ),
        '18446744073709551615',
      );
    });
  });

  group('formatInteger HEX', () {
    test('8 bit padded to two digits', () {
      expect(
        fmt(
          '165',
          size: IntegerSize.bits8,
          signed: false,
          base: NumberBase.hex,
        ),
        '0xA5',
      );
      expect(
        fmt('5', size: IntegerSize.bits8, signed: false, base: NumberBase.hex),
        '0x05',
      );
      expect(
        fmt('-91', size: IntegerSize.bits8, signed: true, base: NumberBase.hex),
        '0xA5',
      );
      expect(
        fmt('-1', size: IntegerSize.bits8, signed: true, base: NumberBase.hex),
        '0xFF',
      );
    });

    test('16 bit padded to four digits', () {
      expect(
        fmt(
          '165',
          size: IntegerSize.bits16,
          signed: false,
          base: NumberBase.hex,
        ),
        '0x00A5',
      );
      expect(
        fmt(
          '-91',
          size: IntegerSize.bits16,
          signed: true,
          base: NumberBase.hex,
        ),
        '0xFFA5',
      );
    });

    test('32 bit padded to eight digits', () {
      expect(
        fmt(
          '165',
          size: IntegerSize.bits32,
          signed: false,
          base: NumberBase.hex,
        ),
        '0x000000A5',
      );
      expect(
        fmt(
          '-91',
          size: IntegerSize.bits32,
          signed: true,
          base: NumberBase.hex,
        ),
        '0xFFFFFFA5',
      );
    });

    test('64 bit padded to sixteen digits', () {
      expect(
        fmt(
          '165',
          size: IntegerSize.bits64,
          signed: false,
          base: NumberBase.hex,
        ),
        '0x00000000000000A5',
      );
      expect(
        fmt('-1', size: IntegerSize.bits64, signed: true, base: NumberBase.hex),
        '0xFFFFFFFFFFFFFFFF',
      );
      expect(
        fmt(
          '18446744073709551615',
          size: IntegerSize.bits64,
          signed: false,
          base: NumberBase.hex,
        ),
        '0xFFFFFFFFFFFFFFFF',
      );
      expect(
        fmt(
          '-9223372036854775808',
          size: IntegerSize.bits64,
          signed: true,
          base: NumberBase.hex,
        ),
        '0x8000000000000000',
      );
    });
  });

  group('formatInteger OCT', () {
    test('8, 16, 32 and 64 bit widths', () {
      expect(
        fmt(
          '165',
          size: IntegerSize.bits8,
          signed: false,
          base: NumberBase.oct,
        ),
        '0o245',
      );
      expect(
        fmt(
          '165',
          size: IntegerSize.bits16,
          signed: false,
          base: NumberBase.oct,
        ),
        '0o000245',
      );
      expect(
        fmt(
          '165',
          size: IntegerSize.bits32,
          signed: false,
          base: NumberBase.oct,
        ),
        '0o00000000245',
      );
      expect(
        fmt(
          '165',
          size: IntegerSize.bits64,
          signed: false,
          base: NumberBase.oct,
        ),
        '0o0000000000000000000245',
      );
    });

    test('two\'s complement for negatives', () {
      expect(
        fmt('-91', size: IntegerSize.bits8, signed: true, base: NumberBase.oct),
        '0o245',
      );
      expect(
        fmt(
          '-91',
          size: IntegerSize.bits16,
          signed: true,
          base: NumberBase.oct,
        ),
        '0o177645',
      );
      expect(
        fmt(
          '-91',
          size: IntegerSize.bits32,
          signed: true,
          base: NumberBase.oct,
        ),
        '0o37777777645',
      );
      expect(
        fmt(
          '18446744073709551615',
          size: IntegerSize.bits64,
          signed: false,
          base: NumberBase.oct,
        ),
        '0o1777777777777777777777',
      );
    });
  });

  group('formatInteger BIN', () {
    test('8 bit grouped in nibbles', () {
      expect(
        fmt(
          '165',
          size: IntegerSize.bits8,
          signed: false,
          base: NumberBase.bin,
        ),
        '0b1010_0101',
      );
      expect(
        fmt('-91', size: IntegerSize.bits8, signed: true, base: NumberBase.bin),
        '0b1010_0101',
      );
      expect(
        fmt('0', size: IntegerSize.bits8, signed: false, base: NumberBase.bin),
        '0b0000_0000',
      );
    });

    test('16 bit padded', () {
      expect(
        fmt(
          '165',
          size: IntegerSize.bits16,
          signed: false,
          base: NumberBase.bin,
        ),
        '0b0000_0000_1010_0101',
      );
      expect(
        fmt(
          '-91',
          size: IntegerSize.bits16,
          signed: true,
          base: NumberBase.bin,
        ),
        '0b1111_1111_1010_0101',
      );
    });

    test('32 bit padded', () {
      expect(
        fmt(
          '165',
          size: IntegerSize.bits32,
          signed: false,
          base: NumberBase.bin,
        ),
        '0b0000_0000_0000_0000_0000_0000_1010_0101',
      );
      expect(
        fmt(
          '-91',
          size: IntegerSize.bits32,
          signed: true,
          base: NumberBase.bin,
        ),
        '0b1111_1111_1111_1111_1111_1111_1010_0101',
      );
    });

    test('64 bit padded', () {
      expect(
        fmt('-1', size: IntegerSize.bits64, signed: true, base: NumberBase.bin),
        '0b1111_1111_1111_1111_1111_1111_1111_1111_'
        '1111_1111_1111_1111_1111_1111_1111_1111',
      );
      expect(
        fmt(
          '-9223372036854775808',
          size: IntegerSize.bits64,
          signed: true,
          base: NumberBase.bin,
        ),
        '0b1000_0000_0000_0000_0000_0000_0000_0000_'
        '0000_0000_0000_0000_0000_0000_0000_0000',
      );
    });
  });

  group('formatInteger errors', () {
    test('signed limits', () {
      expect(
        fmtError(
          '128',
          size: IntegerSize.bits8,
          signed: true,
          base: NumberBase.dec,
        ),
        'Out of range for 8-bit signed',
      );
      expect(
        fmtError(
          '-129',
          size: IntegerSize.bits8,
          signed: true,
          base: NumberBase.hex,
        ),
        'Out of range for 8-bit signed',
      );
      expect(
        fmtError(
          '32768',
          size: IntegerSize.bits16,
          signed: true,
          base: NumberBase.bin,
        ),
        'Out of range for 16-bit signed',
      );
      expect(
        fmtError(
          '-2147483649',
          size: IntegerSize.bits32,
          signed: true,
          base: NumberBase.oct,
        ),
        'Out of range for 32-bit signed',
      );
      expect(
        fmtError(
          '9223372036854775808',
          size: IntegerSize.bits64,
          signed: true,
          base: NumberBase.dec,
        ),
        'Out of range for 64-bit signed',
      );
    });

    test('unsigned limits never cut', () {
      expect(
        fmtError(
          '-1',
          size: IntegerSize.bits8,
          signed: false,
          base: NumberBase.hex,
        ),
        'Out of range for 8-bit unsigned',
      );
      expect(
        fmtError(
          '256',
          size: IntegerSize.bits8,
          signed: false,
          base: NumberBase.bin,
        ),
        'Out of range for 8-bit unsigned',
      );
      expect(
        fmtError(
          '65536',
          size: IntegerSize.bits16,
          signed: false,
          base: NumberBase.dec,
        ),
        'Out of range for 16-bit unsigned',
      );
      expect(
        fmtError(
          '4294967296',
          size: IntegerSize.bits32,
          signed: false,
          base: NumberBase.hex,
        ),
        'Out of range for 32-bit unsigned',
      );
      expect(
        fmtError(
          '18446744073709551616',
          size: IntegerSize.bits64,
          signed: false,
          base: NumberBase.dec,
        ),
        'Out of range for 64-bit unsigned',
      );
      expect(
        fmtError(
          '-1',
          size: IntegerSize.bits64,
          signed: false,
          base: NumberBase.oct,
        ),
        'Out of range for 64-bit unsigned',
      );
    });
  });

  group('parseInteger decimal', () {
    test('valid decimal values and signs', () {
      expect(
        parseInteger('127', size: IntegerSize.bits8, signed: true).value,
        bi('127'),
      );
      expect(
        parseInteger('-91', size: IntegerSize.bits8, signed: true).value,
        bi('-91'),
      );
      expect(
        parseInteger('+165', size: IntegerSize.bits8, signed: false).value,
        bi('165'),
      );
      expect(
        parseInteger(
          '  1_000  ',
          size: IntegerSize.bits16,
          signed: false,
        ).value,
        bi('1000'),
      );
      expect(
        parseInteger(
          '-9_223_372_036_854_775_808',
          size: IntegerSize.bits64,
          signed: true,
        ).value,
        bi('-9223372036854775808'),
      );
      expect(
        parseInteger(
          '18_446_744_073_709_551_615',
          size: IntegerSize.bits64,
          signed: false,
        ).value,
        bi('18446744073709551615'),
      );
    });

    test('signed and unsigned range limits', () {
      expect(
        parseInteger('127', size: IntegerSize.bits8, signed: true).value,
        bi('127'),
      );
      expect(
        parseInteger('-128', size: IntegerSize.bits8, signed: true).value,
        bi('-128'),
      );
      expect(
        parseInteger('255', size: IntegerSize.bits8, signed: false).value,
        bi('255'),
      );
      expect(
        parseInteger(
          '2147483647',
          size: IntegerSize.bits32,
          signed: true,
        ).value,
        bi('2147483647'),
      );
      expect(
        parseInteger(
          '4294967295',
          size: IntegerSize.bits32,
          signed: false,
        ).value,
        bi('4294967295'),
      );
    });

    test('errors on out of range decimal', () {
      final messages = <String>[
        for (final (text, size, signed) in [
          ('128', IntegerSize.bits8, true),
          ('-129', IntegerSize.bits8, true),
          ('256', IntegerSize.bits8, false),
          ('-1', IntegerSize.bits8, false),
          ('32768', IntegerSize.bits16, true),
          ('65536', IntegerSize.bits16, false),
          ('-2147483649', IntegerSize.bits32, true),
          ('4294967296', IntegerSize.bits32, false),
          ('9223372036854775808', IntegerSize.bits64, true),
          ('-9223372036854775809', IntegerSize.bits64, true),
          ('18446744073709551616', IntegerSize.bits64, false),
          ('-1', IntegerSize.bits64, false),
        ])
          parseInteger(text, size: size, signed: signed).error!,
      ];
      expect(messages, hasLength(12));
      expect(messages.every((m) => m.contains('Out of range')), isTrue);
    });
  });

  group('parseInteger prefixed literals are bit patterns', () {
    test('hex', () {
      expect(
        parseInteger('0xA5', size: IntegerSize.bits8, signed: false).value,
        bi('165'),
      );
      expect(
        parseInteger('0xA5', size: IntegerSize.bits8, signed: true).value,
        bi('-91'),
      );
      expect(
        parseInteger('0Xff', size: IntegerSize.bits8, signed: true).value,
        bi('-1'),
      );
      expect(
        parseInteger('0xFF', size: IntegerSize.bits8, signed: false).value,
        bi('255'),
      );
      expect(
        parseInteger('0x7F', size: IntegerSize.bits8, signed: true).value,
        bi('127'),
      );
      expect(
        parseInteger('0x8000', size: IntegerSize.bits16, signed: true).value,
        bi('-32768'),
      );
      expect(
        parseInteger(
          '0xFFFF_FFFF',
          size: IntegerSize.bits32,
          signed: true,
        ).value,
        bi('-1'),
      );
      expect(
        parseInteger(
          '0x80000000',
          size: IntegerSize.bits32,
          signed: true,
        ).value,
        bi('-2147483648'),
      );
      expect(
        parseInteger(
          '0xFFFFFFFFFFFFFFFF',
          size: IntegerSize.bits64,
          signed: true,
        ).value,
        bi('-1'),
      );
      expect(
        parseInteger(
          '0xFFFFFFFFFFFFFFFF',
          size: IntegerSize.bits64,
          signed: false,
        ).value,
        bi('18446744073709551615'),
      );
      expect(
        parseInteger(
          '0x8000000000000000',
          size: IntegerSize.bits64,
          signed: true,
        ).value,
        bi('-9223372036854775808'),
      );
    });

    test('binary with underscores', () {
      expect(
        parseInteger(
          '0b1010_0101',
          size: IntegerSize.bits8,
          signed: false,
        ).value,
        bi('165'),
      );
      expect(
        parseInteger(
          '0b1010_0101',
          size: IntegerSize.bits8,
          signed: true,
        ).value,
        bi('-91'),
      );
      expect(
        parseInteger(
          '0B0111_1111',
          size: IntegerSize.bits8,
          signed: true,
        ).value,
        bi('127'),
      );
      expect(
        parseInteger(
          '0b1000_0000_0000_0000',
          size: IntegerSize.bits16,
          signed: true,
        ).value,
        bi('-32768'),
      );
      expect(
        parseInteger(
          '0b11111111_11111111_11111111_11111111',
          size: IntegerSize.bits32,
          signed: true,
        ).value,
        bi('-1'),
      );
    });

    test('octal', () {
      expect(
        parseInteger('0o245', size: IntegerSize.bits8, signed: false).value,
        bi('165'),
      );
      expect(
        parseInteger('0o245', size: IntegerSize.bits8, signed: true).value,
        bi('-91'),
      );
      expect(
        parseInteger('0O377', size: IntegerSize.bits8, signed: true).value,
        bi('-1'),
      );
      expect(
        parseInteger(
          '0o1777777777777777777777',
          size: IntegerSize.bits64,
          signed: false,
        ).value,
        bi('18446744073709551615'),
      );
    });

    test('prefixed out of range never cuts', () {
      for (final (text, size, signed) in [
        ('0x100', IntegerSize.bits8, false),
        ('0x100', IntegerSize.bits8, true),
        ('0b1_0000_0000', IntegerSize.bits8, false),
        ('0o400', IntegerSize.bits8, false),
        ('0x10000', IntegerSize.bits16, false),
        ('0x100000000', IntegerSize.bits32, false),
        ('0x10000000000000000', IntegerSize.bits64, false),
        ('0x10000000000000000', IntegerSize.bits64, true),
        ('0b1${List.filled(64, '0').join()}', IntegerSize.bits64, true),
      ]) {
        final result = parseInteger(text, size: size, signed: signed);
        expect(result.isValid, isFalse, reason: text);
        expect(result.value, isNull);
        expect(result.error, contains('Out of range'));
      }
    });

    test('invalid literals return an error and never throw', () {
      for (final text in [
        '',
        '   ',
        'abc',
        '+',
        '-',
        '--1',
        '0x',
        '0b',
        '0o',
        '0xG1',
        '0b102',
        '0o8',
        '0x_1',
        '0x1_',
        '0x1__0',
        '1_',
        '1__0',
        '_1',
        '12a',
        '1 2',
        '-0xFF',
        '+0xA5',
        '-0b101',
      ]) {
        final result = parseInteger(
          text,
          size: IntegerSize.bits64,
          signed: true,
        );
        expect(result.isValid, isFalse, reason: '"$text"');
        expect(result.value, isNull);
        expect(result.error, isNotNull);
        expect(result.error, isNotEmpty);
      }
    });

    test('error results have no value and ok results have no error', () {
      final ok = parseInteger('1', size: IntegerSize.bits8, signed: false);
      final bad = parseInteger('x', size: IntegerSize.bits8, signed: false);
      expect(ok.isValid, isTrue);
      expect(ok.error, isNull);
      expect(ok.value, BigInt.one);
      expect(bad.isValid, isFalse);
      expect(bad.value, isNull);
    });
  });

  group('setBitIndexes', () {
    test('lists set bits ascending', () {
      expect(setBitIndexes(bi('165'), size: IntegerSize.bits8, signed: false), [
        0,
        2,
        5,
        7,
      ]);
      expect(setBitIndexes(bi('-91'), size: IntegerSize.bits8, signed: true), [
        0,
        2,
        5,
        7,
      ]);
      expect(
        setBitIndexes(bi('0'), size: IntegerSize.bits8, signed: false),
        isEmpty,
      );
      expect(setBitIndexes(bi('1'), size: IntegerSize.bits32, signed: true), [
        0,
      ]);
    });

    test('64-bit high bits', () {
      expect(
        setBitIndexes(
          bi('9223372036854775808'),
          size: IntegerSize.bits64,
          signed: false,
        ),
        [63],
      );
      expect(
        setBitIndexes(
          bi('-9223372036854775808'),
          size: IntegerSize.bits64,
          signed: true,
        ),
        [63],
      );
      expect(setBitIndexes(bi('-1'), size: IntegerSize.bits64, signed: true), [
        for (var i = 0; i < 64; i++) i,
      ]);
    });

    test('rejects values outside the type', () {
      expect(
        () => setBitIndexes(bi('256'), size: IntegerSize.bits8, signed: false),
        throwsArgumentError,
      );
      expect(
        () => setBitIndexes(bi('-129'), size: IntegerSize.bits8, signed: true),
        throwsArgumentError,
      );
    });
  });

  group('changedBitIndexes', () {
    test('lists bits that differ', () {
      expect(
        changedBitIndexes(
          bi('0'),
          bi('0xA5'),
          size: IntegerSize.bits8,
          signed: false,
        ),
        [0, 2, 5, 7],
      );
      expect(
        changedBitIndexes(
          bi('0x0F'),
          bi('0xA5'),
          size: IntegerSize.bits8,
          signed: false,
        ),
        [1, 3, 5, 7],
      );
      expect(
        changedBitIndexes(
          bi('165'),
          bi('165'),
          size: IntegerSize.bits8,
          signed: false,
        ),
        isEmpty,
      );
    });

    test('works on two\'s complement values', () {
      expect(
        changedBitIndexes(
          bi('-1'),
          bi('0'),
          size: IntegerSize.bits8,
          signed: true,
        ),
        [for (var i = 0; i < 8; i++) i],
      );
      expect(
        changedBitIndexes(
          bi('-1'),
          bi('127'),
          size: IntegerSize.bits8,
          signed: true,
        ),
        [7],
      );
    });

    test('64-bit changed bits', () {
      expect(
        changedBitIndexes(
          bi('0'),
          bi('18446744073709551615'),
          size: IntegerSize.bits64,
          signed: false,
        ),
        [for (var i = 0; i < 64; i++) i],
      );
      expect(
        changedBitIndexes(
          bi('-9223372036854775808'),
          bi('9223372036854775807'),
          size: IntegerSize.bits64,
          signed: true,
        ),
        [for (var i = 0; i < 64; i++) i],
      );
    });

    test('rejects values outside the type', () {
      expect(
        () => changedBitIndexes(
          bi('0'),
          bi('256'),
          size: IntegerSize.bits8,
          signed: false,
        ),
        throwsArgumentError,
      );
    });
  });
}
