import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/tux_state.dart';
import '../../services/editor_settings_service.dart';
import '../../services/theme_service.dart';
import '../../services/tux_status_service.dart';
import '../retro/pencil_textures.dart';
import '../retro/retro_border.dart';
import '../retro/retro_colors.dart';
import '../retro/theme_frame.dart';

/// Key of the monitor, for widget tests and tooling.
const Key kTuxStatusMonitorKey = ValueKey<String>('tux-status-monitor');

/// Key of the monitor's message text.
const Key kTuxStatusMessageKey = ValueKey<String>('tux-status-message');

/// Key of the framed message readout.
const Key kTuxStatusReadoutKey = ValueKey<String>('tux-status-readout');

/// Retro "Tux Status Monitor": a full-width strip under the bottom panel tabs
/// with the message on the left and an animated Tux on the right.
///
/// The strip is [stripHeight] tall: a [spriteSize] row with 2 px free above
/// and below. The message sits in an even double frame (a dark 2 px line
/// around a light 2 px line, the same on all four sides), two lines at most.
/// The 60x60 sprite is
/// drawn at 40x40 with nearest-neighbour sampling: nothing is cropped, and on a
/// Retina screen (80 device pixels) no sprite pixel is lost.
///
/// [TuxState.idle] uses the IDE theme's panel and text colors, so it looks
/// different in each of the four themes; every other state uses its own fixed
/// colors. Switching to a state that [TuxState.shakes] gives the content a
/// short horizontal shake.
///
/// It only shows what real events reported (see `TuxActivityTracker`); the
/// one control is the mute button.
class TuxStatusMonitor extends StatefulWidget {
  /// Creates a monitor for [service] (the app-wide instance by default).
  TuxStatusMonitor({super.key, TuxStatusService? service})
    : service = service ?? TuxStatusService.instance;

  /// Where the state and message come from.
  final TuxStatusService service;

  /// Side of the square sprite, and height of the message frame.
  static const double spriteSize = 40;

  /// Side of the raised box around the sprite: the sprite plus its 2px bevel.
  static const double spriteBoxSize = spriteSize + 4;

  /// Free space above and below the content.
  static const double inset = 2;

  /// Height of the whole strip.
  static const double stripHeight = spriteSize + 2 * inset;

  /// How long one shake lasts.
  static const Duration shakeDuration = Duration(milliseconds: 450);

  /// Bundled Liga Comic Mono (`assets/fonts/LICENSE_LIGA_COMIC_MONO.txt`), the
  /// same family the editor offers as `EditorFontFamily.ligaComicMono`.
  static const String messageFontFamily = 'LigaComicMono';

  /// Size of the message text.
  static const double messageFontSize = 14;

  /// Line height factor of the message: two lines (2 x 14 x 1.1 = 30.8 px)
  /// fit the 32 px field inside the frame.
  static const double messageLineHeight = 1.1;

  /// Side of the mute button.
  static const double muteButtonSize = 25;

  /// Size of the speaker glyph on the mute button.
  static const double muteIconSize = 17;

  @override
  State<TuxStatusMonitor> createState() => _TuxStatusMonitorState();
}

/// Key of the mute / unmute button.
const Key kTuxMuteButtonKey = ValueKey<String>('tux-mute-button');

/// The small raised speaker button that mutes and unmutes the Tux sounds.
class _MuteButton extends StatelessWidget {
  const _MuteButton({
    required this.muted,
    required this.panel,
    required this.iconColor,
  });

  final bool muted;
  final Color panel;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final shadow = ThemeService.instance.colors.solidShadows;
    return Tooltip(
      message: muted ? 'Unmute Tux sounds' : 'Mute Tux sounds',
      child: GestureDetector(
        key: kTuxMuteButtonKey,
        onTap: () => EditorSettingsService.instance.setTuxSoundMuted(!muted),
        child: Container(
          width: TuxStatusMonitor.muteButtonSize,
          height: TuxStatusMonitor.muteButtonSize,
          decoration: muted
              ? RetroBorder.pressed(backgroundColor: panel, shadow: shadow)
              : RetroBorder.raised(backgroundColor: panel, shadow: shadow),
          alignment: Alignment.center,
          child: Transform.translate(
            offset: RetroBorder.contentShift(pressed: muted, shadow: shadow),
            child: Icon(
              muted ? Icons.volume_off : Icons.volume_up,
              size: TuxStatusMonitor.muteIconSize,
              color: iconColor,
            ),
          ),
        ),
      ),
    );
  }
}

