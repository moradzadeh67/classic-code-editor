import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/analyzer_service.dart';
import 'package:classic_code_editor/services/base_debugger.dart';
import 'package:classic_code_editor/services/dart_runner_service.dart';
import 'package:classic_code_editor/services/file_explorer_service.dart';
import 'package:classic_code_editor/services/file_service.dart';
import 'package:classic_code_editor/services/lsp_service.dart';
import 'package:classic_code_editor/services/terminal_service.dart';
import 'package:classic_code_editor/ui/debugger/live_values_controller.dart';
import 'package:classic_code_editor/ui/debugger/live_values_dock.dart';
import 'package:classic_code_editor/ui/debugger/live_values_panel.dart';
import 'package:classic_code_editor/ui/shell/panel_layout.dart';
import 'package:classic_code_editor/ui/shell/retro_menu_bar.dart';
import 'package:classic_code_editor/ui/shell/retro_menu_item.dart';
import 'package:classic_code_editor/ui/shell/retro_toolbar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A plain (not animated) debugger session that the test pauses by hand.
class _Debugger extends BaseDebugger {
  void pause(List<Variable> vars) {
    state = DebugState.paused;
    variables
      ..clear()
      ..addAll(vars);
    notifyListeners();
  }

  void run() {
    state = DebugState.running;
    notifyListeners();
  }

  void end() {
    state = DebugState.inactive;
    variables.clear();
    notifyListeners();
  }

  @override
  Future<void> startDebugging(String filePath, {String? content}) async {}
  @override
  Future<void> stopDebugging() async {}
  @override
  Future<void> stepOver() async {}
  @override
  Future<void> stepInto() async {}
  @override
  Future<void> stepOut() async {}
  @override
  Future<void> continueExecution() async {}
}

