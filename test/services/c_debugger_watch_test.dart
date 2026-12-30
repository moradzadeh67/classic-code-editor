import 'dart:convert';

import 'package:classic_code_editor/services/asm_debugger.dart';
import 'package:classic_code_editor/services/c_debugger.dart';
import 'package:classic_code_editor/utils/watch_expression.dart';
import 'package:flutter_test/flutter_test.dart';

/// Exposes the protected [encodeWatches] to the tests.
class _Probe extends CDebugger {
  String encoded() => encodeWatches();
}

/// Decodes the lower-case hex that [CDebugger.encodeWatches] produces.
List<String> _decodeHexJson(String hex) {
  final bytes = <int>[
    for (var i = 0; i < hex.length; i += 2)
      int.parse(hex.substring(i, i + 2), radix: 16),
  ];
  return (jsonDecode(utf8.decode(bytes)) as List).cast<String>();
}

void main() {
  test('C supports watch, ARM64 assembly does not', () {
    expect(CDebugger().supportsWatch, isTrue);
    expect(CDebugger().watchLanguage, WatchLanguage.c);
    expect(AsmDebugger().supportsWatch, isFalse);
  });

  test('encodes only the allowed expressions, as hex JSON', () {
    final debugger = _Probe();
    addTearDown(debugger.dispose);

    // Assignments are refused before anything is sent. A call is not refused
    // here: lldb fails it, because JIT is off for watches.
    debugger.setWatchExpressions(['str[i]', 'i = 3', 'square(i)', 'p.t']);

    expect(_decodeHexJson(debugger.encoded()), ['str[i]', 'square(i)', 'p.t']);
  });

  test('marker line publishes results and never reaches the Console', () async {
    final debugger = CDebugger();
    addTearDown(debugger.dispose);
    final lines = <String>[];
    final subscription = debugger.output.listen(lines.add);
    addTearDown(subscription.cancel);
    debugger.setWatchExpressions(['str[i]', 'p.t', 'nosuch']);
    var notified = 0;
    debugger.addListener(() => notified++);

    final payload = jsonEncode(<String, Object>{
      'watches': <Map<String, Object>>[
        {
          'expr': 'str[i]',
          'value': "108 'l'",
          'type': 'char',
          'raw': '108',
          'size': 1,
          'signed': true,
        },
        {
          'expr': 'p.t',
          'value': '4',
          'type': 'int',
          'raw': '4',
          'size': 4,
          'signed': true,
        },
        {'expr': 'nosuch', 'error': "use of undeclared identifier 'nosuch'"},
      ],
    });
    debugger.handleStdoutLine('@@BORLAND_WATCH $payload');
    await Future<void>.delayed(Duration.zero);

    expect(lines, isEmpty);
    expect(notified, 1);
    final results = debugger.watchResults;
    expect(results[0].raw, '108');
    expect(results[0].value, "108 'l'");
    expect(results[1].raw, '4');
    expect(results[1].size, 4);
    expect(results[2].error, contains('undeclared'));
  });

  test('a malformed marker is reported once and changes nothing', () async {
    final debugger = CDebugger();
    addTearDown(debugger.dispose);
    final lines = <String>[];
    final subscription = debugger.output.listen(lines.add);
    addTearDown(subscription.cancel);
    debugger.setWatchExpressions(['p.t']);

    debugger.handleStdoutLine('@@BORLAND_WATCH {not json');
    debugger.handleStdoutLine('@@BORLAND_WATCH {"nowatches":1}');
    await Future<void>.delayed(Duration.zero);

    expect(lines, hasLength(2));
    expect(lines.every((line) => line.contains('malformed')), isTrue);
    expect(debugger.watchResults.single.raw, isNull);
  });

  test('text before the marker still reaches the Console', () async {
    final debugger = CDebugger();
    addTearDown(debugger.dispose);
    final lines = <String>[];
    final subscription = debugger.output.listen(lines.add);
    addTearDown(subscription.cancel);
    debugger.setWatchExpressions(['p.t']);

    debugger.handleStdoutLine(
      'program says hi@@BORLAND_WATCH {"watches":[{"expr":"p.t","value":"4"}]}',
    );
    await Future<void>.delayed(Duration.zero);

    expect(lines, ['program says hi']);
    expect(debugger.watchResults.single.value, '4');
  });

  test('stopping clears the values but keeps the refusals', () async {
    final debugger = CDebugger();
    addTearDown(debugger.dispose);
    debugger.setWatchExpressions(['p.t', 'i = 3']);
    debugger.handleStdoutLine(
      '@@BORLAND_WATCH {"watches":[{"expr":"p.t","value":"4","raw":"4"}]}',
    );

    await debugger.stopDebugging();

    expect(debugger.watchResults[0].value, isEmpty);
    expect(debugger.watchResults[0].raw, isNull);
    expect(debugger.watchResults[1].error, isNotNull);
  });
}
