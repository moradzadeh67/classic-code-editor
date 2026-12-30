import 'package:classic_code_editor/models/chip_profile.dart';
import 'package:classic_code_editor/services/chip_memory_service.dart';
import 'package:classic_code_editor/services/editor_settings_service.dart';
import 'package:classic_code_editor/services/file_service.dart';
import 'package:classic_code_editor/services/memory_controller.dart';
import 'package:classic_code_editor/ui/memory/memory_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Builds the panel in a 200 x 120 box, the smallest size it must fit.
Widget _wrap(MemoryPanel panel) => MaterialApp(
  home: Scaffold(body: SizedBox(width: 200, height: 120, child: panel)),
);

/// A successful measurement with the given section sizes.
ChipMeasurement _ok(
  ChipProfile chip, {
  required int text,
  required int data,
  required int bss,
}) => ChipMeasurement(
  chip: chip,
  sizes: SectionSizes(text: text, data: data, bss: bss),
);

/// Taps Measure, then lets the real file check finish (it is real I/O, which
/// the fake clock of `testWidgets` cannot complete on its own).
Future<void> _tapMeasure(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('memory-measure')));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await tester.pump();
}

void main() {
  late FileService files;
  late MemoryController controller;
  late ChipMeasurement Function() nextResult;

  setUp(() async {
    EditorSettingsService.instance.setChipId(ChipProfile.atmega328p.id);
    files = FileService();
    files.openFilePath('/tmp/classic_memory_test/blink.c', 'int main(void) {}');
    nextResult = () => _ok(ChipProfile.atmega328p, text: 1, data: 1, bss: 1);
    controller = MemoryController(
      settings: EditorSettingsService.instance,
      measure: ({
        required chip,
        required source,
        required languageExt,
        sourcePath,
      }) async => nextResult(),
    );
  });

  testWidgets('shows a hint, then bars with percent and level words', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(MemoryPanel(controller: controller, fileService: files)),
    );
    expect(find.textContaining('Press Measure'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);

    // Flash 31000 / 32768 (94.6 %, error); RAM 1600 / 2048 (78.1 %, warning).
    nextResult = () =>
        _ok(ChipProfile.atmega328p, text: 30000, data: 1000, bss: 100);
    await _tapMeasure(tester);

    expect(
      find.text('31000 / 32768 bytes   94.6 %   NEARLY FULL'),
      findsOneWidget,
    );
    expect(find.text('1100 / 2048 bytes   53.7 %   OK'), findsOneWidget);
    expect(find.textContaining('OUTDATED'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'marks the result outdated after an edit and after a file switch',
    (tester) async {
      await tester.pumpWidget(
        _wrap(MemoryPanel(controller: controller, fileService: files)),
      );
      await _tapMeasure(tester);
      expect(find.textContaining('OUTDATED'), findsNothing);

      // Editing the buffer keeps the old numbers, marked as outdated.
      files.updateContent('int main(void) { return 1; }');
      await tester.pump();
      expect(find.textContaining('OUTDATED: the code changed'), findsOneWidget);
      expect(find.textContaining('%'), findsWidgets);

      // Another file names the file the result belongs to.
      files.openFilePath('/tmp/classic_memory_test/other.c', 'int x;');
      await tester.pump();
      expect(find.text('OUTDATED: measured on blink.c.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a failed measurement shows the error and no old bars', (
    tester,
  ) async {
    nextResult = () => _ok(ChipProfile.atmega328p, text: 1, data: 1, bss: 1);
    await tester.pumpWidget(
      _wrap(MemoryPanel(controller: controller, fileService: files)),
    );
    await _tapMeasure(tester);
    expect(find.textContaining('%'), findsWidgets);

    // The next run fails: the bars go, and only the error remains.
    final failing = MemoryController(
      settings: EditorSettingsService.instance,
      measure:
          ({
            required chip,
            required source,
            required languageExt,
            sourcePath,
          }) async =>
              ChipMeasurement(chip: chip, errorText: 'blink.c:1: error: boom'),
    );
    await tester.pumpWidget(
      _wrap(MemoryPanel(controller: failing, fileService: files)),
    );
    await _tapMeasure(tester);
    expect(find.textContaining('error: boom'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
