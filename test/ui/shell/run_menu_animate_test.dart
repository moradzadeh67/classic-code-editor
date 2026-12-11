import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/base_debugger.dart';
import 'package:classic_code_editor/services/debug_animator.dart';
import 'package:classic_code_editor/services/theme_service.dart';
import 'package:classic_code_editor/ui/shell/retro_menu_bar.dart';
import 'package:classic_code_editor/ui/shell/retro_menu_item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A debugger already paused on a line, so Animate needs no new session.
class _PausedDebugger extends BaseDebugger {
  _PausedDebugger({this.animatable = true}) {
    state = DebugState.paused;
    currentPausedLine = 1;
  }

  final bool animatable;

  @override
  bool get supportsAnimation => animatable;

  @override
  Future<void> startDebugging(String filePath, {String? content}) async {}

  @override
  Future<void> stepInto() async {}

  @override
  Future<void> stepOver() async {}

  @override
  Future<void> stepOut() async {}

  @override
  Future<void> continueExecution() async {}

  @override
  Future<void> stopDebugging() async {}
}

void main() {
  setUp(() => ThemeService.instance.switchTheme(ThemeType.vc6));

  Future<DebugAnimator> pumpBar(
    WidgetTester tester, {
    bool animatable = true,
  }) async {
    final animator = DebugAnimator();
    final debugger = _PausedDebugger(animatable: animatable);
    addTearDown(animator.dispose);
    addTearDown(debugger.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [RetroMenuBar(debugger: debugger, animator: animator)],
          ),
        ),
      ),
    );
    return animator;
  }

  Future<void> openRun(WidgetTester tester) async {
    await tester.tap(
      find
          .descendant(of: find.byType(RetroMenuBar), matching: find.text('Run'))
          .first,
    );
    await tester.pumpAndSettle();
  }

  RetroMenuItem<String> row(WidgetTester tester, String label) =>
      tester.widget<RetroMenuItem<String>>(
        find.byWidgetPredicate(
          (w) => w is RetroMenuItem<String> && w.label == label,
        ),
      );

  List<String> checkedSpeeds(WidgetTester tester) => tester
      .widgetList<RetroMenuItem<String>>(find.byType(RetroMenuItem<String>))
      .where((r) => r.checked == true && r.label.startsWith('Speed: '))
      .map((r) => r.label)
      .toList();

  testWidgets('Run > Animate starts, and the label then reads Pause', (
    tester,
  ) async {
    final animator = await pumpBar(tester);
    await openRun(tester);
    expect(checkedSpeeds(tester), <String>['Speed: Normal']);

    await tester.tap(find.text('Animate'));
    await tester.pumpAndSettle();
    expect(animator.isAnimating, isTrue);

    await openRun(tester);
    expect(find.text('Pause Animation'), findsOneWidget);
    await tester.tap(find.text('Pause Animation'));
    await tester.pumpAndSettle();
    expect(animator.isAnimating, isFalse);
  });

  testWidgets('a speed row sets the speed and moves the check mark', (
    tester,
  ) async {
    final animator = await pumpBar(tester);
    await openRun(tester);
    await tester.tap(find.text('Speed: Slow'));
    await tester.pumpAndSettle();
    expect(animator.speed, AnimationSpeed.slow);

    await openRun(tester);
    expect(checkedSpeeds(tester), <String>['Speed: Slow']);
  });

  testWidgets('Animate is disabled for assembly', (tester) async {
    await pumpBar(tester, animatable: false);
    await openRun(tester);
    expect(row(tester, 'Animate').enabled, isFalse);
  });
}
