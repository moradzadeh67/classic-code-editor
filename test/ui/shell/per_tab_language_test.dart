import 'package:classic_code_editor/models/language_config.dart';
import 'package:classic_code_editor/services/analyzer_service.dart';
import 'package:classic_code_editor/services/dart_runner_service.dart';
import 'package:classic_code_editor/services/file_explorer_service.dart';
import 'package:classic_code_editor/services/file_service.dart';
import 'package:classic_code_editor/services/lsp_service.dart';
import 'package:classic_code_editor/services/terminal_service.dart';
import 'package:classic_code_editor/ui/retro/language_logo.dart';
import 'package:classic_code_editor/ui/console/console_panel.dart';
import 'package:classic_code_editor/ui/memory/memory_panel.dart';
import 'package:classic_code_editor/ui/shell/panel_layout.dart';
import 'package:classic_code_editor/utils/multi_language_highlighter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records the language the toolbar's Run path would use, without spawning a
/// compiler.
class _RecordingRunner extends DartRunnerService {
  String? seenPath;
  String? seenLanguage;

  @override
  Future<void> runCode(
    String? filePath,
    String content, {
    String? preferredLanguage,
    bool memoryCheck = false,
  }) async {
    seenPath = filePath;
    seenLanguage = preferredLanguage;
  }
}

String _dropdownValue(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(kLanguageDropdownLabelKey)).data!;

Future<void> _chooseLanguage(WidgetTester tester, String language) async {
  await tester.tap(find.byKey(kLanguageDropdownKey));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.text(language).last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  late FileService fileService;
  late _RecordingRunner runner;
  late LspService lspService;
  late CodeController controller;

  setUp(() {
    fileService = FileService();
    runner = _RecordingRunner();
    lspService = LspService();
    controller = CodeController();
  });

  tearDown(() {
    runner.dispose();
    lspService.dispose();
    fileService.dispose();
  });

  Future<void> pumpPanel(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1000,
            height: 700,
            child: PanelLayout(
              showFileExplorer: false,
              showConsole: true,
              dartRunnerService: runner,
              analyzerService: AnalyzerService(),
              lspService: lspService,
              fileService: fileService,
              explorerService: FileExplorerService(),
              terminalService: TerminalService(),
              activeFilePath: fileService.currentFilePath,
              onOpenFile: (_) {},
              onOpenFolder: () {},
              codeEditorController: controller,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('the selection belongs to the tab: B stays Auto and runs C', (
    tester,
  ) async {
    fileService.openFilePath('/tmp/a.py', 'print("a")');
    fileService.switchTab(0);
    fileService.setActiveLanguage('Python');
    // B is Auto on a .c file; opening it makes it active.
    fileService.openFilePath('/tmp/b.c', 'int main() { return 0; }');

    await pumpPanel(tester);
    expect(_dropdownValue(tester), 'Auto');

    await runner.runActiveFile(fileService);
    expect(runner.seenPath, '/tmp/b.c');
    expect(runner.seenLanguage, 'Auto');
    final effective = LanguageConfig.resolve(
      runner.seenPath,
      fileService.activeTab!.content,
      preferredLanguage: runner.seenLanguage ?? 'Auto',
    );
    expect(effective.language.displayName, 'C');

    // Back to A: its own selection is restored, not B's.
    fileService.switchTab(0);
    await tester.pump();
    expect(_dropdownValue(tester), 'Python');
    await runner.runActiveFile(fileService);
    expect(runner.seenLanguage, 'Python');
  });

  testWidgets('selecting Dart on a .s tab recolors and relabels immediately', (
    tester,
  ) async {
    fileService.openFilePath('/tmp/main.s', '.globl _main\n_main:\n  ret\n');
    await pumpPanel(tester);

    expect(
      controller.language,
      equals(MultiLanguageHighlighter.getModeForLanguage('armasm')),
    );
    expect(
      tester.widget<LanguageLogo>(find.byType(LanguageLogo)).language,
      'asm',
    );
    // The tab was opened before the panel existed, so the editor adopts its
    // text on the first FileService notification — the dropdown change below.
    // The "before" state is therefore the tab's own text, and the caret it
    // settles on, not the empty buffer the controller starts with.
    final before = fileService.fileContent;

    await _chooseLanguage(tester, 'Dart');

    expect(
      controller.language,
      equals(MultiLanguageHighlighter.getModeForLanguage('dart')),
    );
    expect(
      tester.widget<LanguageLogo>(find.byType(LanguageLogo)).language,
      'dart',
    );
    // The tab's text is what the editor shows, and its caret is real.
    expect(controller.text, before);
    final caret = controller.selection;
    expect(caret.isValid, isTrue);

    // Auto goes back to the extension's assembly grammar.
    await _chooseLanguage(tester, 'Auto');
    expect(
      controller.language,
      equals(MultiLanguageHighlighter.getModeForLanguage('armasm')),
    );
    expect(
      tester.widget<LanguageLogo>(find.byType(LanguageLogo)).language,
      'asm',
    );
    // Text and caret survived the second re-highlight.
    expect(controller.text, before);
    expect(controller.selection, caret);
  });

  testWidgets(
    'Memory tab exists only on C/C++ tabs and falls back to Console',
    (tester) async {
      fileService.openFilePath('/tmp/chip.c', 'int main(void) { return 0; }');
      await pumpPanel(tester);
      expect(find.text('Memory'), findsOneWidget);

      // The tab strip scrolls, so the new tab may start past the pane's edge.
      await tester.ensureVisible(find.text('Memory'));
      await tester.pump();
      await tester.tap(find.text('Memory'));
      await tester.pump();
      expect(find.byType(MemoryPanel), findsOneWidget);

      // A Dart tab: the tab disappears and the Console is shown instead.
      fileService.openFilePath('/tmp/app.dart', 'void main() {}');
      await tester.pump();
      expect(find.text('Memory'), findsNothing);
      expect(find.byType(MemoryPanel), findsNothing);
      expect(find.byType(ConsolePanel), findsOneWidget);

      // Back to the C tab: Memory is offered again, not selected.
      fileService.switchTab(0);
      await tester.pump();
      expect(find.text('Memory'), findsOneWidget);
      expect(find.byType(MemoryPanel), findsNothing);
    },
  );
}
