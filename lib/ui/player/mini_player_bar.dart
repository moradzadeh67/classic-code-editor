import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../services/music_service.dart';
import '../../services/theme_service.dart';
import '../retro/retro_border.dart';
import '../retro/retro_button.dart';
import 'player_view.dart';
import 'player_widgets.dart';

/// `m:ss` of a song time.
String formatSongTime(Duration time) =>
    '${time.inMinutes}:${(time.inSeconds % 60).toString().padLeft(2, '0')}';

/// The thin music player at the right end of the menu bar: folder, previous,
/// play / pause, stop, next, volume and the song's progress.
class MiniPlayerBar extends StatefulWidget {
  MiniPlayerBar({super.key, MusicService? service})
    : service = service ?? MusicService.instance;

  final MusicService service;

  @override
  State<MiniPlayerBar> createState() => _MiniPlayerBarState();
}

class _MiniPlayerBarState extends State<MiniPlayerBar> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.service.restore());
  }

  Widget _button(
    String key,
    IconData icon,
    String tooltip,
    VoidCallback onPressed,
  ) {
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: RetroButton(
        key: ValueKey<String>('player-$key'),
        padding: const EdgeInsets.symmetric(horizontal: 3),
        onPressed: onPressed,
        child: Tooltip(
          message: tooltip,
          child: Icon(icon, size: 14, color: ThemeService.instance.colors.text),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    final view = PlayerViewController.instance;
    // Rule 8: theme colors, so the subtree rebuilds and is never const.
    return ListenableBuilder(
      listenable: Listenable.merge([service, view, ThemeService.instance]),
      builder: (context, _) {
        final text = TextStyle(
          fontFamily: 'Arial',
          fontSize: 11,
          color: ThemeService.instance.colors.text,
        );
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Sets the player apart from the menus: the toolbar's etched line.
            Container(
              key: const ValueKey<String>('player-separator'),
              width: 2,
              height: 18,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: ThemeService.instance.colors.borderDark,
                  ),
                  right: BorderSide(
                    color: ThemeService.instance.colors.borderLight,
                  ),
                ),
              ),
            ),
            _button(
              'folder',
              Icons.queue_music_sharp,
              'Playlists',
              view.togglePlaylist,
            ),
            _button(
              'previous',
              Icons.skip_previous_sharp,
              'Previous song',
              () => unawaited(service.previous()),
            ),
            _button(
              'play',
              service.isPlaying ? Icons.pause_sharp : Icons.play_arrow_sharp,
              service.isPlaying ? 'Pause music' : 'Play music',
              () => unawaited(service.togglePlay()),
            ),
            _button(
              'stop',
              Icons.stop_sharp,
              'Stop music',
              () => unawaited(service.stop()),
            ),
            _button(
              'next',
              Icons.skip_next_sharp,
              'Next song',
              () => unawaited(service.next()),
            ),
            const SizedBox(width: 6),
            VolumeSlider(
              key: const ValueKey<String>('player-volume'),
              width: 91,
              value: service.volume,
              capsule: true,
              color: PlayerPalette.black,
              knobColor: PlayerPalette.orange,
              onChanged: (value) => unawaited(service.setVolume(value)),
              onChangeEnd: () => unawaited(service.saveVolume()),
            ),
            SizedBox(
              width: 24,
              child: Text(
                '${(service.volume * 100).round()}',
                textAlign: TextAlign.center,
                maxLines: 1,
                softWrap: false,
                style: text.copyWith(fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 6),
            SeekSlider(
              key: const ValueKey<String>('player-progress'),
              width: 110,
              position: service.position,
              duration: service.duration,
              label:
                  service.error ??
                  service.title ??
                  'Choose a folder of MP3 files',
              onSeek: (value) => unawaited(service.seekTo(value)),
            ),
            const SizedBox(width: 2),
            _button(
              'visualizer',
              view.place == VisualizerPlace.closed
                  ? Icons.arrow_drop_down_sharp
                  : Icons.arrow_drop_up_sharp,
              view.place == VisualizerPlace.closed
                  ? 'Show visualizer'
                  : 'Hide visualizer',
              view.toggleVisualizer,
            ),
            _button(
              'panel',
              Icons.view_sidebar_sharp,
              view.panelOpen ? 'Close player panel' : 'Open player panel',
              view.togglePanel,
            ),
            const SizedBox(width: 4),
            // The playing list and the song's time; a click opens the list.
            Tooltip(
              message: 'Edit this playlist',
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  key: const ValueKey<String>('player-list'),
                  onTap: view.openPlaylist,
                  child: Container(
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: RetroBorder.sunken(
                      backgroundColor: ThemeService.liveValuesBackground,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 80),
                          child: Text(
                            service.playlists[service.currentPlaylist].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.copyWith(
                              fontSize: 12,
                              color: PlayerPalette.amber,
                            ),
                          ),
                        ),
                        Text(
                          service.error != null
                              ? 'Error'
                              : '${formatSongTime(service.position)} / '
                                    '${formatSongTime(service.duration)}',
                          maxLines: 1,
                          style: text.copyWith(
                            fontSize: 12,
                            color: ThemeService.liveValuesText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
