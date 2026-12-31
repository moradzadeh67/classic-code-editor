import 'package:material_ui/material_ui.dart';

import 'visualizer_levels.dart';

/// Ties the keys that open and close the playlist window to the window, so a
/// click on one is not a click outside it.
const String kPlaylistTapGroup = 'playlist';

/// Where the visualizer box is shown.
enum VisualizerPlace {
  closed,

  /// Under the mini player, at the top right of the window.
  corner,

  /// Wherever the user dragged it inside the window.
  floating,

  /// At the right end of the bottom (Console) area.
  console,
}

/// Which parts of the music player are on screen. Only the looks: the music
/// itself lives in `MusicService`.
class PlayerViewController extends ChangeNotifier {
  static final PlayerViewController instance = PlayerViewController();

  VisualizerPlace _place = VisualizerPlace.closed;
  VisualizerPlace _lastPlace = VisualizerPlace.corner;
  VisualizerMode _mode = VisualizerMode.bars;
  bool _small = true;
  bool _panelOpen = false;
  bool _controlsOpen = true;
  Offset _floatAt = Offset.zero;
  bool _equalizerOpen = false;
  Offset? _equalizerAt;

  bool _playlistOpen = false;
  Offset? _playlistAt;
  int? _shownList;

  bool get playlistOpen => _playlistOpen;

  /// Where the playlist window was dragged, or null if it never was.
  Offset? get playlistAt => _playlistAt;

  /// The playlist the window looks at; null follows the playing one.
  int? get shownList => _shownList;

  void togglePlaylist() {
    _playlistOpen = !_playlistOpen;
    _shownList = null;
    notifyListeners();
  }

  /// Opens the playlist window at the list that is playing.
  void openPlaylist() {
    _playlistOpen = true;
    _shownList = null;
    notifyListeners();
  }

  void closePlaylist() {
    if (!_playlistOpen) return;
    _playlistOpen = false;
    _shownList = null;
    notifyListeners();
  }

  void movePlaylist(Offset position) {
    _playlistAt = position;
    notifyListeners();
  }

  void showList(int? list) {
    _shownList = list;
    notifyListeners();
  }

  VisualizerPlace get place => _place;
  VisualizerMode get mode => _mode;
  bool get small => _small;
  bool get panelOpen => _panelOpen;

  /// The control panel under the box.
  bool get controlsOpen => _controlsOpen;
  bool get equalizerOpen => _equalizerOpen;

  /// Where the equalizer window was dragged, or null if it never was.
  Offset? get equalizerAt => _equalizerAt;

  /// Top left corner of the floating box.
  Offset get floatAt => _floatAt;

  /// Opens the box where it was last, or closes it.
  void toggleVisualizer() {
    if (_place == VisualizerPlace.closed) {
      moveTo(_lastPlace);
    } else {
      closeVisualizer();
    }
  }

  void closeVisualizer() => moveTo(VisualizerPlace.closed);

  void moveTo(VisualizerPlace place) {
    if (_place != VisualizerPlace.closed) _lastPlace = _place;
    if (place != VisualizerPlace.closed) _lastPlace = place;
    _place = place;
    notifyListeners();
  }

  /// Keeps a box position inside the window. Set by the dock, which knows the
  /// size of both.
  Offset Function(Offset) keepInside = (position) => position;

  /// The box, last shown at [from], was dragged by [delta]: it floats now.
  void dragBox(Offset from, Offset delta) =>
      floatTo(keepInside(keepInside(from) + delta));

  void floatTo(Offset position) {
    _floatAt = position;
    moveTo(VisualizerPlace.floating);
  }

  void nextMode() {
    _mode = _mode.next;
    notifyListeners();
  }

  void toggleSize() {
    _small = !_small;
    notifyListeners();
  }

  void toggleEqualizer() {
    _equalizerOpen = !_equalizerOpen;
    notifyListeners();
  }

  void moveEqualizer(Offset position) {
    _equalizerAt = position;
    notifyListeners();
  }

  void toggleControls() {
    _controlsOpen = !_controlsOpen;
    notifyListeners();
  }

  void togglePanel() {
    _panelOpen = !_panelOpen;
    notifyListeners();
  }
}
