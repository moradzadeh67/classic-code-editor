import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';

import '../../models/debugger_models.dart';
import '../../models/language_config.dart';
import '../../services/shortcut_service.dart';
import '../../utils/shortcut_registry.dart';
import '../../services/dart_runner_service.dart';
import '../../services/analyzer_service.dart';
import '../../services/diagnostics_source.dart';
import '../../services/watch_service.dart';
import '../../services/memory_controller.dart';
import '../../services/bytes_service.dart';
import '../../services/editor_settings_service.dart';
import '../../services/tux_status_service.dart';
import '../../services/lsp_service.dart';
import '../../services/file_explorer_service.dart';
import '../../services/file_service.dart';
import '../../services/theme_service.dart';
import '../../services/base_debugger.dart';
import '../editor/code_editor_panel.dart';
import '../editor/tab_bar.dart';
import '../console/console_panel.dart';
import '../analyzer/diagnostics_panel.dart';
import '../terminal/terminal_panel.dart';
import '../debugger/debugger_sidebar.dart';
import '../debugger/live_values_controller.dart';
import '../debugger/live_values_panel.dart';
import '../debugger/watch_panel.dart';
import '../memory/memory_panel.dart';
import '../explorer/file_explorer_panel.dart';
import '../fx/panel_fx.dart';
import '../player/player_strip.dart';
import '../player/player_view.dart';
import '../player/visualizer_box.dart';
import '../../services/music_service.dart';
import '../../services/terminal_service.dart';
import '../../services/git_controller.dart';
import '../git/source_control_panel.dart';
import '../retro/panel_text.dart';
import '../retro/retro_border.dart';
import '../retro/retro_button.dart';
import '../retro/retro_colors.dart';
import '../retro/retro_theme.dart';
import '../retro/language_logo.dart';
import 'base_converter_gauge.dart';
import '../tux/tux_status_monitor.dart';
import 'retro_menu_item.dart';
import 'vertical_splitter.dart';
import 'horizontal_splitter.dart';
import 'drawn_dividers.dart';
import 'sketch_corners.dart';

/// Keys of the collapse and expand buttons of the explorer and the bottom area.
const Key kExplorerCollapseKey = ValueKey<String>('explorer-collapse');
const Key kExplorerExpandKey = ValueKey<String>('explorer-expand');
const Key kBottomCollapseKey = ValueKey<String>('bottom-collapse');
const Key kBottomExpandKey = ValueKey<String>('bottom-expand');

/// The second expand button of each collapsed panel: at the foot of the
/// explorer's strip and at the left end of the bottom strip.
const Key kExplorerExpandFootKey = ValueKey<String>('explorer-expand-foot');
const Key kBottomExpandLeftKey = ValueKey<String>('bottom-expand-left');

/// Key of the bottom tab row (the 44 px header above the Console area).
const Key kBottomTabRowKey = ValueKey<String>('bottom-tab-row');

/// Keys of the compact language selector, for widget tests and tooling.
const Key kLanguageDropdownKey = ValueKey<String>('language-dropdown');
const Key kLanguageDropdownLabelKey = ValueKey<String>(
  'language-dropdown-label',
);

/// The tabs of the bottom panel, in display order.
enum BottomTab { console, diagnostics, terminal, sourceControl, watch, memory }

/// Every value the language dropdown offers, in display order.
const List<String> kLanguageOptions = [
  'Auto',
  'Dart',
  'Python',
  'C',
  'C++',
  'ARM64 Assembly',
];

class PanelLayout extends StatefulWidget {
  final bool showFileExplorer;
  final bool showConsole;

  /// Collapse / expand the explorer and the bottom area. Without a callback
  /// the panel has no collapse button and leaves no strip behind.
  final VoidCallback? onToggleExplorer;
  final VoidCallback? onToggleConsole;
  final DartRunnerService dartRunnerService;
  final AnalyzerService analyzerService;
  final LspService lspService;
  final FileService fileService;
  final FileExplorerService explorerService;
  final TerminalService terminalService;

  /// Path of the active tab, highlighted in the explorer.
  final String? activeFilePath;

  /// Double-clicked file in the explorer: the shell opens it.
  final ValueChanged<String> onOpenFile;

  /// "Open Folder..." in the explorer's empty state.
  final VoidCallback onOpenFolder;

  /// A folder typed into the explorer's path bar.
  final ValueChanged<String>? onOpenFolderPath;

  /// The explorer renamed or moved an entry (see
  /// [FileExplorerPanel.onPathMoved]).
  final void Function(String from, String to)? onExplorerPathMoved;

  /// The explorer is about to trash an entry (see
  /// [FileExplorerPanel.onBeforeDelete]).
  final Future<bool> Function(String path)? onExplorerBeforeDelete;
  final BaseDebugger? debugger;
  final CodeController? codeEditorController;

