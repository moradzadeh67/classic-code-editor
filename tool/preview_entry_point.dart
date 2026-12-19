// Renders the `main(...)` entry-point color for every syntax scheme, in a C
// and a Dart sample, through the editor's own highlighter, saves the
// picture as a PNG and quits.
//
//     flutter run -d macos -t tool/preview_entry_point.dart
//
// The real app is needed: `flutter_tester` has no system fonts (Menlo).
// ignore_for_file: implementation_imports, avoid_print

import 'dart:io';
import 'dart:ui' as ui;

import 'package:classic_code_editor/models/syntax_scheme.dart';
import 'package:classic_code_editor/services/theme_service.dart';
import 'package:classic_code_editor/utils/multi_language_highlighter.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';
import 'package:flutter_code_editor/src/code_field/span_builder.dart';
import 'package:material_ui/material_ui.dart';

/// Where the picture is written.
const String outputPath = '/tmp/cce_entry_point_preview.png';

const String cSample =
    '#include <stdio.h>\n'
    '\n'
    'int add(int a, int b) {\n'
    '  return a + b;\n'
    '}\n'
    '\n'
    'int main(void) {\n'
    '  int sum = add(2, 3);\n'
    '  printf("%d\\n", sum);\n'
    '  return 0;\n'
    '}\n';

const String dartSample =
    'int add(int a, int b) => a + b;\n'
    '\n'
    'void main(List<String> args) {\n'
    '  final sum = add(2, 3);\n'
    '  print(sum);\n'
    '}\n';

void main() {
  registerHighlightLanguages();
  runApp(const _PreviewApp());
}

class _PreviewApp extends StatefulWidget {
  const _PreviewApp();

  @override
  State<_PreviewApp> createState() => _PreviewAppState();
}

class _PreviewAppState extends State<_PreviewApp> {
  final GlobalKey _boundary = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _capture());
  }

  Future<void> _capture() async {
    // Let fonts settle for a couple of frames before reading the pixels.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final boundary =
        _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(outputPath).writeAsBytes(bytes!.buffer.asUint8List());
    print('PREVIEW_WRITTEN $outputPath');
    exit(0);
  }

  TextSpan _code(SyntaxScheme scheme, String source, String file) {
    final controller = MultiLanguageHighlighter.createController(
      text: source,
      filePath: file,
    );
    final styles = MultiLanguageHighlighter.getThemeStyles(scheme);
    return SpanBuilder(
      code: controller.code,
      theme: CodeThemeData(styles: styles),
      rootStyle: const TextStyle(
        fontFamily: 'Menlo',
        fontSize: 15,
        height: 1.45,
        color: Color(0xFF000000),
      ),
    ).build();
  }

  Widget _cell(String title, SyntaxScheme scheme, String source, String file) {
    return Container(
      width: 330,
      margin: const EdgeInsets.all(6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: kEditorBackgroundColor,
        border: Border.all(color: const Color(0xFF808080), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Arial',
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Color(0xFF000000),
            ),
          ),
          const SizedBox(height: 8),
          RichText(text: _code(scheme, source, file)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFFC0C0C0),
        body: SingleChildScrollView(
          child: RepaintBoundary(
            key: _boundary,
            child: Container(
              color: const Color(0xFFC0C0C0),
              padding: const EdgeInsets.all(6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // One row per scheme: the C sample next to the Dart one.
                  for (final scheme in SyntaxScheme.values)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final (label, source, file) in [
                          ('C', cSample, 'main.c'),
                          ('Dart', dartSample, 'main.dart'),
                        ])
                          _cell(
                            '${scheme.label} - $label',
                            scheme,
                            source,
                            file,
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
