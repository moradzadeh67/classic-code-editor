import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';

import '../editor/bracket_code_controller.dart';
import '../../models/debugger_models.dart';
import '../../services/music_service.dart';
import '../../services/base_debugger.dart';
import '../../services/shortcut_service.dart';
import '../../services/theme_service.dart';
import '../../utils/shortcut_registry.dart';
import '../../services/dart_runner_service.dart';
import '../../services/file_explorer_service.dart';
import '../../services/file_service.dart';
import '../../services/git_controller.dart';
import '../../services/analyzer_service.dart';
import '../../services/lsp_server_manager.dart';
import '../../services/lsp_service.dart';
import '../../models/language_config.dart';
import '../../services/terminal_service.dart';
import '../../services/unsaved_buffer_workspace.dart';
import '../../services/debug_animator.dart';
import '../debugger/live_values_controller.dart';
import '../debugger/live_values_dock.dart';
import '../debugger/watch_panel.dart';
import '../../services/debugger_manager.dart';
import '../../utils/line_edit.dart';
import '../../utils/toggle_comment.dart';
import '../../services/editor_settings_service.dart';
import '../../services/session_service.dart';
import '../../services/tab_language_server_sync.dart';
import '../../services/diagnostics_source.dart';
import '../../services/watch_service.dart';
import '../../services/bytes_service.dart';
import '../../services/tux_activity_tracker.dart';
import '../../services/tux_sound_service.dart';
import '../../services/tux_status_service.dart';
import '../editor/code_editor_panel.dart';
import '../editor/find_replace_bar.dart';
import '../editor/go_to_line_dialog.dart';
import '../fx/panel_fx.dart';
import '../player/player_view.dart';
import '../player/player_dock.dart';
import '../retro/canvas_pattern.dart';
import '../retro/retro_colors.dart';
import 'close_guard.dart';
import 'retro_menu_bar.dart';
import 'retro_toolbar.dart';
import 'retro_status_bar.dart';
import 'panel_layout.dart';

class IDEShell extends StatefulWidget {
  const IDEShell({super.key});

  @override
  State<IDEShell> createState() => _IDEShellState();
}

class _IDEShellState extends State<IDEShell> {
  bool _showFileExplorer = true;
  bool _showConsole = true;
  final DartRunnerService _dartRunnerService = DartRunnerService();
  final FileService _fileService = FileService();
  final FileExplorerService _explorerService = FileExplorerService();

  /// Set by File > Close Folder: stops opening a file's folder automatically.
  bool _explorerAutoOpenSuppressed = false;
  final AnalyzerService _analyzerService = AnalyzerService();

  /// Read-only Git snapshot for the status bar. It runs no command until a
  /// folder or a file-backed tab tells it where a repository could be.
  final GitController _gitController = GitController();

  /// Picks the language server per file (Dart, clangd, pyright/pylsp) and keeps
  /// each of them warm across tab switches.
  late final LspServerManager _lspManager = LspServerManager(
    onOutput: (message) => _dartRunnerService.emitOutput(message),
  );

  /// The server for the active file. Never null: `Off` when nothing applies.
  LspService get _lspService => _lspManager.active;

  /// Where an unsaved buffer is analyzed: servers need a document path, so the
  /// buffer is exposed under a lowercase name with the right extension inside a
  /// temp workspace (see [UnsavedBufferWorkspace]).
  final UnsavedBufferWorkspace _unsavedWorkspace = UnsavedBufferWorkspace();
  final TerminalService _terminalService = TerminalService();
  final CodeController _codeController = BracketCodeController();

  /// Owns one debugger per language and swaps the active one as tabs change.
  late final DebuggerManager _debuggerManager = DebuggerManager(
    _fileService,
    preferredLanguage: () => _fileService.activeLanguageOverride,
  );

  /// `Run > Animate`: slow-motion Step Into on the active debugger.
  final DebugAnimator _debugAnimator = DebugAnimator();

  /// Open/closed state of the Live Values pane, shared by the toolbar button,
  /// the View menu and the panel layout.
  final LiveValuesController _liveValues = LiveValuesController();

  /// The Watch tab's expressions. Kept for the whole run and attached to the
  /// active debugger, which changes with the tab's language.
  final WatchService _watchService = WatchService();

  /// The Bytes tab's request in the debugger sidebar. Kept for the whole run
  /// and attached to the active debugger, like the Watch expressions.
  final BytesService _bytesService = BytesService();

  /// Forwards every language debugger's output into the shared Console stream.
  final List<StreamSubscription<String>> _debuggerOutputSubscriptions = [];
  final FocusNode _shellFocusNode = FocusNode();
  String? _lastAnalyzedPath;

  /// Receives the platform's cancelable exit request (Cmd+Q / window close).
  late final AppLifecycleListener _appLifecycle;

  /// Lets the shell ask the editor to jump to a line (Cmd+L).
  final GlobalKey<CodeEditorPanelState> _editorKey =
      GlobalKey<CodeEditorPanelState>();

  /// Lets the shell drive the panel layout (e.g. selecting Source Control tab).
  final GlobalKey<PanelLayoutState> _panelLayoutKey =
      GlobalKey<PanelLayoutState>();

