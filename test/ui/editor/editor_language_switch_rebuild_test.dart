import 'package:classic_code_editor/models/language_config.dart';
import 'package:classic_code_editor/models/lsp_models.dart';
import 'package:classic_code_editor/services/base_debugger.dart';
import 'package:classic_code_editor/services/debugger_factory.dart';
import 'package:classic_code_editor/services/file_service.dart';
import 'package:classic_code_editor/services/lsp_service.dart';
import 'package:classic_code_editor/ui/editor/code_editor_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A language server that never connects, keeping the widget tests offline.
class _OfflineLspService extends LspService {
  @override
  bool get isConnected => false;

  @override
  Future<List<CompletionItem>> requestCompletion(
    String filePath,
    int line,
    int column, {
    String? triggerCharacter,
    int? triggerKind,
  }) async => const <CompletionItem>[];

  @override
  Future<HoverInfo?> requestHover(
    String filePath,
    int line,
    int column,
  ) async => null;
}

/// Stands in for `IDEShell` / `PanelLayout`: an ancestor of the editor that
/// rebuilds on the caret callback and on every debugger notification, the way
/// the status bar (Ln/Col) and the panel layout do.
class _Host extends StatefulWidget {
  const _Host({
    required this.fileService,
    required this.lspService,
    required this.debugger,
  });

  final FileService fileService;
  final LspService lspService;
  final BaseDebugger debugger;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  int caretLine = 1;

  @override
  void initState() {
    super.initState();
    widget.debugger.addListener(_onDebugger);
  }

  @override
  void didUpdateWidget(covariant _Host oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.debugger != widget.debugger) {
      oldWidget.debugger.removeListener(_onDebugger);
      widget.debugger.addListener(_onDebugger);
    }
  }

  @override
  void dispose() {
    widget.debugger.removeListener(_onDebugger);
    super.dispose();
  }

  void _onDebugger() => setState(() {});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text('Ln $caretLine'),
      Expanded(
        child: CodeEditorPanel(
          fileService: widget.fileService,
          lspService: widget.lspService,
          debugger: widget.debugger,
          onCaretChanged: (line, _) {
            if (line != caretLine) setState(() => caretLine = line);
          },
        ),
      ),
    ],
  );
}

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(body: SizedBox(width: 900, height: 700, child: child)),
);

void main() {
  // Switching tabs across languages hands the panel a new LspService (one warm
  // server per language) and a FileService with other text. The panel used to
  // apply that text inside didUpdateWidget, i.e. in the middle of a build, and
  // its listeners (caret -> status bar, debugger -> panel layout) called
  // setState on ancestors that were being built.
  for (final (label, newText) in <(String, String)>[
    ('non-empty file', 'x = 1\ny = 2\nprint(x + y)\n'),
    ('empty file', ''),
  ]) {
    testWidgets('switching language to a $label never setStates mid-build', (
      tester,
    ) async {
      final dartFile = FileService();
      addTearDown(dartFile.dispose);
      dartFile.openFilePath(
        '/tmp/switch_a.dart',
        'void main() {\n  print(1);\n}\n',
      );
      final pyFile = FileService();
      addTearDown(pyFile.dispose);
      pyFile.openFilePath('/tmp/switch_b.py', newText);

      final dartLsp = _OfflineLspService();
      addTearDown(dartLsp.dispose);
      final pyLsp = _OfflineLspService();
      addTearDown(pyLsp.dispose);

      final factory = DebuggerFactory();
      final dartDebugger = factory.forLanguage(
        LanguageConfig.fromExtension('/tmp/switch_a.dart'),
      );
      final pyDebugger = factory.forLanguage(
        LanguageConfig.fromExtension('/tmp/switch_b.py'),
      );
      // A breakpoint on the target file, so an empty buffer has one to clear.
      pyDebugger.setBreakpoint('/tmp/switch_b.py', 1);

      await tester.pumpWidget(
        _wrap(
          _Host(
            fileService: dartFile,
            lspService: dartLsp,
            debugger: dartDebugger,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _wrap(
          _Host(fileService: pyFile, lspService: pyLsp, debugger: pyDebugger),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // The switch still lands: the new text is shown.
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.controller.text, newText);
      // The deferred work still happens, one frame later: an empty buffer
      // drops its breakpoints, a non-empty one keeps line 1.
      expect(pyDebugger.breakpoints.isEmpty, newText.isEmpty);
    });
  }
}
