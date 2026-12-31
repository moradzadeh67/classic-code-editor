import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../services/music_service.dart';
import '../../services/theme_service.dart';
import '../retro/retro_border.dart';
import '../retro/retro_button.dart';
import '../retro/retro_separator.dart';
import '../fx/panel_fx.dart';
import 'player_view.dart';
import 'player_widgets.dart';

/// `m:ss` of a song time, `h:mm:ss` from one hour on.
String formatSongTime(Duration time) {
  String two(int value) => value.toString().padLeft(2, '0');
  final seconds = two(time.inSeconds % 60);
  if (time.inHours == 0) return '${time.inMinutes}:$seconds';
  return '${time.inHours}:${two(time.inMinutes % 60)}:$seconds';
}

/// How much the menu bar magnifies the player: buttons, icons, lettering and
/// shadows grow together.
const double kMiniPlayerScale = 1.25;

/// The height of the player before it is magnified: that of its `|`, which
/// stands as tall on screen as the toolbar's (33px where the toolbar is taller
/// for its shadows, 30px elsewhere).
double miniPlayerHeight() =>
    (ThemeService.instance.colors.frame.shadowsOnRequest ? 33 : 30) /
    kMiniPlayerScale;

/// The widest the song's name is in the menu bar, before magnification.
const double kMiniSongWidth = 110;

/// What follows a song name that was cut. Drawn in Arial, whose dots stand
/// closer together than the typewriter's.
const String kSongEllipsis = '...';

/// [name] as it fits in [maxWidth]: a name that is too long is cut, and `cut`
/// says that [kSongEllipsis] (in [ellipsisStyle]) has to follow it.
({String name, bool cut}) fitSongName(
  String name,
  double maxWidth,
  TextStyle style,
  TextStyle ellipsisStyle, {
  TextScaler scaler = TextScaler.noScaling,
}) {
  final painter = TextPainter(
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  );
  bool fits(String text, bool cut) {
    painter.text = TextSpan(
      text: text,
      style: style,
      children: [if (cut) TextSpan(text: kSongEllipsis, style: ellipsisStyle)],
    );
    painter.layout();
    return painter.width <= maxWidth;
  }

  var result = name;
  var cut = false;
  if (!fits(result, cut)) {
    cut = true;
    // By code points, so a surrogate pair is never split.
    final runes = name.runes.toList();
    do {
      runes.removeLast();
      result = String.fromCharCodes(runes).trimRight();
    } while (runes.isNotEmpty && !fits(result, cut));
  }
  painter.dispose();
  return (name: result, cut: cut);
}

/// The thin music player at the right end of the menu bar: folder, previous,
/// play / pause, next, volume and the song's progress.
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

  /// The room left for the song's name: a time that is wider than
  /// `00:00 / 00:00` (a song of an hour or more) takes it from the name.
  double _songWidth(BuildContext context, String time, TextStyle style) {
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    double widthOf(String text) {
      painter.text = TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      );
      painter.layout();
      return painter.width;
    }

    final extra = widthOf(time) - widthOf('00:00 / 00:00');
    painter.dispose();
    return extra > 0 ? kMiniSongWidth - extra : kMiniSongWidth;
  }

  /// The current song's name, between the list's name and the time.
  Widget _songName(BuildContext context, String title, double maxWidth) {
    const style = TextStyle(
      fontFamily: 'CMUTypewriter',
      fontSize: 12,
      color: PlayerPalette.songBlue,
    );
    const dots = TextStyle(fontFamily: 'Arial');
    final base = DefaultTextStyle.of(context).style.merge(style);
    final fitted = fitSongName(
      title,
      maxWidth,
      base,
      base.merge(dots),
      scaler: MediaQuery.textScalerOf(context),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Text.rich(
        TextSpan(
          text: fitted.name,
          children: [
            if (fitted.cut) const TextSpan(text: kSongEllipsis, style: dots),
          ],
        ),
        key: const ValueKey<String>('player-song'),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.clip,
        style: style,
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
        final time = service.error != null
            ? 'Error'
            : '${formatSongTime(service.position)} / '
                  '${formatSongTime(service.duration)}';
        final timeStyle = text.copyWith(
          fontSize: 12,
          color: ThemeService.liveValuesText,
        );
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Sets the player apart from the menus, like the toolbar's groups.
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: RetroSeparator(
                key: const ValueKey<String>('player-separator'),
                height: miniPlayerHeight(),
                scale: kMiniPlayerScale,
              ),
            ),
            TapRegion(
              groupId: kPlaylistTapGroup,
              child: _button(
                'folder',
                Icons.queue_music_sharp,
                'Playlists',
                view.togglePlaylist,
              ),
            ),
            _button(
              'previous',
              Icons.skip_previous_sharp,
              'Previous song',
              () => unawaited(service.previous()),
            ),
            // One key for both, to keep the bar short.
            _button(
              'play',
              service.isPlaying ? Icons.pause_sharp : Icons.play_arrow_sharp,
              service.isPlaying ? 'Pause music' : 'Play music',
              () => unawaited(service.togglePlay()),
            ),
            _button(
              'next',
              Icons.skip_next_sharp,
              'Next song',
              () => unawaited(service.next()),
            ),
            const SizedBox(width: 6),
            _button(
              'mute',
              service.volume == 0
                  ? Icons.volume_off_sharp
                  : Icons.volume_up_sharp,
              service.volume == 0 ? 'Unmute music' : 'Mute music',
              () => unawaited(service.toggleMute()),
            ),
            const SizedBox(width: 4),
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
            FxAnchor(
              slot: FxSlot.visualizer,
              child: _button(
                'visualizer',
                view.place == VisualizerPlace.closed
                    ? Icons.arrow_drop_down_sharp
                    : Icons.arrow_drop_up_sharp,
                view.place == VisualizerPlace.closed
                    ? 'Show visualizer'
                    : 'Hide visualizer',
                view.toggleVisualizer,
              ),
            ),
            FxAnchor(
              slot: FxSlot.playerPanel,
              child: _button(
                'panel',
                Icons.view_sidebar_sharp,
                view.panelOpen ? 'Close player panel' : 'Open player panel',
                view.togglePanel,
              ),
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
                        if (service.title case final title?)
                          _songName(
                            context,
                            title,
                            _songWidth(context, time, timeStyle),
                          ),
                        Text(time, maxLines: 1, style: timeStyle),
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
