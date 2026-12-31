/// The commands a shortcut can be given to, their default keys, and how a key
/// press is named. Everything that shows or handles a shortcut reads this.
library;

import 'package:flutter/services.dart';

/// One key with its modifiers. [key] is a letter, digit or punctuation mark of
/// the US layout, or a name such as `f5`, `tab`, `up`.
class KeyCombo {
  final String key;
  final bool meta;
  final bool control;
  final bool alt;
  final bool shift;

  const KeyCombo(
    this.key, {
    this.meta = false,
    this.control = false,
    this.alt = false,
    this.shift = false,
  });

  /// The form `shortcuts.json` stores, e.g. `meta+shift+s`.
  String get id => [
    if (control) 'ctrl',
    if (meta) 'meta',
    if (alt) 'alt',
    if (shift) 'shift',
    key,
  ].join('+');

  /// Reads [id] back; null when it is not one.
  static KeyCombo? parse(String id) {
    final parts = id.split('+');
    final key = parts.removeLast();
    const modifiers = {'ctrl', 'meta', 'alt', 'shift'};
    if (key.isEmpty || !parts.every(modifiers.contains)) return null;
    return KeyCombo(
      key,
      control: parts.contains('ctrl'),
      meta: parts.contains('meta'),
      alt: parts.contains('alt'),
      shift: parts.contains('shift'),
    );
  }

  /// How menus and help write it, e.g. `Cmd + Shift + S`.
  String get label {
    final name = switch (key) {
      'up' => '↑',
      'down' => '↓',
      'left' => '←',
      'right' => '→',
      '=' => '+',
      _ when key.length == 1 => key.toUpperCase(),
      'pageup' => 'Page Up',
      'pagedown' => 'Page Down',
      _ => '${key[0].toUpperCase()}${key.substring(1)}',
    };
    // The zoom keys are written the classic short way.
    if (meta &&
        !control &&
        !alt &&
        !shift &&
        const {'=', '-', '0'}.contains(key)) {
      return 'Cmd $name';
    }
    return [
      if (control) 'Ctrl',
      if (meta) 'Cmd',
      if (alt) 'Option',
      if (shift) 'Shift',
      name,
    ].join(' + ');
  }

  /// The combo of a pressed key, or null for a lone modifier and for keys no
  /// shortcut can use.
  static KeyCombo? fromEvent(KeyEvent event, HardwareKeyboard keyboard) {
    final key = _keyName(event);
    if (key == null) return null;
    return KeyCombo(
      key,
      meta: keyboard.isMetaPressed,
      control: keyboard.isControlPressed,
      alt: keyboard.isAltPressed,
      shift: keyboard.isShiftPressed,
    );
  }

  /// A Latin letter comes from the layout. Everything else printable comes from
  /// the key's place, so that Shift, Option and a Persian layout do not change
  /// the answer.
  static String? _keyName(KeyEvent event) {
    final named = _namedKeys[event.logicalKey];
    if (named != null) return named;
    final label = event.logicalKey.keyLabel;
    if (label.length == 1) {
      final code = label.toLowerCase().codeUnitAt(0);
      if (code >= 0x61 && code <= 0x7A) return label.toLowerCase();
    }
    return _printableKeys[event.physicalKey];
  }

  static final Map<LogicalKeyboardKey, String> _namedKeys = {
    LogicalKeyboardKey.f1: 'f1',
    LogicalKeyboardKey.f2: 'f2',
    LogicalKeyboardKey.f3: 'f3',
    LogicalKeyboardKey.f4: 'f4',
    LogicalKeyboardKey.f5: 'f5',
    LogicalKeyboardKey.f6: 'f6',
    LogicalKeyboardKey.f7: 'f7',
    LogicalKeyboardKey.f8: 'f8',
    LogicalKeyboardKey.f9: 'f9',
    LogicalKeyboardKey.f10: 'f10',
    LogicalKeyboardKey.f11: 'f11',
    LogicalKeyboardKey.f12: 'f12',
    LogicalKeyboardKey.tab: 'tab',
    LogicalKeyboardKey.space: 'space',
    LogicalKeyboardKey.enter: 'enter',
    LogicalKeyboardKey.escape: 'escape',
    LogicalKeyboardKey.backspace: 'backspace',
    LogicalKeyboardKey.delete: 'delete',
    LogicalKeyboardKey.arrowUp: 'up',
    LogicalKeyboardKey.arrowDown: 'down',
    LogicalKeyboardKey.arrowLeft: 'left',
    LogicalKeyboardKey.arrowRight: 'right',
    LogicalKeyboardKey.home: 'home',
    LogicalKeyboardKey.end: 'end',
    LogicalKeyboardKey.pageUp: 'pageup',
    LogicalKeyboardKey.pageDown: 'pagedown',
    LogicalKeyboardKey.numpadAdd: '=',
    LogicalKeyboardKey.numpadSubtract: '-',
    LogicalKeyboardKey.numpad0: '0',
  };

