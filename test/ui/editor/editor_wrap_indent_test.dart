import 'dart:io';

import 'package:classic_code_editor/services/editor_settings_service.dart';
import 'package:classic_code_editor/services/file_service.dart';
import 'package:classic_code_editor/services/lsp_service.dart';
import 'package:classic_code_editor/ui/editor/bracket_code_controller.dart';
import 'package:classic_code_editor/ui/editor/code_editor_panel.dart';
import 'package:classic_code_editor/utils/multi_language_highlighter.dart';
import 'package:classic_code_editor/utils/wrap_indent.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highlight/languages/cpp.dart';
import 'package:material_ui/material_ui.dart';

class _QuietLspService extends LspService {
  @override
  bool get isConnected => false;
}

/// A wrapped line continues under its own indentation, and nothing that works
/// with offsets notices the painted break.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final bytes = File('assets/fonts/FiraCode-Regular.ttf').readAsBytesSync();
    await (FontLoader(
      'FiraCode',
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  });

  setUp(() {
    EditorSettingsService.instance.setFontFamily(EditorFontFamily.firaCode);
  });

  tearDown(() {
    EditorSettingsService.instance.setFontFamily(EditorFontFamily.menlo);
  });

  const source =
      'void main() {\n'
      '  print(alphabet bravado charlie delta echoes foxtrot golfing hotels);\n'
      '}';

  Future<(BracketCodeController, RenderEditable)> pump(
    WidgetTester tester,
  ) async {
    final files = FileService()..openFilePath('/tmp/wrap.dart', source);
    final controller = BracketCodeController();
    addTearDown(files.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 500,
              child: CodeEditorPanel(
                fileService: files,
                lspService: _QuietLspService(),
                controller: controller,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final editable = tester
        .state<EditableTextState>(find.byType(EditableText))
        .renderEditable;
    return (controller, editable);
  }

  Rect caret(RenderEditable editable, int offset) =>
      editable.getLocalRectForCaret(TextPosition(offset: offset));

  /// Offset of the first character of the first continuation row.
  int firstContinuation(RenderEditable editable) {
    final lineStart = source.indexOf('  print');
    final top = caret(editable, lineStart).top;
    var offset = lineStart;
    while (caret(editable, offset).top == top) {
      offset++;
    }
    return offset;
  }

  testWidgets('a continuation row is indented under its line', (tester) async {
    final (controller, editable) = await pump(tester);
    final lineStart = source.indexOf('  print');
    final head = firstContinuation(editable);
    final advance =
        caret(editable, lineStart + 1).left - caret(editable, lineStart).left;

    // Two columns of the line's own indentation plus four, then one glyph.
    expect(
      caret(editable, head + 1).left - caret(editable, lineStart).left,
      closeTo(7 * advance, 1.5),
    );
    // The painted break changes no offset and no character of the buffer.
    expect(controller.text, source);
    expect(editable.plainText.length, source.length);

    final rowsOfLine =
        ((caret(editable, source.length).top - caret(editable, lineStart).top) /
                (caret(editable, lineStart).top - caret(editable, 0).top))
            .round();
    expect(rowsOfLine, greaterThan(2));
    // Line 3 sits below every row of the wrapped line, numbered in step.
    expect(
      tester.getTopLeft(find.text('3')).dy -
          tester.getTopLeft(find.text('2')).dy,
      closeTo(
        caret(editable, source.length).top - caret(editable, lineStart).top,
        0.5,
      ),
    );
  });

  testWidgets('a double click takes the whole continuation word', (
    tester,
  ) async {
    final (controller, editable) = await pump(tester);
    final head = firstContinuation(editable);
    final word = source.substring(head).split(' ').first;

    final point = editable.localToGlobal(caret(editable, head + 3).center);
    await tester.tapAt(point);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(point);
    await tester.pumpAndSettle();

    expect(controller.selection.textInside(controller.text), word);
  });

  testWidgets('⌥← and ⌥⌫ treat the continuation word as one', (tester) async {
    final (controller, editable) = await pump(tester);
    final head = firstContinuation(editable);
    final end = source.indexOf(' ', head);
    await tester.tapAt(editable.localToGlobal(caret(editable, end).center));
    await tester.pumpAndSettle();
    controller.selection = TextSelection.collapsed(offset: end);
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
    expect(controller.selection.baseOffset, head);

    controller.selection = TextSelection.collapsed(offset: end);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(controller.text, source.replaceRange(head, end, ''));
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('a click and Shift+→ one character in stay where they are', (
    tester,
  ) async {
    final (controller, editable) = await pump(tester);
    final head = firstContinuation(editable);

    await tester.tapAt(
      editable.localToGlobal(caret(editable, head + 1).center),
    );
    await tester.pumpAndSettle();
    expect(controller.selection, TextSelection.collapsed(offset: head + 1));

    controller.selection = TextSelection.collapsed(offset: head);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(controller.selection.start, head);
    expect(controller.selection.end, head + 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  group('computeWrapBreaks', () {
    const style = TextStyle(fontFamily: 'FiraCode', fontSize: 13);
    List<WrapBreak> breaks(String text) => computeWrapBreaks(
      text: text,
      maxWidth: 200,
      style: style,
      textScaler: TextScaler.noScaling,
    );

    test('short lines and unbreakable tokens are left alone', () {
      expect(breaks('int a = 1;\nreturn;'), isEmpty);
      expect(breaks('x' * 80), isEmpty);
      expect(breaks('    ${'x' * 80}'), isEmpty);
    });

    test('rows indent again after a word too long for an indented row', () {
      final text = 'ab ${'x' * 40} ${'word ' * 20}';
      final found = breaks(text);
      expect(found, isNotEmpty);
      expect(found.first.space, greaterThan(text.indexOf('x')));
    });

    test('a right-to-left word is never drawn on its own', () {
      final text = '// ${'متن ' * 40}';
      expect(breaks(text), isEmpty);
    });

    test('every break is a space followed by a word', () {
      final text = '  ${'word ' * 30}';
      final found = breaks(text);
      expect(found, isNotEmpty);
      for (final wrap in found) {
        expect(text[wrap.space], ' ');
        expect(text[wrap.space + 1], 'w');
      }
    });
  });

  // The C++ highlighter leaves an empty span where `function` ends, right on
  // its `{`. A break there used to be painted twice, adding an empty row.
  testWidgets('a lone brace on a continuation row adds no empty row', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    const code =
        'void count_vowels(const char *str) {\n'
        '    int n = 0;\n'
        '}\n';
    MultiLanguageHighlighter.patchSymbolModes();
    final controller = BracketCodeController(text: code, language: cpp);
    addTearDown(controller.dispose);

    var loneBrace = 0;
    for (var width = 200.0; width <= 700; width++) {
      controller.wrapWidth = width;
      final painted = controller
          .buildTextSpan(context: context, style: const TextStyle(fontSize: 14))
          .toPlainText();
      expect(painted.length, code.length, reason: 'width $width');
      if (painted.split('\n')[1] == '\uFFFC') loneBrace++;
    }
    expect(loneBrace, greaterThan(0), reason: 'the sweep must reach the break');
  });
}
