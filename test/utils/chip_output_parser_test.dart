import 'package:classic_code_editor/models/chip_profile.dart';
import 'package:classic_code_editor/utils/chip_output_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseSizeOutput reads the Berkeley table', () {
    const out =
        '   text\t   data\t    bss\t    dec\t    hex\tfilename\n'
        '    414\t     50\t     70\t    534\t    216\tout.elf\n';
    final sizes = parseSizeOutput(out);
    expect(sizes, isNotNull);
    expect(sizes!.text, 414);
    expect(sizes.data, 50);
    expect(sizes.bss, 70);
    expect(sizes.flash, 464);
    expect(sizes.staticRam, 120);
    expect(parseSizeOutput('no table here'), isNull);
  });

  test('parseNmOutput filters noise and sorts by size', () {
    const out =
        '00000166 00000002 t .Loc.1\t/x/lib1funcs.S:1409\n'
        '000001c9 00000003 N .Lname77\n'
        '0000003c 00000007 N .Lname10\n'
        '00800172 00000006 B p\t/x/a.c:6\n'
        '00800120 00000011 D msg\t/x/a.c:3\n'
        '000000a2 00000004 W __vector_9\n'
        '00800132 00000040 b buf\t/x/a.c:5\n'
        '00800100 00000020 D table\t/x/a.c:4\n'
        '00000116 00000026 T main\t/x/a.c:8\n'
        '000000a6 00000070 T sum\t/x/a.c:7\n'
        '00810000 ff7f0026 N __eeprom_end\n';
    final symbols = parseNmOutput(out);
    expect(symbols.map((s) => s.name).toList(), [
      'sum',
      'buf',
      'main',
      'table',
      'msg',
      'p',
      '__vector_9',
    ]);
    expect(symbols.first.size, 0x70);
    expect(symbols.first.type, 'T');
    expect(symbols.first.file, '/x/a.c');
    expect(symbols.first.line, 7);
    expect(symbols.last.size, 0x04);
    expect(symbols.last.line, isNull);
    expect(symbols.any((s) => s.name.startsWith('.')), isFalse);
    expect(symbols.any((s) => s.type == 'N'), isFalse);
  });

  test('parseStackUsage reads .su lines with C++ function names', () {
    const out =
        'a.c:7:31:sum\t26\tstatic\n'
        'a.c:8:5:main\t2\tstatic\n'
        'bad line without tabs\n'
        'b.cpp:12:3:ns::Foo::bar(int) const\t64\tdynamic,bounded\n';
    final entries = parseStackUsage(out);
    expect(entries.length, 3);
    expect(entries[0].file, 'a.c');
    expect(entries[0].line, 7);
    expect(entries[0].function, 'sum');
    expect(entries[0].bytes, 26);
    expect(entries[0].kind, 'static');
    expect(entries[1].line, 8);
    expect(entries[1].bytes, 2);
    expect(entries[2].function, 'ns::Foo::bar(int) const');
    expect(entries[2].bytes, 64);
    expect(entries[2].kind, 'dynamic,bounded');
  });

  test('ChipProfile.byId falls back to atmega328p', () {
    expect(ChipProfile.byId('stm32f103rb').name, 'STM32F103RB');
    expect(ChipProfile.byId('atmega328p').arch, ChipArch.avr);
    expect(ChipProfile.byId('unknown').id, 'atmega328p');
    expect(ChipProfile.byId(null).id, 'atmega328p');
  });
}
