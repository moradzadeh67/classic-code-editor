import 'package:classic_code_editor/models/lsp_models.dart';
import 'package:classic_code_editor/services/file_service.dart';
import 'package:classic_code_editor/services/lsp_service.dart';
import 'package:classic_code_editor/ui/editor/bracket_code_controller.dart';
import 'package:classic_code_editor/ui/editor/code_editor_panel.dart';
import 'package:classic_code_editor/utils/text_search.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _QuietLspService extends LspService {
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
}

const _code = 'int count = 0;\nint Count = count + 1;\n// count (a.b)\n';

void main() {
  test('matches are literal and can ignore case', () {
    expect(findMatches(_code, 'count'), hasLength(4));
    expect(findMatches(_code, 'count', caseSensitive: true), hasLength(3));
    expect(findMatches(_code, '(a.b)'), hasLength(1));
    expect(findMatches('axb', 'a.b'), isEmpty);
    expect(findMatches('aaaa', 'aa'), [0, 2]);
    expect(findMatches('abc', ''), isEmpty);
    expect(replaceAllMatches('a a', 'a', r'$1'), r'$1 $1');
  });

  Future<(BracketCodeController, CodeEditorPanelState, FileService)> pump(
    WidgetTester tester,
  ) async {
    final files = FileService();
    files.openFilePath('/tmp/find_replace.cpp', _code);
    final controller = BracketCodeController();
    final key = GlobalKey<CodeEditorPanelState>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CodeEditorPanel(
            key: key,
            controller: controller,
            fileService: files,
            lspService: _QuietLspService(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (controller, key.currentState!, files);
  }

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    List<LogicalKeyboardKey> with_ = const [],
  }) async {
    for (final modifier in with_) {
      await tester.sendKeyDownEvent(modifier);
    }
    await tester.sendKeyEvent(key);
    for (final modifier in with_) {
      await tester.sendKeyUpEvent(modifier);
    }
    await tester.pumpAndSettle();
  }

  final findField = find.byKey(const ValueKey('find-field'));
  final replaceField = find.byKey(const ValueKey('replace-field'));

  testWidgets('Cmd+F finds as you type and walks the matches', (tester) async {
    final (controller, _, _) = await pump(tester);

    await press(
      tester,
      LogicalKeyboardKey.keyF,
      with_: [LogicalKeyboardKey.metaLeft],
    );
    expect(findField, findsOneWidget);
    expect(replaceField, findsNothing);

    await tester.enterText(findField, 'count');
    await tester.pumpAndSettle();
    expect(find.text('1 / 4'), findsOneWidget);
    expect(controller.selection.start, 4);

    await press(tester, LogicalKeyboardKey.enter);
    expect(find.text('2 / 4'), findsOneWidget);
    await press(
      tester,
      LogicalKeyboardKey.enter,
      with_: [LogicalKeyboardKey.shiftLeft],
    );
    await press(
      tester,
      LogicalKeyboardKey.enter,
      with_: [LogicalKeyboardKey.shiftLeft],
    );
    expect(find.text('4 / 4'), findsOneWidget, reason: 'wraps backwards');

    await tester.tap(find.text('Aa'));
    await tester.pumpAndSettle();
    expect(find.text('3 / 3'), findsOneWidget);

    await press(tester, LogicalKeyboardKey.escape);
    expect(findField, findsNothing);
    expect(controller.searchMatches, isEmpty);
    expect(controller.text, _code);
  });

  testWidgets('Replace changes one match, Replace All the rest', (
    tester,
  ) async {
    final (controller, editor, files) = await pump(tester);

    editor.openFind(replace: true);
    await tester.pumpAndSettle();
    await tester.enterText(findField, 'count');
    await tester.enterText(replaceField, 'total');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Replace').last);
    await tester.pumpAndSettle();
    expect(controller.text, _code.replaceFirst('count', 'total'));
    expect(files.fileContent, controller.text);
    expect(find.text('1 / 3'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    final before = controller.text;
    await tester.tap(find.text('Replace All'));
    await tester.pumpAndSettle();
    expect(
      controller.text,
      'int total = 0;\nint total = total + 1;\n// total (a.b)\n',
    );
    expect(files.fileContent, controller.text);
    expect(find.text('No results'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    editor.runEditCommand(EditorCommand.undo);
    await tester.pumpAndSettle();
    expect(controller.text, before, reason: 'one Undo brings all back');
  });
}