  /// Read-only Git controller for the Source Control panel.
  final GitController? gitController;

  /// Lets the shell drive the editor ("Go to Line").
  final GlobalKey<CodeEditorPanelState>? editorKey;

  /// Forwarded to [CodeEditorPanel] so the status bar can show the caret
  /// position.
  final void Function(int line, int column)? onCaretChanged;

  /// Shared open/closed state of the Live Values pane (toolbar button, View
  /// menu and this layout). When null the layout keeps its own.
  final LiveValuesController? liveValues;

  /// The expressions of the Watch tab, owned by the shell. When null the tab
  /// keeps its own (empty, not attached to any debugger).
  final WatchService? watchService;

  /// The request of the sidebar's Bytes tab, owned by the shell. When null the
  /// sidebar keeps its own (not attached to any debugger).
  final BytesService? bytesService;

  /// Jumps the editor to a line; the Memory tab calls it when a symbol row is
  /// clicked. Null keeps the rows inert.
  final void Function(int line)? onMemoryGoToLine;

  /// Console link to a memory-check finding: the shell activates the tab that
  /// ran the program and jumps to the line. Null keeps the link inert.
  final void Function(String path, int line)? onOpenMemoryLine;

  /// Opens a Call Stack frame's source line in the editor (the shell activates
  /// the tab). Null keeps the frames inert.
  final void Function(String path, int line)? onOpenSourceLine;

  const PanelLayout({
    super.key,
    required this.showFileExplorer,
    required this.showConsole,
    this.onToggleExplorer,
    this.onToggleConsole,
    required this.dartRunnerService,
    required this.analyzerService,
    required this.lspService,
    required this.fileService,
    required this.explorerService,
    required this.terminalService,
    required this.activeFilePath,
    required this.onOpenFile,
    required this.onOpenFolder,
    this.onOpenFolderPath,
    this.onExplorerPathMoved,
    this.onExplorerBeforeDelete,
    this.debugger,
    this.codeEditorController,
    this.gitController,
    this.editorKey,
    this.onCaretChanged,
    this.liveValues,
    this.watchService,
    this.bytesService,
    this.onMemoryGoToLine,
    this.onOpenMemoryLine,
    this.onOpenSourceLine,
  });

  @override
  State<PanelLayout> createState() => PanelLayoutState();
}

class PanelLayoutState extends State<PanelLayout> {
  double _explorerWidth = 200;
  double _debuggerWidth = 240;
  double _consoleHeight = 240;

  /// Where the splitters are, for [DrawnDividerPainter].
  final GlobalKey _dividerHostKey = GlobalKey();
  final GlobalKey _explorerSplitterKey = GlobalKey();
  final GlobalKey _debuggerSplitterKey = GlobalKey();
  final GlobalKey _consoleSplitterKey = GlobalKey();
  final GlobalKey _editorAreaKey = GlobalKey();
  Rect? _reportedEditorRect;
  BottomTab _activeBottomTab = BottomTab.console;

  /// Whether the Diagnostics tab is the selected bottom tab.
  bool get isDiagnosticsTabSelected =>
      _activeBottomTab == BottomTab.diagnostics;

  /// Switches the active bottom tab to [tab].
  void selectBottomTab(BottomTab tab) {
    if (mounted) {
      setState(() {
        _activeBottomTab = tab;
      });
    }
  }

  /// Whether the Live Values pane is open is [LiveValuesController.isOpen]:
  /// the toolbar button, the View menu and an Animate session open it, and it
  /// then stays (showing the last values) until the user closes it, even after
  /// the session ended.
  final LiveValuesController _ownLiveValues = LiveValuesController();
  LiveValuesController get _live => widget.liveValues ?? _ownLiveValues;

  void _onLiveValuesChanged() {
    if (mounted) setState(() {});
  }

  final PlayerViewController _player = PlayerViewController.instance;

  final WatchService _ownWatch = WatchService();
  WatchService get _watch => widget.watchService ?? _ownWatch;

  /// State of the Memory tab (C and C++ only), owned here like the Watch tab.
  final MemoryController _memory = MemoryController();

  /// Whether the active tab is C or C++, the only tabs that get Memory.
  bool get _memoryTabAvailable {
    final language = LanguageConfig.resolveTab(widget.fileService.activeTab)
        .language
        .highlightLanguage;
    return language == 'c' || language == 'cpp';
  }

  final BytesService _ownBytes = BytesService();
  BytesService get _bytes => widget.bytesService ?? _ownBytes;

  void _onPlayerViewChanged() {
    if (mounted) setState(() {});
  }

