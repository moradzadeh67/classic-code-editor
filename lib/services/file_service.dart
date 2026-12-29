import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../models/language_config.dart';
import '../models/tab_file.dart';
import '../utils/asm_format.dart';
import '../utils/brace_indent.dart';
import '../utils/python_indent_repair.dart';
import 'tool_path_resolver.dart';

/// Reads the current bytes of a tab's file, or null when it is gone or
/// unreadable.
typedef TabDiskReader = Future<String?> Function(String path);

/// What [FileService.reloadTabsFromDisk] did to the open tabs.
class TabReloadResult {
  const TabReloadResult({
    this.reloaded = const <String>[],
    this.skipped = const <String>[],
  });

  /// Files whose tab was replaced with the content found on disk.
  final List<String> reloaded;

  /// Files that changed on disk but kept their unsaved edits in the editor.
  final List<String> skipped;

  /// Whether nothing changed on disk for any open file-backed tab.
  bool get isEmpty => reloaded.isEmpty && skipped.isEmpty;
}

class FileService extends ChangeNotifier {
  FileService({TabDiskReader? readTabFromDisk})
    : _readTabFromDisk = readTabFromDisk ?? _readFromDisk;

  /// How a tab's file is read back from disk.
  ///
  /// Injectable so a test can describe the disk with a map instead of real
  /// files: real I/O inside `testWidgets` leaves its future pending on the
  /// fake clock and hangs the test.
  final TabDiskReader _readTabFromDisk;

