import 'package:classic_code_editor/ui/console/console_panel.dart';
import 'package:classic_code_editor/ui/debugger/live_values_panel.dart';
import 'package:classic_code_editor/ui/shell/ide_shell.dart';
import 'package:classic_code_editor/ui/shell/panel_layout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Live Values never opens a collapsed Console: it floats instead.
void main() {
  testWidgets('floats while the Console is closed', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(const MaterialApp(home: IDEShell()));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    final console = find.byType(ConsolePanel);
    final pane = find.byType(LiveValuesPanel);
    final floating = find.byKey(const ValueKey('live-values-floating'));

    Future<void> tap(Key key) async {
      await tester.tap(find.byKey(key));
      await tester.pump();
    }

    const button = ValueKey('toolbar-liveValues');
    await tap(kBottomCollapseKey);
    await tap(button);
    expect(console, findsNothing);
    expect(floating, findsOneWidget);
    expect(pane, findsOneWidget);
    await tester.pump();
    expect(console, findsNothing);

    await tap(button);
    expect(pane, findsNothing);
    expect(console, findsNothing);

    // Opening the Console docks the pane in the same frame: a window left
    // for one frame would be photographed by the panel animations.
    await tap(button);
    await tap(kBottomExpandKey);
    expect(console, findsOneWidget);
    expect(floating, findsNothing);
    expect(pane, findsOneWidget);

    // Hiding the Console takes a docked pane with it, as before.
    await tap(kBottomCollapseKey);
    expect(console, findsNothing);
    expect(pane, findsNothing);
    expect(tester.takeException(), isNull);

    await tester.runAsync(() async {
      await tester.pumpWidget(const SizedBox.shrink());
    });
    await tester.pump();
  });
}
