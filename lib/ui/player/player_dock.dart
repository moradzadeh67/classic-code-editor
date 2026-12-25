import 'package:material_ui/material_ui.dart';

import '../../services/music_service.dart';
import 'equalizer_window.dart';
import 'player_panel.dart';
import 'player_strip.dart';
import 'player_view.dart';
import 'playlist_window.dart';
import 'visualizer_box.dart';

/// Lays the player's windows over the IDE: the visualizer (in its corner or
/// floating) and the drawer panel that slides in from the right edge.
class PlayerDock extends StatelessWidget {
  PlayerDock({super.key, required this.child, MusicService? service})
    : service = service ?? MusicService.instance;

  final Widget child;
  final MusicService service;

  /// Height of the menu bar, where the mini player sits.
  static const double top = 32;
  static const double _right = 1;
  static const double _stripHeight = 60;

  @override
  Widget build(BuildContext context) {
    final view = PlayerViewController.instance;
    return LayoutBuilder(
      builder: (context, constraints) => ListenableBuilder(
        listenable: view,
        builder: (context, _) {
          final width = VisualizerBox.widthFor(small: view.small);
          final height =
              VisualizerBox.heightFor(width) +
              (view.controlsOpen ? 2 + _stripHeight : 0);
          // Beside the drawer panel while that is open.
          final corner = Offset(
            constraints.maxWidth -
                width -
                _right -
                (view.panelOpen ? PlayerPanel.width + 2 : 0),
            top,
          );
          final floating = view.place == VisualizerPlace.floating;
          // Kept inside the window, also after it was made smaller.
          Offset inside(Offset at) => Offset(
            at.dx.clamp(0.0, _atLeastZero(constraints.maxWidth - width)),
            at.dy.clamp(0.0, _atLeastZero(constraints.maxHeight - height)),
          );
          view.keepInside = inside;
          final at = inside(floating ? view.floatAt : corner);
          Offset insideEqualizer(Offset at) => Offset(
            at.dx.clamp(
              0.0,
              _atLeastZero(constraints.maxWidth - EqualizerWindow.width),
            ),
            at.dy.clamp(
              0.0,
              _atLeastZero(constraints.maxHeight - EqualizerWindow.height),
            ),
          );
          final equalizerAt = insideEqualizer(
            view.equalizerAt ??
                Offset((constraints.maxWidth - EqualizerWindow.width) / 2, 90),
          );
          Offset insidePlaylist(Offset at) => Offset(
            at.dx.clamp(
              0.0,
              _atLeastZero(constraints.maxWidth - PlaylistWindow.width),
            ),
            at.dy.clamp(
              0.0,
              _atLeastZero(constraints.maxHeight - PlaylistWindow.height),
            ),
          );
          final playlistAt = insidePlaylist(
            view.playlistAt ?? const Offset(40, 70),
          );
          return Stack(
            children: [
              Positioned.fill(child: child),
              if (floating || view.place == VisualizerPlace.corner)
                Positioned(
                  left: at.dx,
                  top: at.dy,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      VisualizerBox(service: service),
                      if (view.controlsOpen) ...[
                        const SizedBox(height: 2),
                        SizedBox(
                          width: width,
                          height: _stripHeight,
                          child: PlayerStrip(service: service),
                        ),
                      ],
                    ],
                  ),
                ),
              if (view.playlistOpen)
                Positioned(
                  left: playlistAt.dx,
                  top: playlistAt.dy,
                  child: PlaylistWindow(
                    service: service,
                    onDrag: (delta) => view.movePlaylist(
                      insidePlaylist((view.playlistAt ?? playlistAt) + delta),
                    ),
                  ),
                ),
              if (view.equalizerOpen)
                Positioned(
                  left: equalizerAt.dx,
                  top: equalizerAt.dy,
                  child: EqualizerWindow(
                    service: service,
                    onDrag: (delta) => view.moveEqualizer(
                      insideEqualizer(
                        (view.equalizerAt ?? equalizerAt) + delta,
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: top,
                right: 0,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, animation) => ClipRect(
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(1, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: view.panelOpen
                      ? PlayerPanel(service: service)
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static double _atLeastZero(double value) => value < 0 ? 0 : value;
}
