import 'dart:io';

import 'package:classic_code_editor/services/shortcut_service.dart';
import 'package:classic_code_editor/utils/shortcut_registry.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const cmdK = KeyCombo('k', meta: true);
  const cmdS = KeyCombo('s', meta: true);

  test('no two commands share a default key', () {
    final all = [for (final command in AppCommand.values) ...command.defaults];
    expect(all.toSet(), hasLength(all.length));
  });

  test('every default may be recorded again', () {
    for (final command in AppCommand.values) {
      for (final combo in command.defaults) {
        expect(shortcutRefusal(combo), isNull, reason: combo.label);
        expect(KeyCombo.parse(combo.id), combo);
      }
    }
  });

  test('typing, editing and system keys are refused', () {
    for (final id in [
      'a',
      'shift+a',
      'meta+c',
      'ctrl+v',
      'meta+q',
      'meta+up',
    ]) {
      expect(shortcutRefusal(KeyCombo.parse(id)!), isNotNull, reason: id);
    }
    expect(shortcutRefusal(cmdK), isNull);
    expect(KeyCombo.parse('hyper+a'), isNull);
  });

  test('a Persian layout and Option keep the key of its place', () {
    for (final typed in [0x628, 0x192]) {
      final event = KeyDownEvent(
        physicalKey: PhysicalKeyboardKey.keyF,
        logicalKey: LogicalKeyboardKey(typed),
        timeStamp: Duration.zero,
      );
      expect(KeyCombo.fromEvent(event, HardwareKeyboard())?.key, 'f');
    }
  });

  test('assigning takes the key away, resetting gives it back', () {
    final shortcuts = ShortcutService.forTesting();
    expect(shortcuts.conflicts(AppCommand.run, [cmdS]), [AppCommand.save]);

    shortcuts.assign(AppCommand.run, cmdS);
    expect(shortcuts.commandForCombo(cmdS), AppCommand.run);
    expect(shortcuts.label(AppCommand.run), 'Cmd + S');
    expect(shortcuts.label(AppCommand.save), 'Ctrl + S');

    shortcuts.reset(AppCommand.save);
    expect(shortcuts.commandForCombo(cmdS), AppCommand.save);
    expect(shortcuts.label(AppCommand.run), '');
    expect(shortcuts.isChanged(AppCommand.save), isFalse);

    shortcuts.resetAll();
    expect(shortcuts.label(AppCommand.run), 'F5');
    expect(shortcuts.hasChanges, isFalse);
  });

  test('changes survive a restart; a damaged file is ignored', () async {
    final directory = await Directory.systemTemp.createTemp('shortcuts');
    addTearDown(() => directory.delete(recursive: true));
    ShortcutService open() =>
        ShortcutService.forTesting(directoryProvider: () async => directory);

    final first = open()..assign(AppCommand.run, cmdK);
    await first.saved;
    final second = open();
    await second.load();
    expect(second.label(AppCommand.run), 'Cmd + K');
    expect(second.label(AppCommand.save), 'Cmd + S');

    File('${directory.path}/shortcuts.json').writeAsStringSync('not json');
    final third = open();
    await third.load();
    expect(third.hasChanges, isFalse);
  });
}
