import 'dart:io';

import 'package:classic_code_editor/services/file_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opt-in end-to-end test of format on save with the real formatters.
///
/// Run it with launchd's minimal PATH, the one an app started from Finder, the
/// Dock or an IDE gets, to prove the formatters are found the way the runner
/// finds its tools (`ToolPathResolver`), not through the app's own PATH:
///
///     env PATH=/usr/bin:/bin:/usr/sbin:/sbin BORLAND_REAL_FORMAT_TEST=1 \
///       <flutter-sdk>/bin/flutter test test/integration/format_on_save_test.dart
void main() {
  final enabled = Platform.environment['BORLAND_REAL_FORMAT_TEST'] == '1';
  final skip = enabled
      ? false
      : 'set BORLAND_REAL_FORMAT_TEST=1 to run this test';

  late Directory tempDir;
  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('borland_format_it_');
  });
  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Future<(String saved, List<String> warnings)> save(
    String name,
    String source,
  ) async {
    final path = '${tempDir.path}${Platform.pathSeparator}$name';
    await File(path).writeAsString(source);
    final service = FileService();
    final warnings = <String>[];
    service.onFormatWarning = warnings.add;
    service.restoreFile(path, source);
    final ok = await service.saveFile(service.fileContent);
    expect(ok, isTrue);
    // What the editor reloads from is the tab content; the disk must match.
    expect(await File(path).readAsString(), service.fileContent);
    return (service.fileContent, warnings);
  }

  test('Dart is formatted with dart format', () async {
    final (saved, warnings) = await save(
      'main.dart',
      'void main(){\nprint("hi");\nif(true){print(1);}\n}\n',
    );
    expect(warnings, isEmpty);
    expect(
      saved,
      'void main() {\n  print("hi");\n  if (true) {\n    print(1);\n  }\n}\n',
    );
  }, skip: skip);

  test('C is formatted with clang-format', () async {
    final (saved, warnings) = await save(
      'main.c',
      'int main(void){\nint a;\nif(a<0){\nreturn 1;}\n}\n',
    );
    expect(warnings, isEmpty);
    expect(
      saved,
      'int main(void) {\n  int a;\n  if (a < 0) {\n    return 1;\n  }\n}\n',
    );
  }, skip: skip);

  test('broken C and Dart are indented by braces', () async {
    for (final name in ['main.c', 'main.dart']) {
      final (saved, warnings) = await save(
        name,
        'void main() {\nint x = f((1, 2;\n}\n',
      );
      expect(saved, 'void main() {\n  int x = f((1, 2;\n}\n');
      expect(warnings.single, contains('indented by braces only'));
    }
  }, skip: skip);
}
