import 'package:classic_code_editor/services/editor_settings_service.dart';
import 'package:classic_code_editor/services/theme_service.dart';
import 'package:classic_code_editor/ui/retro/retro_button.dart';
import 'package:classic_code_editor/ui/shell/retro_menu_bar.dart';
import 'package:classic_code_editor/ui/shell/retro_menu_item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// View > "Font Size...": one prompt with one-click preset buttons and a field
/// for any whole size. The size is shared by every editor font.
void main() {
  group('validateFontSizeInput', () {
    test('accepts every whole size in range, spaces ignored', () {
      for (var s = 8; s <= 32; s++) {
        expect(validateFontSizeInput('$s'), isNull, reason: '$s');
      }
      expect(validateFontSizeInput(' 16 '), isNull);
    });

    test('rejects out-of-range, fractional and non-numeric input', () {
      for (final bad in ['7', '33', '0', '-12', '16.5', '', 'abc', '1 6']) {
        expect(validateFontSizeInput(bad), isNotNull, reason: '"$bad"');
      }
    });

    test('presets are whole, ascending, in range and include the default', () {
      expect(
        kFontSizePresets,
        contains(EditorSettingsService.defaultFontSize.toInt()),
      );
      expect(kFontSizePresets, contains(16));
      for (var i = 0; i < kFontSizePresets.length; i++) {
        final s = kFontSizePresets[i];
        expect(s, inInclusiveRange(8, 32));
        if (i > 0) expect(s, greaterThan(kFontSizePresets[i - 1]));
      }
    });
  });

  group('View > Font Size...', () {
    setUp(() {
      EditorSettingsService.instance.setFontFamily(EditorFontFamily.menlo);
      EditorSettingsService.instance.setFontSize(
        EditorSettingsService.defaultFontSize,
      );
    });

    tearDown(() {
      EditorSettingsService.instance.setFontFamily(EditorFontFamily.menlo);
      EditorSettingsService.instance.setFontSize(
        EditorSettingsService.defaultFontSize,
      );
    });

    Widget wrap() => MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            RetroMenuBar(key: ValueKey(ThemeService.instance.currentTheme)),
          ],
        ),
      ),
    );

    Future<void> openView(WidgetTester tester) async {
      await tester.tap(
        find
            .descendant(
              of: find.byType(RetroMenuBar),
              matching: find.text('View'),
            )
            .first,
      );
      await tester.pumpAndSettle();
    }

    Future<void> openPrompt(WidgetTester tester) async {
      await tester.pumpWidget(wrap());
      await openView(tester);
      final size = EditorSettingsService.instance.fontSize.toInt();
      await tester.tap(find.text('Font Size... ($size)'));
      await tester.pumpAndSettle();
      expect(find.text('Font Size'), findsOneWidget);
    }

    Finder field() => find.byKey(const ValueKey<String>('retro-input-field'));
    Finder pick(int size) =>
        find.byKey(ValueKey<String>('retro-input-pick-$size'));

    testWidgets('adds exactly one row to the View menu, with the live size', (
      tester,
    ) async {
      await tester.pumpWidget(wrap());
      await openView(tester);
      expect(find.text('Font Size... (13)'), findsOneWidget);
      // The presets live in the prompt, not as menu rows.
      expect(
        tester
            .widgetList<RetroMenuItem<String>>(
              find.byType(RetroMenuItem<String>),
            )
            .where((row) => row.label.startsWith('Size: ')),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows every preset and marks the current size', (
      tester,
    ) async {
      EditorSettingsService.instance.setFontSize(16);
      await openPrompt(tester);

      for (final size in kFontSizePresets) {
        expect(pick(size), findsOneWidget, reason: '$size');
        expect(
          tester.widget<RetroButton>(pick(size)).isPressed,
          size == 16,
          reason: 'only the live size is drawn pressed ($size)',
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('one click on a preset sets the size for every font', (
      tester,
    ) async {
      for (final family in EditorFontFamily.values) {
        EditorSettingsService.instance.setFontFamily(family);
        EditorSettingsService.instance.setFontSize(13);
        await openPrompt(tester);
        await tester.tap(pick(16));
        await tester.pumpAndSettle();

        expect(EditorSettingsService.instance.fontSize, 16, reason: family.id);
        // Picking a size never changes the chosen font.
        expect(EditorSettingsService.instance.fontFamily, family);
        expect(find.text('Font Size'), findsNothing, reason: 'closes at once');
      }
    });

    testWidgets('the field applies any whole size in range', (tester) async {
      await openPrompt(tester);
      await tester.enterText(field(), '17');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(EditorSettingsService.instance.fontSize, 17);
      expect(find.text('Font Size'), findsNothing);

      // The menu row follows the new size.
      await openView(tester);
      expect(find.text('Font Size... (17)'), findsOneWidget);
    });

    testWidgets('an invalid size keeps the prompt open and changes nothing', (
      tester,
    ) async {
      await openPrompt(tester);
      await tester.enterText(field(), '40');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.text('The size must be from 8 to 32.'), findsOneWidget);
      expect(EditorSettingsService.instance.fontSize, 13);

      await tester.enterText(field(), 'abc');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a whole number from 8 to 32.'), findsOneWidget);
      expect(EditorSettingsService.instance.fontSize, 13);
    });

    testWidgets('Cancel leaves the size unchanged', (tester) async {
      await openPrompt(tester);
      await tester.enterText(field(), '20');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(EditorSettingsService.instance.fontSize, 13);
      expect(find.text('Font Size'), findsNothing);
    });

    testWidgets('+ and - apply one point at once, Cancel restores', (
      tester,
    ) async {
      await openPrompt(tester);
      Finder button(String name) =>
          find.byKey(ValueKey<String>('retro-input-$name'));

      await tester.tap(button('plus'));
      await tester.tap(button('plus'));
      await tester.pump();
      expect(EditorSettingsService.instance.fontSize, 15);

      await tester.tap(button('minus'));
      await tester.pump();
      expect(EditorSettingsService.instance.fontSize, 14);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(EditorSettingsService.instance.fontSize, 13);
    });

    testWidgets('Default goes back to 13 and + stops at the maximum', (
      tester,
    ) async {
      EditorSettingsService.instance.setFontSize(32);
      await openPrompt(tester);

      await tester.tap(find.byKey(const ValueKey<String>('retro-input-plus')));
      await tester.pump();
      expect(EditorSettingsService.instance.fontSize, 32);

      await tester.tap(
        find.byKey(const ValueKey<String>('retro-input-default')),
      );
      await tester.pump();
      expect(EditorSettingsService.instance.fontSize, 13);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(EditorSettingsService.instance.fontSize, 13);
    });
  });
}
