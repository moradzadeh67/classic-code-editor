import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/base_debugger.dart';
import 'package:classic_code_editor/services/c_debugger.dart';
import 'package:classic_code_editor/services/debugger_snapshot.dart';
import 'package:classic_code_editor/ui/debugger/live_values_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _StubDebugger extends BaseDebugger {
  void pause({List<Variable> vars = const [], ReturnValue? returned}) {
    state = DebugState.paused;
    variables
      ..clear()
      ..addAll(vars);
    if (returned != null) lastReturn = returned;
    notifyListeners();
  }

  @override
  Future<void> startDebugging(String filePath, {String? content}) async {}
  @override
  Future<void> stopDebugging() async {}
  @override
  Future<void> stepOver() async {}
  @override
  Future<void> stepInto() async {}
  @override
  Future<void> stepOut() async {}
  @override
  Future<void> continueExecution() async {}
}

Widget _wrap(BaseDebugger debugger) => MaterialApp(
  home: Scaffold(
    body: SizedBox(
      width: 300,
      height: 300,
      child: LiveValuesPanel(debugger: debugger),
    ),
  ),
);

void main() {
  testWidgets(
    'shows variables and the returned value, and follows the debugger',
    (tester) async {
      final debugger = _StubDebugger();
      addTearDown(debugger.dispose);
      await tester.pumpWidget(_wrap(debugger));
      expect(find.text('No values yet.'), findsOneWidget);

      debugger.pause(
        vars: [
          Variable(name: 'p', value: '{x = 1, y = 2}', type: 'Point'),
          Variable(name: 'arr', value: '{10, 20, 30}', type: 'int[3]'),
        ],
        returned: const ReturnValue(function: 'add', value: '21'),
      );
      await tester.pump();
      expect(find.text('p = {x = 1, y = 2}'), findsOneWidget);
      expect(find.text('arr = {10, 20, 30}'), findsOneWidget);
      expect(find.text('add() → 21'), findsOneWidget);

      debugger.pause(
        vars: [Variable(name: 'r', value: '21', type: 'int')],
      );
      await tester.pump();
      expect(find.text('r = 21'), findsOneWidget);
      expect(find.text('p = {x = 1, y = 2}'), findsNothing);
      expect(find.text('add() → 21'), findsOneWidget, reason: 'sticky');
    },
  );

  testWidgets('keeps the last values after the session ends; × closes it', (
    tester,
  ) async {
    final debugger = _StubDebugger();
    addTearDown(debugger.dispose);
    var closed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            height: 300,
            child: LiveValuesPanel(debugger: debugger, onClose: () => closed++),
          ),
        ),
      ),
    );

    debugger.pause(
      vars: [Variable(name: 'r', value: '21', type: 'int')],
      returned: const ReturnValue(function: 'add', value: '21'),
    );
    await tester.pump();

    // The program ends: the debugger empties its own lists.
    debugger
      ..state = DebugState.inactive
      ..variables.clear()
      ..lastReturn = null
      ..notifyListeners();
    await tester.pump();
    expect(find.text('r = 21'), findsOneWidget, reason: 'stays after the end');
    expect(find.text('add() → 21'), findsOneWidget);

    // A new session starts: the old values are gone.
    debugger
      ..state = DebugState.running
      ..notifyListeners();
    await tester.pump();
    expect(find.text('r = 21'), findsNothing);

    expect(closed, 0);
    await tester.tap(find.byKey(const ValueKey('live-values-close')));
    expect(closed, 1);
  });

  test('snapshots carry the returned value', () {
    final snapshot = DebugSnapshot.tryParse(
      '{"file":"m.c","line":9,"reason":"8","vars":[],"stack":[],'
      '"returned":{"function":"add","value":"21"}}',
    );
    expect(snapshot!.returned.toString(), 'add() → 21');
    expect(DebugSnapshot.tryParse('{"file":"m.c","line":9}')!.returned, isNull);
  });

  group('an animated C session reads like Run', () {
    Future<List<String>> feed(bool animated, List<String> lines) async {
      final debugger = CDebugger()..animatedSession = animated;
      addTearDown(debugger.dispose);
      final out = <String>[];
      debugger.output.listen(out.add);
      for (final line in lines) {
        debugger.handleStdoutLine(line);
      }
      await Future<void>.delayed(Duration.zero);
      return out;
    }

    const chatter = <String>[
      "Current executable set to '/tmp/x' (arm64).",
      'Stop hook #1 added.',
      'Breakpoint 1: where = x`main + 32 at main.c:13:18, address = 0x1',
      "Process 7 launched: '/tmp/x' (arm64)",
      '-> 13  \t    struct Point p = {1, 2};',
      'dyld`start:',
      '->  0x1852c8d7c <+6652>: mov    x19, x0',
      'Process 7 resuming',
      'Process 7 exited with status = 0 (0x00000000) ',
      'error: Process must be launched.',
    ];

    test('lldb chatter is hidden, program output is kept', () async {
      // The exit line also makes the debugger report the exit code, which
      // reads exactly like Run's.
      final withOutput = [...chatter]..insertAll(5, <String>['21', '[1, 2]']);
      expect(await feed(true, withOutput), <String>[
        '21',
        '[1, 2]',
        '\n[Process exited with code: 0]',
      ]);
    });

    test('a normal Debug session still shows everything', () async {
      final out = await feed(false, chatter);
      expect(out, containsAll(chatter));
      expect(out, contains('[C program exited with code 0]'));
    });
  });
}