  /// Height the bottom area may not go under while the visualizer sits in it.
  double get _playerExtent {
    if (_player.place != VisualizerPlace.console) return 0;
    final box = VisualizerBox.heightFor(
      VisualizerBox.widthFor(small: _player.small),
    );
    // The small box has its control panel under it.
    return _player.small ? box + 2 + PlayerStrip.minHeight : box;
  }

  /// Last tab whose dropdown value this panel painted, so a tab switch (or a
  /// dropdown change) rebuilds it without rebuilding on every keystroke.
  int _lastTabIndex = -1;
  String _lastLanguageOverride = 'Auto';

  @override
  void initState() {
    super.initState();
    widget.debugger?.addListener(_onDebuggerChanged);
    _live.attach(widget.debugger);
    _live.addListener(_onLiveValuesChanged);
    _player.addListener(_onPlayerViewChanged);
    _syncLanguageFromTab();
    widget.fileService.addListener(_onFileChanged);
  }

  @override
  void didUpdateWidget(covariant PanelLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The shell hands us a different debugger when the tab language changes.
    if (oldWidget.debugger != widget.debugger) {
      oldWidget.debugger?.removeListener(_onDebuggerChanged);
      widget.debugger?.addListener(_onDebuggerChanged);
      _live.attach(widget.debugger);
    }
    if (oldWidget.liveValues != widget.liveValues) {
      final oldLive = oldWidget.liveValues ?? _ownLiveValues;
      oldLive.removeListener(_onLiveValuesChanged);
      oldLive.attach(null);
      _reportedEditorRect = null;
      _live.addListener(_onLiveValuesChanged);
      _live.attach(widget.debugger);
    }
    if (oldWidget.fileService != widget.fileService) {
      oldWidget.fileService.removeListener(_onFileChanged);
      widget.fileService.addListener(_onFileChanged);
    }
    _syncLanguageFromTab();
  }

  @override
  void dispose() {
    widget.fileService.removeListener(_onFileChanged);
    widget.debugger?.removeListener(_onDebuggerChanged);
    _live.removeListener(_onLiveValuesChanged);
    _live.attach(null);
    _player.removeListener(_onPlayerViewChanged);
    _ownLiveValues.dispose();
    _ownWatch.dispose();
    _memory.dispose();
    _ownBytes.dispose();
    super.dispose();
  }

  /// Rebuilds only when the dropdown really has to change: another tab became
  /// active, or that tab's own language selection changed. Typing notifies the
  /// same service on every keystroke and must not rebuild this panel.
  void _onFileChanged() {
    if (!mounted) return;
    final tab = widget.fileService.activeTab;
    final index = widget.fileService.activeTabIndex;
    final override = tab?.languageOverride ?? 'Auto';
    if (index != _lastTabIndex || override != _lastLanguageOverride) {
      setState(_syncLanguageFromTab);
    }
  }

  void _syncLanguageFromTab() {
    _lastTabIndex = widget.fileService.activeTabIndex;
    _lastLanguageOverride = widget.fileService.activeLanguageOverride;
  }

  /// Rebuilds when a session starts or ends so the debugger sidebar appears
  /// only while something is actually being debugged.
  void _onDebuggerChanged() {
    if (!mounted) return;
    setState(() {});
  }

