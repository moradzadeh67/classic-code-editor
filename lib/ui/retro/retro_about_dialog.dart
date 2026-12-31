import '../../services/shortcut_service.dart';
import '../../utils/shortcut_registry.dart';

import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import 'retro_border.dart';
import 'retro_button.dart';

/// Credit line for the Tux status monitor sprites, shown on the About tab.
///
/// The sprites are derivative works of SuperTux artwork (CC BY-SA /
/// GPL-3.0), which requires attribution. Full notice:
/// `assets/tux_states/LICENSE_TUX.txt` and `THIRD_PARTY_NOTICES.md`.
const String kTuxSpritesCredit =
    'Tux sprites adapted from SuperTux artwork (supertux.org) by the '
    'SuperTux team; Tux created by Larry Ewing. Licensed CC BY-SA / '
    'GPL-3.0. Not endorsed by the SuperTux project.';

/// Credit line for the bundled fonts, shown on the About tab under
/// [kTuxSpritesCredit]. Full notices: `assets/fonts/` and
/// `THIRD_PARTY_NOTICES.md`.
const String kFontsCredit =
    'Fonts: Recursive Mono Casual (OFL 1.1), Fira Code (OFL 1.1, '
    'github.com/tonsky/FiraCode), Liga Comic Mono (MIT, '
    'github.com/wayou/comic-mono-font; based on Comic Mono by dtinth and '
    'Comic Shanns by Shannon Miwa, ligatures from Fira Code), CMU '
    'Typewriter Text (OFL 1.1, Computer Modern Unicode).';

/// Shows a retro 90s-styled "About Classic Code Editor" dialog.
void showRetroAboutDialog(BuildContext context, {int initialTab = 0}) {
  showDialog(
    context: context,
    barrierDismissible: true,
    builder: (context) => _RetroAboutDialogWidget(initialTab: initialTab),
  );
}

class _RetroAboutDialogWidget extends StatefulWidget {
  final int initialTab;

  const _RetroAboutDialogWidget({this.initialTab = 0});

  @override
  State<_RetroAboutDialogWidget> createState() =>
      _RetroAboutDialogWidgetState();
}

