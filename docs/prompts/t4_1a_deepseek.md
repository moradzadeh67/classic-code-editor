You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Do ONLY the model and the pure parsers of task T4.1. The plan is already approved: do
not wait for an OK, just do it. Code and comments are English. End with a short report.

## Rules
- Read section "T4.1" of `docs/EMBEDDED_DEBUG_PLAN.md`. Do not read other large files.
- NEVER commit, push, stash, reset, checkout or switch branches. NEVER touch `windows/`,
  `CHANGES_FOR_GIT.txt`, `TASKS.md`, `docs/`. No new package.
- Write ONLY the three files below. Another worker is writing
  `lib/services/chip_memory_service.dart` at the same time: do not create or edit it.
- Do not run the whole test suite; run `flutter analyze` on your files and your one test file.

## File 1: `lib/models/chip_profile.dart` (pure Dart)
```dart
enum ChipArch { avr, arm }

class ChipProfile {
  final String id;          // 'atmega328p', 'stm32f103rb'
  final String name;        // 'ATmega328P', 'STM32F103RB'
  final ChipArch arch;
  final String toolPrefix;  // 'avr-', 'arm-none-eabi-'
  final List<String> machineFlags; // ['-mmcu=atmega328p'], ['-mcpu=cortex-m3', '-mthumb']
  final int flashBytes;     // 32768, 131072
  final int ramBytes;       // 2048, 20480
  const ChipProfile({required ...});
  static const ChipProfile atmega328p, stm32f103rb;
  static const List<ChipProfile> all;
  /// The profile with [id], or atmega328p when unknown or null.
  static ChipProfile byId(String? id);
}

class SectionSizes { final int text, data, bss; int get flash => text + data; int get staticRam => data + bss; }

class ChipSymbol { final String name; final int size; final String type; // nm letter
  final String? file; final int? line; }

class StackUsage { final String file; final int line; final String function; final int bytes;
  final String kind; // 'static', 'dynamic', 'dynamic,bounded', ...
}
```
All with const constructors and doc comments.

## File 2: `lib/utils/chip_output_parser.dart` (pure, no dart:io)
- `SectionSizes? parseSizeOutput(String out)`: the Berkeley table of `size`
  (header `text data bss dec hex filename`); null if there is no such table.
- `List<ChipSymbol> parseNmOutput(String out)`: output of `nm -S --size-sort -l`, lines
  `address size type name[TAB file:line]`, address and size are hex. Keep ONLY types
  `T t D d B b R r V W`, drop names starting with `.`, drop size 0, drop lines without a
  size column. Names may contain spaces (C++ demangled). Sort by size, largest first.
- `List<StackUsage> parseStackUsage(String out)`: lines of a `.su` file:
  `file:line:column:function<TAB>bytes<TAB>kind`. The function part may contain `::`,
  spaces and colons (C++). Skip lines that do not match.

## File 3: `test/utils/chip_output_parser_test.dart`
Few tests only (one per parser, plus one for `byId`), using these RECORDED outputs
(real tab characters between name and file, and between `.su` columns):

size (AVR):
```
   text	   data	    bss	    dec	    hex	filename
    414	     50	     70	    534	    216	out.elf
```
nm (AVR, excerpt, note the debug noise that must be dropped):
```
00000166 00000002 t .Loc.1	/x/lib1funcs.S:1409
000001c9 00000003 N .Lname77
0000003c 00000007 N .Lname10
00800172 00000006 B p	/x/a.c:6
00800120 00000011 D msg	/x/a.c:3
000000a2 00000004 W __vector_9
00800132 00000040 b buf	/x/a.c:5
00800100 00000020 D table	/x/a.c:4
00000116 00000026 T main	/x/a.c:8
000000a6 00000070 T sum	/x/a.c:7
00810000 ff7f0026 N __eeprom_end
```
.su:
```
a.c:7:31:sum	26	static
a.c:8:5:main	2	static
```
