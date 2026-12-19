import 'dart:convert';
import 'dart:io';

import 'package:classic_code_editor/services/editor_settings_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// View > Tux Status Monitor: on by default, off only when the user says so,
/// and the choice survives a restart.
void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('tux_setting_test');
  });

  tearDown(() async {
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  Future<EditorSettingsService> loadService() async {
    final service = EditorSettingsService.forTesting(
      directoryProvider: () async => tempDir,
    );
    await service.load();
    return service;
  }

  File settingsFile() => File('${tempDir.path}/editor_settings.json');

  test('is on by default, with no settings file', () async {
    final service = await loadService();
    expect(service.showTuxMonitor, isTrue);
  });

  test('an older settings file without the key keeps it on', () async {
    settingsFile().writeAsStringSync(jsonEncode({'fontSize': 14}));
    final service = await loadService();
    expect(service.showTuxMonitor, isTrue);
    expect(service.fontSize, 14);
  });

  test('a corrupt value keeps it on', () async {
    settingsFile().writeAsStringSync(jsonEncode({'showTuxMonitor': 'nope'}));
    final service = await loadService();
    expect(service.showTuxMonitor, isTrue);
  });

  test('turning it off notifies once and persists', () async {
    final service = await loadService();
    var notified = 0;
    service.addListener(() => notified++);

    service.setShowTuxMonitor(false);
    service.setShowTuxMonitor(false);
    expect(service.showTuxMonitor, isFalse);
    expect(notified, 1);

    final saved = jsonDecode(settingsFile().readAsStringSync()) as Map;
    expect(saved['showTuxMonitor'], isFalse);

    final reloaded = await loadService();
    expect(reloaded.showTuxMonitor, isFalse);
  });

  test('turning it back on persists too', () async {
    final service = await loadService();
    service.setShowTuxMonitor(false);
    service.setShowTuxMonitor(true);
    final reloaded = await loadService();
    expect(reloaded.showTuxMonitor, isTrue);
  });

  group('sound mute', () {
    test('sounds are on by default and for older files', () async {
      expect((await loadService()).tuxSoundMuted, isFalse);
      settingsFile().writeAsStringSync(jsonEncode({'fontSize': 13}));
      expect((await loadService()).tuxSoundMuted, isFalse);
    });

    test('muting persists across a restart, and so does unmuting', () async {
      final service = await loadService();
      service.setTuxSoundMuted(true);
      expect((await loadService()).tuxSoundMuted, isTrue);
      service.setTuxSoundMuted(false);
      expect((await loadService()).tuxSoundMuted, isFalse);
    });
  });
}
