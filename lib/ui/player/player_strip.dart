import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../services/music_service.dart';
import '../../services/theme_service.dart';
import 'pencil_player.dart';
import 'player_view.dart';
import 'player_widgets.dart';

/// The flat control panel under the small visualizer in the Console area.
class PlayerStrip extends StatelessWidget {
  const PlayerStrip({super.key, required this.service});

  final MusicService service;

  static const double minHeight = 58;

  /// Longest a slider gets; a narrow strip has shorter ones.
  static const double _sliderMax = 137;

  /// The five transport keys and the speaker.
  static const double _keysWidth = 6 * 24;

  Widget _icon(String key, IconData icon, VoidCallback onTap) => PlayerKey(
    key: ValueKey<String>('strip-$key'),
    width: 24,
    pencil: PencilPlayer.active,
    dropShadow: ThemeService.instance.colors.solidShadows,
    face: PencilPlayer.active ? PencilPlayer.keyFace : PlayerPalette.keyFace,
    onTap: onTap,
    child: Icon(icon, size: 14, color: PencilPlayer.ink),
  );

  Widget _word(
    String key,
    String text,
    double width,
    VoidCallback onTap, {
    bool pressed = false,
  }) => PlayerKey(
    key: ValueKey<String>('strip-$key'),
    width: width,
    pressed: pressed,
    pencil: PencilPlayer.active,
    dropShadow: ThemeService.instance.colors.solidShadows,
    face: PencilPlayer.active
        ? (pressed ? PencilPlayer.accent : PencilPlayer.keyFace)
        : (pressed ? PlayerPalette.yellow : PlayerPalette.keyFace),
    onTap: onTap,
    child: PlayerWords(
      text,
      color: pressed ? PlayerPalette.black : PencilPlayer.ink,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final view = PlayerViewController.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([service, ThemeService.instance]),
      builder: (context, _) => Container(
        decoration: ThemeService.instance.colors.solidShadows
            // The theme's own flat cyan instead of the classic gradient.
            ? BoxDecoration(
                color: ThemeService.instance.colors.activeTab,
                border: Border.all(color: PlayerPalette.black, width: 2),
              )
            : PencilPlayer.body(
                BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [PlayerPalette.white, PlayerPalette.ice],
                  ),
                  border: Border.all(color: PlayerPalette.black, width: 2),
                ),
              ),
        alignment: Alignment.center,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final roomy = constraints.maxWidth > 420;
            final gap = roomy ? 8.0 : 5.0;
            // Two sliders share what the keys and the seven gaps leave.
            final slider = math.max(
              40.0,
              math.min(
                _sliderMax,
                (constraints.maxWidth - 12 - _keysWidth - 7 * gap) / 2,
              ),
            );
            return FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: gap,
                    children: [
                      SeekSlider(
                        key: const ValueKey<String>('strip-seek'),
                        pencil: PencilPlayer.active,
                        width: slider,
                        position: service.position,
                        duration: service.duration,
                        onSeek: (value) => unawaited(service.seekTo(value)),
                      ),
                      _icon(
                        'previous',
                        Icons.skip_previous_sharp,
                        () => unawaited(service.previous()),
                      ),
                      _icon(
                        'play',
                        service.isPlaying
                            ? Icons.pause_sharp
                            : Icons.play_arrow_sharp,
                        () => unawaited(service.togglePlay()),
                      ),
                      _icon(
                        'stop',
                        Icons.stop_sharp,
                        () => unawaited(service.stop()),
                      ),
                      _icon(
                        'next',
                        Icons.skip_next_sharp,
                        () => unawaited(service.next()),
                      ),
                      TapRegion(
                        groupId: kPlaylistTapGroup,
                        child: _icon(
                          'eject',
                          Icons.queue_music_sharp,
                          view.togglePlaylist,
                        ),
                      ),
                      _icon(
                        'mute',
                        service.volume == 0
                            ? Icons.volume_off_sharp
                            : Icons.volume_up_sharp,
                        () => unawaited(service.toggleMute()),
                      ),
                      VolumeSlider(
                        key: const ValueKey<String>('strip-volume'),
                        pencil: PencilPlayer.active,
                        width: slider,
                        capsule: true,
                        value: service.volume,
                        color: PlayerPalette.black,
                        knobColor: PlayerPalette.orange,
                        onChanged: (value) =>
                            unawaited(service.setVolume(value)),
                        onChangeEnd: () => unawaited(service.saveVolume()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      _word('vis', 'VIS', 36, view.nextMode),
                      _word(
                        'shuffle',
                        'SHUF',
                        38,
                        () => unawaited(service.toggleShuffle()),
                        pressed: service.shuffle,
                      ),
                      _word(
                        'repeat',
                        'REP',
                        32,
                        () => unawaited(service.toggleRepeat()),
                        pressed: service.repeat,
                      ),
                      _word(
                        'bass',
                        'BASS',
                        38,
                        () => unawaited(service.toggleBass()),
                        pressed: service.bass,
                      ),
                      _word('equalizer', 'EQ', 30, view.toggleEqualizer),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
