import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/base_debugger.dart';
import 'package:classic_code_editor/services/editor_settings_service.dart';
import 'package:classic_code_editor/services/theme_service.dart';
import 'package:classic_code_editor/services/watch_service.dart';
import 'package:classic_code_editor/ui/debugger/live_values_panel.dart'
    show formatIntegerRaw;
import 'package:classic_code_editor/ui/debugger/watch_panel.dart';
import 'package:classic_code_editor/utils/number_format.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _StubDebugger extends BaseDebugger {
  _StubDebugger({this.watchSupported = true});

  final bool watchSupported;

  @override
  bool get supportsWatch => watchSupported;

  void pause() {
    state = DebugState.paused;
    notifyListeners();
  }

  void resume() {
    state = DebugState.running;
    notifyListeners();
  }

  /// Gives the engine's answers for a stop, then pauses.
  void stopWith(List<WatchResult> results) {
    publishWatchResults(results);
    pause();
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

Widget _wrap(Widget child, {double width = 300, double height = 300}) =>
    MaterialApp(
      home: Scaffold(
        body: SizedBox(width: width, height: height, child: child),
      ),
    );

Future<void> _addExpression(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const ValueKey('watch-add')), text);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
}

/// Two quick taps, the way a double click reaches a row.
Future<void> _doubleTap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(finder);
  // Lets the double-tap window close, so no timer outlives the test.
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _editRow(WidgetTester tester, String current, String text) async {
  await _doubleTap(tester, find.text(current));
  await tester.pump();
  await tester.enterText(find.byKey(const ValueKey('watch-edit')), text);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
  await tester.pump();
}

