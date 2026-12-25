import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/tux_state.dart';
import 'editor_settings_service.dart';
import 'tux_status_service.dart';

/// Plays a short retro sound when the Tux status monitor switches state.
///
/// It only listens to [TuxStatusService]: a sound plays when the *state*
/// changes, never when only the message changes, so typing never spams it.
/// [TuxState.idle] is the exception: its soft click is only for waking up from
/// a long idle (a [TuxState.wakeUpMessages] message), not for every return to
/// idle. Nothing plays while the user muted the sounds or hid the monitor.
///
/// The sounds are original, synthesized files in `assets/tux_sounds/`. macOS
/// `afplay` (part of the OS) plays them, so no audio package is needed; the
/// asset is copied to a temp file once because `afplay` needs a path.
class TuxSoundService {
  /// Starts listening to [status]. Tests pass their own [player] and
  /// [settings]; under `FLUTTER_TEST` the real player never runs.
  TuxSoundService({
    required this.status,
    EditorSettingsService? settings,
    Future<void> Function(String assetPath)? player,
  }) : _settings = settings ?? EditorSettingsService.instance,
       _player = player ?? _playWithAfplay {
    _lastState = status.state;
    status.addListener(_onStatusChanged);
  }

  /// The monitor state the sounds follow.
  final TuxStatusService status;

  final EditorSettingsService _settings;
  final Future<void> Function(String assetPath) _player;

  late TuxState _lastState;

  /// Asset path of the sound for [state].
  static String assetPathFor(TuxState state) =>
      'assets/tux_sounds/${state.id}.wav';

  void _onStatusChanged() {
    final state = status.state;
    final switched = state != _lastState;
    _lastState = state;
    if (!switched) return;
    if (state == TuxState.idle &&
        !TuxState.wakeUpMessages.contains(status.message)) {
      return;
    }
    if (_settings.tuxSoundMuted ||
        !_settings.showTuxMonitor ||
        !status.enabled) {
      return;
    }
    _player(assetPathFor(state)).catchError((Object e) {
      debugPrint('TuxSoundService: could not play ${state.id}: $e');
    });
  }

  /// Stops listening.
  void dispose() => status.removeListener(_onStatusChanged);

  static final Map<String, File> _extracted = <String, File>{};
  static Process? _playing;

  /// Copies the asset to a temp file (once) and plays it with `afplay`,
  /// cutting off a sound that is still playing.
  static Future<void> _playWithAfplay(String assetPath) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    // `afplay` is macOS only; elsewhere the monitor stays silent.
    if (!Platform.isMacOS) return;
    var file = _extracted[assetPath];
    if (file == null || !file.existsSync()) {
      final data = await rootBundle.load(assetPath);
      final dir = await Directory.systemTemp.createTemp('tux_sounds_');
      file = File('${dir.path}/${assetPath.split('/').last}');
      await file.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      _extracted[assetPath] = file;
    }
    _playing?.kill();
    _playing = await Process.start('afplay', <String>[file.path]);
  }
}