  static final Map<PhysicalKeyboardKey, String> _printableKeys = {
    PhysicalKeyboardKey.keyA: 'a',
    PhysicalKeyboardKey.keyB: 'b',
    PhysicalKeyboardKey.keyC: 'c',
    PhysicalKeyboardKey.keyD: 'd',
    PhysicalKeyboardKey.keyE: 'e',
    PhysicalKeyboardKey.keyF: 'f',
    PhysicalKeyboardKey.keyG: 'g',
    PhysicalKeyboardKey.keyH: 'h',
    PhysicalKeyboardKey.keyI: 'i',
    PhysicalKeyboardKey.keyJ: 'j',
    PhysicalKeyboardKey.keyK: 'k',
    PhysicalKeyboardKey.keyL: 'l',
    PhysicalKeyboardKey.keyM: 'm',
    PhysicalKeyboardKey.keyN: 'n',
    PhysicalKeyboardKey.keyO: 'o',
    PhysicalKeyboardKey.keyP: 'p',
    PhysicalKeyboardKey.keyQ: 'q',
    PhysicalKeyboardKey.keyR: 'r',
    PhysicalKeyboardKey.keyS: 's',
    PhysicalKeyboardKey.keyT: 't',
    PhysicalKeyboardKey.keyU: 'u',
    PhysicalKeyboardKey.keyV: 'v',
    PhysicalKeyboardKey.keyW: 'w',
    PhysicalKeyboardKey.keyX: 'x',
    PhysicalKeyboardKey.keyY: 'y',
    PhysicalKeyboardKey.keyZ: 'z',
    PhysicalKeyboardKey.digit0: '0',
    PhysicalKeyboardKey.digit1: '1',
    PhysicalKeyboardKey.digit2: '2',
    PhysicalKeyboardKey.digit3: '3',
    PhysicalKeyboardKey.digit4: '4',
    PhysicalKeyboardKey.digit5: '5',
    PhysicalKeyboardKey.digit6: '6',
    PhysicalKeyboardKey.digit7: '7',
    PhysicalKeyboardKey.digit8: '8',
    PhysicalKeyboardKey.digit9: '9',
    PhysicalKeyboardKey.slash: '/',
    PhysicalKeyboardKey.equal: '=',
    PhysicalKeyboardKey.minus: '-',
    PhysicalKeyboardKey.bracketLeft: '[',
    PhysicalKeyboardKey.bracketRight: ']',
    PhysicalKeyboardKey.semicolon: ';',
    PhysicalKeyboardKey.quote: "'",
    PhysicalKeyboardKey.comma: ',',
    PhysicalKeyboardKey.period: '.',
    PhysicalKeyboardKey.backslash: r'\',
    PhysicalKeyboardKey.backquote: '`',
  };