void main() {
  test(
    'the controller toggles, shows and hides, and only notifies on change',
    () {
      final controller = LiveValuesController();
      var notifications = 0;
      controller.addListener(() => notifications++);

      expect(controller.isOpen, isFalse);
      controller.hide();
      expect(notifications, 0);
      controller.toggle();
      expect(controller.isOpen, isTrue);
      controller.show();
      expect(notifications, 1);
      controller.toggle();
      expect(controller.isOpen, isFalse);
      expect(notifications, 2);
    },
  );

  testWidgets(
    'the toolbar button opens and closes it, with no debugger at all',
    (tester) async {
      final controller = LiveValuesController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1400,
              child: RetroToolbar(liveValues: controller),
            ),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('toolbar-liveValues')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('toolbar-liveValues')));
      await tester.pump();
      expect(controller.isOpen, isTrue);

      await tester.tap(find.byKey(const ValueKey('toolbar-liveValues')));
      await tester.pump();
      expect(controller.isOpen, isFalse);
    },
  );

  testWidgets('View > Live Values is checked while open and toggles it', (
    tester,
  ) async {
    final controller = LiveValuesController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(children: [RetroMenuBar(liveValues: controller)]),
        ),
      ),
    );

    Future<void> openView() async {
      await tester.tap(
        find
            .descendant(
              of: find.byType(RetroMenuBar),
              matching: find.text('View'),
            )
            .first,
      );
      await tester.pumpAndSettle();
    }

    await openView();
    RetroMenuItem<String> row() => tester.widget<RetroMenuItem<String>>(
      find.byWidgetPredicate(
        (w) => w is RetroMenuItem<String> && w.label == 'Live Values',
      ),
    );
    expect(row().checked, isFalse);
    await tester.tap(find.text('Live Values'));
    await tester.pumpAndSettle();
    expect(controller.isOpen, isTrue);

    await openView();
    expect(row().checked, isTrue);
  });

  group('in the panel layout, with an ordinary Debug session', () {
    late FileService fileService;
    late DartRunnerService runner;
    late LspService lspService;
    late _Debugger debugger;
    late LiveValuesController controller;

    setUp(() {
      fileService = FileService();
      runner = DartRunnerService();
      lspService = LspService();
      debugger = _Debugger();
      controller = LiveValuesController();
    });

    tearDown(() {
      controller.dispose();
      debugger.dispose();
      runner.dispose();
      lspService.dispose();
      fileService.dispose();
    });

    Future<void> pumpPanel(WidgetTester tester, {double width = 1200}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: width,
              height: 800,
              child: LiveValuesDock(
                controller: controller,
                debugger: debugger,
                child: PanelLayout(
                  showFileExplorer: false,
                  showConsole: false,
                  dartRunnerService: runner,
                  analyzerService: AnalyzerService(),
                  lspService: lspService,
                  fileService: fileService,
                  explorerService: FileExplorerService(),
                  terminalService: TerminalService(),
                  activeFilePath: null,
                  onOpenFile: (_) {},
                  onOpenFolder: () {},
                  debugger: debugger,
                  liveValues: controller,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets(
      'opens on demand, shows values, survives the end, closes with ×',
      (tester) async {
        await pumpPanel(tester);
        expect(find.byType(LiveValuesPanel), findsNothing);

        // Opened with no Animate involved - even with Console and Diagnostics
        // hidden the bottom area appears to hold it.
        controller.show();
        await tester.pump();
        expect(find.byType(LiveValuesPanel), findsOneWidget);

        debugger.pause([Variable(name: 'x', value: '5', type: 'int')]);
        await tester.pump();
        expect(find.text('x  5  int'), findsOneWidget);

        debugger.end();
        await tester.pump();
        expect(
          find.text('x  5  int'),
          findsOneWidget,
          reason: 'stays after the end',
        );

        await tester.tap(find.byKey(const ValueKey('live-values-close')));
        await tester.pump();
        expect(controller.isOpen, isFalse);
        expect(find.byType(LiveValuesPanel), findsNothing);
      },
    );

    testWidgets('an Animate session opens it again after the user closed it', (
      tester,
    ) async {
      await pumpPanel(tester);
      controller.show();
      controller.hide();
      await tester.pump();
      expect(find.byType(LiveValuesPanel), findsNothing);

      debugger
        ..animatedSession = true
        ..pause(const <Variable>[]);
      await tester.pump();
      expect(controller.isOpen, isTrue);
      expect(find.byType(LiveValuesPanel), findsOneWidget);
    });

    testWidgets(
      'docked when wide, floating when narrow, back again with values kept',
      (tester) async {
        await pumpPanel(tester);
        debugger.pause([Variable(name: 'x', value: '5', type: 'int')]);
        await tester.pump();
        expect(
          controller.isOpen,
          isTrue,
          reason: 'ordinary session auto-opens',
        );
        expect(controller.isDocked, isTrue);
        expect(
          find.byKey(const ValueKey('live-values-floating')),
          findsNothing,
        );
        expect(find.byType(LiveValuesPanel), findsOneWidget);
        expect(find.text('x  5  int'), findsOneWidget);

        await pumpPanel(tester, width: 500);
        await tester.pump();
        expect(controller.isDocked, isFalse);
        expect(
          find.byKey(const ValueKey('live-values-floating')),
          findsOneWidget,
        );
        expect(find.text('x  5  int'), findsOneWidget);

        // Between 560 and 600 it stays floating: no flicker while resizing.
        await pumpPanel(tester, width: 580);
        await tester.pump();
        expect(controller.isDocked, isFalse);
        expect(
          find.byKey(const ValueKey('live-values-floating')),
          findsOneWidget,
        );

        await pumpPanel(tester);
        await tester.pump();
        expect(controller.isDocked, isTrue);
        expect(
          find.byKey(const ValueKey('live-values-floating')),
          findsNothing,
        );
        expect(find.byType(LiveValuesPanel), findsOneWidget);
        expect(find.text('x  5  int'), findsOneWidget, reason: 'values kept');
      },
    );

    testWidgets('the floating window drag is clamped inside the shell', (
      tester,
    ) async {
      await pumpPanel(tester, width: 500);
      debugger.pause([Variable(name: 'x', value: '5', type: 'int')]);
      await tester.pump();
      final floating = find.byKey(const ValueKey('live-values-floating'));
      expect(floating, findsOneWidget);
      final drag = find.byKey(const ValueKey('live-values-drag'));

      await tester.drag(drag, const Offset(5000, 5000));
      await tester.pump();
      var rect = tester.getRect(floating);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(500));
      expect(rect.bottom, lessThanOrEqualTo(800));

      await tester.drag(drag, const Offset(-5000, -5000));
      await tester.pump();
      rect = tester.getRect(floating);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.top, greaterThanOrEqualTo(0));
    });

    testWidgets('closed stays closed in that session, next session opens it', (
      tester,
    ) async {
      await pumpPanel(tester);
      debugger.pause([Variable(name: 'x', value: '5', type: 'int')]);
      await tester.pump();
      expect(controller.isOpen, isTrue);
      expect(find.byType(LiveValuesPanel), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('live-values-close')));
      await tester.pump();
      expect(controller.isOpen, isFalse);
      expect(find.byType(LiveValuesPanel), findsNothing);

      debugger.run();
      await tester.pump();
      debugger.pause([Variable(name: 'x', value: '6', type: 'int')]);
      await tester.pump();
      expect(controller.isOpen, isFalse, reason: 'same session stays closed');
      expect(find.byType(LiveValuesPanel), findsNothing);

      debugger.end();
      await tester.pump();
      debugger.pause([Variable(name: 'y', value: '1', type: 'int')]);
      await tester.pump();
      expect(controller.isOpen, isTrue, reason: 'new session opens it again');
      expect(find.byType(LiveValuesPanel), findsOneWidget);
      expect(find.text('y  1  int'), findsOneWidget);
    });
  });
}
