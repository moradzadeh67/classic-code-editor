import 'package:classic_code_editor/services/theme_service.dart';
import 'package:classic_code_editor/ui/console/console_panel.dart';
import 'package:classic_code_editor/ui/explorer/file_explorer_panel.dart';
import 'package:classic_code_editor/ui/fx/panel_fx.dart';
import 'package:classic_code_editor/ui/player/player_panel.dart';
import 'package:classic_code_editor/ui/player/player_view.dart';
import 'package:classic_code_editor/ui/player/visualizer_box.dart';
import 'package:classic_code_editor/ui/retro/base_converter_dialog.dart';
import 'package:classic_code_editor/ui/shell/ide_shell.dart';
import 'package:classic_code_editor/ui/shell/panel_layout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Panels change at once; a picture of them animates above.
void main() {
  testWidgets('open, close and quick clicks', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = ThemeService.instance.currentTheme;
    PanelFx.enabled = true;
    addTearDown(() {
      PanelFx.enabled = false;
      ThemeService.instance.switchTheme(theme);
    });
    await tester.runAsync(() async {
      await tester.pumpWidget(const MaterialApp(home: IDEShell()));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    // After the shell started: it loads a theme of its own.
    ThemeService.instance.switchTheme(ThemeType.turboPascal);
    await tester.pump();

    final console = find.byType(ConsolePanel);
    final consoleState = tester.state(console);

    Future<void> settle() async {
      for (var i = 0; i < 34; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(PanelFx.running, isEmpty);
    }

    Future<void> tap(Key key) async {
      await tester.tap(find.byKey(key));
      await tester.pump();
    }

    await tap(kBottomCollapseKey);
    expect(console, findsNothing);
    expect(PanelFx.running, {FxSlot.console: false});
    await settle();

    await tap(kBottomExpandKey);
    expect(PanelFx.running, {FxSlot.console: true});
    await settle();
    expect(tester.state(console), same(consoleState));

    // Live Values beside an open Console: only its own pane animates, and the
    // Console is not built anew.
    final live = tester
        .widget<PanelLayout>(find.byType(PanelLayout))
        .liveValues!;
    for (final open in [true, false]) {
      live.toggle();
      await tester.pump();
      expect(PanelFx.running, {FxSlot.liveDocked: open});
      expect(tester.state(console), same(consoleState));
      await settle();
    }

    // A second click in the middle of an animation replaces it.
    await tap(kExplorerCollapseKey);
    await tester.pump(const Duration(milliseconds: 100));
    await tap(kExplorerExpandKey);
    expect(PanelFx.running, {FxSlot.explorer: true});
    await tester.pump(const Duration(milliseconds: 100));
    await tap(kExplorerCollapseKey);
    expect(PanelFx.running, {FxSlot.explorer: false});
    expect(find.byType(FileExplorerPanel), findsNothing);
    await settle();

    // The player uses its own animation in every theme.
    final player = PlayerViewController.instance;
    for (final open in [true, false]) {
      player.togglePanel();
      await tester.pump();
      expect(PanelFx.running, {FxSlot.playerPanel: open});
      expect(find.byType(PlayerPanel), open ? findsOneWidget : findsNothing);
      await settle();
      player.toggleVisualizer();
      await tester.pump();
      expect(PanelFx.running, {FxSlot.visualizer: open});
      expect(find.byType(VisualizerBox), open ? findsOneWidget : findsNothing);
      await settle();
    }

    // The Base Converter springs out of its gauge and pours back into it.
    await tap(const ValueKey<String>('base-converter-gauge'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SnapshotWidget), findsWidgets);
    await settle();
    expect(find.byType(BaseConverterDialog), findsOneWidget);
    await tap(const ValueKey<String>('base-converter-close'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(BaseConverterDialog), findsOneWidget);
    await settle();
    await tester.pump();
    expect(find.byType(BaseConverterDialog), findsNothing);
    expect(tester.takeException(), isNull);

    // Every theme animates, and its pictures paint cleanly all the way, with
    // the explorer, the Console and Live Values docked and floating.
    await tap(kExplorerExpandKey);
    await settle();
    for (final type in ThemeType.values) {
      ThemeService.instance.switchTheme(type);
      await tester.pump();
      for (final (slot, toggle) in [
        (FxSlot.explorer, () => tap(kExplorerCollapseKey)),
        (FxSlot.explorer, () => tap(kExplorerExpandKey)),
        (FxSlot.liveDocked, () async => live.toggle()),
        (FxSlot.liveDocked, () async => live.toggle()),
        (FxSlot.console, () => tap(kBottomCollapseKey)),
        (FxSlot.liveFloating, () async => live.toggle()),
        (FxSlot.liveFloating, () async => live.toggle()),
        (FxSlot.console, () => tap(kBottomExpandKey)),
      ]) {
        await toggle();
        await tester.pump();
        expect(PanelFx.running.keys, [slot], reason: '$type $slot');
        await settle();
        expect(tester.takeException(), isNull, reason: '$type $slot');
      }
    }

    await tester.runAsync(() async {
      await tester.pumpWidget(const SizedBox.shrink());
    });
    await tester.pump();
  });
}
