import 'package:classic_code_editor/ui/console/console_panel.dart';
import 'package:classic_code_editor/ui/explorer/file_explorer_panel.dart';
import 'package:classic_code_editor/ui/shell/ide_shell.dart';
import 'package:classic_code_editor/ui/shell/panel_layout.dart';
import 'package:classic_code_editor/ui/shell/vertical_splitter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The explorer and the Console collapse by their buttons and by Cmd+B / Cmd+J.
void main() {
  testWidgets('collapse, expand and keyboard shortcuts', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // The shell warms up services that need the real clock.
    await tester.runAsync(() async {
      await tester.pumpWidget(const MaterialApp(home: IDEShell()));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    final console = find.byType(ConsolePanel);
    final explorer = find.byType(FileExplorerPanel);
    final consoleState = tester.state(console);

    Future<void> tap(Key key) async {
      await tester.tap(find.byKey(key));
      await tester.pump();
      await tester.pump();
    }

    Future<void> command(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
      await tester.pump();
    }

    // The header still fits its buttons at the explorer's narrowest width.
    await tester.drag(find.byType(VerticalSplitter), const Offset(-600, 0));
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tap(kBottomCollapseKey);
    expect(console, findsNothing);
    await tap(kBottomExpandKey);
    // The same state object: the output was not thrown away.
    expect(tester.state(console), same(consoleState));

    // Each collapsed panel has a second expand button; the Console's left one
    // sits under the editor, not under the explorer.
    await tap(kBottomCollapseKey);
    expect(
      tester.getTopLeft(find.byKey(kBottomExpandLeftKey)).dx,
      greaterThanOrEqualTo(tester.getTopRight(explorer).dx),
    );
    await tap(kBottomExpandLeftKey);
    expect(console, findsOneWidget);
    await tap(kExplorerCollapseKey);
    await tap(kExplorerExpandFootKey);
    expect(explorer, findsOneWidget);

    await tap(kExplorerCollapseKey);
    expect(explorer, findsNothing);
    await tap(kExplorerExpandKey);
    expect(explorer, findsOneWidget);

    await command(LogicalKeyboardKey.keyB);
    expect(explorer, findsNothing);
    await command(LogicalKeyboardKey.keyB);
    expect(explorer, findsOneWidget);
    await command(LogicalKeyboardKey.keyJ);
    expect(console, findsNothing);
    await command(LogicalKeyboardKey.keyJ);
    expect(console, findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.runAsync(() async {
      await tester.pumpWidget(const SizedBox.shrink());
    });
    await tester.pump();
  });
}