  /// Tells the controller where the editor area is, so a floating Live Values
  /// window opens at its lower right, away from the paused line.
  void _reportEditorArea() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final renderObject = _editorAreaKey.currentContext?.findRenderObject();
      if (renderObject is! RenderBox || !renderObject.hasSize) return;
      final rect = renderObject.localToGlobal(Offset.zero) & renderObject.size;
      if (rect == _reportedEditorRect) return;
      _reportedEditorRect = rect;
      _live.setEditorRect(rect);
    });
  }

  /// Width of the collapsed explorer's strip.
  static const double _explorerStripWidth = 28;

  /// The explorer's width on screen.
  double get _explorerExtent => ThemeService.instance.colors.notebookDetails
      // The notebook's binding needs a little more room.
      ? math.max(_explorerWidth, 124)
      : _explorerWidth;

  /// How far right of the layout's edge the editor starts, so the collapsed
  /// bottom area's left button sits under the editor, not under the explorer.
  double get _editorInset {
    if (!widget.showFileExplorer) {
      return widget.onToggleExplorer == null ? 0 : _explorerStripWidth + 2;
    }
    return _explorerExtent + _explorerGap;
  }

  /// The explorer's splitter with the space on both of its sides.
  double get _explorerGap {
    final colors = ThemeService.instance.colors;
    return colors.columnMargin +
        colors.splitterWidth +
        (colors.columnMarginAfter ?? colors.columnMargin) +
        3 * colors.explorerSplitterGrow;
  }

  void _onExplorerResize(double delta) {
    setState(() {
      _explorerWidth = (_explorerWidth + delta).clamp(100, 400);
    });
  }

  void _onDebuggerResize(double delta) {
    setState(() {
      _debuggerWidth = (_debuggerWidth + delta).clamp(200, 480);
    });
  }

  /// Narrowest the editor gets while the debugger sidebar is shown.
  static const double _minEditorWidth = 160;

  /// The sidebar width that fits the row: the dragged [_debuggerWidth], cut
  /// down when the explorer, margins and splitters leave less room than the
  /// editor's minimum (a small window with the File Explorer open).
  double _fitDebuggerWidth(BoxConstraints constraints) {
    final colors = ThemeService.instance.colors;
    final explorer = widget.showFileExplorer
        ? _explorerExtent + _explorerGap
        : widget.onToggleExplorer != null
        ? _explorerStripWidth + 2
        : 0.0;
    final chrome =
        colors.columnMargin +
        colors.splitterWidth +
        (colors.columnMarginAfter ?? colors.columnMargin);
    final available =
        constraints.maxWidth - explorer - chrome - _minEditorWidth;
    return math.min(_debuggerWidth, math.max(0.0, available));
  }

  void _onConsoleResize(double delta) {
    setState(() {
      // Keep a floor that still fits the tab strip, the "Console" header and
      // the stdin input bar; below that the output ListView collapses to a
      // few pixels and the console looks empty. The Tux strip, when shown,
      // is added on top of this height (see [_tuxStripExtent]).
      final lowest = math.max(150.0, _playerExtent - _tuxStripExtent);
      // From the height on screen, which the visualizer may have raised.
      _consoleHeight = (math.max(_consoleHeight, lowest) - delta).clamp(
        lowest,
        550,
      );
    });
  }

  /// Extra height the bottom area gets for the Tux strip and its 2 px gap, so
  /// showing Tux never takes space away from the Console.
  double get _tuxStripExtent =>
      _tuxStripVisible ? TuxStatusMonitor.stripHeight + 2 : 0;

  /// The strip shows when View > Tux Status Monitor is on and the active tab
  /// is in a covered language (not Python or ARM64, see
  /// [TuxStatusService.enabled]).
  bool get _tuxStripVisible =>
      EditorSettingsService.instance.showTuxMonitor &&
      TuxStatusService.instance.enabled;

  /// Whether the active debugger is running a `Run > Animate` session.
  bool get _animatedSessionActive {
    final debugger = widget.debugger;
    return debugger != null &&
        debugger.animatedSession &&
        (debugger.state == DebugState.running ||
            debugger.state == DebugState.paused);
  }

  /// The diagnostics of the active document, from the single resolver both this
  /// panel and the status bar use.
  DiagnosticsView get _diagnosticsView => resolveDiagnostics(
    lsp: widget.lspService,
    analyzer: widget.analyzerService,
  );

  @override
  Widget build(BuildContext context) {
    // An Animate session shows its values next to the Console instead of in
    // the debugger sidebar, so the bottom area must be there to hold them.
    final animated = _animatedSessionActive;
    // Live Values never opens it: with the Console closed the pane floats.
    final showBottom =
        widget.showConsole || _player.place == VisualizerPlace.console;
    // Only an actual debug session earns the sidebar. Breakpoints alone are a
    // gutter concept - clicking one while merely editing used to pop the whole
    // debugger panel open, which read as "why did the debugger open?".
    final debuggerState = widget.debugger?.state;
    final showDebugger =
        widget.debugger != null &&
        !animated &&
        (debuggerState == DebugState.running ||
            debuggerState == DebugState.paused);

    final layout = Container(
      color: RetroColors.chrome,
      padding: EdgeInsets.fromLTRB(
        (ThemeService.instance.colors.notebookDetails ? 5 : 2) +
            ThemeService.instance.colors.leftInset,
        2,
        4,
        2,
      ),
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                _reportEditorArea();
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!widget.showFileExplorer &&
                        widget.onToggleExplorer != null) ...[
                      SizedBox(
                        width: _explorerStripWidth,
                        child: _buildExplorerStrip(),
                      ),
                      const SizedBox(width: 2),
                    ],
                    if (widget.showFileExplorer) ...[
                      SizedBox(
                        width: _explorerExtent,
                        child: FxTarget(
                          slot: FxSlot.explorer,
                          child: FileExplorerPanel(
                            service: widget.explorerService,
                            activeFilePath: widget.activeFilePath,
                            onOpenFile: widget.onOpenFile,
                            onOpenFolder: widget.onOpenFolder,
                            onOpenPath: widget.onOpenFolderPath,
                            onPathMoved: widget.onExplorerPathMoved,
                            onBeforeDelete: widget.onExplorerBeforeDelete,
                            onCollapse: widget.onToggleExplorer,
                          ),
                        ),
                      ),
                      SizedBox(
                        width:
                            ThemeService.instance.colors.columnMargin +
                            ThemeService.instance.colors.explorerSplitterGrow,
                      ),
                      VerticalSplitter(
                        key: _explorerSplitterKey,
                        grow: ThemeService.instance.colors.explorerSplitterGrow,
                        onDragUpdate: _onExplorerResize,
                      ),
                      SizedBox(
                        width:
                            (ThemeService.instance.colors.columnMarginAfter ??
                                ThemeService.instance.colors.columnMargin) +
                            ThemeService.instance.colors.explorerSplitterGrow,
                      ),
                    ],
                    if (showDebugger) ...[
                      DebuggerSidebar(
                        debugger: widget.debugger!,
                        width: _fitDebuggerWidth(constraints),
                        bytesService: _bytes,
                        onOpenFrame: widget.onOpenSourceLine,
                      ),
                      SizedBox(
                        width: ThemeService.instance.colors.columnMargin,
                      ),
                      VerticalSplitter(
                        key: _debuggerSplitterKey,
                        onDragUpdate: _onDebuggerResize,
                      ),
                      SizedBox(
                        width:
                            ThemeService.instance.colors.columnMarginAfter ??
                            ThemeService.instance.colors.columnMargin,
                      ),
                    ],
                    // Editor area with TabBar above CodeEditorPanel
                    Expanded(
                      // Same sunken frame as the File Explorer, so the editor starts
                      // at the very top and spans the full height like that panel.
                      child: Container(
                        key: _editorAreaKey,
                        decoration: RetroBorder.panel(
                          backgroundColor:
                              ThemeService.instance.uiColors['panel'],
                          flat: ThemeService.instance.colors.frame.chalk,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TabBarWidget(fileService: widget.fileService),
                            Expanded(
                              child: CodeEditorPanel(
                                key: widget.editorKey,
                                fileService: widget.fileService,
                                lspService: widget.lspService,
                                debugger: widget.debugger,
                                controller: widget.codeEditorController,
                                languageOverride:
                                    widget.fileService.activeLanguageOverride,
                                onCaretChanged: widget.onCaretChanged,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          if (showBottom) ...[
            SizedBox(
              height:
                  ThemeService.instance.colors.rowMarginAbove +
                  ThemeService.instance.colors.rowSplitterDrop,
            ),
            HorizontalSplitter(
              key: _consoleSplitterKey,
              grow: ThemeService.instance.colors.rowSplitterGrow,
              onDragUpdate: _onConsoleResize,
            ),
            if (ThemeService.instance.colors.rowSplitterUnderline != null)
              Container(
                height: 3,
                color: ThemeService.instance.colors.rowSplitterUnderline,
              ),
            const SizedBox(height: 2),
          ],
          if (!showBottom && widget.onToggleConsole != null)
            _buildBottomStrip(),
          // Only hidden when collapsed, never removed: the Console and the
          // Terminal keep their output.
          Offstage(
            key: const ValueKey<String>('bottom-area'),
            offstage: !showBottom,
            child: ExcludeFocus(
              excluding: !showBottom,
              child: TickerMode(
                enabled: showBottom,
                child: ListenableBuilder(
                  listenable: Listenable.merge([
                    EditorSettingsService.instance,
                    TuxStatusService.instance,
                    ThemeService.instance,
                  ]),
                  builder: (context, _) => SizedBox(
                    height: math.max(
                      _consoleHeight +
                          _tuxStripExtent -
                          ThemeService.instance.colors.rowSplitterDrop -
                          ThemeService.instance.colors.rowSplitterGrow,
                      _playerExtent,
                    ),
                    child: ListenableBuilder(
                      listenable: Listenable.merge([
                        widget.analyzerService,
                        widget.lspService,
                        widget.fileService,
                        if (widget.gitController != null) widget.gitController!,
                        ThemeService.instance,
                      ]),
                      builder: (context, _) => _withPlayer(
                        FxTarget(
                          slot: FxSlot.console,
                          visible: showBottom,
                          child: _buildBottomPanel(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    final colors = ThemeService.instance.colors;
    final leather = colors.stitchedLeather;
    final columns = [
      if (widget.showFileExplorer) _explorerSplitterKey,
      if (showDebugger) _debuggerSplitterKey,
    ];
    final row = showBottom ? _consoleSplitterKey : null;
    // Always in the tree, so a theme change keeps the panels' state.
    return CustomPaint(
      key: _dividerHostKey,
      foregroundPainter: colors.drawnDividers
          ? DrawnDividerPainter(
              host: _dividerHostKey,
              columns: columns,
              row: row,
              fill: colors.selection,
              ink: colors.frame.ink,
              inkWidth: colors.dividerInkWidth ?? colors.frame.borderWidth,
              jitter: colors.frame.jitter,
            )
          : leather != null
          ? StitchedDividerPainter(
              host: _dividerHostKey,
              columns: columns,
              row: row,
              leather: leather,
              thread: colors.frame.ink,
              brass: colors.frame.shadowColor,
            )
          : null,
      child: layout,
    );
  }

  Widget _buildPanelButton({
    required Key key,
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return RetroButton(
      key: key,
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 3),
      onPressed: onPressed,
      child: Tooltip(
        message: tooltip,
        child: Icon(
          icon,
          size: 16,
          color: ThemeService.instance.uiColors['text'],
        ),
      ),
    );
  }

  /// What is left of the collapsed explorer: a narrow column with the button
  /// that brings it back.
  Widget _buildExplorerStrip() {
    Widget button(Key key) => _buildPanelButton(
      key: key,
      icon: Icons.keyboard_double_arrow_right_sharp,
      tooltip:
          'Show File Explorer (${ShortcutService.instance.label(AppCommand.toggleExplorer)})',
      onPressed: widget.onToggleExplorer!,
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [button(kExplorerExpandKey), button(kExplorerExpandFootKey)],
    );
  }

  /// What is left of the collapsed bottom area.
  Widget _buildBottomStrip() {
    Widget button(Key key) => _buildPanelButton(
      key: key,
      icon: Icons.keyboard_double_arrow_up_sharp,
      tooltip:
          'Show Console (${ShortcutService.instance.label(AppCommand.toggleConsole)})',
      onPressed: widget.onToggleConsole!,
    );
    return Padding(
      padding: EdgeInsets.only(top: 2, left: _editorInset),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [button(kBottomExpandLeftKey), button(kBottomExpandKey)],
      ),
    );
  }

  /// Puts the visualizer at the right end of the bottom area.
  Widget _withPlayer(Widget panel) {
    if (_player.place != VisualizerPlace.console) return panel;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: panel),
        const SizedBox(width: 2),
        SizedBox(
          width: VisualizerBox.widthFor(small: _player.small),
          child: FxTarget(
            slot: FxSlot.visualizer,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                VisualizerBox(service: MusicService.instance),
                if (_player.small) ...[
                  const SizedBox(height: 2),
                  Expanded(child: PlayerStrip(service: MusicService.instance)),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomPanel() {
    final diagnosticsView = _diagnosticsView;
    // Chalk shadows eat into the room between the tabs.
    final tabGap = ThemeService.instance.colors.frame.chalk ? 10.0 : 4.0;
    final memoryAvailable = _memoryTabAvailable;
    // Memory is only for C/C++ tabs: on any other tab the Console is shown.
    // The selection is kept in the state, not changed during build; it is
    // reset after the frame so returning to a C tab opens the Console too.
    final shownTab = _activeBottomTab == BottomTab.memory && !memoryAvailable
        ? BottomTab.console
        : _activeBottomTab;
    if (shownTab != _activeBottomTab) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _activeBottomTab == BottomTab.memory &&
            !_memoryTabAvailable) {
          setState(() => _activeBottomTab = BottomTab.console);
        }
      });
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: kBottomTabRowKey,
          height: 44,
          color: RetroColors.chrome,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // The tab strip grows with every panel that is added, and the
              // console can be dragged narrow, so the buttons scroll instead of
              // overflowing. The language selector stays pinned to the right.
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  // Inside the scroll view, so overrunning strokes show.
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _buildTabButton(
                        'Console',
                        shownTab == BottomTab.console,
                        () => selectBottomTab(BottomTab.console),
                      ),
                      SizedBox(width: tabGap),
                      _buildTabButton(
                        'Diagnostics',
                        shownTab == BottomTab.diagnostics,
                        () => selectBottomTab(BottomTab.diagnostics),
                      ),
                      SizedBox(width: tabGap),
                      _buildTabButton(
                        'Terminal',
                        shownTab == BottomTab.terminal,
                        () => selectBottomTab(BottomTab.terminal),
                      ),
                      SizedBox(width: tabGap),
                      _buildTabButton(
                        'Source Control',
                        shownTab == BottomTab.sourceControl,
                        () => selectBottomTab(BottomTab.sourceControl),
                      ),
                      SizedBox(width: tabGap),
                      _buildTabButton(
                        'Watch',
                        shownTab == BottomTab.watch,
                        () => selectBottomTab(BottomTab.watch),
                      ),
                      if (memoryAvailable) ...[
                        SizedBox(width: tabGap),
                        _buildTabButton(
                          'Memory',
                          shownTab == BottomTab.memory,
                          () => selectBottomTab(BottomTab.memory),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              // Pinned outside the scroll view: the Base Converter gauge stays
              // visible however many tabs the strip holds.
              const SizedBox(width: 6),
              FxAnchor(slot: FxSlot.baseConverter, child: BaseConverterGauge()),
              // The area stays while the visualizer sits in it, so there is
              // nothing to collapse then.
              if (widget.onToggleConsole != null &&
                  _player.place != VisualizerPlace.console) ...[
                const SizedBox(width: 6),
                _buildPanelButton(
                  key: kBottomCollapseKey,
                  icon: Icons.keyboard_double_arrow_down_sharp,
                  tooltip:
                      'Hide Console (${ShortcutService.instance.label(AppCommand.toggleConsole)})',
                  onPressed: widget.onToggleConsole!,
                ),
              ],
              const SizedBox(width: 6),
              _buildLanguageDropdown(),
              // The visualizer narrows this row when it sits down here, and
              // the logo gives up its place to it.
              if (_player.place != VisualizerPlace.console) ...[
                const SizedBox(width: 6),
                _buildLanguageIcon(),
              ],
            ],
          ),
        ),
        const SizedBox(height: 2),
        // View > Tux Status Monitor (on by default): its own strip under the
        // tabs, so the tab header keeps its original 44 px layout.
        if (_tuxStripVisible) ...[
          TuxStatusMonitor(),
          const SizedBox(height: 2),
        ],
        Expanded(
          child: _withLiveValues(_buildBottomBody(diagnosticsView, shownTab)),
        ),
      ],
    );
  }

  /// Puts the Live Values pane on the right quarter of the bottom area while
  /// it is docked. With the area collapsed, or below 560 px, the pane floats
  /// instead (see `LiveValuesDock`);
  /// it goes back to docked only above 600 px, so resizing around the limit
  /// does not flicker. The effective mode is computed here and stored in the
  /// controller after the frame, never during build.
  Widget _withLiveValues(Widget body) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final docked = width > 600
            ? true
            : width < 560
            ? false
            : _live.fitsDocked;
        if (_live.fitsDocked != docked) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _live.setDocked(docked);
          });
        }
        final debugger = widget.debugger;
        final show =
            _live.isOpen && debugger != null && docked && !_live.bottomHidden();
        final panelWidth = (width * 0.25).clamp(220.0, 420.0);
        // Always a Row with the body first: another shape around it would
        // build the Console and the Terminal anew and lose their output.
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: body),
            if (show) ...[
              const SizedBox(width: 2),
              SizedBox(
                width: panelWidth,
                child: FxTarget(
                  slot: FxSlot.liveDocked,
                  child: LiveValuesPanel(
                    key: ObjectKey(debugger),
                    debugger: debugger,
                    controller: _live,
                    onClose: _live.hide,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildBottomBody(DiagnosticsView diagnosticsView, BottomTab tab) {
    return Column(
      children: [
        Expanded(
          child: switch (tab) {
            BottomTab.console => ConsolePanel(
              dartRunnerService: widget.dartRunnerService,
              onOpenMemoryLine: widget.onOpenMemoryLine,
            ),
            BottomTab.diagnostics => DiagnosticsPanel(
              diagnostics: diagnosticsView.diagnostics,
              isAnalyzing: diagnosticsView.isAnalyzing,
              sourceLabel: diagnosticsView.sourceLabel,
            ),
            BottomTab.terminal => TerminalPanel(
              terminalService: widget.terminalService,
            ),
            BottomTab.sourceControl =>
              widget.gitController != null
                  ? SourceControlPanel(
                      gitController: widget.gitController!,
                      dartRunnerService: widget.dartRunnerService,
                      fileService: widget.fileService,
                      explorerService: widget.explorerService,
                      onOpenFile: widget.onOpenFile,
                    )
                  : const SizedBox.shrink(),
            BottomTab.watch =>
              widget.debugger != null
                  ? WatchPanel(debugger: widget.debugger!, watch: _watch)
                  : const SizedBox.shrink(),
            BottomTab.memory => MemoryPanel(
              controller: _memory,
              fileService: widget.fileService,
              onGoToLine: widget.onMemoryGoToLine,
            ),
          },
        ),
      ],
    );
  }

  /// Detects the language of the currently active editor, using the file
  /// extension when available and falling back to sniffing the file content
  /// (so untitled buffers still show the right icon).
  String _detectLanguageExt() {
    final tab = widget.fileService.activeTab;
    // The one resolver the runner and the highlighter also use: the tab's own
    // selection wins, then the extension, then content sniffing. The logo can
    // therefore never contradict Run/Debug.
    final hasExtension =
        LanguageConfig.fromExtensionOrNull(tab?.filePath ?? tab?.fileName) !=
        null;
    // An empty tab has a logo only once a language was chosen for it.
    if (!hasExtension &&
        widget.fileService.activeLanguageOverride == 'Auto' &&
        (tab?.content ?? '').trim().isEmpty) {
      return '';
    }

    switch (LanguageConfig.resolveTab(tab).language.highlightLanguage) {
      case 'dart':
        return 'dart';
      case 'python':
        return 'py';
      case 'c':
        return 'c';
      case 'cpp':
        return 'cpp';
      case 'armasm':
        return 'asm';
    }
    return '';
  }

  /// Compact retro language selector ("Auto" keeps the automatic
  /// content/extension detection).
  ///
  /// Deliberately not a [DropdownButton]: Material forces an item height of at
  /// least 48 px, which was taller than the 44 px panel header. A
  /// [PopupMenuButton] with a sunken 28 px field keeps the header tidy while
  /// the menu itself uses the app's retro popup border.
  Widget _buildLanguageDropdown() {
    final uiColors = ThemeService.instance.uiColors;
    final value = widget.fileService.activeLanguageOverride;
    return PopupMenuButton<String>(
      key: kLanguageDropdownKey,
      tooltip: 'Language',
      initialValue: value,
      position: PopupMenuPosition.under,
      offset: const Offset(0, 2),
      color: uiColors['panel'],
      elevation: 0,
      shape: const RetroPopupShape(),
      menuPadding: const EdgeInsets.symmetric(vertical: 2),
      constraints: const BoxConstraints(minWidth: 120),
      onSelected: (language) {
        // Per tab, in memory: the shell/editor pick it up from the tab and
        // re-highlight immediately (text, caret and scroll are untouched).
        widget.fileService.setActiveLanguage(language);
      },
      itemBuilder: (context) => [
        for (final language in kLanguageOptions)
          PopupMenuItem<String>(
            value: language,
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              language,
              style: PanelText.body.copyWith(
                fontWeight: language == value
                    ? FontWeight.bold
                    : FontWeight.normal,
              ),
            ),
          ),
      ],
      child: Container(
        height: 28,
        padding: const EdgeInsets.only(left: 8, right: 4),
        decoration: RetroBorder.sunken(
          // Neon Concrete's ground is grey: the field is white like its buttons.
          backgroundColor:
              ThemeService.instance.currentTheme == ThemeType.neonConcrete
              ? RetroColors.button
              : uiColors['panel'],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(value, key: kLanguageDropdownLabelKey, style: PanelText.body),
            const SizedBox(width: 3),
            Icon(Icons.arrow_drop_down, size: 18, color: uiColors['text']),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageIcon() {
    final ext = _detectLanguageExt();
    if (ext.isEmpty) return const SizedBox.shrink();

    return Container(
      width: 40,
      height: 40,
      decoration: RetroBorder.raised(
        backgroundColor: Colors.white,
        shadow: true,
      ),
      padding: const EdgeInsets.all(3),
      child: Center(
        child: Transform.translate(
          offset: RetroBorder.contentShift(shadow: true),
          child: LanguageLogo(
            language: ext,
            size: ThemeService.instance.colors.frame.isBrutalist ? 30 : 34,
          ),
        ),
      ),
    );
  }

  Widget _buildTabButton(String label, bool isActive, VoidCallback onPressed) {
    final button = InkWell(
      onTap: onPressed,
      child: Container(
        margin: EdgeInsets.only(
          top: 2,
          bottom: 2,
          right: ThemeService.instance.colors.frame.shadowsOnRequest ? 3 : 0,
        ),
        constraints: const BoxConstraints(minHeight: 38),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
        decoration: RetroBorder.tab(active: isActive, shadow: true),
        child: Transform.translate(
          offset: RetroBorder.contentShift(shadow: true),
          child: Text(
            label,
            style: RetroTheme.heading(
              TextStyle(
                fontSize: 14,
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                color:
                    (isActive
                        ? ThemeService.instance.colors.activeTabText
                        : null) ??
                    ThemeService.instance.uiColors['text'],
              ),
            ),
            overflow: TextOverflow.visible,
          ),
        ),
      ),
    );
    final colors = ThemeService.instance.colors;
    if (!colors.notebookDetails) return button;
    return CustomPaint(
      foregroundPainter: SketchCornersPainter(
        overruns: kTabOverruns[label] ?? const [],
        ink: colors.frame.ink,
        width: colors.frame.fieldWidth,
        shadow: colors.frame.shadowOffset,
        inset: const EdgeInsets.only(top: 2, bottom: 2, right: 3),
      ),
      child: button,
    );
  }
}
