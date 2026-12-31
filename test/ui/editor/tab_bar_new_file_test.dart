import 'package:classic_code_editor/models/language_config.dart';
import 'package:classic_code_editor/services/file_service.dart';
import 'package:classic_code_editor/services/unsaved_buffer_workspace.dart';
import 'package:classic_code_editor/ui/editor/tab_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(body: SizedBox(width: 700, height: 120, child: child)),
  );
}

void main() {
  late FileService fileService;

  setUp(() {
    fileService = FileService();
    // The strip (and its "+") only exists once there is a tab to sit beside.
    fileService.openFilePath('/tmp/main.dart', 'void main() {}');
  });

  tearDown(() => fileService.dispose());

  testWidgets('the "+" button adds an active Untitled tab, twice distinct', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(TabBarWidget(fileService: fileService)));

    await tester.tap(find.byKey(kNewTabButtonKey));
    await tester.pump();

    expect(fileService.openTabs, hasLength(2));
    expect(fileService.activeTabIndex, 1);
    expect(fileService.activeTab!.fileName, 'Untitled');
    expect(fileService.activeTab!.content, isEmpty);

    await tester.tap(find.byKey(kNewTabButtonKey));
    await tester.pump();

    expect(fileService.openTabs, hasLength(3));
    expect(fileService.activeTabIndex, 2);
    final names = fileService.openTabs.map((tab) => tab.fileName).toList();
    expect(names, ['main.dart', 'Untitled', 'Untitled 2']);

    expect(tester.takeException(), isNull);
  });

  test('two untitled tabs get two distinct virtual LSP documents', () async {
    fileService.createNewFile();
    fileService.createNewFile();
    final workspace = UnsavedBufferWorkspace();
    addTearDown(workspace.dispose);

    final config = LanguageConfig.fromPathOrContent(null, '');
    final first = await workspace.pathFor(
      config,
      bufferName: fileService.openTabs[1].fileName,
    );
    final second = await workspace.pathFor(
      config,
      bufferName: fileService.openTabs[2].fileName,
    );

    expect(first, endsWith('/untitled${config.extension}'));
    expect(second, endsWith('/untitled-2${config.extension}'));
    expect(first, isNot(second));
  });

  test('closing a tab drops its language selection', () {
    fileService.switchTab(0);
    fileService.setActiveLanguage('Python');
    expect(fileService.activeLanguageOverride, 'Python');

    fileService.createNewFile();
    expect(fileService.activeLanguageOverride, 'Auto');

    fileService.switchTab(0);
    expect(fileService.activeLanguageOverride, 'Python');

    fileService.closeTab(0);
    expect(fileService.activeTab!.languageOverride, 'Auto');
  });

  testWidgets('the "+" stays inside the strip when the tabs overflow', (
    tester,
  ) async {
    for (var i = 0; i < 12; i++) {
      fileService.openFilePath('/tmp/file$i.dart', 'void main() {}');
    }
    await tester.pumpWidget(_wrap(TabBarWidget(fileService: fileService)));

    final plus = find.byKey(kNewTabButtonKey);
    expect(plus, findsOneWidget);
    // Still inside the strip's right edge, even with many tabs.
    final strip = tester.getRect(find.byType(TabBarWidget));
    final button = tester.getRect(plus);
    expect(button.right, lessThanOrEqualTo(strip.right));
    expect(button.height, lessThan(kEditorTabHeight));
    expect(tester.takeException(), isNull);
  });

  Rect tabRect(WidgetTester tester, int index) =>
      tester.getRect(find.byKey(editorTabKey(index)));

  /// The "×" of the tab at [index].
  Finder closeButton(int index) => find.descendant(
    of: find.byKey(editorTabKey(index)),
    matching: find.text('×'),
  );

  void open(String name) =>
      fileService.openFilePath('/tmp/$name', 'void main() {}');

  testWidgets('tabs share one width whatever their names are', (tester) async {
    open('a.c');
    open('a_very_long_file_name_that_cannot_possibly_fit.dart');
    await tester.pumpWidget(_wrap(TabBarWidget(fileService: fileService)));

    for (var i = 0; i < 3; i++) {
      expect(tabRect(tester, i).width, tabRect(tester, 0).width);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the "+" follows the last tab', (tester) async {
    await tester.pumpWidget(_wrap(TabBarWidget(fileService: fileService)));

    final gap =
        tester.getRect(find.byKey(kNewTabButtonKey)).left -
        tabRect(tester, 0).right;
    expect(gap, lessThan(16));
  });

  testWidgets('many tabs scroll to the active one', (tester) async {
    for (var i = 0; i < 12; i++) {
      open('file$i.dart');
    }
    await tester.pumpWidget(_wrap(TabBarWidget(fileService: fileService)));
    await tester.pumpAndSettle();

    final strip = tester.getRect(find.byType(TabBarWidget));
    final last = tabRect(tester, 12);
    expect(last.left, greaterThanOrEqualTo(strip.left));
    expect(
      last.right,
      lessThanOrEqualTo(tester.getRect(find.byKey(kNewTabButtonKey)).left),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the next "×" arrives where the closed one was', (tester) async {
    for (var i = 0; i < 4; i++) {
      open('file$i.dart');
    }
    await tester.pumpWidget(_wrap(TabBarWidget(fileService: fileService)));
    final cross = tester.getCenter(closeButton(1));

    await tester.tapAt(cross);
    await tester.pump();
    expect(tester.getCenter(closeButton(1)), cross);
  });

  testWidgets('the "+" sits at the foot of the last tab', (tester) async {
    await tester.pumpWidget(_wrap(TabBarWidget(fileService: fileService)));

    final plus = tester.getRect(find.byKey(kNewTabButtonKey));
    expect(plus.bottom, tabRect(tester, 0).bottom);
  });
}
