import 'package:classic_code_editor/utils/sanitizer_report.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('SanitizerSummary.text includes the line only when it is known', () {
    const withLine = SanitizerSummary(kind: 'heap-buffer-overflow', line: 12);
    const withoutLine = SanitizerSummary(kind: 'SEGV');
    expect(withLine.text, 'heap-buffer-overflow, line 12');
    expect(withoutLine.text, 'SEGV');
  });

  test('parses an AddressSanitizer heap-buffer-overflow report', () {
    const report =
        '=================================================================\n'
        '==38412==ERROR: AddressSanitizer: heap-buffer-overflow on address 0x000102800000 at pc 0x000100003f50\n'
        'READ of size 4 at 0x000102800000 thread T0\n'
        '    #0 0x000100003f50 in main /Users/reza/Developer/demo/main.c:12:5\n'
        '    #1 0x000100003f90 in start (libdyld.dylib:x86_64+0x1f3d0)\n'
        '\n'
        '0x000102800000 is located 0 bytes after 4-byte region [0x000102800000,0x000102800004)\n';

    final summary = parseSanitizerReport(report, sourceFileName: 'main.c');

    expect(summary?.kind, 'heap-buffer-overflow');
    expect(summary?.line, 12);
    expect(summary?.text, 'heap-buffer-overflow, line 12');
  });

  test('normalizes double-free and skips a similarly ending file name', () {
    const doubleFree =
        '==41027==ERROR: AddressSanitizer: attempting double-free on 0x000102800000 in thread T0:\n'
        '    #0 0x000100003f10 in helper domain.c:8:5\n'
        '    #1 0x000100003f80 in start (libdyld.dylib:x86_64+0x1f3d0)\n';
    const otherFile =
        '==41028==ERROR: AddressSanitizer: SEGV on unknown address 0x000000000000\n'
        '    #0 0x000100003f10 in helper domain.c:8:5\n';

    final doubleFreeSummary = parseSanitizerReport(
      doubleFree,
      sourceFileName: 'main.c',
    );
    final otherFileSummary = parseSanitizerReport(
      otherFile,
      sourceFileName: 'main.c',
    );

    expect(doubleFreeSummary?.kind, 'double-free');
    expect(doubleFreeSummary?.line, isNull);
    expect(otherFileSummary?.kind, 'SEGV');
    expect(otherFileSummary?.line, isNull);
  });

  test('parses UBSan runtime errors with and without a colon in the message', () {
    const overflow =
        '/Users/reza/Developer/demo/main.c:5:7: runtime error: signed integer overflow: 2147483647 + 1 cannot be represented in type int\n';
    const alignment =
        '/Users/reza/Developer/demo/main.c:9:3: runtime error: load of misaligned address 0x000102800001 for type \'int\', which requires 4 byte alignment\n';

    final overflowSummary = parseSanitizerReport(
      overflow,
      sourceFileName: 'main.c',
    );
    final alignmentSummary = parseSanitizerReport(
      alignment,
      sourceFileName: 'main.c',
    );

    expect(overflowSummary?.kind, 'signed integer overflow');
    expect(overflowSummary?.line, 5);
    expect(
      alignmentSummary?.kind,
      'load of misaligned address 0x000102800001 for type \'int\', which requires 4 byte alignment',
    );
    expect(alignmentSummary?.line, 9);
  });

  test('returns the first report and null when there is no sanitizer report', () {
    const report =
        '/Users/reza/Developer/demo/main.c:5:7: runtime error: signed integer overflow: 2147483647 + 1 cannot be represented in type int\n'
        '==9==ERROR: AddressSanitizer: SEGV on unknown address 0x000000000000\n'
        '    #0 0x000100003f50 in main main.c:20:5\n';

    final summary = parseSanitizerReport(report, sourceFileName: 'main.c');

    expect(summary?.kind, 'signed integer overflow');
    expect(summary?.line, 5);
    expect(
      parseSanitizerReport('hello\nworld\n', sourceFileName: 'main.c'),
      isNull,
    );
  });

  test('AddressSanitizer wins over an earlier UBSan line', () {
    final summary = parseSanitizerReport(
      '/tmp/main.c:5:3: runtime error: store to address 0x1 with insufficient '
      'space\n'
      '==1==ERROR: AddressSanitizer: heap-buffer-overflow on address 0x1\n'
      '    #0 0x1 in main main.c:5\n',
      sourceFileName: 'main.c',
    );
    expect(summary?.text, 'heap-buffer-overflow, line 5');
  });
}