class _TuxStatusMonitorState extends State<TuxStatusMonitor>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: TuxStatusMonitor.shakeDuration,
  );

  /// The service's [TuxStatusService.shakeCount] at the last shake. Read in
  /// [initState], not lazily: a lazy read would first happen *after* the
  /// count grew, and the first shake would be lost.
  late int _seenShakeCount;

  @override
  void initState() {
    super.initState();
    _seenShakeCount = widget.service.shakeCount;
    widget.service.addListener(_onServiceChanged);
  }

  @override
  void didUpdateWidget(TuxStatusMonitor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.service != widget.service) {
      oldWidget.service.removeListener(_onServiceChanged);
      widget.service.addListener(_onServiceChanged);
      _seenShakeCount = widget.service.shakeCount;
    }
  }

  @override
  void dispose() {
    widget.service.removeListener(_onServiceChanged);
    _shake.dispose();
    super.dispose();
  }

  void _onServiceChanged() {
    final count = widget.service.shakeCount;
    if (count != _seenShakeCount) {
      _seenShakeCount = count;
      _shake.forward(from: 0);
    }
  }

  /// A few decaying swings left and right, at most 3 px.
  Offset _shakeOffset(double t) {
    if (t == 0 || t == 1) return Offset.zero;
    return Offset(math.sin(t * math.pi * 6) * 3 * (1 - t), 0);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      // The frame and the idle colors follow the IDE theme; the other states
      // follow the Tux state.
      listenable: Listenable.merge([
        widget.service,
        ThemeService.instance,
        EditorSettingsService.instance,
      ]),
      builder: (context, _) {
        final state = widget.service.state;
        final panel =
            ThemeService.instance.uiColors['panel'] ?? RetroColors.panel;
        final colors = ThemeService.instance.colors;
        final background = state.followsTheme
            ? (colors.banner ?? panel)
            : Color(state.backgroundArgb);
        final textColor = state.followsTheme
            ? (colors.bannerText ?? colors.text)
            : Color(state.textArgb);
        // Every theme but Neon Concrete and Quest shows 3 px of white
        // around the message.
        final whiteBand =
            !colors.solidShadows &&
            ThemeService.instance.currentTheme != ThemeType.quest;
        final chalk = colors.frame.chalk;
        return Container(
          height: TuxStatusMonitor.stripHeight,
          color: RetroColors.chrome,
          padding: const EdgeInsets.symmetric(
            horizontal: 4,
            vertical: TuxStatusMonitor.inset,
          ),
          child: AnimatedBuilder(
            animation: _shake,
            builder: (context, child) => Transform.translate(
              offset: _shakeOffset(_shake.value),
              child: child,
            ),
            child: KeyedSubtree(
              key: kTuxStatusMonitorKey,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    // Even double frame: the same dark-then-light 2 px
                    // lines on all four sides.
                    child: Container(
                      key: kTuxStatusReadoutKey,
                      decoration: colors.solidShadows
                          ? BrutalistDecoration(
                              frame: colors.frame,
                              fill: background,
                              shape: BrutalistShape.raised,
                            )
                          : RetroBorder.flat(
                              backgroundColor: panel,
                              borderColor: RetroColors.borderDark,
                            ).copyWith(
                              // The chalk line is the white band itself.
                              border: chalk
                                  ? Border.all(
                                      color: RetroColors.borderDark,
                                      width: 3,
                                    )
                                  : null,
                            ),
                      // The text stays off the shadow.
                      padding: colors.solidShadows
                          ? EdgeInsets.only(
                              right: colors.frame.shadowOffset,
                              bottom: colors.frame.shadowOffset,
                            )
                          : null,
                      child: Container(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration:
                            RetroBorder.flat(
                              backgroundColor: background,
                              // One pen line is enough on paper. A theme
                              // with a trim line draws it here too: on Quest
                              // the fill is the color of the outer line.
                              borderColor: colors.frame.isBrutalist
                                  ? colors.frame.trim ?? background
                                  : RetroColors.borderLight,
                            ).copyWith(
                              border: whiteBand && !chalk
                                  ? Border.all(
                                      color: const Color(0xFFFFFFFF),
                                      width: 3,
                                    )
                                  : null,
                              // The state colors stay flat.
                              image:
                                  colors.frame.pencilFill && state.followsTheme
                                  ? const DecorationImage(
                                      image: AssetImage(
                                        PencilTextures.yellowAsset,
                                      ),
                                      repeat: ImageRepeat.repeat,
                                      scale: 4 / 3,
                                    )
                                  : null,
                            ),
                        child: Text(
                          widget.service.message,
                          key: kTuxStatusMessageKey,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: TuxStatusMonitor.messageFontFamily,
                            fontFamilyFallback: const <String>[
                              'Courier New',
                              'Menlo',
                            ],
                            fontSize: TuxStatusMonitor.messageFontSize,
                            height: whiteBand
                                ? 1.05
                                : TuxStatusMonitor.messageLineHeight,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  // Top-right mini button, Win98 style.
                  Align(
                    alignment: Alignment.topCenter,
                    child: _MuteButton(
                      muted: EditorSettingsService.instance.tuxSoundMuted,
                      panel: panel,
                      iconColor:
                          ThemeService.instance.uiColors['text'] ??
                          RetroColors.text,
                    ),
                  ),
                  const SizedBox(width: 4),
                  // A raised box lifts Tux off the strip; its face stays the
                  // panel color, so the sprite's transparent pixels look as
                  // before. The bevel uses the strip's top and bottom inset
                  // (hence the overflow), so the sprite keeps its 40 px.
                  SizedBox(
                    width: TuxStatusMonitor.spriteBoxSize,
                    child: OverflowBox(
                      minHeight: TuxStatusMonitor.spriteBoxSize,
                      maxHeight: TuxStatusMonitor.spriteBoxSize,
                      child: Container(
                        // Tux needs the whole box, so on paper it is a plain
                        // frame without a shadow.
                        decoration: colors.frame.isBrutalist
                            ? RetroBorder.sunken(
                                backgroundColor: RetroColors.button,
                              )
                            : RetroBorder.raised(backgroundColor: panel),
                        alignment: Alignment.center,
                        child: Image.asset(
                          // A pencil theme has its own drawing of every state.
                          colors.frame.pencilFill
                              ? state.pencilAssetPath
                              : state.assetPath,
                          key: ValueKey<TuxState>(state),
                          width: TuxStatusMonitor.spriteSize,
                          height: TuxStatusMonitor.spriteSize,
                          // The whole 60x60 sprite, scaled, never cropped.
                          fit: BoxFit.fill,
                          // CSS `image-rendering: pixelated`.
                          // The drawings are smooth, not pixel art.
                          filterQuality: colors.frame.pencilFill
                              ? FilterQuality.medium
                              : FilterQuality.none,
                          gaplessPlayback: true,
                          errorBuilder: (context, error, stackTrace) =>
                              Icon(Icons.pets, color: textColor),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
