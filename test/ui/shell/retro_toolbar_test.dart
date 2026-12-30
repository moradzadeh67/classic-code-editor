import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/base_debugger.dart';
import 'package:classic_code_editor/services/debug_animator.dart';
import 'package:classic_code_editor/services/theme_service.dart';
import 'package:classic_code_editor/ui/retro/theme_frame.dart';
import 'package:classic_code_editor/ui/shell/retro_toolbar.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// A debugger already paused on a line, so Animate needs no new session.
class _PausedDebugger extends BaseDebugger {
  _PausedDebugger({this.animatable = true}) {
    state = DebugState.paused;
    currentPausedLine = 1;
  }

  final bool animatable;
  int stepIntoCalls = 0;

  @override
  bool get supportsAnimation => animatable;

  @override
  Future<void> startDebugging(String filePath, {String? content}) async {}

  @override
  Future<void> stepInto() async => stepIntoCalls++;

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
  late List<String> pressed;

  Future<void> pumpToolbar(WidgetTester tester) async {
    pressed = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 900,
            child: RetroToolbar(
              onUndo: () => pressed.add('undo'),
              onRedo: () => pressed.add('redo'),
              onCut: () => pressed.add('cut'),
              onCopy: () => pressed.add('copy'),
              onPaste: () => pressed.add('paste'),
            ),
          ),
        ),
      ),
    );
  }

  BoxDecoration decorationOf(WidgetTester tester, String name) {
    final container = tester.widget<Container>(
      find.descendant(
        of: find.byKey(ValueKey<String>('toolbar-$name')),
        matching: find.byType(Container),
      ),
    );
    return container.decoration! as BoxDecoration;
  }

  testWidgets('edit buttons call their callbacks', (tester) async {
    await pumpToolbar(tester);
    for (final name in <String>['cut', 'copy', 'paste', 'undo', 'redo']) {
      await tester.tap(find.byKey(ValueKey<String>('toolbar-$name')));
      await tester.pump();
    }
    expect(pressed, <String>['cut', 'copy', 'paste', 'undo', 'redo']);
  });

  testWidgets('buttons are raised at rest and sunken while pressed', (
    tester,
  ) async {
    await pumpToolbar(tester);
    final colors = ThemeService.instance.colors;

    final rest = decorationOf(tester, 'save').border! as Border;
    expect(rest.top.color, colors.borderLight);
    expect(rest.bottom.color, colors.borderDark);

    final press = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('toolbar-save'))),
    );
    // A tap reports "down" only after the press timeout.
    await tester.pump(kPressTimeout);
    await tester.pumpAndSettle(); // the press takes kRetroPressDown to land
    final down = decorationOf(tester, 'save').border! as Border;
    expect(down.top.color, colors.borderDark);
    expect(down.bottom.color, colors.borderLight);

    await press.up();
    await tester.pumpAndSettle();
    final up = decorationOf(tester, 'save').border! as Border;
    expect(up.top.color, colors.borderLight);
  });

  testWidgets('on paper a pressed button sinks into its shadow', (
    tester,
  ) async {
    ThemeService.instance.switchTheme(ThemeType.sketchbook);
    addTearDown(() => ThemeService.instance.switchTheme(ThemeType.vc6));
    await pumpToolbar(tester);

    final button = find.byKey(const ValueKey('toolbar-save'));
    BrutalistShape shape() {
      final container = tester.widget<Container>(
        find.descendant(of: button, matching: find.byType(Container)),
      );
      return (container.decoration! as BrutalistDecoration).shape;
    }

    final size = tester.getSize(button);
    expect(shape(), BrutalistShape.raised);
    final press = await tester.startGesture(tester.getCenter(button));
    await tester.pump(kPressTimeout);
    await tester.pumpAndSettle(); // the press takes kRetroPressDown to land
    expect(shape(), BrutalistShape.pressed);
    expect(tester.getSize(button), size);
    await press.up();
    await tester.pumpAndSettle();
    expect(shape(), BrutalistShape.raised);
  });

  testWidgets('buttons sit 4px below the top and 1px above the bottom', (
    tester,
  ) async {
    await pumpToolbar(tester);
    final bar = tester.getRect(find.byType(RetroToolbar));
    for (final name in <String>['open', 'save', 'cut', 'undo', 'redo', 'run']) {
      final button = tester.getRect(
        find.byKey(ValueKey<String>('toolbar-$name')),
      );
      expect(button.top - bar.top, 4, reason: name);
      expect(bar.bottom - button.bottom, 1, reason: name);
      // And the icon is in the middle of its button.
      final icon = tester.getRect(
        find.descendant(
          of: find.byKey(ValueKey<String>('toolbar-$name')),
          matching: find.byType(CustomPaint),
        ),
      );
      expect(icon.center.dy, closeTo(button.center.dy, 0.5), reason: name);
    }
  });

  group('Animate', () {
    Future<DebugAnimator> pumpDebugToolbar(
      WidgetTester tester,
      BaseDebugger debugger,
    ) async {
      final animator = DebugAnimator();
      addTearDown(animator.dispose);
      addTearDown(debugger.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1400,
              child: RetroToolbar(debugger: debugger, animator: animator),
            ),
          ),
        ),
      );
      return animator;
    }

    testWidgets('the button toggles the animation and swaps its icon', (
      tester,
    ) async {
      final animator = await pumpDebugToolbar(tester, _PausedDebugger());
      expect(find.byKey(const ValueKey('toolbar-animate')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('toolbar-animate')));
      await tester.pump();
      expect(animator.isAnimating, isTrue);
      expect(find.byKey(const ValueKey('toolbar-animate')), findsNothing);
      expect(
        find.byKey(const ValueKey('toolbar-pauseAnimation')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('toolbar-pauseAnimation')));
      await tester.pump();
      expect(animator.isAnimating, isFalse);
      expect(find.byKey(const ValueKey('toolbar-animate')), findsOneWidget);
    });

    testWidgets('a manual Step Into takes over from the animation', (
      tester,
    ) async {
      final debugger = _PausedDebugger();
      final animator = await pumpDebugToolbar(tester, debugger);
      await tester.tap(find.byKey(const ValueKey('toolbar-animate')));
      await tester.pump();
      expect(animator.isAnimating, isTrue);

      await tester.tap(find.byKey(const ValueKey('toolbar-stepInto')));
      await tester.pump();
      expect(animator.isAnimating, isFalse);
      expect(debugger.stepIntoCalls, 1, reason: 'only the manual step');
    });

    testWidgets('there is no Animate button for assembly', (tester) async {
      await pumpDebugToolbar(tester, _PausedDebugger(animatable: false));
      expect(find.byKey(const ValueKey('toolbar-animate')), findsNothing);
      expect(find.byKey(const ValueKey('toolbar-stepInto')), findsOneWidget);
    });
  });
}
