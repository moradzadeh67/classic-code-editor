import 'dart:async';
import 'dart:ui' show AppExitType;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';

import '../../services/base_debugger.dart';
import '../../services/dart_runner_service.dart';
import '../../services/debug_animator.dart';
import '../../services/file_service.dart';
import '../../services/analyzer_service.dart';
import '../../models/language_config.dart';
import '../../services/shortcut_service.dart';
import '../../services/theme_service.dart';
import '../../utils/shortcut_registry.dart';
import '../retro/shortcuts_dialog.dart';
import '../../models/syntax_scheme.dart';
import '../../services/editor_settings_service.dart';
import '../../services/session_service.dart';
import '../../utils/line_edit.dart';
import '../../utils/toggle_comment.dart';
import '../retro/retro_colors.dart';
import '../retro/retro_theme.dart';
import '../retro/base_converter_dialog.dart';
import '../retro/retro_border.dart';
import '../retro/retro_about_dialog.dart';
import '../retro/retro_input_dialog.dart';
import '../debugger/live_values_controller.dart';
import '../editor/editor_metrics.dart';
import '../player/mini_player_bar.dart';
import 'retro_menu_item.dart';
import 'theme_menu.dart';
import 'retro_toolbar.dart';

class RetroMenuBar extends StatelessWidget {
  final VoidCallback? onToggleFileExplorer;
  final VoidCallback? onToggleConsole;
  final VoidCallback? onToggleDiagnostics;
  final VoidCallback? onRun;

  /// Run > Run with Memory Check (C and C++ only).
  final VoidCallback? onRunWithMemoryCheck;
  final VoidCallback? onStop;

  /// Closes the active tab through the unsaved-changes guard.
  final VoidCallback? onCloseTab;

  /// Opens the retro "Go to Line" prompt (Cmd+L).
  final VoidCallback? onGoToLine;
  final VoidCallback? onFind;
  final VoidCallback? onReplace;
  final VoidCallback? onFindNext;
  final VoidCallback? onFindPrevious;

  /// Opens a file from the "Open Recent" section of the File menu.
  final ValueChanged<String>? onOpenRecent;

  /// File > "Open Folder..." (Cmd+Shift+O).
  final VoidCallback? onOpenFolder;

  /// File > "Close Folder".
  final VoidCallback? onCloseFolder;
  final VoidCallback? onTriggerCompletion;

  /// Edit > Undo / Redo: the same undo history as `Cmd+Z` in the editor.
  final VoidCallback? onUndo;
  final VoidCallback? onRedo;
  final FileService? fileService;
  final AnalyzerService? analyzerService;
  final DartRunnerService? dartRunnerService;
  final CodeController? codeEditorController;

  /// The active tab's debugger and the animator for `Run > Animate`.
  final BaseDebugger? debugger;
  final DebugAnimator? animator;

  /// View > Live Values: shows or hides the Live Values pane.
  final LiveValuesController? liveValues;

  const RetroMenuBar({
    super.key,
    this.onToggleFileExplorer,
    this.onToggleConsole,
    this.onToggleDiagnostics,
    this.onRun,
    this.onRunWithMemoryCheck,
    this.onStop,
    this.onCloseTab,
    this.onGoToLine,
    this.onFind,
    this.onReplace,
    this.onFindNext,
    this.onFindPrevious,
    this.onOpenRecent,
    this.onOpenFolder,
    this.onCloseFolder,
    this.fileService,
    this.analyzerService,
    this.dartRunnerService,
    this.codeEditorController,
    this.onTriggerCompletion,
    this.onUndo,
    this.onRedo,
    this.debugger,
    this.animator,
    this.liveValues,
  });

  /// Whether the active tab resolves to C or C++, the two languages the memory
  /// check covers. Same resolver as Run, so the tab's own language choice counts.
  bool _memoryCheckAvailable() {
    if (fileService == null) return false;
    final extension = LanguageConfig.resolveTab(fileService!.activeTab)
        .language
        .extension;
    return extension == '.c' || extension == '.cpp';
  }