  void _handleOpenSourceControlTab() {
    PanelFx.watch();
    setState(() {
      _showConsole = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _panelLayoutKey.currentState?.selectBottomTab(BottomTab.sourceControl);
    });
  }

  /// Caret position shown in the status bar (`Ln 12, Col 5`). The editor
  /// reports it on every move; the shell only rebuilds when it really changes.
  int _caretLine = 1;
  int _caretColumn = 1;

  void _onCaretChanged(int line, int column) {
    if (line == _caretLine && column == _caretColumn) return;
    setState(() {
      _caretLine = line;
      _caretColumn = column;
    });
  }

  /// Last persisted tab set, so typing never rewrites `session.json`.
  String? _lastSessionSignature;

  /// Path the language server currently has `didOpen` for, on which service.

  /// Keeps the active server's document aligned with the tab's effective
  /// language (see [TabLanguageServerSync]).
  late final TabLanguageServerSync _lspSync = TabLanguageServerSync(
    manager: _lspManager,
    workspace: _unsavedWorkspace,
    onOutput: (message) => _dartRunnerService.emitOutput(message),
  );

  /// Path + content the one-shot analyzer result describes. When either changes
  /// the result is stale, so it is dropped instead of being shown for new text.
  String? _analyzerSnapshotPath;
  String? _analyzerSnapshotContent;

  /// Feeds the Tux status monitor from runs, diagnostics and typing.
  final TuxActivityTracker _tuxTracker = TuxActivityTracker(
    status: TuxStatusService.instance,
  );

  /// Plays the retro sound of each new Tux state (unless muted).
  final TuxSoundService _tuxSound = TuxSoundService(
    status: TuxStatusService.instance,
  );

  /// The language server whose diagnostics [_tuxTracker] currently follows.
  LspService? _tuxLspService;

  /// Tab and text last seen by [_onFileServiceChanged], so only a real edit
  /// of the same tab counts as typing (not a tab switch or an open).
  int _tuxTabIndex = -1;
  String? _tuxContent;

