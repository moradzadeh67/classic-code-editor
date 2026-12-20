import 'package:classic_code_editor/services/analyzer_service.dart';
import 'package:classic_code_editor/services/dart_runner_service.dart';
import 'package:classic_code_editor/services/editor_settings_service.dart';
import 'package:classic_code_editor/services/file_explorer_service.dart';
import 'package:classic_code_editor/services/file_service.dart';
import 'package:classic_code_editor/services/lsp_service.dart';
import 'package:classic_code_editor/services/terminal_service.dart';
import 'package:classic_code_editor/services/tux_status_service.dart';
import 'package:classic_code_editor/ui/shell/panel_layout.dart';
import 'package:classic_code_editor/ui/tux/tux_status_monitor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The Tux strip shows under the bottom tabs only when View > Tux Status
/// Monitor is on *and* the active tab is in a covered language.
void main() {
  late DartRunnerService runner;
  late LspService lspService;
  late FileService fileService;

  setUp(() {
    runner = DartRunnerService();
    lspService = LspService();
    fileService = FileService();
    TuxStatusService.instance.enabled = true;
    EditorSettingsService.instance.setShowTuxMonitor(true);
  });

  tearDown(() {
    TuxStatusService.instance.enabled = true;
    EditorSettingsService.instance.setShowTuxMonitor(true);
    runner.dispose();
    lspService.dispose();
    fileService.dispose();
  });

  Future<void> pumpPanel(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1200,
            height: 700,
            child: PanelLayout(
              showFileExplorer: false,
              showConsole: true,
              showDiagnostics: true,
              dartRunnerService: runner,
              analyzerService: AnalyzerService(),
              lspService: lspService,
              fileService: fileService,
              explorerService: FileExplorerService(),
              terminalService: TerminalService(),
              activeFilePath: fileService.currentFilePath,
              onOpenFile: (_) {},
              onOpenFolder: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('shown for a covered language', (tester) async {
    await pumpPanel(tester);
    expect(find.byType(TuxStatusMonitor), findsOneWidget);
  });

  testWidgets('hidden for Python / ARM64 (not enabled), back after', (
    tester,
  ) async {
    await pumpPanel(tester);
    TuxStatusService.instance.enabled = false;
    await tester.pump();
    expect(find.byType(TuxStatusMonitor), findsNothing);

    TuxStatusService.instance.enabled = true;
    await tester.pump();
    expect(find.byType(TuxStatusMonitor), findsOneWidget);
  });

  testWidgets('hidden when View > Tux Status Monitor is off', (tester) async {
    await pumpPanel(tester);
    EditorSettingsService.instance.setShowTuxMonitor(false);
    await tester.pump();
    expect(find.byType(TuxStatusMonitor), findsNothing);
  });
}