  /// The Run path used when no shell callback is given: save first (the same
  /// `beforeRun` hook as the toolbar), then run the active tab.
  Future<void> _runFromMenu({required bool memoryCheck}) async {
    if (dartRunnerService == null || fileService == null) return;
    await dartRunnerService!.beforeRun?.call();
    final path = fileService!.currentFilePath;
    final content = fileService!.activeTab?.content ?? fileService!.fileContent;
    if (content.isNotEmpty) {
      debugPrint('Run menu clicked, executing code...');
      dartRunnerService!.runCode(
        path,
        content,
        preferredLanguage: fileService!.activeTab?.languageOverride ?? 'Auto',
        memoryCheck: memoryCheck,
      );
    }
  }

  /// `Run > Animate` / `Pause Animation`.
  void _toggleAnimation() {
    final animator = this.animator;
    final debugger = this.debugger;
    if (animator == null || debugger == null) return;
    if (animator.isAnimating) {
      animator.pause();
      return;
    }
    animator.start(
      debugger,
      startSession: () => RetroToolbar.startDebugSession(
        debugger: debugger,
        fileService: fileService,
        dartRunnerService: dartRunnerService,
        animated: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The File menu shows the MRU list, so rebuild when the session changes.
    return ListenableBuilder(
      listenable: SessionService.instance,
      builder: (context, _) => Container(
        // The chalk board's bar has 2 px more above its titles, 3 below.
        height: ThemeService.instance.colors.frame.chalk ? 45 : 40,
        decoration: RetroBorder.bar(backgroundColor: RetroColors.panel),
        padding: EdgeInsets.only(
          left: 4 + ThemeService.instance.colors.leftInset,
          right: 4,
          top: ThemeService.instance.colors.frame.chalk ? 2 : 0,
          bottom: ThemeService.instance.colors.frame.chalk ? 3 : 0,
        ),
        child: Row(
          children: [
            _buildMenuHeader(
              context: context,
              label: 'File',
              items: _fileMenuItems,
              onSelected: (value) {
                if (value == 'open') {
                  fileService?.openFile();
                } else if (value == 'save') {
                  if (fileService != null) {
                    fileService!.saveFile(fileService!.fileContent);
                  }
                } else if (value == 'save_as') {
                  if (fileService != null) {
                    fileService!.saveFileAs(fileService!.fileContent);
                  }
                } else if (value == 'new') {
                  fileService?.createNewFile();
                } else if (value == 'close_tab') {
                  onCloseTab?.call();
                } else if (value == 'open_folder') {
                  onOpenFolder?.call();
                } else if (value == 'close_folder') {
                  onCloseFolder?.call();
                } else if (value == 'clear_recent') {
                  SessionService.instance.clearRecentFiles();
                } else if (value.startsWith('recent_')) {
                  final index = int.tryParse(value.substring('recent_'.length));
                  final recents = SessionService.instance.recentFiles;
                  if (index != null && index < recents.length) {
                    onOpenRecent?.call(recents[index]);
                  }
                } else if (value == 'exit') {
                  // Asking the engine for a *cancelable* exit routes through
                  // AppLifecycleListener.onExitRequested, i.e. the same guard.
                  unawaited(
                    ServicesBinding.instance.exitApplication(
                      AppExitType.cancelable,
                    ),
                  );
                }
              },
            ),
            _buildMenuHeader(
              context: context,
              label: 'Edit',
              items: () => <PopupMenuEntry<String>>[
                RetroMenuItem<String>(
                  value: 'undo',
                  label: 'Undo',
                  shortcut: 'Cmd + Z',
                ),
                RetroMenuItem<String>(
                  value: 'redo',
                  label: 'Redo',
                  shortcut: 'Cmd + Y',
                ),
                RetroMenuSeparator<String>(),
                RetroMenuItem<String>(
                  value: 'cut',
                  label: 'Cut',
                  shortcut: 'Cmd + X',
                ),
                RetroMenuItem<String>(
                  value: 'copy',
                  label: 'Copy',
                  shortcut: 'Cmd + C',
                ),
                RetroMenuItem<String>(
                  value: 'paste',
                  label: 'Paste',
                  shortcut: 'Cmd + V',
                ),
                RetroMenuSeparator<String>(),
                RetroMenuItem<String>(
                  value: 'select_all',
                  label: 'Select All',
                  shortcut: 'Cmd + A',
                ),
                RetroMenuItem<String>(
                  value: 'find',
                  label: 'Find',
                  shortcut: ShortcutService.instance.label(AppCommand.find),
                ),
                RetroMenuItem<String>(
                  value: 'find_next',
                  label: 'Find Next',
                  shortcut: ShortcutService.instance.label(AppCommand.findNext),
                ),
                RetroMenuItem<String>(
                  value: 'find_previous',
                  label: 'Find Previous',
                  shortcut: ShortcutService.instance.label(
                    AppCommand.findPrevious,
                  ),
                ),
                RetroMenuItem<String>(
                  value: 'replace',
                  label: 'Replace',
                  shortcut: ShortcutService.instance.label(AppCommand.replace),
                ),
                RetroMenuItem<String>(
                  value: 'go_to_line',
                  label: 'Go to Line',
                  shortcut: ShortcutService.instance.label(AppCommand.goToLine),
                ),
                RetroMenuItem<String>(
                  value: 'trigger_completion',
                  label: 'Trigger Completion',
                  shortcut: ShortcutService.instance.label(
                    AppCommand.triggerCompletion,
                  ),
                ),
                RetroMenuItem<String>(
                  value: 'toggle_comment',
                  label: 'Toggle Comment',
                  shortcut: ShortcutService.instance.label(
                    AppCommand.toggleComment,
                  ),
                ),
                RetroMenuItem<String>(
                  value: 'duplicate_line',
                  label: 'Duplicate Line',
                  shortcut: ShortcutService.instance.label(
                    AppCommand.duplicateLine,
                  ),
                ),
              ],
              onSelected: (value) {
                if (value == 'undo') {
                  onUndo?.call();
                } else if (value == 'redo') {
                  onRedo?.call();
                } else if (value == 'cut') {
                  _cutSelectedText();
                } else if (value == 'copy') {
                  _copySelectedText();
                } else if (value == 'paste') {
                  _pasteText();
                } else if (value == 'select_all') {
                  _selectAllText();
                } else if (value == 'find') {
                  onFind?.call();
                } else if (value == 'find_next') {
                  onFindNext?.call();
                } else if (value == 'find_previous') {
                  onFindPrevious?.call();
                } else if (value == 'replace') {
                  onReplace?.call();
                } else if (value == 'go_to_line') {
                  onGoToLine?.call();
                } else if (value == 'trigger_completion') {
                  onTriggerCompletion?.call();
                } else if (value == 'toggle_comment') {
                  _toggleComment();
                } else if (value == 'duplicate_line') {
                  _duplicateLine();
                }
              },
            ),
            _buildMenuHeader(
              context: context,
              label: 'View',
              items: () => <PopupMenuEntry<String>>[
                // First, because this menu is taller than a small window. The
                // themes are one row that opens their own list; the label names
                // the live theme, so this row is intentionally not const.
                RetroMenuItem<String>(
                  value: 'theme_menu',
                  label:
                      'Theme... '
                      '(${ThemeService.instance.currentTheme.shortName})',
                ),
                const RetroMenuSeparator<String>(),
                RetroMenuItem<String>(
                  value: 'toggle_explorer',
                  label: 'Toggle File Explorer',
                  shortcut: ShortcutService.instance.label(
                    AppCommand.toggleExplorer,
                  ),
                ),
                RetroMenuItem<String>(
                  value: 'toggle_console',
                  label: 'Toggle Console',
                  shortcut: ShortcutService.instance.label(
                    AppCommand.toggleConsole,
                  ),
                ),
                const RetroMenuItem<String>(
                  value: 'toggle_diagnostics',
                  label: 'Toggle Diagnostics',
                ),
                if (liveValues != null)
                  RetroMenuItem<String>(
                    value: 'toggle_live_values',
                    label: 'Live Values',
                    checked: liveValues!.isOpen,
                  ),
                // Rule 8: the check mark follows the live setting.
                RetroMenuItem<String>(
                  value: 'toggle_tux',
                  label: 'Tux Status Monitor',
                  checked: EditorSettingsService.instance.showTuxMonitor,
                ),
                const RetroMenuSeparator<String>(),
                RetroMenuItem<String>(
                  value: 'font_increase',
                  label: 'Increase Font Size',
                  shortcut: ShortcutService.instance.label(
                    AppCommand.fontIncrease,
                  ),
                ),
                RetroMenuItem<String>(
                  value: 'font_decrease',
                  label: 'Decrease Font Size',
                  shortcut: ShortcutService.instance.label(
                    AppCommand.fontDecrease,
                  ),
                ),
                RetroMenuItem<String>(
                  value: 'font_reset',
                  label: 'Reset Font Size',
                  shortcut: ShortcutService.instance.label(
                    AppCommand.fontReset,
                  ),
                ),
                // Pick a size directly: one-click preset buttons plus a field
                // for any whole size, in one prompt, so the View menu stays
                // short. The size is shared by all five fonts. The label shows
                // the live size, so it is built when the popup opens (Rule 9).
                RetroMenuItem<String>(
                  value: 'font_size_prompt',
                  label:
                      'Font Size... '
                      '(${EditorSettingsService.instance.fontSize.toInt()})',
                ),
                const RetroMenuSeparator<String>(),
                const RetroMenuItem<String>(
                  value: 'console_font_increase',
                  label: 'Increase Console Font Size',
                ),
                const RetroMenuItem<String>(
                  value: 'console_font_decrease',
                  label: 'Decrease Console Font Size',
                ),
                const RetroMenuItem<String>(
                  value: 'console_font_reset',
                  label: 'Reset Console Font Size',
                ),
                const RetroMenuSeparator<String>(),
                // Rule 8: the check mark depends on the live font choice, so
                // these rows are intentionally not const.
                // One row per EditorFontFamily, in enum order; the value is
                // `font_<persisted id>`.
                for (final family in EditorFontFamily.values)
                  RetroMenuItem<String>(
                    value: 'font_${family.id}',
                    label: 'Font: ${family.label}',
                    checked:
                        EditorSettingsService.instance.fontFamily == family,
                  ),
                RetroMenuSeparator<String>(),
                // A non-selectable group label, then the two schemes. Rule 8:
                // the check mark depends on the live setting, so these rows are
                // intentionally not const.
                const RetroMenuItem<String>(
                  value: 'syntax_header',
                  label: 'Syntax Colors',
                  enabled: false,
                ),
                for (final scheme in SyntaxScheme.values)
                  RetroMenuItem<String>(
                    value: 'syntax_${scheme.id}',
                    label: scheme.label,
                    checked:
                        EditorSettingsService.instance.syntaxScheme == scheme,
                  ),
              ],
              onSelected: (value) {
                if (value == 'toggle_explorer') {
                  onToggleFileExplorer?.call();
                } else if (value == 'toggle_console') {
                  onToggleConsole?.call();
                } else if (value == 'toggle_diagnostics') {
                  onToggleDiagnostics?.call();
                } else if (value == 'toggle_live_values') {
                  liveValues?.toggle();
                } else if (value == 'toggle_tux') {
                  EditorSettingsService.instance.setShowTuxMonitor(
                    !EditorSettingsService.instance.showTuxMonitor,
                  );
                } else if (value == 'font_increase') {
                  EditorSettingsService.instance.increase();
                } else if (value == 'font_decrease') {
                  EditorSettingsService.instance.decrease();
                } else if (value == 'font_reset') {
                  EditorSettingsService.instance.reset();
                } else if (value == 'font_size_prompt') {
                  _promptFontSize(context);
                } else if (value == 'console_font_increase') {
                  EditorSettingsService.instance.increaseConsole();
                } else if (value == 'console_font_decrease') {
                  EditorSettingsService.instance.decreaseConsole();
                } else if (value == 'console_font_reset') {
                  EditorSettingsService.instance.resetConsole();
                } else if (EditorFontFamily.values.any(
                  (family) => value == 'font_${family.id}',
                )) {
                  EditorSettingsService.instance.setFontFamily(
                    EditorFontFamily.fromId(value.substring('font_'.length)),
                  );
                } else if (SyntaxScheme.values.any(
                  (scheme) => value == 'syntax_${scheme.id}',
                )) {
                  EditorSettingsService.instance.setSyntaxScheme(
                    SyntaxScheme.fromId(value.substring('syntax_'.length)),
                  );
                } else if (value == 'theme_menu') {
                  showThemeMenu(
                    context,
                    const RelativeRect.fromLTRB(96, 24, 96, 0),
                  );
                }
              },
            ),
            _buildMenuHeader(
              context: context,
              label: 'Run',
              // Built when the popup opens, so the Animate label and the speed
              // check mark are always live.
              items: () => <PopupMenuEntry<String>>[
                RetroMenuItem<String>(
                  value: 'run',
                  label: 'Run',
                  shortcut: ShortcutService.instance.label(AppCommand.run),
                ),
                RetroMenuItem<String>(
                  value: 'run_memory',
                  label: 'Run with Memory Check',
                  enabled: _memoryCheckAvailable(),
                ),
                RetroMenuItem<String>(
                  value: 'stop',
                  label: 'Stop',
                  shortcut: ShortcutService.instance.label(AppCommand.stop),
                ),
                if (animator != null) ...[
                  const RetroMenuSeparator<String>(),
                  RetroMenuItem<String>(
                    value: 'animate',
                    label: animator!.isAnimating
                        ? 'Pause Animation'
                        : 'Animate',
                    enabled: debugger?.supportsAnimation ?? false,
                  ),
                  for (final speed in AnimationSpeed.values)
                    RetroMenuItem<String>(
                      value: 'animate_speed_${speed.id}',
                      label: 'Speed: ${speed.label}',
                      checked: animator!.speed == speed,
                    ),
                ],
              ],
              onSelected: (value) async {
                if (value == 'run') {
                  if (onRun != null) {
                    onRun!();
                  } else {
                    await _runFromMenu(memoryCheck: false);
                  }
                } else if (value == 'run_memory') {
                  if (onRunWithMemoryCheck != null) {
                    onRunWithMemoryCheck!();
                  } else {
                    await _runFromMenu(memoryCheck: true);
                  }
                } else if (value == 'animate') {
                  _toggleAnimation();
                } else if (value.startsWith('animate_speed_')) {
                  final id = value.substring('animate_speed_'.length);
                  for (final speed in AnimationSpeed.values) {
                    if (speed.id == id) animator?.setSpeed(speed);
                  }
                } else if (value == 'stop') {
                  if (onStop != null) {
                    onStop!();
                  } else {
                    dartRunnerService?.stopExecution();
                  }
                }
              },
            ),
            _buildMenuHeader(
              context: context,
              label: 'Tools',
              items: () => const <PopupMenuEntry<String>>[
                RetroMenuItem<String>(
                  value: 'run_analysis',
                  label: 'Run Analysis',
                ),
                RetroMenuItem<String>(
                  value: 'base_converter',
                  label: 'Base Converter...',
                ),
                RetroMenuItem<String>(
                  value: 'customize_shortcuts',
                  label: 'Customize Shortcuts...',
                ),
              ],
              onSelected: (value) {
                if (value == 'run_analysis') {
                  final path = fileService?.currentFilePath;
                  if (path != null) {
                    analyzerService?.analyzeFile(path);
                  }
                } else if (value == 'base_converter') {
                  showBaseConverterDialog(context);
                } else if (value == 'customize_shortcuts') {
                  showShortcutsDialog(context);
                }
              },
            ),
            _buildMenuHeader(
              context: context,
              label: 'Help',
              items: () => const <PopupMenuEntry<String>>[
                RetroMenuItem<String>(
                  value: 'about',
                  label: 'About Classic Code Editor',
                ),
                RetroMenuItem<String>(
                  value: 'shortcuts',
                  label: 'Keyboard Shortcuts',
                ),
                RetroMenuItem<String>(
                  value: 'system',
                  label: 'System & Tech Info',
                ),
              ],
              onSelected: (value) {
                if (value == 'about') {
                  showRetroAboutDialog(context, initialTab: 0);
                } else if (value == 'shortcuts') {
                  showRetroAboutDialog(context, initialTab: 1);
                } else if (value == 'system') {
                  showRetroAboutDialog(context, initialTab: 2);
                }
              },
            ),
            // The mini music player sits at the right end, magnified, and
            // shrinks rather than overflow a narrow window.
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: SizedBox(
                  height: miniPlayerHeight() * kMiniPlayerScale,
                  child: FittedBox(
                    alignment: Alignment.centerRight,
                    child: MiniPlayerBar(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// File menu, including the numbered "Open Recent" section.
  ///
  /// The list is read while the menu is built (and the bar rebuilds whenever
  /// the session changes), so there is no nested popup: exactly the classic
  /// numbered MRU block, then "Clear Recent Files", then Exit.
  List<PopupMenuEntry<String>> _fileMenuItems() {
    final recents = SessionService.instance.recentFiles;
    return <PopupMenuEntry<String>>[
      RetroMenuItem<String>(
        value: 'new',
        label: 'New File',
        shortcut: ShortcutService.instance.label(AppCommand.newFile),
      ),
      RetroMenuItem<String>(
        value: 'open',
        label: 'Open File',
        shortcut: ShortcutService.instance.label(AppCommand.openFile),
      ),
      RetroMenuItem<String>(
        value: 'open_folder',
        label: 'Open Folder...',
        shortcut: ShortcutService.instance.label(AppCommand.openFolder),
      ),
      const RetroMenuItem<String>(value: 'close_folder', label: 'Close Folder'),
      RetroMenuItem<String>(
        value: 'save',
        label: 'Save',
        shortcut: ShortcutService.instance.label(AppCommand.save),
      ),
      RetroMenuItem<String>(
        value: 'save_as',
        label: 'Save As',
        shortcut: ShortcutService.instance.label(AppCommand.saveAs),
      ),
      RetroMenuItem<String>(
        value: 'close_tab',
        label: 'Close Tab',
        shortcut: ShortcutService.instance.label(AppCommand.closeTab),
      ),
      const RetroMenuSeparator<String>(),
      if (recents.isEmpty)
        const RetroMenuItem<String>(
          value: 'no_recent',
          label: '(No recent files)',
          enabled: false,
        )
      else ...[
        for (var i = 0; i < recents.length; i++)
          RetroMenuItem<String>(
            value: 'recent_$i',
            label: '${i + 1}  ${recents[i].split(RegExp(r'[\\/]')).last}',
          ),
        const RetroMenuItem<String>(
          value: 'clear_recent',
          label: 'Clear Recent Files',
        ),
      ],
      const RetroMenuSeparator<String>(),
      const RetroMenuItem<String>(value: 'exit', label: 'Exit'),
    ];
  }

  /// Selects the whole buffer (same action as the editor's own Cmd+A).
  void _selectAllText() {
    final controller = codeEditorController;
    if (controller == null) return;
    controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: controller.text.length,
    );
  }

  /// Adds or removes the language's line comment on the selected lines.
  void _toggleComment() {
    final controller = codeEditorController;
    if (controller == null) return;
    final selection = controller.selection;
    final start = selection.isValid ? selection.start : 0;
    final end = selection.isValid ? selection.end : 0;

    final result = toggleComment(
      text: controller.text,
      selectionStart: start,
      selectionEnd: end,
      filePath: fileService?.currentFilePath,
    );
    controller.value = TextEditingValue(
      text: result.text,
      selection: TextSelection(
        baseOffset: result.selectionStart,
        extentOffset: result.selectionEnd,
      ),
    );
  }

  /// Duplicates the current line (or selected lines) right below itself.
  void _duplicateLine() {
    final controller = codeEditorController;
    if (controller == null) return;
    final selection = controller.selection;
    final start = selection.isValid ? selection.start : 0;
    final end = selection.isValid ? selection.end : 0;

    final result = duplicateLines(
      text: controller.text,
      selectionStart: start,
      selectionEnd: end,
    );
    controller.value = TextEditingValue(
      text: result.text,
      selection: TextSelection(
        baseOffset: result.selectionStart,
        extentOffset: result.selectionEnd,
      ),
    );
  }

  void _copySelectedText() async {
    final controller = codeEditorController;
    if (controller == null) return;
    final selectedText = controller.selection.textInside(controller.text);
    if (selectedText.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: selectedText));
    }
  }

  void _cutSelectedText() async {
    final controller = codeEditorController;
    if (controller == null || !controller.selection.isValid) return;
    final selectedText = controller.selection.textInside(controller.text);
    if (selectedText.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: selectedText));
      final buffer = controller.text;
      final start = controller.selection.start;
      final end = controller.selection.end;
      if (start >= 0 && end >= start && end <= buffer.length) {
        final newText = buffer.substring(0, start) + buffer.substring(end);
        controller.value = TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: start),
        );
      }
    }
  }

  void _pasteText() async {
    final controller = codeEditorController;
    if (controller == null) return;
    final data = await Clipboard.getData('text/plain');
    if (data?.text != null) {
      final buffer = controller.text;
      final start = controller.selection.start;
      final end = controller.selection.end;
      if (start < 0 || end < start) return;
      final newText =
          buffer.substring(0, start) +
          data!.text! +
          buffer.substring(end.clamp(0, buffer.length));
      controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(
          offset: (start + data.text!.length).clamp(0, newText.length),
        ),
      );
    }
  }

  /// View > "Font Size...": one-click [kFontSizePresets] buttons (the current
  /// size drawn pressed) plus a field for any whole size, applied to the editor
  /// (every font shares it). Anything [validateFontSizeInput] rejects keeps the
  /// prompt open with an error. `−` / `+` / `Default` apply at once, so the
  /// editor follows while the prompt is open; Cancel restores the old size.
  Future<void> _promptFontSize(BuildContext context) async {
    final settings = EditorSettingsService.instance;
    final original = settings.fontSize;
    final value = await showRetroInputDialog(
      context,
      title: 'Font Size',
      label:
          'Editor font size, ${EditorSettingsService.minFontSize.toInt()}'
          '-${EditorSettingsService.maxFontSize.toInt()} (all fonts):',
      initialValue: '${settings.fontSize.toInt()}',
      validator: validateFontSizeInput,
      quickPicks: [for (final size in kFontSizePresets) '$size'],
      textSize: 14,
      stepper: RetroStepper(
        min: EditorSettingsService.minFontSize.toInt(),
        max: EditorSettingsService.maxFontSize.toInt(),
        defaultValue: EditorSettingsService.defaultFontSize.toInt(),
        onStep: (size) => settings.setFontSize(size.toDouble()),
      ),
      previewBuilder: _fontSizePreview,
    );
    if (value == null) {
      settings.setFontSize(original);
      return;
    }
    settings.setFontSize(double.parse(value.trim()));
  }

  /// One line of code in the editor's font at the size typed in the prompt.
  /// The box keeps one height, so the dialog never jumps while stepping.
  Widget _fontSizePreview(String text) {
    final settings = EditorSettingsService.instance;
    final colors = ThemeService.instance.colors;
    final size = validateFontSizeInput(text) == null
        ? double.parse(text.trim())
        : settings.fontSize;
    return Container(
      key: const ValueKey<String>('font-size-preview'),
      height: 52,
      width: double.infinity,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      clipBehavior: Clip.hardEdge,
      decoration: RetroBorder.sunken(backgroundColor: colors.editorBackground),
      child: Text(
        'int x = a + 1; // 0O',
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontFamily: settings.fontFamily.fontFamily,
          fontFeatures: EditorMetrics.fontFeaturesFor(settings.fontFamily),
          fontSize: size,
          color: colors.editorText,
        ),
      ),
    );
  }

  /// Gives every row of one dropdown the same measured widths, so labels and
  /// the shortcut column line up and no row can ever overflow.
  List<PopupMenuEntry<T>> _sizedRows<T>(List<PopupMenuEntry<T>> built) {
    final rows = built.whereType<RetroMenuItem<T>>().toList(growable: false);
    final shortcutColumn = RetroMenuMetrics.shortcutColumnWidth(
      rows.map((row) => row.shortcut).whereType<String>(),
    );
    // One measured width for the whole dropdown, so labels and the
    // shortcut column line up and no row can ever overflow.
    final rowWidth = RetroMenuMetrics.menuWidth(
      rows.map((row) => row.label),
      rows.any((row) => row.shortcut != null) ? shortcutColumn : 0,
    );
    return built
        .map(
          (item) => item is RetroMenuItem<T>
              ? item.withMetrics(
                  rowWidth: rowWidth,
                  shortcutColumnWidth: shortcutColumn,
                )
              : item,
        )
        .toList(growable: false);
  }

  /// Builds one dropdown with the shared retro look.
  ///
  /// [items] is a **builder**, not a list: the rows are constructed when the
  /// popup opens, because their `checked` flag reflects live state (the active
  /// theme, the active font). Building them in `build()` froze the check marks
  /// at the last rebuild of this bar - which only listens to [SessionService] -
  /// so choosing a font updated the editor but left the check on the previous
  /// row. All rows also get the same shortcut-column width (measured from the
  /// real text) so labels and shortcuts line up across the whole menu.
  Widget _buildMenuHeader({
    required BuildContext context,
    required String label,
    required List<PopupMenuEntry<String>> Function() items,
    required PopupMenuItemSelected<String> onSelected,
  }) {
    return PopupMenuButton<String>(
      onSelected: onSelected,
      itemBuilder: (context) {
        return _sizedRows(items());
      },
      offset: const Offset(0, 28),
      color: RetroColors.panel,
      elevation: 0,
      shape: const RetroPopupShape(),
      menuPadding: const EdgeInsets.symmetric(vertical: 2),
      constraints: const BoxConstraints(
        minWidth: RetroMenuMetrics.minMenuWidth,
        maxWidth: RetroMenuMetrics.maxMenuWidth,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: ThemeService.instance.colors.menuTitlePadding,
          vertical: 2,
        ),
        child: Transform.translate(
          offset: RetroTheme.centring(
            ThemeService.instance.colors.chromeFont ??
                ThemeService.instance.colors.uiFont,
            ThemeService.instance.colors.menuFontSize,
          ),
          child: Text(
            label,
            style: RetroMenuMetrics.textStyle.copyWith(
              fontSize: ThemeService.instance.colors.menuFontSize,
              color: RetroColors.text,
              fontFamily: ThemeService.instance.colors.chromeFont,
              // Quest alone has bold menu titles.
              fontWeight: ThemeService.instance.currentTheme == ThemeType.quest
                  ? FontWeight.bold
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