  @override
  void initState() {
    super.initState();
    _fileService.addListener(_onFileServiceChanged);
    _liveValues.bottomHidden = () =>
        !_showConsole &&
        PlayerViewController.instance.place != VisualizerPlace.console;
    // A missing or failing formatter is reported in the Console, not swallowed.
    _fileService.onFormatWarning = _dartRunnerService.emitOutput;
    _dartRunnerService.beforeRun = _saveModifiedPythonBeforeRun;
    _explorerService.addListener(_onExplorerServiceChanged);
    // Mirror every language debugger's output into the Console stream so a
    // debug session is never silent.
    for (final debugger in _debuggerManager.factory.all) {
      _debuggerOutputSubscriptions.add(
        debugger.output.listen(_dartRunnerService.emitOutput),
      );
      // The Console input bar follows the debug session's stdin channel.
      debugger.addListener(_dartRunnerService.refreshInputAvailability);
      debugger.addListener(_onDebugSessionChanged);
    }
    // Console input reaches the debugged program while no Run process is up.
    _dartRunnerService.debugInputAvailable = () =>
        _debuggerManager.activeDebugger.acceptsProgramInput;
    _dartRunnerService.debugInputSink = (line) =>
        _debuggerManager.activeDebugger.sendProgramInput(line);
    // The language server is *not* started here: a `.app` opened from Finder or
    // Launchpad starts with `Directory.current == "/"`, and a server rooted
    // there (or at `$HOME`) indexes the whole tree, pegs a core and never
    // answers a completion inside its deadline. [_restoreSession] re-opens the
    // project folder first and roots the servers at it.
    _dartRunnerService.addListener(_flushPendingDocumentChange);
    _dartRunnerService.addListener(_onRunnerChanged);
    // Tux follows every run, the active document's diagnostics and typing.
    _tuxTracker.attachRunnerOutput(_dartRunnerService.outputStream);
    _analyzerService.addListener(_reportTuxDiagnostics);
    _debuggerManager.addListener(_attachWatch);
    _debuggerManager.addListener(_attachBytes);
    // After the first frame: attaching pushes the list to the debugger, which
    // must not happen while the tree is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _attachWatch();
        _attachBytes();
      }
    });
    _lspManager.addListener(_followTuxLspService);
    _followTuxLspService();
    // macOS routes Cmd+Q and the red window button through the engine's
    // cancelable exit request, so this is the single quit guard.
    _appLifecycle = AppLifecycleListener(
      onExitRequested: _handleExitRequested,
      // Coming back to the window is a good moment to re-read the repository:
      // commits or branch switches made elsewhere show up without polling.
      onResume: _gitController.refreshForExternalChange,
    );
    unawaited(_restoreSession());
  }

  /// Asks about every modified tab before the app terminates.
  Future<AppExitResponse> _handleExitRequested() async {
    if (!mounted) return AppExitResponse.exit;
    final canQuit = await TabCloseGuard.confirmExit(
      context,
      fileService: _fileService,
    );
    return canQuit ? AppExitResponse.exit : AppExitResponse.cancel;
  }

  Future<void> _handleCloseTab() async {
    final index = _fileService.activeTabIndex;
    if (index < 0) return;
    await TabCloseGuard.confirmClose(
      context,
      fileService: _fileService,
      index: index,
    );
  }

  @override
  void dispose() {
    _appLifecycle.dispose();
    _shellFocusNode.dispose();
    _dartRunnerService.removeListener(_flushPendingDocumentChange);
    _dartRunnerService.removeListener(_onRunnerChanged);
    _tuxTracker.dispose();
    _tuxSound.dispose();
    _analyzerService.removeListener(_reportTuxDiagnostics);
    _lspManager.removeListener(_followTuxLspService);
    _tuxLspService?.removeListener(_reportTuxDiagnostics);
    _fileService.removeListener(_onFileServiceChanged);
    _explorerService.removeListener(_onExplorerServiceChanged);
    _gitController.dispose();
    _lspManager.dispose();
    _unsavedWorkspace.dispose();
    for (final subscription in _debuggerOutputSubscriptions) {
      unawaited(subscription.cancel());
    }
    _debugAnimator.dispose();
    _liveValues.dispose();
    _debuggerManager.removeListener(_attachWatch);
    _debuggerManager.removeListener(_attachBytes);
    _watchService.dispose();
    _bytesService.dispose();
    for (final debugger in _debuggerManager.factory.all) {
      debugger.removeListener(_dartRunnerService.refreshInputAvailability);
      debugger.removeListener(_onDebugSessionChanged);
    }
    _debuggerManager.dispose();
    _dartRunnerService.dispose();
    _terminalService.dispose();
    _fileService.dispose();
    _analyzerService.dispose();
    super.dispose();
  }

  bool _runnerWasRunning = false;

  /// A plain Run (F5, toolbar or menu) is not a debug session: the values of
  /// the last debug stop would sit next to output they do not describe, so
  /// Live Values is emptied when a run starts.
  void _onRunnerChanged() {
    _reportTuxBusy();
    final running = _dartRunnerService.isRunning;
    if (running && !_runnerWasRunning) {
      _liveValues.clearValues();
      _revealConsole();
    }
    _runnerWasRunning = running;
  }

  /// Gives the Watch expressions to the active debugger.
  void _attachWatch() => _watchService.attach(_debuggerManager.activeDebugger);

  /// Gives the Bytes request to the active debugger. Attaching clears its
  /// bytes, so this runs only when the active debugger changes, like
  /// [_attachWatch].
  void _attachBytes() => _bytesService.attach(_debuggerManager.activeDebugger);

  /// Moves the Tux diagnostics listener to the server of the focused file.
  void _followTuxLspService() {
    final active = _lspService;
    if (identical(active, _tuxLspService)) return;
    _tuxLspService?.removeListener(_reportTuxDiagnostics);
    _tuxLspService = active;
    active.addListener(_reportTuxDiagnostics);
    _reportTuxDiagnostics();
  }

  /// Hands Tux the counts the Diagnostics panel and status bar show (same
  /// resolver, so the three never disagree).
  void _reportTuxDiagnostics() {
    final view = resolveDiagnostics(
      lsp: _lspService,
      analyzer: _analyzerService,
    );
    if (view.isAnalyzing) return;
    _tuxTracker.reportDiagnostics(warnings: view.warningCount);
  }

  /// No idle complaints while a program runs or is being debugged.
  void _reportTuxBusy() => _tuxTracker.reportBusy(
    _dartRunnerService.isRunning || _debugSessionActive,
  );

  bool get _debugSessionActive => _debuggerManager.factory.all.any(
    (debugger) =>
        debugger.state == DebugState.running ||
        debugger.state == DebugState.paused,
  );

  /// Tells Tux about a keystroke: the same tab's text changed.
  void _reportTuxTyping() {
    final index = _fileService.activeTabIndex;
    final content = _fileService.fileContent;
    if (index == _tuxTabIndex &&
        _tuxContent != null &&
        content != _tuxContent) {
      _tuxTracker.reportTyping();
    }
    _tuxTabIndex = index;
    _tuxContent = content;
  }

  /// Keeps the Git segment's folder in step with the explorer's open folder.
  void _onExplorerServiceChanged() {
    _gitController.setExplorerFolder(_explorerService.rootPath);
  }

  void _onFileServiceChanged() {
    final path = _fileService.currentFilePath;
    final content = _fileService.fileContent;

    _reportTuxTyping();
    // Tux is not shown (and stays silent) for ARM64 tabs; the same
    // resolver as Run, the colors and the language logo.
    TuxStatusService.instance.enabled = TuxStatusService.coversLanguage(
      LanguageConfig.resolveTab(_fileService.activeTab)
          .language
          .highlightLanguage,
    );

    // The one-shot analyzer result for the previous text of this file is
    // immediately stale once the content changed — drop it, don't wait for
    // the server.
    if (path != null &&
        (_analyzerSnapshotPath != path ||
            _analyzerSnapshotContent != content)) {
      _analyzerSnapshotPath = path;
      _analyzerSnapshotContent = content;
      _analyzerService.clearDiagnostics();
    }

    // A tab switch (or a save that gives a buffer its path) can move the Git
    // segment to another repository.
    _gitController.setActiveFilePath(path);

    unawaited(_syncLanguageServer(path, content));

    // Keep the one-shot analyzer running for Dart files when the LSP is still
    // unavailable. Only run when the path has changed (not on every keystroke).
    final language = LanguageConfig.fromPathOrContent(
      path,
      content,
    ).highlightLanguage;
    if (path != null &&
        !_lspService.isConnected &&
        language == 'dart' &&
        path != _lastAnalyzedPath) {
      _lastAnalyzedPath = path;
      _analyzerService.analyzeFile(path);
    }

    // Persist the tab set (open / close / switch) and the MRU list.
    _persistSession();
  }

  /// Points the matching language server at the document for this tab and
  /// keeps it in sync.
  ///
  /// The tab's **effective** language decides (explicit dropdown choice, else
  /// the extension/content resolver), so a `.c` buffer switched to Dart is
  /// served by the Dart server as a virtual `.dart` document instead of being
  /// flagged by clangd. Activation is asynchronous, so a token inside
  /// [TabLanguageServerSync] discards a superseded tab switch.
  Future<void> _syncLanguageServer(String? path, String content) async {
    // With no project folder open the servers are rooted at the file's folder,
    // so a file from another directory (Open Recent, a second project) has to
    // move them: a server that cannot see the file's package context answers
    // completion with nothing at all.
    await _rebaseToFileDirectory(path);
    final tab = _fileService.activeTab;
    return _lspSync.sync(
      effective: LanguageConfig.resolveTab(tab).language,
      realPath: path,
      content: content,
      bufferName: tab?.fileName ?? path?.split(RegExp(r'[\\/]')).last,
    );
  }

  /// Folder the language servers should be rooted at.
  ///
  /// The open project first, then the folder of the file being edited (a file
  /// opened with no folder open), then `null` so [LspServerManager] falls back
  /// to the temp workspace instead of `"/"` or `$HOME`.
  String? _languageServerRoot() {
    final folder = _explorerService.rootPath;
    if (folder != null && folder.isNotEmpty) return folder;
    return _activeFileDirectory();
  }

  String? _activeFileDirectory() {
    final path = _fileService.currentFilePath;
    if (path == null || path.isEmpty) return null;
    return File(path).parent.path;
  }

  /// Re-roots the servers at the active file's folder when no project folder is
  /// open and the file lives outside the current root.
  ///
  /// A no-op while the open project already contains the file, so typing and
  /// switching tabs never restart a warm server.
  Future<void> _rebaseToFileDirectory(String? path) async {
    if (path == null || path.isEmpty) return;
    if (_explorerService.rootPath != null) return;
    final directory = File(path).parent.path;
    // A file opened with no folder open shows its folder in the explorer, so
    // the tree is never empty next to the file being edited. A folder the user
    // closed on purpose stays closed until they open one again.
    if (!_explorerAutoOpenSuppressed && File(path).existsSync()) {
      unawaited(_explorerService.openFolder(directory));
    }
    if (LspServerManager.containsPath(_lspManager.workspaceRoot, directory)) {
      return;
    }
    await _lspManager.rebase(directory);
  }

  /// Re-roots the servers after the project folder changed, then re-opens the
  /// active document on the new server.
  Future<void> _rebaseServersAndResync() async {
    await _lspManager.rebase(_languageServerRoot());
    if (!mounted) return;
    await _syncLanguageServer(
      _fileService.currentFilePath,
      _fileService.fileContent,
    );
  }

  void _toggleFileExplorer() {
    PanelFx.watch();
    setState(() {
      _showFileExplorer = !_showFileExplorer;
    });
  }

  /// Whether the bottom area is open: the Console, or a docked Live Values
  /// pane that the visualizer keeps on screen.
  bool get _bottomOpen =>
      _showConsole || (_liveValues.isOpen && _liveValues.isDocked);

  void _toggleConsole() {
    PanelFx.watch();
    if (_bottomOpen) {
      if (_liveValues.isDocked) _liveValues.hide();
      setState(() => _showConsole = false);
      _keepShortcutsAlive();
    } else {
      setState(() => _showConsole = true);
    }
  }

  /// View > Toggle Diagnostics: shows that tab, or closes the bottom area when
  /// it is already on screen.
  void _toggleDiagnostics() {
    final layout = _panelLayoutKey.currentState;
    if (_bottomOpen && (layout?.isDiagnosticsTabSelected ?? false)) {
      _toggleConsole();
      return;
    }
    PanelFx.watch();
    setState(() => _showConsole = true);
    layout?.selectBottomTab(BottomTab.diagnostics);
  }

  /// A collapsed panel may have held the focus, and the shell's shortcuts only
  /// hear keys while the focus is inside the shell.
  void _keepShortcutsAlive() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_shellFocusNode.hasFocus) _shellFocusNode.requestFocus();
    });
  }

  /// A Run or debug session that starts re-opens a collapsed Console.
  void _revealConsole() {
    if (mounted && !_showConsole) {
      PanelFx.watch();
      setState(() => _showConsole = true);
    }
  }

  bool _debugWasActive = false;

  void _onDebugSessionChanged() {
    final active = _debugSessionActive;
    _reportTuxBusy();
    if (active && !_debugWasActive) _revealConsole();
    _debugWasActive = active;
  }

  Future<void> _handleSave() async {
    _flushPendingDocumentChange();
    await _fileService.saveCurrentFile();
    // A save can add or rename nothing (no create/rename in this task), but the
    // file's size and timestamp changed: re-read the expanded folders.
    final savedPath = _fileService.currentFilePath;
    if (savedPath != null && _explorerService.contains(savedPath)) {
      unawaited(_explorerService.refresh());
    }
    // The write changed the worktree: re-read the status (debounced).
    _gitController.refresh();
  }

  /// Cmd+Shift+S: Save As for the active tab.
  Future<void> _handleSaveAs() async {
    _flushPendingDocumentChange();
    final saved = await _fileService.saveFileAs(_fileService.fileContent);
    if (!saved) return;
    final savedPath = _fileService.currentFilePath;
    if (savedPath != null && _explorerService.contains(savedPath)) {
      unawaited(_explorerService.refresh());
    }
    _gitController.refresh();
  }

  /// File > "Open Folder..." / the explorer's empty-state button.
  Future<void> _handleOpenFolder() async {
    final path = await _explorerService.pickFolder();
    if (path == null) return;
    _explorerAutoOpenSuppressed = false;
    SessionService.instance.setOpenFolderPath(path);
    // The new project is the folder the servers must root themselves at before
    // the active buffer is opened on them again.
    await _rebaseServersAndResync();
  }

  /// A folder typed into the explorer's path bar (the panel already checked
  /// that it exists): same follow-up as the Open Folder dialog.
  Future<void> _handleOpenFolderPath(String path) async {
    await _explorerService.openFolder(path);
    _explorerAutoOpenSuppressed = false;
    SessionService.instance.setOpenFolderPath(path);
    await _rebaseServersAndResync();
  }

  /// File > "Close Folder": forgets the folder in this and the next session.
  void _handleCloseFolder() {
    _explorerAutoOpenSuppressed = true;
    _explorerService.closeFolder();
    SessionService.instance.setOpenFolderPath(null);
    // Back to the file's own folder (or the temp workspace).
    unawaited(_rebaseServersAndResync());
  }

  /// Double-click in the explorer: the one open path, with the size/binary
  /// guards in front of it.
  Future<void> _openFileFromExplorer(String path) async {
    final content = await _explorerService.readFileForOpen(path);
    if (content == null) {
      _dartRunnerService.emitOutput('Not opened: binary or too large');
      return;
    }
    _fileService.restoreFile(path, content);
  }

  /// The explorer renamed or moved [from] to [to]: open tabs follow the file.
  void _handleExplorerPathMoved(String from, String to) {
    _fileService.retargetTabs(from, to);
    _gitController.refresh();
  }

  /// The explorer is about to trash [path]: close its tabs first (asking about
  /// unsaved edits). Returns false when the user cancelled one of them.
  Future<bool> _handleExplorerBeforeDelete(String path) async {
    // Close from the last tab down, so the remaining indexes stay valid.
    final indexes = _fileService.tabIndexesUnder(path).reversed;
    for (final index in indexes) {
      if (!mounted) return false;
      final closed = await TabCloseGuard.confirmClose(
        context,
        fileService: _fileService,
        index: index,
      );
      if (!closed) return false;
    }
    _gitController.refresh();
    return true;
  }

  Future<void> _handleNewFile() async {
    _fileService.createNewFile();
  }

  Future<void> _handleRun() async {
    _flushPendingDocumentChange();
    // runActiveFile awaits [_dartRunnerService.beforeRun] (the save below).
    _dartRunnerService.runActiveFile(_fileService);
  }

  /// Run > Run with Memory Check: the same save and flush path as [_handleRun].
  void _handleRunWithMemoryCheck() {
    _flushPendingDocumentChange();
    _dartRunnerService.runActiveFile(_fileService, memoryCheck: true);
  }

  /// Opens [line] of the debugged file at [path] (a Console memory-check link or
  /// a Call Stack frame): activates its open tab (never opens another file) and
  /// jumps to the line once it is shown.
  void _openSourceLine(String path, int line) {
    final index = _fileService.openTabs.indexWhere(
      // An unsaved tab has no path; it is debugged and run under its name.
      (tab) => (tab.filePath ?? tab.fileName) == path,
    );
    if (index < 0) return;
    _fileService.switchTab(index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _editorKey.currentState?.goToLine(line);
    });
  }

  /// Python runs the file on disk, so an unsaved edit would be ignored and the
  /// old text would run. Every Run entry point saves first (this also formats).
  Future<void> _saveModifiedPythonBeforeRun() async {
    _flushPendingDocumentChange();
    final tab = _fileService.activeTab;
    if (tab != null &&
        tab.filePath != null &&
        tab.isModified &&
        tab.filePath!.toLowerCase().endsWith('.py')) {
      await _handleSave();
    }
  }

  /// Sends any document change the service's debounce still holds so Run/Debug
  /// and Save never operate on text the server has not seen yet.
  void _flushPendingDocumentChange() => _lspSync.flushPendingChange();

  void _handleUndo() {
    // Undo handled natively by platform/focused editor
  }

  /// Opens a file picked from the "Open Recent" section.
  Future<void> _openRecent(String path) async {
    final file = File(path);
    if (!file.existsSync()) {
      // The file moved or was deleted since it entered the MRU list.
      SessionService.instance.removeRecentFile(path);
      return;
    }
    try {
      _fileService.restoreFile(path, await file.readAsString());
    } on FileSystemException catch (e) {
      debugPrint('Could not open recent file $path: $e');
    }
  }

  /// Cmd+/: comments or uncomments the selected lines.
  void _handleToggleComment() {
    final selection = _codeController.selection;
    if (!selection.isValid) return;
    final result = toggleComment(
      text: _codeController.text,
      selectionStart: selection.start,
      selectionEnd: selection.end,
      filePath: _fileService.currentFilePath,
    );
    _codeController.value = TextEditingValue(
      text: result.text,
      selection: TextSelection(
        baseOffset: result.selectionStart,
        extentOffset: result.selectionEnd,
      ),
    );
  }

  /// Cmd+Shift+D: duplicates the current line (or the selected lines).
  void _handleDuplicateLine() {
    final selection = _codeController.selection;
    if (!selection.isValid) return;
    final result = duplicateLines(
      text: _codeController.text,
      selectionStart: selection.start,
      selectionEnd: selection.end,
    );
    _codeController.value = TextEditingValue(
      text: result.text,
      selection: TextSelection(
        baseOffset: result.selectionStart,
        extentOffset: result.selectionEnd,
      ),
    );
  }

  /// Reopens only the parts of the previous session that are still useful: the
  /// File Explorer's folder and the recent-files list.
  ///
  /// Tabs are never replayed. An old `session.json` may still contain
  /// `openPaths`/`activePath`; it loads without error and simply has no effect,
  /// because a launch always starts on one empty **Untitled** editor.
  Future<void> _restoreSession() async {
    await SessionService.instance.load();
    if (!mounted) return;

    // Re-open the explorer's folder only when it still exists.
    final folder = SessionService.instance.openFolderPath;
    if (folder != null && Directory(folder).existsSync()) {
      await _explorerService.openFolder(folder);
    }
    // Seed the Git segment with the folder that came back from the session
    // (the explorer may have opened it before the controller listened).
    _gitController.setExplorerFolder(_explorerService.rootPath);

    // Root the language servers at the restored project *before* the first
    // document is opened on them. This is the step that makes a Finder/Launchpad
    // launch behave like `flutter run`: without it the root is whatever
    // `Directory.current` holds, which launchd sets to `"/"`, and the server
    // spends minutes walking the filesystem instead of answering completion.
    await _lspManager.rebase(_languageServerRoot());

    // Always start empty: one Untitled buffer, whatever is on disk.
    _fileService.createNewFile();
    _persistSession();
  }

  /// Stores the open paths + active path, and keeps the MRU list fresh.
  ///
  /// Only writes when the tab set actually changed, so typing never touches the
  /// disk.
  void _persistSession() {
    final paths = [
      for (final tab in _fileService.openTabs)
        if (tab.filePath != null) tab.filePath!,
    ];
    final activePath = _fileService.currentFilePath;
    final signature = '${paths.join('|')}#$activePath';
    if (signature == _lastSessionSignature) return;
    _lastSessionSignature = signature;

    SessionService.instance.saveSession(
      openPaths: paths,
      activePath: activePath,
    );
    if (activePath != null) {
      SessionService.instance.addRecentFile(activePath);
    }
  }

  /// Cmd+L: asks for a line number and jumps there.
  Future<void> _handleGoToLine() async {
    final editor = _editorKey.currentState;
    if (editor == null) return;
    final line = await showGoToLineDialog(context, maxLines: editor.lineCount);
    if (line != null) editor.goToLine(line);
  }

  /// Sends an Edit command (toolbar, Edit menu) to the editor.
  void _runEditorCommand(EditorCommand command) =>
      _editorKey.currentState?.runEditCommand(command);

  /// Cmd+Y: macOS text fields only bind Cmd+Shift+Z for redo, so the shortcut
  /// the Edit menu shows is routed to the editor here (only while the editor
  /// has the focus, so Cmd+Y elsewhere never jumps into the code).
  void _handleRedo() {
    if (!HardwareKeyboard.instance.isMetaPressed) return;
    final editor = _editorKey.currentState;
    if (editor == null || !editor.hasEditorFocus) return;
    editor.runEditCommand(EditorCommand.redo);
  }

  /// Stops the running program and the debugger, like the toolbar's Stop.
  void _handleStop() {
    _dartRunnerService.stopExecution();
    _debuggerManager.activeDebugger.stopDebugging();
  }

  /// Moves [delta] tabs along the strip, wrapping at both ends.
  void _switchTabBy(int delta) {
    final count = _fileService.openTabs.length;
    if (count < 2) return;
    _fileService.switchTab((_fileService.activeTabIndex + delta) % count);
  }

  /// Runs a step key on the paused debugger. Like the toolbar's step buttons,
  /// it takes over from Animate.
  void _handleStep(Future<void> Function(BaseDebugger debugger) step) {
    final debugger = _debuggerManager.activeDebugger;
    if (debugger.state != DebugState.paused) return;
    _debugAnimator.pause();
    unawaited(step(debugger));
  }

  /// Runs the command of a key that bubbled up to the shell. A command's key
  /// stops here, so that no text field also acts on it.
  KeyEventResult _handleKey(KeyEvent event) {
    // A key typed in a Watch or Find field belongs to that field.
    final focused = FocusManager.instance.primaryFocus?.debugLabel;
    if (focused == kWatchFieldLabel || focused == kFindFieldLabel) {
      return KeyEventResult.ignored;
    }
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final command = ShortcutService.instance.commandFor(event);
    if (command != null) return _runCommand(command);
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isMetaPressed) {
      if (event.logicalKey == LogicalKeyboardKey.keyZ) {
        _handleUndo();
      } else if (event.logicalKey == LogicalKeyboardKey.keyY) {
        _handleRedo();
      }
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _runCommand(AppCommand command) {
    final editor = _editorKey.currentState;
    final settings = EditorSettingsService.instance;
    switch (command) {
      case AppCommand.newFile:
        _handleNewFile();
      case AppCommand.openFile:
        unawaited(_fileService.openFile());
      case AppCommand.openFolder:
        unawaited(_handleOpenFolder());
      case AppCommand.save:
        _handleSave();
      case AppCommand.saveAs:
        unawaited(_handleSaveAs());
      case AppCommand.closeTab:
        // Through the unsaved-changes guard.
        unawaited(_handleCloseTab());
      case AppCommand.nextTab:
        _switchTabBy(1);
      case AppCommand.previousTab:
        _switchTabBy(-1);
      case AppCommand.find:
        editor?.openFind();
      case AppCommand.replace:
        editor?.openFind(replace: true);
      case AppCommand.findNext:
        editor?.findNext();
      case AppCommand.findPrevious:
        editor?.findNext(backwards: true);
      case AppCommand.goToLine:
        unawaited(_handleGoToLine());
      case AppCommand.toggleComment:
        _handleToggleComment();
      case AppCommand.duplicateLine:
        // Without Cmd it belongs to the editor (the terminal uses Ctrl+D).
        if (!HardwareKeyboard.instance.isMetaPressed) {
          return KeyEventResult.ignored;
        }
        _handleDuplicateLine();
      case AppCommand.deleteLine:
      case AppCommand.moveLineUp:
      case AppCommand.moveLineDown:
        // Only the editor moves and deletes lines.
        return KeyEventResult.ignored;
      case AppCommand.triggerCompletion:
        editor?.triggerCompletionFromCommand();
      case AppCommand.toggleExplorer:
        _toggleFileExplorer();
        _keepShortcutsAlive();
      case AppCommand.toggleConsole:
        _toggleConsole();
      case AppCommand.fontIncrease:
        settings.increase();
      case AppCommand.fontDecrease:
        settings.decrease();
      case AppCommand.fontReset:
        settings.reset();
      case AppCommand.run:
        _handleRun();
      case AppCommand.stop:
        _handleStop();
      case AppCommand.toggleBreakpoint:
        editor?.toggleBreakpointAtCaret();
      case AppCommand.stepOver:
        _handleStep((debugger) => debugger.stepOver());
      case AppCommand.stepInto:
        _handleStep((debugger) => debugger.stepInto());
      case AppCommand.stepOut:
        _handleStep((debugger) => debugger.stepOut());
      case AppCommand.playPause:
        unawaited(MusicService.instance.togglePlay());
      case AppCommand.stopMusic:
        unawaited(MusicService.instance.stop());
      case AppCommand.previousSong:
        unawaited(MusicService.instance.previous());
      case AppCommand.nextSong:
        unawaited(MusicService.instance.next());
      case AppCommand.muteMusic:
        unawaited(MusicService.instance.toggleMute());
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      // Not `autofocus: true`: grabbing the keyboard here kept the editor from
      // ever being focused on launch (no caret, no typing). Key events still
      // reach this node because they bubble up from the focused editor.
      focusNode: _shellFocusNode,
      onKeyEvent: (node, event) => _handleKey(event),
      child: ListenableBuilder(
        // Rebuild on theme changes, when the active debugger swaps language, and
        // when the language server for the focused file changes.
        listenable: Listenable.merge([
          ThemeService.instance,
          _debuggerManager,
          _lspManager,
        ]),
        builder: (context, _) {
          return Scaffold(
            backgroundColor: ThemeService.instance.colors.background,
            body: SafeArea(
              child: PanelFxLayer(
                liveValues: _liveValues,
                child: PlayerDock(
                  // Always there, for the same reason as the editor's pattern.
                  child: LiveValuesDock(
                    controller: _liveValues,
                    debugger: _debuggerManager.activeDebugger,
                    child: CustomPaint(
                      painter: ThemeService.instance.colors.paper
                          ? PaperPainter(
                              ThemeService.instance.colors.background,
                            )
                          : null,
                      // Always there, so a theme change keeps the panels' state.
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: ThemeService.instance.colors.sideInset,
                        ),
                        child: Column(
                          children: [
                            RetroMenuBar(
                              onToggleFileExplorer: _toggleFileExplorer,
                              onToggleConsole: _toggleConsole,
                              onToggleDiagnostics: _toggleDiagnostics,
                              onRun: _handleRun,
                              onRunWithMemoryCheck: _handleRunWithMemoryCheck,
                              onStop: _handleStop,
                              fileService: _fileService,
                              analyzerService: _analyzerService,
                              dartRunnerService: _dartRunnerService,
                              codeEditorController: _codeController,
                              onCloseTab: () => unawaited(_handleCloseTab()),
                              onGoToLine: () => unawaited(_handleGoToLine()),
                              onFind: () => _editorKey.currentState?.openFind(),
                              onReplace: () => _editorKey.currentState
                                  ?.openFind(replace: true),
                              onFindNext: () =>
                                  _editorKey.currentState?.findNext(),
                              onFindPrevious: () => _editorKey.currentState
                                  ?.findNext(backwards: true),
                              onOpenRecent: (path) =>
                                  unawaited(_openRecent(path)),
                              onOpenFolder: () =>
                                  unawaited(_handleOpenFolder()),
                              onCloseFolder: _handleCloseFolder,
                              onTriggerCompletion: () => _editorKey.currentState
                                  ?.triggerCompletionFromCommand(),
                              onUndo: () =>
                                  _runEditorCommand(EditorCommand.undo),
                              onRedo: () =>
                                  _runEditorCommand(EditorCommand.redo),
                              debugger: _debuggerManager.activeDebugger,
                              animator: _debugAnimator,
                              liveValues: _liveValues,
                            ),
                            // NOTE: deliberately NOT `const` so their build() re-runs when
                            // the theme changes.
                            RetroToolbar(
                              onRun: _handleRun,
                              onUndo: () =>
                                  _runEditorCommand(EditorCommand.undo),
                              onRedo: () =>
                                  _runEditorCommand(EditorCommand.redo),
                              onCut: () => _runEditorCommand(EditorCommand.cut),
                              onCopy: () =>
                                  _runEditorCommand(EditorCommand.copy),
                              onPaste: () =>
                                  _runEditorCommand(EditorCommand.paste),
                              fileService: _fileService,
                              analyzerService: _analyzerService,
                              dartRunnerService: _dartRunnerService,
                              debugger: _debuggerManager.activeDebugger,
                              animator: _debugAnimator,
                              liveValues: _liveValues,
                            ),
                            Expanded(
                              child: PanelLayout(
                                key: _panelLayoutKey,
                                showFileExplorer: _showFileExplorer,
                                showConsole: _showConsole,
                                onToggleExplorer: _toggleFileExplorer,
                                onToggleConsole: _toggleConsole,
                                dartRunnerService: _dartRunnerService,
                                analyzerService: _analyzerService,
                                lspService: _lspService,
                                fileService: _fileService,
                                explorerService: _explorerService,
                                terminalService: _terminalService,
                                gitController: _gitController,
                                activeFilePath: _fileService.currentFilePath,
                                onOpenFile: (path) =>
                                    unawaited(_openFileFromExplorer(path)),
                                onOpenFolder: () =>
                                    unawaited(_handleOpenFolder()),
                                onOpenFolderPath: (path) =>
                                    unawaited(_handleOpenFolderPath(path)),
                                onExplorerPathMoved: _handleExplorerPathMoved,
                                onExplorerBeforeDelete:
                                    _handleExplorerBeforeDelete,
                                debugger: _debuggerManager.activeDebugger,
                                codeEditorController: _codeController,
                                editorKey: _editorKey,
                                onCaretChanged: _onCaretChanged,
                                liveValues: _liveValues,
                                watchService: _watchService,
                                bytesService: _bytesService,
                                onMemoryGoToLine: (line) =>
                                    _editorKey.currentState?.goToLine(line),
                                onOpenMemoryLine: _openSourceLine,
                                onOpenSourceLine: _openSourceLine,
                              ),
                            ),
                            // The margin keeps the bar a full rectangle inside the
                            // window's rounded bottom corners.
                            Container(
                              color: RetroColors.chrome,
                              padding: EdgeInsets.fromLTRB(
                                8 + ThemeService.instance.colors.leftInset,
                                2,
                                8,
                                8,
                              ),
                              child: RetroStatusBar(
                                positionText:
                                    'Ln $_caretLine, Col $_caretColumn',
                                analyzerService: _analyzerService,
                                lspService: _lspService,
                                gitController: _gitController,
                                onGitSegmentTap: _handleOpenSourceControlTab,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
