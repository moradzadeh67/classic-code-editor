import 'package:classic_code_editor/services/theme_service.dart';
import 'package:classic_code_editor/ui/retro/theme_frame.dart';
import 'package:classic_code_editor/ui/retro/retro_about_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) {
  return MaterialApp(home: Scaffold(body: child));
}

void main() {
  testWidgets('renders RetroAboutDialog with developer and app info', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) {
            return ElevatedButton(
              onPressed: () => showRetroAboutDialog(context),
              child: const Text('Open About'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Open About'));
    await tester.pumpAndSettle();

    // Verify Title and Developer Name
    expect(find.text('About Classic Code Editor'), findsOneWidget);
    expect(find.text('Reza Moradzadeh (moradzadeh67)'), findsOneWidget);
    expect(find.text('Lead Flutter & Systems Engineer'), findsOneWidget);

    // Switch to Shortcuts tab
    await tester.tap(find.text('Shortcuts'));
    await tester.pumpAndSettle();
    expect(find.text('⌨️ Keyboard Shortcuts'), findsOneWidget);
    expect(find.text('Run Active Code File'), findsOneWidget);
    expect(
      find.text('Editor Font Size (Increase / Decrease / Reset)'),
      findsOneWidget,
    );

    // Switch to System tab
    await tester.tap(find.text('System Info'));
    await tester.pumpAndSettle();
    expect(find.text('🛠️ Tech Stack & System Specs'), findsOneWidget);

    // Close Dialog
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('About Classic Code Editor'), findsNothing);
  });

  testWidgets('on paper the text sits in the middle of every raised face', (
    tester,
  ) async {
    ThemeService.instance.switchTheme(ThemeType.sketchbook);
    addTearDown(() => ThemeService.instance.switchTheme(ThemeType.vc6));
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showRetroAboutDialog(context),
            child: const Text('Open About'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open About'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shortcuts'));
    await tester.pump();

    final boxes = find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.decoration is BrutalistDecoration &&
          (widget.decoration! as BrutalistDecoration).shape ==
              BrutalistShape.raised,
    );
    // The close button, three tabs, the first shortcuts and OK.
    expect(boxes.evaluate().length, greaterThan(5));
    for (final element in boxes.evaluate()) {
      final box = find.byWidget(element.widget);
      final decoration =
          (element.widget as Container).decoration! as BrutalistDecoration;
      final face = decoration.faceOf(tester.getRect(box));
      final text = tester.getRect(
        find.descendant(of: box, matching: find.byType(Text)).first,
      );
      expect(text.center.dy, moreOrLessEquals(face.center.dy, epsilon: 0.6));
    }
    final close = find.text('×');
    final closeFace = tester.getRect(
      find.ancestor(of: close, matching: find.byType(Container)).first,
    );
    // The face sits half a shadow up and to the left of the box's middle.
    final half = ThemeService.instance.colors.frame.shadowOffset / 2;
    expect(
      tester.getCenter(close).dx,
      moreOrLessEquals(closeFace.center.dx - half, epsilon: 0.1),
    );
  });
}