  @override
  bool operator ==(Object other) => other is KeyCombo && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Why [combo] cannot be given to a command, or null when it can.
String? shortcutRefusal(KeyCombo combo) {
  final key = combo.key;
  final command = combo.meta || combo.control;
  final functionKey = key.length > 1 && key.startsWith('f');
  final moveKeys = combo.alt && (key == 'up' || key == 'down');
  if (!command && !functionKey && !moveKeys) {
    return 'Use Cmd or Ctrl, or an F key.';
  }
  const arrows = {'up', 'down', 'left', 'right'};
  final editing =
      command &&
      (const {'c', 'v', 'x', 'a', 'z', 'y'}.contains(key) ||
          arrows.contains(key) ||
          key == 'backspace' ||
          key == 'delete');
  final system =
      combo.meta && const {'q', 'h', 'm', 'space', 'tab'}.contains(key);
  if (editing || system) {
    return '${combo.label} is kept for text editing or macOS.';
  }
  return null;
}

/// Cmd and Ctrl with [key], the pair most commands answer to.
List<KeyCombo> _both(String key, {bool shift = false, bool alt = false}) => [
  KeyCombo(key, meta: true, shift: shift, alt: alt),
  KeyCombo(key, control: true, shift: shift, alt: alt),
];

/// A command of the menus and the shell that has a shortcut. The first default
/// is the one menus show. Undo, Redo, the clipboard keys and the two-letter
/// chords are fixed and are not listed here.
enum AppCommand {
  newFile('new_file', 'File', 'New File'),
  openFile('open_file', 'File', 'Open File'),
  openFolder('open_folder', 'File', 'Open Folder'),
  save('save', 'File', 'Save Current File'),
  saveAs('save_as', 'File', 'Save As'),
  closeTab('close_tab', 'File', 'Close Tab'),
  nextTab('next_tab', 'File', 'Next Tab'),
  previousTab('previous_tab', 'File', 'Previous Tab'),
  find('find', 'Editor', 'Find'),
  replace('replace', 'Editor', 'Replace'),
  findNext('find_next', 'Editor', 'Next Match'),
  findPrevious('find_previous', 'Editor', 'Previous Match'),
  goToLine('go_to_line', 'Editor', 'Go to Line'),
  toggleComment('toggle_comment', 'Editor', 'Toggle Comment'),
  duplicateLine('duplicate_line', 'Editor', 'Duplicate Line'),
  deleteLine('delete_line', 'Editor', 'Delete Line'),
  moveLineUp('move_line_up', 'Editor', 'Move Line Up'),
  moveLineDown('move_line_down', 'Editor', 'Move Line Down'),
  triggerCompletion('trigger_completion', 'Editor', 'Trigger Completion'),
  toggleExplorer('toggle_explorer', 'View', 'Show / Hide File Explorer'),
  toggleConsole('toggle_console', 'View', 'Show / Hide Console'),
  fontIncrease('font_increase', 'View', 'Increase Font Size'),
  fontDecrease('font_decrease', 'View', 'Decrease Font Size'),
  fontReset('font_reset', 'View', 'Reset Font Size'),
  run('run', 'Run & Debug', 'Run Active Code File'),
  stop('stop', 'Run & Debug', 'Stop'),
  toggleBreakpoint('toggle_breakpoint', 'Run & Debug', 'Toggle Breakpoint'),
  stepOver('step_over', 'Run & Debug', 'Step Over'),
  stepInto('step_into', 'Run & Debug', 'Step Into'),
  stepOut('step_out', 'Run & Debug', 'Step Out'),
  playPause('music_play', 'Music', 'Play / Pause Music'),
  stopMusic('music_stop', 'Music', 'Stop Music'),
  previousSong('music_previous', 'Music', 'Previous Song'),
  nextSong('music_next', 'Music', 'Next Song'),
  muteMusic('music_mute', 'Music', 'Mute / Unmute Music');

  const AppCommand(this.id, this.group, this.title);

  /// What `shortcuts.json` calls it.
  final String id;
  final String group;
  final String title;

  List<KeyCombo> get defaults => switch (this) {
    newFile => _both('n'),
    openFile => _both('o'),
    openFolder => _both('o', shift: true),
    save => _both('s'),
    saveAs => _both('s', shift: true),
    closeTab => _both('w'),
    nextTab => const [KeyCombo('tab', control: true)],
    previousTab => const [KeyCombo('tab', control: true, shift: true)],
    find => _both('f'),
    replace => _both('f', alt: true),
    findNext => _both('g'),
    findPrevious => _both('g', shift: true),
    goToLine => _both('l'),
    toggleComment => [..._both('/'), ..._both('/', shift: true)],
    duplicateLine => const [
      KeyCombo('d', meta: true, shift: true),
      KeyCombo('d', control: true),
      KeyCombo('d', control: true, shift: true),
    ],
    deleteLine => const [KeyCombo('k', meta: true, shift: true)],
    moveLineUp => const [KeyCombo('up', alt: true)],
    moveLineDown => const [KeyCombo('down', alt: true)],
    triggerCompletion => const [
      KeyCombo('space', control: true, shift: true),
      KeyCombo('space', control: true),
    ],
    toggleExplorer => const [KeyCombo('b', meta: true)],
    toggleConsole => const [KeyCombo('j', meta: true)],
    fontIncrease => [..._both('='), ..._both('=', shift: true)],
    fontDecrease => [..._both('-'), ..._both('-', shift: true)],
    fontReset => _both('0'),
    run => const [KeyCombo('f5')],
    stop => const [KeyCombo('f5', shift: true)],
    toggleBreakpoint => const [KeyCombo('f9')],
    stepOver => const [KeyCombo('f10')],
    stepInto => const [KeyCombo('f11')],
    stepOut => const [KeyCombo('f11', shift: true)],
    playPause => _both('p', alt: true),
    stopMusic => _both('s', alt: true),
    previousSong => _both('b', alt: true),
    nextSong => _both('n', alt: true),
    muteMusic => _both('u', alt: true),
  };
}
