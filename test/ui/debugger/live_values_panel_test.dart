import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/base_debugger.dart';
import 'package:classic_code_editor/services/c_debugger.dart';
import 'package:classic_code_editor/services/debugger_snapshot.dart';
import 'package:classic_code_editor/services/theme_service.dart';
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

  void resume() {
    state = DebugState.running;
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
      expect(find.text('p  {x = 1, y = 2}  Point'), findsOneWidget);
      expect(find.text('arr  {10, 20, 30}  int[3]'), findsOneWidget);
      expect(find.text('add() → 21'), findsOneWidget);

      debugger.pause(
        vars: [Variable(name: 'r', value: '21', type: 'int')],
      );
      await tester.pump();
      expect(find.text('r  21  int'), findsOneWidget);
      expect(find.text('p  {x = 1, y = 2}  Point'), findsNothing);
      expect(find.text('add() → 21'), findsOneWidget, reason: 'sticky');
    },
  );

  testWidgets('marks a changed value until the next stop', (tester) async {
    final debugger = _StubDebugger();
    addTearDown(debugger.dispose);
    await tester.pumpWidget(_wrap(debugger));

    TextSpan valueSpan(String name, String value) {
      final rich = tester.widget<RichText>(
        find.descendant(
          of: find.byKey(ValueKey<String>('live-$name')),
          matching: find.byType(RichText),
        ),
      );
      TextSpan? findSpan(InlineSpan span) {
        if (span is! TextSpan) return null;
        if (span.text == value) return span;
        for (final child in span.children ?? const <InlineSpan>[]) {
          final match = findSpan(child);
          if (match != null) return match;
        }
        return null;
      }

      return findSpan(rich.text)!;
    }

    void expectWeight(String name, String value, {required bool changed}) {
      final style = valueSpan(name, value).style!;
      expect(
        style.fontWeight,
        changed ? FontWeight.bold : FontWeight.normal,
        reason: '$name=$value weight',
      );
      expect(
        style.color,
        changed
            ? ThemeService.liveValuesChangedText
            : ThemeService.liveValuesText,
        reason: '$name=$value color',
      );
    }

    // The first stop of a session marks nothing.
    debugger.pause(
      vars: [
        Variable(name: 'count', value: '2', type: 'int'),
        Variable(name: 'other', value: '9', type: 'int'),
      ],
    );
    await tester.pump();
    expectWeight('count', '2', changed: false);
    expectWeight('other', '9', changed: false);

    // Next stop: count changed, entered is new in scope, other is unchanged.
    debugger.resume();
    debugger.pause(
      vars: [
        Variable(name: 'count', value: '3', type: 'int'),
        Variable(name: 'other', value: '9', type: 'int'),
        Variable(name: 'entered', value: '1', type: 'int'),
      ],
    );
    await tester.pump();
    expectWeight('count', '3', changed: true);
    expectWeight('other', '9', changed: false);
    expectWeight('entered', '1', changed: false);
    expect(find.text('count  3  int'), findsOneWidget);

    // Another notification while already paused keeps the marks.
    debugger.pause(
      vars: [
        Variable(name: 'count', value: '3', type: 'int'),
        Variable(name: 'other', value: '9', type: 'int'),
        Variable(name: 'entered', value: '1', type: 'int'),
      ],
    );
    await tester.pump();
    expectWeight('count', '3', changed: true);
    expectWeight('entered', '1', changed: false);

    // The next stop replaces the marks.
    debugger.resume();
    debugger.pause(
      vars: [
        Variable(name: 'count', value: '3', type: 'int'),
        Variable(name: 'other', value: '10', type: 'int'),
      ],
    );
    await tester.pump();
    expectWeight('count', '3', changed: false);
    expectWeight('other', '10', changed: true);
  });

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
    expect(
      find.text('r  21  int'),
      findsOneWidget,
      reason: 'stays after the end',
    );
    expect(find.text('add() → 21'), findsOneWidget);

    // A new session starts: the old values are gone.
    debugger
      ..state = DebugState.running
      ..notifyListeners();
    await tester.pump();
    expect(find.text('r  21  int'), findsNothing);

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

  test('snapshots carry optional raw, size and signed', () {
    final snapshot = DebugSnapshot.tryParse(
      '{"file":"m.c","line":9,"vars":['
      '{"name":"x","value":"-1","type":"int","raw":"-1",'
      '"size":4,"signed":true},'
      '{"name":"p","value":"0x1","type":"int *","raw":"1",'
      '"size":8,"signed":false},'
      '{"name":"old","value":"1","type":"int"}],"stack":[]}',
    );
    expect(snapshot, isNotNull);
    final vars = snapshot!.variables;
    expect(vars[0].raw, '-1');
    expect(vars[0].size, 4);
    expect(vars[0].signed, isTrue);
    expect(vars[1].raw, '1');
    expect(vars[1].size, 8);
    expect(vars[1].signed, isFalse);
    expect(vars[2].raw, isNull);
    expect(vars[2].size, isNull);
    expect(vars[2].signed, isNull);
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
