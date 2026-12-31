import 'package:classic_code_editor/services/editor_settings_service.dart';
import 'package:classic_code_editor/services/shortcut_service.dart';
import 'package:classic_code_editor/ui/shell/ide_shell.dart';
import 'package:classic_code_editor/utils/shortcut_registry.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a key recorded in the window works from the editor', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1300, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(ShortcutService.instance.resetAll);
    addTearDown(EditorSettingsService.instance.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(const MaterialApp(home: IDEShell()));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();

    Future<void> press(LogicalKeyboardKey key, LogicalKeyboardKey with_) async {
      await tester.sendKeyDownEvent(with_);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(with_);
      await tester.pumpAndSettle();
    }

    final shortcuts = ShortcutService.instance;
    await tester.tap(find.text('Tools'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customize Shortcuts...'));
    await tester.pumpAndSettle();

    // Find takes Cmd+/, which belongs to Toggle Comment and to the editor
    // package's own comment action.
    await tester.tap(find.byKey(const ValueKey('change-find')));
    await tester.pumpAndSettle();
    await press(LogicalKeyboardKey.slash, LogicalKeyboardKey.metaLeft);
    expect(find.text('Cmd + / is used by Toggle Comment.'), findsOneWidget);
    await tester.tap(find.text('Move'));
    await tester.pumpAndSettle();
    expect(shortcuts.label(AppCommand.find), 'Cmd + /');
    expect(shortcuts.label(AppCommand.toggleComment), 'Ctrl + /');

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    final before = tester
        .widget<EditableText>(find.byType(EditableText).first)
        .controller
        .text;
    await tester.tap(find.byType(EditableText).first);
    await tester.pumpAndSettle();
    await press(LogicalKeyboardKey.slash, LogicalKeyboardKey.metaLeft);
    expect(find.byKey(const ValueKey('find-field')), findsOneWidget);
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText).first)
          .controller
          .text,
      before,
      reason: 'the old comment binding is gone',
    );

    await tester.runAsync(() async {
      await tester.pumpWidget(const SizedBox.shrink());
    });
    await tester.pump();
  });
}
