// Plays the music-player demo inside the real app and records it.
//
// The app draws its own frames into ffmpeg, so no screen recording permission
// and no clicking are needed. Run it with an isolated home folder:
//
//   flutter build macos --profile -t tool/demo_player.dart \
//     --dart-define=DEMO_OUT=/tmp/demo_player.mp4
//   CFFIXED_USER_HOME=<demo home> HOME=<demo home> \
//     "build/macos/Build/Products/Profile/Classic Code Editor.app/Contents/MacOS/Classic Code Editor"
//
// The demo home needs a saved session, the Quest theme and a playlist.

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:classic_code_editor/app.dart';
import 'package:classic_code_editor/services/music_service.dart';
import 'package:classic_code_editor/services/theme_service.dart';
import 'package:classic_code_editor/ui/explorer/file_explorer_panel.dart';
import 'package:classic_code_editor/ui/player/player_panel.dart';
import 'package:classic_code_editor/ui/player/player_view.dart';
import 'package:classic_code_editor/ui/player/visualizer_box.dart';
import 'package:classic_code_editor/ui/retro/pencil_textures.dart';
import 'package:classic_code_editor/ui/shell/retro_menu_bar.dart';
import 'package:classic_code_editor/ui/shell/retro_toolbar.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

const String _out = String.fromEnvironment(
  'DEMO_OUT',
  defaultValue: '/tmp/demo_player.mp4',
);
const int _fps = 12;

final GlobalKey _boundary = GlobalKey();
final PlayerViewController _view = PlayerViewController.instance;
bool _recording = true;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeService.instance.load();
  await PencilTextures.load();
  runApp(RepaintBoundary(key: _boundary, child: const RetroDartApp()));
  await _wait(4000);

  // The app starts on an empty tab: open the sample program.
  final explorer = _find<FileExplorerPanel>();
  explorer.onOpenFile(const String.fromEnvironment('DEMO_FILE'));
  await _wait(1500);

  final music = MusicService.instance;
  await music.restore();
  // The visualizer reads the song file, so a silent player still moves it.
  await music.setVolume(0);
  await music.playTrack(0, 0);

  final recorder = _record();
  try {
    await _scenario();
  } catch (error, stack) {
    stderr.writeln('DEMO failed: $error\n$stack');
  }
  _recording = false;
  await recorder;
  await music.stop();
  stdout.writeln('DEMO done: $_out');
  exit(0);
}

Future<void> _wait(int milliseconds) =>
    Future<void>.delayed(Duration(milliseconds: milliseconds));

/// The first widget of type [T] on screen.
T _find<T extends Widget>() {
  T? found;
  void visit(Element element) {
    if (found != null) return;
    final widget = element.widget;
    if (widget is T) {
      found = widget;
      return;
    }
    element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement!.visitChildren(visit);
  return found!;
}

Size get _window =>
    (_boundary.currentContext!.findRenderObject()! as RenderBox).size;

void _run() => _find<RetroToolbar>().onRun!();

void _toggleConsole() => _find<RetroMenuBar>().onToggleConsole!();

void _toggleExplorer() => _find<RetroMenuBar>().onToggleFileExplorer!();

void _drawer(bool open) {
  if (_view.panelOpen != open) _view.togglePanel();
}

void _small(bool small) {
  if (_view.small != small) _view.toggleSize();
}

void _controls(bool open) {
  if (_view.controlsOpen != open) _view.toggleControls();
}

/// Drags the floating box to [target] the way a hand would: eased, not jumped.
Future<void> _glide(Offset target) async {
  final from = _view.floatAt;
  const steps = 45;
  for (var i = 1; i <= steps; i++) {
    final t = Curves.easeInOut.transform(i / steps);
    _view.floatTo(Offset.lerp(from, target, t)!);
    await _wait(20);
  }
}

/// Three places for the box, clear of the drawer while that is open.
List<Offset> _places() {
  final window = _window;
  final width = VisualizerBox.widthFor(small: _view.small);
  final height = VisualizerBox.heightFor(width) + (_view.controlsOpen ? 62 : 0);
  final right =
      window.width - width - 8 - (_view.panelOpen ? PlayerPanel.width + 4 : 0);
  return <Offset>[
    const Offset(8, 74),
    Offset((window.width - width) / 2, (window.height - height) / 2),
    Offset(right, window.height - height - 36),
  ];
}

Future<void> _tour() async {
  for (final place in _places()) {
    await _glide(place);
    await _wait(350);
    _view.nextMode();
    await _wait(900);
  }
}

Future<void> _scenario() async {
  stdout.writeln('DEMO window: $_window');
  _drawer(false);
  _controls(false);
  _small(true);
  _view.floatTo(Offset(_window.width - 360, 74));
  _run();
  await _wait(1200);

  // Small box: one trip to each place.
  await _tour();

  // Panels close and come back once, under the moving box.
  _toggleConsole();
  _toggleExplorer();
  await _glide(Offset(8, _window.height - 330));
  await _wait(600);
  _toggleConsole();
  _toggleExplorer();
  await _wait(900);

  // Big box: one move bare, one with its strip.
  _small(false);
  await _glide(Offset(_window.width / 3, 120));
  _view.nextMode();
  await _wait(800);
  _controls(true);
  await _glide(Offset(_window.width / 2, 300));
  await _wait(800);

  // The drawer once, then small again.
  _controls(false);
  _small(true);
  _drawer(true);
  await _wait(1600);
  _drawer(false);
  await _glide(Offset(_window.width - 360, 74));
  await _wait(800);
}

/// Feeds frames of the window to ffmpeg at a steady [_fps] until the scenario
/// ends; a slow frame is repeated, so the film keeps real time.
Future<void> _record() async {
  final boundary =
      _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final ratio = 960 / boundary.size.width;
  final width = 960;
  final first = await boundary.toImage(pixelRatio: ratio);
  final height = first.height;
  first.dispose();
  final ffmpeg = await Process.start('/opt/homebrew/bin/ffmpeg', <String>[
    '-loglevel', 'error', '-y', //
    '-f', 'rawvideo', '-pix_fmt', 'rgba',
    '-s', '${width}x$height', '-r', '$_fps', '-i', '-',
    '-vf', 'crop=trunc(iw/2)*2:trunc(ih/2)*2',
    '-c:v', 'libx264', '-crf', '12', '-pix_fmt', 'yuv420p', _out,
  ]);
  unawaited(ffmpeg.stderr.forEach(stderr.add));
  unawaited(ffmpeg.stdout.drain<void>());

  final clock = Stopwatch()..start();
  var written = 0;
  while (_recording) {
    final image = await boundary.toImage(pixelRatio: ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    final due = clock.elapsedMilliseconds * _fps ~/ 1000;
    if (data != null) {
      for (; written <= due; written++) {
        ffmpeg.stdin.add(data.buffer.asUint8List());
      }
      await ffmpeg.stdin.flush();
    }
    await _wait(1000 ~/ _fps ~/ 2);
  }
  await ffmpeg.stdin.close();
  stdout.writeln('DEMO frames: $written, ffmpeg ${await ffmpeg.exitCode}');
}
