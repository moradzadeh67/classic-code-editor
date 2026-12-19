import 'dart:io';
import 'dart:math';

import 'package:classic_code_editor/models/tux_state.dart';
import 'package:classic_code_editor/services/editor_settings_service.dart';
import 'package:classic_code_editor/services/tux_sound_service.dart';
import 'package:classic_code_editor/services/tux_status_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late TuxStatusService status;
  late EditorSettingsService settings;
  late List<String> played;
  late TuxSoundService sound;

  setUp(() {
    status = TuxStatusService(random: Random(5));
    settings = EditorSettingsService.forTesting();
    played = <String>[];
    sound = TuxSoundService(
      status: status,
      settings: settings,
      player: (asset) async => played.add(asset),
    );
  });

  tearDown(() => sound.dispose());

  test('every state has a bundled wav file', () {
    for (final state in TuxState.values) {
      final file = File(TuxSoundService.assetPathFor(state));
      expect(file.existsSync(), isTrue, reason: state.id);
      final header = file.readAsBytesSync().sublist(0, 12);
      expect(String.fromCharCodes(header.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(header.sublist(8, 12)), 'WAVE');
    }
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('- assets/tux_sounds/'),
    );
  });

  test('a state switch plays that state\'s sound', () {
    status.setTuxState(TuxState.success);
    status.setTuxState(TuxState.runtimeCrash);
    expect(played, <String>[
      'assets/tux_sounds/success.wav',
      'assets/tux_sounds/runtime_crash.wav',
    ]);
  });

  test('a new message in the same state plays nothing', () {
    status.setTuxState(TuxState.warning);
    played.clear();
    status.showNextMessage();
    status.setTuxState(TuxState.warning, refreshMessage: true);
    expect(played, isEmpty);
  });

  test('idle is silent except when waking up from a long idle', () {
    status.setTuxState(TuxState.success);
    played.clear();
    status.setTuxState(TuxState.idle);
    expect(played, isEmpty);

    status.setTuxState(TuxState.warning);
    played.clear();
    status.setTuxState(TuxState.idle, message: TuxState.wakeUpMessages.first);
    expect(played, <String>['assets/tux_sounds/idle.wav']);
  });

  test('muted or hidden: nothing plays', () {
    settings.setTuxSoundMuted(true);
    status.setTuxState(TuxState.success);
    expect(played, isEmpty);

    settings.setTuxSoundMuted(false);
    settings.setShowTuxMonitor(false);
    status.setTuxState(TuxState.compileError);
    expect(played, isEmpty);
  });

  test('a Python or ARM64 tab (monitor not covering it) is silent', () {
    status.enabled = false;
    status.setTuxState(TuxState.warning);
    expect(played, isEmpty);

    status.enabled = true;
    status.setTuxState(TuxState.success);
    expect(played, <String>['assets/tux_sounds/success.wav']);
  });

  test('a failing player is reported, never thrown', () {
    final failing = TuxSoundService(
      status: status,
      settings: settings,
      player: (asset) async => throw const FileSystemException('no afplay'),
    );
    addTearDown(failing.dispose);
    expect(() => status.setTuxState(TuxState.success), returnsNormally);
  });
}