  /// The production reader: null when the file disappeared or cannot be read.
  static Future<String?> _readFromDisk(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      return await file.readAsString();
    } on FileSystemException catch (error) {
      debugPrint('Could not read $path: $error');
      return null;
    }
  }

  final List<TabFile> _openTabs = [];
  int _activeTabIndex = -1;

  List<TabFile> get openTabs => _openTabs;
  int get activeTabIndex => _activeTabIndex;

  TabFile? get activeTab =>
      (_activeTabIndex >= 0 && _activeTabIndex < _openTabs.length)
      ? _openTabs[_activeTabIndex]
      : null;

  String? get currentFilePath => activeTab?.filePath;

  String get fileName => activeTab?.fileName ?? 'Untitled';

  String get fileContent => activeTab?.content ?? '';

  bool get isModified => activeTab?.isModified ?? false;

  /// Language chosen on the active tab ("Auto" when nothing was picked).
  ///
  /// The choice belongs to the tab, not the app: switching tabs reads another
  /// tab's value, closing a tab drops it, and a new tab starts at Auto.
  String get activeLanguageOverride => activeTab?.languageOverride ?? 'Auto';

  /// Stores the toolbar dropdown value on the active tab (memory only).
  void setActiveLanguage(String language) {
    final tab = activeTab;
    if (tab == null || tab.languageOverride == language) return;
    tab.languageOverride = language;
    notifyListeners();
  }

  /// First free "Untitled", "Untitled 2", "Untitled 3", … name.
  ///
  /// Distinct names matter beyond the tab strip: the language servers address
  /// an unsaved buffer by a virtual document path derived from this name, so
  /// two buffers sharing it would overwrite each other's diagnostics.
  String _nextUntitledName() {
    final used = _openTabs.map((tab) => tab.fileName).toSet();
    if (!used.contains('Untitled')) return 'Untitled';
    var suffix = 2;
    while (used.contains('Untitled $suffix')) {
      suffix++;
    }
    return 'Untitled $suffix';
  }

  /// Creates a new untitled tab for editing, making it the active tab.
  void createNewFile() {
    _openTabs.add(TabFile(fileName: _nextUntitledName(), content: ''));
    _activeTabIndex = _openTabs.length - 1;
    notifyListeners();
  }

  Future<void> openFile() async {
    try {
      await FilePicker.skipEntitlementsChecks();
      final result = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['dart', 'c', 'cpp', 'py', 's'],
      );

      if (result != null && result.path != null) {
        final filePath = result.path!;
        final file = File(filePath);
        final content = await file.readAsString();
        openFilePath(filePath, content);
      }
    } catch (e) {
      debugPrint('Error opening file: $e');
    }
  }

  /// Opens a file from an already-resolved [filePath] and [content].
  ///
  /// Reuses an existing tab when the file is already open, otherwise appends
  /// a new one and makes it active. Exposed separately from [openFile] so it
  /// can be driven from tests without invoking the platform file picker.
  /// Re-opens a file that was open in the previous session (no picker, no
  /// dialog), reusing its tab when it is already open.
  void restoreFile(String filePath, String content) {
    openFilePath(filePath, content);
  }

  @visibleForTesting
  void openFilePath(String filePath, String content) {
    final name = filePath.split(RegExp(r'[\\/]')).last;

    // Check if file is already open
    final existingIndex = _openTabs.indexWhere(
      (tab) => tab.filePath == filePath,
    );
    if (existingIndex >= 0) {
      _activeTabIndex = existingIndex;
    } else {
      final newTab = TabFile(
        filePath: filePath,
        fileName: name,
        content: content,
      );
      _openTabs.add(newTab);
      _activeTabIndex = _openTabs.length - 1;
    }
    notifyListeners();
  }

  void closeTab(int index) {
    if (index < 0 || index >= _openTabs.length) return;

    _openTabs.removeAt(index);

    if (_openTabs.isEmpty) {
      _activeTabIndex = -1;
    } else if (_activeTabIndex >= index) {
      _activeTabIndex = (_activeTabIndex - 1).clamp(0, _openTabs.length - 1);
    }
    notifyListeners();
  }

  /// Indexes of the tabs showing [path] or a file inside the folder [path].
  List<int> tabIndexesUnder(String path) => <int>[
    for (var i = 0; i < _openTabs.length; i++)
      if (_isUnder(_openTabs[i].filePath, path)) i,
  ];

  static bool _isUnder(String? filePath, String path) =>
      filePath != null &&
      (filePath == path ||
          filePath.startsWith('$path${Platform.pathSeparator}'));

  /// Points every tab of [from] (a file, or any file inside the folder
  /// [from]) at its new place under [to], keeping unsaved edits.
  ///
  /// Called after the explorer renamed or moved an entry on disk.
  void retargetTabs(String from, String to) {
    var changed = false;
    for (var i = 0; i < _openTabs.length; i++) {
      final tab = _openTabs[i];
      final path = tab.filePath;
      if (!_isUnder(path, from)) continue;
      _openTabs[i] = tab.movedTo('$to${path!.substring(from.length)}');
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void switchTab(int index) {
    if (index >= 0 && index < _openTabs.length && index != _activeTabIndex) {
      _activeTabIndex = index;
      notifyListeners();
    }
  }

  /// Receives one Console line when a formatter is missing or rejects the
  /// file (the shell forwards it to the Console). Each problem is reported
  /// once per session, not on every save.
  ValueChanged<String>? onFormatWarning;

  final Set<String> _reportedFormatWarnings = {};

  /// Formatter command lines per language, tried in order until one runs.
  ///
  /// `clang-format` is not on PATH on a stock macOS; Xcode ships it behind
  /// `xcrun`. `black` may be installed as a module only (`pip3 install black`).
  static List<List<String>> _formatterCandidates(
    LanguageConfig config,
    String? filePath,
  ) {
    switch (config.extension) {
      case '.dart':
        // `dart` from PATH, NOT Platform.resolvedExecutable: inside a packaged
        // macOS app the latter is the app binary itself, so saving a .dart file
        // launched a second copy of the IDE (the empty black window).
        return [
          ['dart', 'format', '--output=show'],
        ];
      case '.c':
      case '.cpp':
        // --assume-filename picks the right language and lets a project's
        // own `.clang-format` win over the default LLVM style.
        final assume = '--assume-filename=${filePath ?? 'untitled.c'}';
        return [
          ['clang-format', assume],
          ['xcrun', 'clang-format', assume],
        ];
      case '.py':
        return [
          ['black', '-q', '-'],
          ['python3', '-m', 'black', '-q', '-'],
        ];
      default:
        return const [];
    }
  }

  static const Map<String, String> _formatterInstallHints = {
    '.c':
        'clang-format not found: install Xcode Command Line Tools '
        '(xcode-select --install).',
    '.cpp':
        'clang-format not found: install Xcode Command Line Tools '
        '(xcode-select --install).',
    '.py': 'Python formatter not found: install it with `pip3 install black`.',
    '.dart': 'dart not found on PATH: Dart files are saved unformatted.',
  };

  void _warnFormatOnce(String message) {
    if (!_reportedFormatWarnings.add(message)) return;
    debugPrint(message);
    onFormatWarning?.call(message);
  }

  /// Called when the formatter rejected a file even after the indentation
  /// repair (so the text was saved as typed). The argument is the file path.
  ValueChanged<String?>? onFormatRejected;

  bool _lastFormatRejected = false;

  Future<String> _formatCode(
    String content,
    String? filePath, {
    bool repaired = false,
  }) async {
    final config = LanguageConfig.fromExtension(filePath);
    // Assembly has no external formatter; ours only moves indentation.
    if (config.extension == '.s') return formatAsm(content);
    if (config.formatCommand == null) return content;
    if (!repaired) _lastFormatRejected = false;

    // `clang-format` accepts unbalanced code and mangles it, so its exit code
    // cannot be trusted here.
    final isC = config.extension == '.c' || config.extension == '.cpp';
    if (isC && !bracketsBalanced(content, dart: false)) {
      _warnFormatOnce(
        'Format on save: unmatched brackets, indented by braces only.',
      );
      return indentByBraces(content, dart: false);
    }

    // Found the way Run finds its tools: an app started from Finder, the Dock
    // or an IDE only has launchd's PATH (`/usr/bin:/bin:...`), so `dart` from
    // the Flutter SDK or a Homebrew `black` were invisible and every save
    // silently skipped formatting.
    final resolver = ToolPathResolver.instance;
    final environment = await resolver.processEnvironment();
    for (final command in _formatterCandidates(config, filePath)) {
      final executable = await resolver.find(command.first);
      if (executable == null) continue; // Not installed: try the next one.
      final Process process;
      try {
        process = await Process.start(
          executable,
          command.sublist(1),
          environment: environment,
        );
      } on ProcessException {
        continue; // Not runnable after all: try the next candidate.
      }
      process.stdin.write(content);
      await process.stdin.close();
      final results = await Future.wait([
        process.stdout.transform(utf8.decoder).join(),
        process.stderr.transform(utf8.decoder).join(),
      ]);
      final exitCode = await process.exitCode;
      if (exitCode == 0 && results[0].isNotEmpty) return results[0];

      final stderr = results[1];
      // `xcrun` / `python3 -m` exist even when the tool does not: move on.
      if (stderr.contains('unable to find utility') ||
          stderr.contains('No module named')) {
        continue;
      }
      // The formatter ran but rejected the code (usually a syntax error).
      // Python only: a slightly wrong indentation (one space too many, a
      // dedent that matches nothing) is repaired and handed back to the
      // formatter. The repair is kept only if the formatter accepts it.
      if (config.extension == '.py' && !repaired) {
        final fixed = PythonIndentRepair.repair(content);
        if (fixed != null) {
          final result = await _formatCode(fixed, filePath, repaired: true);
          if (!_lastFormatRejected) return result;
        }
      }
      _lastFormatRejected = true;
      onFormatRejected?.call(filePath);
      final firstLine = stderr.trim().split('\n').first;
      // Python's indentation is its syntax: keep the text exactly as typed.
      // The brace languages can still be indented.
      final python = config.extension == '.py';
      _warnFormatOnce(
        'Format on save ${python ? 'skipped' : 'indented by braces only'} '
        '(${command.join(' ')}): '
        '${firstLine.isEmpty ? 'exit code $exitCode' : firstLine}',
      );
      return python
          ? content
          : indentByBraces(content, dart: config.extension == '.dart');
    }

    final hint = _formatterInstallHints[config.extension];
    if (hint != null) _warnFormatOnce(hint);
    return content;
  }

  Future<void> saveCurrentFile() async {
    await saveFile(fileContent);
  }

  /// Saves the active tab. Returns false when the user cancelled the Save As
  /// dialog or the write failed, so callers can treat it as "not saved".
  Future<bool> saveFile(String content) async {
    final tab = activeTab;
    if (tab == null) return false;
    if (tab.filePath == null) return saveFileAs(content);

    try {
      final formattedContent = await _formatCode(content, tab.filePath);
      final file = File(tab.filePath!);
      await file.writeAsString(formattedContent);

      // Update tab with new content and sync originalContent
      _openTabs[_activeTabIndex] = TabFile(
        filePath: tab.filePath,
        fileName: tab.fileName,
        content: formattedContent,
        languageOverride: tab.languageOverride,
      );
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error saving file: $e');
      return false;
    }
  }

  /// Saves tab [index] to its own path without changing the active tab.
  ///
  /// Untitled tabs fall back to Save As (which needs the native dialog and
  /// therefore acts on the active tab). Used by the unsaved-changes guard.
  Future<bool> saveTab(int index) async {
    if (index < 0 || index >= _openTabs.length) return false;
    final tab = _openTabs[index];
    if (tab.filePath == null) {
      switchTab(index);
      return saveFileAs(tab.content);
    }

    try {
      final filePath = tab.filePath!;
      final formattedContent = await _formatCode(tab.content, filePath);
      await File(filePath).writeAsString(formattedContent);
      _openTabs[index] = TabFile(
        filePath: filePath,
        fileName: tab.fileName,
        content: formattedContent,
        languageOverride: tab.languageOverride,
      );
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error saving file: $e');
      return false;
    }
  }

  /// Returns false when the user cancelled the native save dialog.
  Future<bool> saveFileAs(String content) async {
    try {
      // Let the current frame (and any dialog that is closing) finish before the
      // native panel is shown: opening it mid-frame is what produced the empty
      // black window on macOS.
      await Future<void>.delayed(Duration.zero);
      await FilePicker.skipEntitlementsChecks();

      // Show the native save dialog FIRST, before spawning any subprocess
      // (e.g. the formatter), so there is no black overlay on macOS.
      //
      // file_picker 13.x writes [bytes] itself at the chosen destination; the
      // formatted content is written back over it right after.
      //
      // No extension filter on purpose: with a custom filter the macOS save
      // panel opened its own un-themed window that rendered black. The
      // suggested file name still carries the right extension.
      final tab = activeTab;
      final savedUri = await FilePicker.saveFile(
        dialogTitle: 'Save File As',
        fileName: tab == null
            ? 'Untitled.c'
            : LanguageConfig.suggestedSaveName(tab, content),
        bytes: utf8.encode(content),
      );
      final path = savedUri?.toFilePath();
      if (path == null) return false;
      // Only format/write once the user has chosen a destination.
      final formattedContent = await _formatCode(content, path);
      final fileName = path.split(RegExp(r'[\\/]')).last;
      final file = File(path);
      await file.writeAsString(formattedContent);
      // If active tab exists, update it or add new
      if (_activeTabIndex >= 0 && _activeTabIndex < _openTabs.length) {
        _openTabs[_activeTabIndex] = TabFile(
          filePath: path,
          fileName: fileName,
          content: formattedContent,
          languageOverride: _openTabs[_activeTabIndex].languageOverride,
        );
      } else {
        final newTab = TabFile(
          filePath: path,
          fileName: fileName,
          content: formattedContent,
        );
        _openTabs.add(newTab);
        _activeTabIndex = _openTabs.length - 1;
      }
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error saving file as: $e');
      return false;
    }
  }

  void updateContent(String newContent) {
    final tab = activeTab;
    if (tab != null && tab.content != newContent) {
      tab.content = newContent;
      notifyListeners();
    }
  }

  /// Reloads tab at [index] with [newContent] from disk, resetting originalContent.
  void reloadTabFromDisk(int index, String newContent) {
    if (index < 0 || index >= _openTabs.length) return;
    final tab = _openTabs[index];
    _openTabs[index] = TabFile(
      filePath: tab.filePath,
      fileName: tab.fileName,
      content: newContent,
      languageOverride: tab.languageOverride,
    );
    notifyListeners();
  }

  /// Reloads every open file-backed tab whose content changed on disk.
  ///
  /// Called by the Git operations that rewrite the working tree (a pull). A
  /// tab without unsaved edits takes the new content; a tab with unsaved edits
  /// is left exactly as the user typed it and reported in
  /// [TabReloadResult.skipped], so the caller warns instead of silently
  /// discarding the user's work. A path that disappeared from disk is left
  /// alone too: closing the user's tab is not this method's decision.
  Future<TabReloadResult> reloadTabsFromDisk() async {
    final reloaded = <String>[];
    final skipped = <String>[];
    for (var index = 0; index < _openTabs.length; index++) {
      final path = _openTabs[index].filePath;
      if (path == null) continue;
      final diskContent = await _readTabFromDisk(path);
      if (diskContent == null) continue;
      final tab = _openTabs[index];
      if (diskContent == tab.content) continue;
      if (tab.isModified) {
        skipped.add(path);
      } else {
        reloadTabFromDisk(index, diskContent);
        reloaded.add(path);
      }
    }
    return TabReloadResult(reloaded: reloaded, skipped: skipped);
  }
}
