// ignore_for_file: prefer_initializing_formals
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../utils/shortcut_registry.dart';

/// The keys of every [AppCommand]: the defaults, with the user's changes saved
/// in `shortcuts.json`.
class ShortcutService extends ChangeNotifier {
  static final ShortcutService instance = ShortcutService._();

  ShortcutService._() : _directoryProvider = null {
    load();
  }

  @visibleForTesting
  ShortcutService.forTesting({Future<Directory> Function()? directoryProvider})
    : _directoryProvider = directoryProvider;

  final Future<Directory> Function()? _directoryProvider;

  /// Only the commands the user changed. An empty list means no key.
  final Map<AppCommand, List<KeyCombo>> _changes = {};

  List<KeyCombo> combosFor(AppCommand command) =>
      _changes[command] ?? command.defaults;

  /// The shortcut as menus write it; empty when the command has no key.
  String label(AppCommand command) {
    final combos = combosFor(command);
    return combos.isEmpty ? '' : combos.first.label;
  }

  bool isChanged(AppCommand command) => _changes.containsKey(command);

  bool get hasChanges => _changes.isNotEmpty;

  AppCommand? commandForCombo(KeyCombo combo) {
    for (final command in AppCommand.values) {
      if (combosFor(command).contains(combo)) return command;
    }
    return null;
  }

  /// The command the pressed key belongs to.
  AppCommand? commandFor(KeyEvent event) {
    final combo = KeyCombo.fromEvent(event, HardwareKeyboard.instance);
    return combo == null ? null : commandForCombo(combo);
  }

  /// The other commands that would lose a key if [command] got [combos].
  List<AppCommand> conflicts(AppCommand command, List<KeyCombo> combos) => [
    for (final other in AppCommand.values)
      if (other != command && combosFor(other).any(combos.contains)) other,
  ];

  /// Gives [command] the single key [combo], taking it from any other command.
  void assign(AppCommand command, KeyCombo combo) {
    _takeAway(command, [combo]);
    _set(command, [combo]);
    _changed();
  }

  /// Gives [command] its default keys back, taking them from any other command.
  void reset(AppCommand command) {
    _takeAway(command, command.defaults);
    _changes.remove(command);
    _changed();
  }

  void resetAll() {
    _changes.clear();
    _changed();
  }

  void _takeAway(AppCommand owner, List<KeyCombo> combos) {
    for (final other in conflicts(owner, combos)) {
      _set(other, [
        for (final combo in combosFor(other))
          if (!combos.contains(combo)) combo,
      ]);
    }
  }

  void _set(AppCommand command, List<KeyCombo> combos) {
    if (listEquals(combos, command.defaults)) {
      _changes.remove(command);
    } else {
      _changes[command] = combos;
    }
  }

  void _changed() {
    notifyListeners();
    _save();
  }

  static const String _fileName = 'shortcuts.json';

  /// Under `flutter test` nothing touches the user's real settings.
  bool get _persists =>
      _directoryProvider != null ||
      !Platform.environment.containsKey('FLUTTER_TEST');

  Future<File> _file() async {
    final directory =
        await (_directoryProvider ?? getApplicationSupportDirectory)();
    return File('${directory.path}/$_fileName');
  }

  /// Reads the saved changes. A missing or damaged file leaves the defaults.
  Future<void> load() async {
    if (!_persists) return;
    try {
      final file = await _file();
      if (!await file.exists()) return;
      final data =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      for (final command in AppCommand.values) {
        final saved = data[command.id];
        if (saved is! List) continue;
        _changes[command] = [
          for (final id in saved.whereType<String>()) ?KeyCombo.parse(id),
        ];
      }
      notifyListeners();
    } catch (e) {
      debugPrint('ShortcutService load error: $e');
    }
  }

  Future<void> _pending = Future<void>.value();

  /// Completes when every change so far is on disk.
  @visibleForTesting
  Future<void> get saved => _pending;

  void _save() {
    if (!_persists) return;
    final content = jsonEncode({
      for (final entry in _changes.entries)
        entry.key.id: [for (final combo in entry.value) combo.id],
    });
    // One write after another, so the last change is the one that stays.
    _pending = _pending.then((_) async {
      try {
        await (await _file()).writeAsString(content);
      } catch (e) {
        debugPrint('ShortcutService save error: $e');
      }
    });
  }
}