class _RetroAboutDialogWidgetState extends State<_RetroAboutDialogWidget> {
  late int _activeTab;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final colors = ThemeService.instance.colors;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: Container(
        width: 560,
        decoration: RetroBorder.popup(backgroundColor: colors.panel),
        padding: const EdgeInsets.all(4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Retro Title Bar
            Container(
              height: 26,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              color: colors.selection,
              child: Row(
                children: [
                  Icon(Icons.code, size: 14, color: colors.menuActiveText),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'About Classic Code Editor',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Arial',
                        color: colors.menuActiveText,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: RetroBorder.raised(
                        backgroundColor: colors.panel,
                      ),
                      child: Center(
                        child: Transform.translate(
                          offset: RetroBorder.contentShift(),
                          child: Text(
                            '×',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              height: 1.0,
                              color: colors.text,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // 2. Tab Bar (About / Shortcuts / System)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Expanded(
                    child: _buildTabButton('About & Developer', 0, colors),
                  ),
                  const SizedBox(width: 4),
                  Expanded(child: _buildTabButton('Shortcuts', 1, colors)),
                  const SizedBox(width: 4),
                  Expanded(child: _buildTabButton('System Info', 2, colors)),
                ],
              ),
            ),
            const SizedBox(height: 6),

            // 3. Main Content Panel
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Container(
                height: 280,
                decoration: RetroBorder.sunken(
                  backgroundColor: colors.editorBackground,
                ),
                padding: const EdgeInsets.all(12),
                child: SingleChildScrollView(
                  child: switch (_activeTab) {
                    1 => _buildShortcutsTab(colors),
                    2 => _buildSystemTab(colors),
                    _ => _buildAboutTab(colors),
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),

            // 4. Footer OK Button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  RetroButton(
                    onPressed: () => Navigator.of(context).pop(),
                    height: 26,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 4,
                    ),
                    child: const Text('OK'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabButton(String label, int index, ThemeColorsData colors) {
    final isActive = _activeTab == index;
    return GestureDetector(
      onTap: () => setState(() => _activeTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: isActive
            ? RetroBorder.tab(active: true, shadow: true)
            : RetroBorder.tab(active: false, shadow: true),
        child: Transform.translate(
          offset: RetroBorder.contentShift(),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
              fontFamily: 'Arial',
              color: (isActive ? colors.activeTabText : null) ?? colors.text,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAboutTab(ThemeColorsData colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // App Banner / Logo
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: RetroBorder.raised(backgroundColor: colors.panel),
              child: Center(
                child: Transform.translate(
                  offset: RetroBorder.contentShift(),
                  child: Image.asset(
                    'assets/branding/about-logo.png',
                    width: 46,
                    height: 46,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) =>
                        Icon(Icons.terminal, size: 32, color: colors.selection),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Classic Code Editor',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Arial',
                      color: colors.editorText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Version 2.0.0, build 15 (macOS Edition)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Arial',
                      color: colors.editorText.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'A 90s retro-styled multi-language IDE inspired by Borland C++, Visual C++ 6.0, and Delphi.',
                    style: TextStyle(
                      fontSize: 11,
                      fontFamily: 'Arial',
                      height: 1.3,
                      color: colors.editorText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const Divider(height: 20),

        // Developer Information Box
        Container(
          padding: const EdgeInsets.all(8),
          decoration: RetroBorder.flat(
            backgroundColor: colors.panel.withValues(alpha: 0.3),
            borderColor: colors.borderDark,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '👨‍💻 Developer Information',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Arial',
                  color: colors.editorText,
                ),
              ),
              const SizedBox(height: 6),
              _buildInfoRow(
                'Lead Developer:',
                'Reza Moradzadeh (moradzadeh67)',
                colors,
              ),
              _buildInfoRow('Role:', 'Lead Flutter & Systems Engineer', colors),
              _buildInfoRow(
                'GitHub Repository:',
                'github.com/moradzadeh67/classic-code-editor',
                colors,
              ),
              _buildInfoRow(
                'License:',
                'MIT License (Copyright © 2026)',
                colors,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Description
        Text(
          'Classic Code Editor was built to recreate the dense, functional, and productive workflow of 90s IDEs with modern LSP support, interactive terminal, real-time debugging, and syntax highlighting across Dart, Python, C, C++, and ARM64 Assembly.',
          style: TextStyle(
            fontSize: 11,
            fontFamily: 'Arial',
            height: 1.35,
            color: colors.editorText.withValues(alpha: 0.9),
          ),
        ),
        const SizedBox(height: 8),

        // Attribution for the bundled Tux sprites (CC BY-SA requires it).
        Text(
          kTuxSpritesCredit,
          style: TextStyle(
            fontSize: 10,
            fontFamily: 'Arial',
            height: 1.3,
            color: colors.editorText.withValues(alpha: 0.75),
          ),
        ),
        const SizedBox(height: 4),
        // Attribution for the bundled fonts (OFL 1.1 / MIT).
        Text(
          kFontsCredit,
          style: TextStyle(
            fontSize: 10,
            fontFamily: 'Arial',
            height: 1.3,
            color: colors.editorText.withValues(alpha: 0.75),
          ),
        ),
      ],
    );
  }

  static const List<AppCommand> _fontCommands = [
    AppCommand.fontIncrease,
    AppCommand.fontDecrease,
    AppCommand.fontReset,
  ];

  /// One row of a command the user can re-bind; [also] names a second key.
  static (String, String) _command(AppCommand command, {bool also = false}) {
    final shortcuts = ShortcutService.instance;
    final combos = shortcuts.combosFor(command);
    return (
      combos.isEmpty ? 'None' : combos.first.label,
      also && combos.length > 1
          ? '${command.title} (also ${combos[1].label})'
          : command.title,
    );
  }

  /// Every shortcut the app really handles, grouped like the menus, with the
  /// user's own keys.
  static List<(String, List<(String, String)>)> get _shortcutGroups => [
    (
      'File',
      [
        for (final command in AppCommand.values)
          if (command.group == 'File') _command(command),
      ],
    ),
    (
      'Edit',
      [
        ('Cmd + Z', 'Undo'),
        ('Cmd + Y', 'Redo'),
        ('Cmd + X', 'Cut'),
        ('Cmd + C', 'Copy'),
        ('Cmd + V', 'Paste'),
        ('Cmd + A', 'Select All'),
      ],
    ),
    (
      'Editor',
      [
        for (final command in AppCommand.values)
          if (command.group == 'Editor' &&
              command != AppCommand.triggerCompletion)
            _command(command, also: command == AppCommand.duplicateLine),
        ('J + H together', 'Go to Start of Line'),
        ('J + K together', 'Go to End of Line'),
        ('J + L together', 'Go to Next Line'),
        ('F + D together', 'Move Caret One Character Forward'),
        ('S + D together', 'Move Caret One Character Back'),
        ('J + F together', 'Move Closing Bracket Forward'),
        ('Tab', 'Indent Line / Selection'),
        ('Shift + Tab', 'Outdent Line / Selection'),
        (
          _fontCommands.map(ShortcutService.instance.label).join(' / '),
          'Editor Font Size (Increase / Decrease / Reset)',
        ),
      ],
    ),
    (
      'View',
      [
        for (final command in AppCommand.values)
          if (command.group == 'View' && !_fontCommands.contains(command))
            _command(command),
      ],
    ),
    (
      'Completion',
      [
        _command(AppCommand.triggerCompletion, also: true),
        ('↑ / ↓', 'Navigate Autocomplete Suggestions'),
        ('Tab / Shift + Tab', 'Next / Previous Suggestion'),
        ('Enter', 'Accept Selected Completion'),
        ('Escape', 'Dismiss Autocomplete / Tooltip'),
      ],
    ),
    (
      'Run & Debug',
      [
        for (final command in AppCommand.values)
          if (command.group == 'Run & Debug') _command(command),
      ],
    ),
    (
      'Music',
      [
        for (final command in AppCommand.values)
          if (command.group == 'Music') _command(command),
      ],
    ),
    (
      'File Explorer & Source Control',
      [
        ('Right Click', 'File / Folder Menu (New, Rename, Delete, ...)'),
        ('Cmd + Enter', 'Commit (in the Source Control message box)'),
      ],
    ),
  ];

  Widget _buildShortcutsTab(ThemeColorsData colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '⌨️ Keyboard Shortcuts',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            fontFamily: 'Arial',
            color: colors.editorText,
          ),
        ),
        for (final (title, shortcuts) in _shortcutGroups) ...[
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              fontFamily: 'Arial',
              color: colors.editorText,
            ),
          ),
          const SizedBox(height: 2),
          ...shortcuts.map((s) => _shortcutRow(colors, s.$1, s.$2)),
        ],
      ],
    );
  }

  /// One row of the shortcuts tab: the keys in a raised box, then the action.
  Widget _shortcutRow(ThemeColorsData colors, String keys, String action) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Container(
            width: 150,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: RetroBorder.raised(backgroundColor: colors.panel),
            child: Transform.translate(
              offset: RetroBorder.contentShift(),
              child: Text(
                keys,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Menlo',
                  color: colors.text,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              action,
              style: TextStyle(
                fontSize: 11,
                fontFamily: 'Arial',
                color: colors.editorText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSystemTab(ThemeColorsData colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '🛠️ Tech Stack & System Specs',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            fontFamily: 'Arial',
            color: colors.editorText,
          ),
        ),
        const SizedBox(height: 8),
        _buildInfoRow(
          'Framework:',
          'Flutter 3.50.0 Desktop (macOS Native)',
          colors,
        ),
        _buildInfoRow('Language:', 'Dart 3.14.0', colors),
        _buildInfoRow(
          'Supported Languages:',
          'Dart (.dart), Python (.py), C (.c), C++ (.cpp), ARM64 Assembly (.s)',
          colors,
        ),
        _buildInfoRow(
          'Language Server:',
          'LSP via stdio JSON-RPC (Dart, clangd, pyright / pylsp)',
          colors,
        ),
        _buildInfoRow(
          'Compilers / Run-Times:',
          'dart, python3, clang, clang++',
          colors,
        ),
        _buildInfoRow(
          'Editor Engine:',
          'flutter_code_editor + highlight',
          colors,
        ),
        _buildInfoRow(
          'Themes Available:',
          [for (final theme in ThemeType.values) theme.label].join(', '),
          colors,
        ),
      ],
    );
  }

  Widget _buildInfoRow(String title, String value, ThemeColorsData colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                fontFamily: 'Arial',
                color: colors.editorText,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 11,
                fontFamily: 'Arial',
                color: colors.editorText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
