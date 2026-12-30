import 'dart:io';

import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/c_debugger.dart';
import 'package:classic_code_editor/services/debugger_environment.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opt-in end-to-end test: the Bytes view reads raw memory at real stops.
///
/// Covers a malloc block through a pointer (with paging at offset 64), a
/// global array, a little-endian struct, a byte changed between two stops,
/// a bad address and a refused assignment that must not touch memory.
///
///     BORLAND_REAL_BYTES_TEST=1 flutter test test/integration/c_bytes_real_test.dart
void main() {
  final enabled = Platform.environment['BORLAND_REAL_BYTES_TEST'] == '1';

  final source = [
    '#include <stdio.h>',
    '#include <stdlib.h>',
    '',
    'struct rec {',
    '  unsigned short a;',
    '  unsigned short b;',
    '  unsigned int c;',
    '};',
    '',
    'unsigned char table[4] = {0xAA, 0xBB, 0xCC, 0xDD};',
    'struct rec r = {0x0102, 0x0304, 0x05060708};',
    '',
    'int main(void) {',
    '  unsigned char *p = malloc(128);',
    '  for (int i = 0; i < 128; i++) p[i] = (unsigned char)(i * 3);',
    '  printf("%d\\n", p[0]); // stop 1',
    '  table[1] = 0x11;',
    '  printf("%d\\n", table[1]); // stop 2',
    '  free(p);',
    '  return 0;',
    '}',
    '',
  ].join('\n');

  late bool previousAllowRealProcesses;
  late Directory tempDir;

  setUp(() async {
    previousAllowRealProcesses = DebuggerEnvironment.allowRealProcesses;
    DebuggerEnvironment.allowRealProcesses = true;
    tempDir = await Directory.systemTemp.createTemp('borland_c_bytes_it_');
  });

  tearDown(() async {
    DebuggerEnvironment.allowRealProcesses = previousAllowRealProcesses;
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Future<bool> waitFor(bool Function() done) async {
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while (DateTime.now().isBefore(deadline)) {
      if (done()) return true;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return done();
  }

  /// Requests [expression] at [offset] while paused and waits for its result.
  Future<MemoryBytes> readBytes(
    CDebugger debugger,
    String expression,
    int offset,
    List<String> console,
  ) async {
    debugger.setBytesRequest(expression, offset);
    final ready = await waitFor(() {
      final result = debugger.bytesResult;
      return result != null &&
          result.expression == expression &&
          result.offset == offset &&
          (result.bytes.isNotEmpty || result.error != null);
    });
    expect(
      ready,
      isTrue,
      reason: 'no bytes for $expression\n${console.join('\n')}',
    );
    return debugger.bytesResult!;
  }

  test(
    'the Bytes view reads raw memory at stops',
    skip: enabled ? false : 'set BORLAND_REAL_BYTES_TEST=1 to run',
    () async {
      final path = '${tempDir.path}${Platform.pathSeparator}main.c';
      await File(path).writeAsString(source);
      int lineOf(String marker) =>
          source.split('\n').indexWhere((line) => line.contains(marker)) + 1;
      final stop1Line = lineOf('// stop 1');
      final stop2Line = lineOf('// stop 2');

      final debugger = CDebugger();
      addTearDown(() async {
        await debugger.stopDebugging();
        debugger.dispose();
      });
      final console = <String>[];
      final subscription = debugger.output.listen(console.add);
      addTearDown(subscription.cancel);

      expect(debugger.supportsBytes, isTrue);
      debugger.setBreakpoint(path, stop1Line);
      debugger.setBreakpoint(path, stop2Line);
      await debugger.startDebugging(path, content: source);
      // The first stop is the implicit one at the entry of main.
      expect(
        await waitFor(() => debugger.state == DebugState.paused),
        isTrue,
        reason: 'no entry stop\n${console.join('\n')}',
      );
      await debugger.continueExecution();
      expect(
        await waitFor(
          () =>
              debugger.state == DebugState.paused &&
              debugger.currentPausedLine == stop1Line,
        ),
        isTrue,
        reason: 'no stop at line $stop1Line\n${console.join('\n')}',
      );

      // Global array: four known bytes.
      final table = await readBytes(debugger, 'table', 0, console);
      expect(table.error, isNull);
      expect(table.bytes.sublist(0, 4), [0xAA, 0xBB, 0xCC, 0xDD]);

      // Struct: little-endian fields, no padding (8 bytes).
      final rec = await readBytes(debugger, 'r', 0, console);
      expect(rec.bytes.sublist(0, 8), [
        0x02,
        0x01,
        0x04,
        0x03,
        0x08,
        0x07,
        0x06,
        0x05,
      ]);

      // malloc block through a pointer; byte i holds (i * 3) & 0xFF.
      final first = await readBytes(debugger, 'p', 0, console);
      expect(first.error, isNull);
      expect(first.bytes, hasLength(kMemoryPageSize));
      expect(first.bytes.sublist(0, 4), [0, 3, 6, 9]);

      // Paging: offset 64 gives the second page, bytes 64..127.
      final second = await readBytes(debugger, 'p', 64, console);
      expect(second.offset, 64);
      expect(second.bytes.first, (64 * 3) & 0xFF);
      expect(second.address, isNotNull);

      // Bad address: refused with an error and no bytes.
      final bad = await readBytes(debugger, '(unsigned char *)0x1', 0, console);
      expect(bad.error, isNotNull);
      expect(bad.bytes, isEmpty);

      // Assignment is refused and memory stays as it was.
      final write = await readBytes(debugger, 'p[0]=1', 0, console);
      expect(write.error, isNotNull, reason: 'assignments are refused');
      expect(write.bytes, isEmpty);
      final afterWrite = await readBytes(debugger, 'p', 0, console);
      expect(afterWrite.bytes.first, 0, reason: 'p[0] is still 0');

      // Changed bytes: table[1] is written between the two stops.
      await debugger.continueExecution();
      expect(
        await waitFor(
          () =>
              debugger.state == DebugState.paused &&
              debugger.currentPausedLine == stop2Line,
        ),
        isTrue,
        reason: 'no stop at line $stop2Line\n${console.join('\n')}',
      );
      final again = await readBytes(debugger, 'table', 0, console);
      expect(again.bytes.sublist(0, 4), [0xAA, 0x11, 0xCC, 0xDD]);
      expect(debugger.changedByteIndexes, {1});

      expect(
        console.any((line) => line.contains('@@BORLAND_')),
        isFalse,
        reason: 'protocol lines must not reach the Console',
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