void main() {
  setUp(() {
    ThemeService.instance.switchTheme(ThemeType.vc6);
    EditorSettingsService.instance.setLiveValuesBase(NumberBase.dec);
  });

  tearDown(() {
    EditorSettingsService.instance.setLiveValuesBase(NumberBase.dec);
  });

  testWidgets('adds an expression with Enter and clears the field', (
    tester,
  ) async {
    final debugger = _StubDebugger();
    final watch = WatchService()..attach(debugger);
    addTearDown(debugger.dispose);
    addTearDown(watch.dispose);
    await tester.pumpWidget(
      _wrap(WatchPanel(debugger: debugger, watch: watch)),
    );
    expect(find.textContaining('Type an expression above'), findsOneWidget);

    await _addExpression(tester, '  count  ');
    expect(watch.expressions, ['count']);
    expect(debugger.watchExpressions, ['count'], reason: 'pushed to engine');
    expect(find.text('count'), findsOneWidget);
    expect(find.textContaining('Type an expression above'), findsNothing);
    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('watch-add')),
    );
    expect(field.controller!.text, '');
  });

  testWidgets('shows values and types only at a paused stop, in the base set', (
    tester,
  ) async {
    final debugger = _StubDebugger();
    final watch = WatchService()..attach(debugger);
    addTearDown(debugger.dispose);
    addTearDown(watch.dispose);
    await tester.pumpWidget(
      _wrap(WatchPanel(debugger: debugger, watch: watch)),
    );
    await _addExpression(tester, 'count');

    debugger.stopWith([
      const WatchResult(
        expression: 'count',
        value: '3',
        type: 'int',
        raw: '3',
        size: 4,
        signed: true,
      ),
    ]);
    await tester.pump();
    expect(find.text('3'), findsOneWidget);
    expect(find.text('int'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('watch-base-hex')));
    await tester.pump();
    expect(
      find.text(
        formatIntegerRaw('3', bytes: 4, signed: true, base: NumberBase.hex)!,
      ),
      findsOneWidget,
    );

    debugger.resume();
    await tester.pump();
    expect(find.text('int'), findsNothing, reason: 'no values while running');
  });

  testWidgets(
    'edits on double click: Enter confirms, Escape cancels, empty removes',
    (tester) async {
      final debugger = _StubDebugger();
      final watch = WatchService()..attach(debugger);
      addTearDown(debugger.dispose);
      addTearDown(watch.dispose);
      await tester.pumpWidget(
        _wrap(WatchPanel(debugger: debugger, watch: watch)),
      );
      await _addExpression(tester, 'a');
      await _addExpression(tester, 'b');

      await _doubleTap(tester, find.text('a'));
      await tester.pump();
      await tester.enterText(find.byKey(const ValueKey('watch-edit')), 'zzz');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('watch-edit')), findsNothing);
      expect(watch.expressions, ['a', 'b'], reason: 'Escape cancels');

      await _editRow(tester, 'a', 'x + 1');
      expect(watch.expressions, ['x + 1', 'b']);
      expect(debugger.watchExpressions, ['x + 1', 'b']);

      await _editRow(tester, 'b', '');
      expect(watch.expressions, [
        'x + 1',
      ], reason: 'empty text removes the row');
      expect(find.text('b'), findsNothing);
    },
  );

  testWidgets('the delete button removes its own row', (tester) async {
    final debugger = _StubDebugger();
    final watch = WatchService()..attach(debugger);
    addTearDown(debugger.dispose);
    addTearDown(watch.dispose);
    await tester.pumpWidget(
      _wrap(WatchPanel(debugger: debugger, watch: watch)),
    );
    await _addExpression(tester, 'p');
    await _addExpression(tester, 'q');

    await tester.tap(find.byKey(const ValueKey('watch-delete-0')));
    await tester.pump();
    expect(watch.expressions, ['q']);
    expect(find.text('p'), findsNothing);
    expect(find.text('q'), findsOneWidget);
  });

  testWidgets(
    'an error row shows its message and leaves the other rows alone',
    (tester) async {
      final debugger = _StubDebugger();
      final watch = WatchService()..attach(debugger);
      addTearDown(debugger.dispose);
      addTearDown(watch.dispose);
      await tester.pumpWidget(
        _wrap(WatchPanel(debugger: debugger, watch: watch)),
      );
      await _addExpression(tester, 'count');
      await _addExpression(tester, 'bad');

      debugger.stopWith([
        const WatchResult(
          expression: 'count',
          value: '3',
          type: 'int',
          raw: '3',
          size: 4,
          signed: true,
        ),
        const WatchResult(expression: 'bad', error: 'no symbol "bad"'),
      ]);
      await tester.pump();
      expect(find.text('3'), findsOneWidget);
      expect(find.text('int'), findsOneWidget);
      expect(find.text('no symbol "bad"'), findsOneWidget);
    },
  );

  testWidgets('says Watch is not available when the debugger has no engine', (
    tester,
  ) async {
    final debugger = _StubDebugger(watchSupported: false);
    final watch = WatchService()..attach(debugger);
    addTearDown(debugger.dispose);
    addTearDown(watch.dispose);
    await tester.pumpWidget(
      _wrap(WatchPanel(debugger: debugger, watch: watch)),
    );
    expect(
      find.text('Watch is not available for this language (ARM64).'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('watch-add')), findsNothing);
  });

  testWidgets('long values and names clip in a narrow panel', (tester) async {
    final debugger = _StubDebugger();
    final watch = WatchService()..attach(debugger);
    addTearDown(debugger.dispose);
    addTearDown(watch.dispose);
    await tester.pumpWidget(
      _wrap(WatchPanel(debugger: debugger, watch: watch), width: 300),
    );
    final longName = 'a_very_long_expression_name_' * 4;
    await _addExpression(tester, longName);
    debugger.stopWith([
      WatchResult(expression: longName, value: 'x' * 300, type: 'char [300]'),
    ]);
    await tester.pump();
    // Any RenderFlex overflow is reported as a test failure by the framework.
    expect(tester.takeException(), isNull);
    expect(find.text('x' * 300), findsOneWidget);
  });
}
