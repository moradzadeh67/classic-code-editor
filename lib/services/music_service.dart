import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../models/playlist.dart';

/// The audio engine behind [MusicService].
abstract class MusicBackend {
  /// Opens [path] without starting it and returns its length.
  Future<Duration> load(String path);

  Future<void> play();

  Future<void> pause();

  Future<void> stop();

  Future<void> seek(Duration position);

  /// [volume] is 0..1.
  Future<void> setVolume(double volume);

  Future<Duration> position();

  /// Gain in dB of each of the [MusicService.eqFrequencies].
  Future<void> setEqualizer(List<double> gains);

  /// Loudness of the frequency bands (0..1, low to high) being heard now.
  Future<List<double>> spectrum();

  /// Called when a song has played to its end.
  set onCompleted(VoidCallback? callback);
}

/// The native macOS player (`macos/Runner/MainFlutterWindow.swift`).
class ChannelMusicBackend implements MusicBackend {
  static const MethodChannel _channel = MethodChannel(
    'classic_code_editor/music',
  );

  static Duration _duration(double? seconds) =>
      Duration(milliseconds: ((seconds ?? 0) * 1000).round());

  @override
  Future<Duration> load(String path) async =>
      _duration(await _channel.invokeMethod<double>('load', path));

  @override
  Future<void> play() => _channel.invokeMethod<void>('play');

  @override
  Future<void> pause() => _channel.invokeMethod<void>('pause');

  @override
  Future<void> stop() => _channel.invokeMethod<void>('stop');

  @override
  Future<void> seek(Duration position) =>
      _channel.invokeMethod<void>('seek', position.inMilliseconds / 1000);

  @override
  Future<void> setVolume(double volume) =>
      _channel.invokeMethod<void>('setVolume', volume);

  @override
  Future<Duration> position() async =>
      _duration(await _channel.invokeMethod<double>('position'));

  @override
  Future<void> setEqualizer(List<double> gains) =>
      _channel.invokeMethod<void>('setEqualizer', gains);

  @override
  Future<List<double>> spectrum() async =>
      await _channel.invokeListMethod<double>('spectrum') ?? const <double>[];

  @override
  set onCompleted(VoidCallback? callback) {
    _channel.setMethodCallHandler(
      callback == null
          ? null
          : (call) async {
              if (call.method == 'completed') callback();
            },
    );
  }
}

/// Plays the MP3 files of up to [maxPlaylists] playlists. The player widgets
/// only read this and call it, so the music goes on whatever the UI does.
class MusicService extends ChangeNotifier {
  MusicService({MusicBackend? backend, this._directoryProvider})
    : _backend = backend ?? ChannelMusicBackend() {
    _backend.onCompleted = () => unawaited(next(autoplay: true));
  }

  static final MusicService instance = MusicService();

  static const int maxPlaylists = 10;
  static const double volumeStep = 0.1;
  static const String _fileName = 'music_player.json';

  static const List<String> eqFrequencies = [
    '31', '62', '125', '250', '500', '1k', '2k', //
    '3k', '4k', '6k', '8k', '12k', '16k',
  ];
  static const double eqRange = 12;

  static const Map<String, List<double>> eqPresets = {
    'FLAT': [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    'ROCK': [5, 4, 3, 1, -1, -1, 0, 1, 2, 3, 3, 4, 4],
    'POP': [-1, 0, 2, 4, 5, 4, 2, 1, 0, -1, -1, -1, -1],
    'JAZZ': [3, 2, 1, 2, -1, -1, 0, 1, 1, 2, 2, 3, 3],
    'CLASSIC': [4, 3, 2, 0, 0, 0, -1, 0, 1, 2, 2, 3, 3],
    'BASS': [8, 7, 5, 3, 1, 0, 0, 0, 0, 0, 0, 0, 0],
    'VOICE': [-3, -2, -1, 1, 4, 5, 4, 3, 2, 1, 0, -1, -2],
    'HANDSFREE': [5, 5, 3, 1, -1, -1, 0, 2, 3, 2, 2, 4, 3],
  };

  /// What the BASS key adds to the low bands.
  static const List<double> _bassBoost = [
    6, 5, 3, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, //
  ];

  /// Settings written with the earlier ten bands get 3k, 6k and 12k from the
  /// bands around them.
  static List<double> _withNewBands(List<double> old) {
    if (old.length != 10) return old;
    double between(int i) => ((old[i] + old[i + 1]) / 2).roundToDouble();
    return [
      ...old.sublist(0, 7),
      between(6),
      old[7],
      between(7),
      old[8],
      between(8),
      old[9],
    ];
  }

  final MusicBackend _backend;
  final Future<Directory> Function()? _directoryProvider;

  List<Playlist> _playlists = const [Playlist('List 1')];

  /// The playlist the songs come from.
  int _current = 0;

  /// With shuffle on, the songs still to come: drawn ahead, so they can be
  /// shown before they play.
  final List<int> _queue = <int>[];
  Future<void> _saving = Future<void>.value();
  int _index = 0;
  bool _loaded = false;
  bool _playing = false;
  bool _restored = false;
  bool _shuffle = false;
  bool _repeat = false;
  final Random _random = Random();
  List<double> _gains = List<double>.filled(eqFrequencies.length, 0);
  bool _eqOn = true;
  bool _bass = false;
  double _volume = 0.7;

  /// The volume to come back to from silence.
  double _unmuted = 0.7;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  String? _error;
  Timer? _ticker;

  /// Numbers the load requests, so a slow one never overrides a newer one.
  int _request = 0;

  List<Playlist> get playlists => _playlists;

  /// The playlist that is playing.
  int get currentPlaylist => _current;

  /// Position of the current song in [tracks].
  int get index => _index;

  /// The songs of the playing playlist.
  List<String> get tracks => _playlists[_current].tracks;
  bool get isPlaying => _playing;

  /// The next song is picked at random.
  bool get shuffle => _shuffle;

  /// A song that ends starts again.
  bool get repeat => _repeat;

  /// Gain in dB of each band, as set on the equalizer.
  List<double> get eqGains => _gains;
  bool get eqOn => _eqOn;
  bool get bass => _bass;

  /// Name of the preset the bands are at, or `CUSTOM`.
  String get eqPreset {
    for (final MapEntry(:key, :value) in eqPresets.entries) {
      if (listEquals(value, eqGains)) return key;
    }
    return 'CUSTOM';
  }

  double get volume => _volume;
  Duration get position => _position;
  Duration get duration => _duration;

  /// Why the last action failed, or null.
  String? get error => _error;

  /// File name of a song without `.mp3`.
  static String songName(String path) {
    final name = path.split('/').last;
    return name.toLowerCase().endsWith('.mp3')
        ? name.substring(0, name.length - '.mp3'.length)
        : name;
  }

  /// Name of the current song, or null with an empty playlist.
  String? get title => tracks.isEmpty ? null : songName(tracks[_index]);

  /// The positions in [tracks] of the next [count] songs, soonest first.
  List<int> upcoming([int count = 3]) {
    final length = tracks.length;
    if (length < 2) return const <int>[];
    if (!_shuffle) {
      return [
        for (var i = 1; i <= min(count, length - 1); i++) (_index + i) % length,
      ];
    }
    _fillQueue(count);
    return _queue.take(count).toList();
  }

  /// Draws shuffled rounds until [count] songs wait, never the same one twice
  /// in a row.
  void _fillQueue(int count) {
    while (_queue.length < count) {
      final last = _queue.isEmpty ? _index : _queue.last;
      final round = [
        for (var i = 0; i < tracks.length; i++)
          if (i != last) i,
      ]..shuffle(_random);
      _queue.addAll(round);
    }
  }

  /// Restores the playlists and settings. Never starts playing.
  Future<void> restore() async {
    if (_restored) return;
    _restored = true;
    final file = await _settingsFile();
    if (file == null || !await file.exists()) return;
    try {
      final data = jsonDecode(await file.readAsString());
      if (data is! Map<String, dynamic>) return;
      final volume = data['volume'];
      if (volume is num) _volume = volume.toDouble().clamp(0.0, 1.0);
      _shuffle = data['shuffle'] == true;
      _repeat = data['repeat'] == true;
      _bass = data['bass'] == true;
      _eqOn = data['eqOn'] != false;
      final gains = data['eq'];
      if (gains is List && gains.every((g) => g is num)) {
        final read = _withNewBands([
          for (final g in gains.cast<num>())
            g.toDouble().clamp(-eqRange, eqRange),
        ]);
        if (read.length == eqFrequencies.length) _gains = read;
      }
      final saved = data['playlists'];
      if (saved is List) {
        final lists = saved
            .map(Playlist.fromJson)
            .nonNulls
            .take(maxPlaylists)
            .toList();
        if (lists.isNotEmpty) _playlists = lists;
        final current = data['current'];
        if (current is int && current >= 0 && current < _playlists.length) {
          _current = current;
        }
        final song = data['song'];
        if (song is int && song >= 0 && song < tracks.length) _index = song;
      } else {
        // Settings from before playlists held one folder.
        final folder = data['folder'];
        if (folder is String && await Directory(folder).exists()) {
          await openFolder(folder);
        }
      }
      notifyListeners();
    } on FormatException catch (e) {
      debugPrint('MusicService: unreadable settings: $e');
    } on FileSystemException catch (e) {
      debugPrint('MusicService: could not read settings: $e');
    }
  }

  /// Asks for a folder and adds its songs to playlist [list] (the playing one
  /// when null).
  Future<void> pickFolder([int? list]) async {
    try {
      await FilePicker.skipEntitlementsChecks();
      final picked = await FilePicker.getDirectoryPath();
      if (picked == null) return;
      final found = await _scan(picked);
      if (found != null) await addFiles(list ?? _current, found);
    } on PlatformException catch (e) {
      _fail('Could not choose a folder: ${e.message}');
    }
  }

  /// Asks for MP3 files and adds them to playlist [list].
  Future<void> pickSongs(int list) async {
    try {
      await FilePicker.skipEntitlementsChecks();
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['mp3'],
      );
      final paths = [for (final file in picked) ?file.path];
      if (paths.isNotEmpty) await addFiles(list, paths);
    } on PlatformException catch (e) {
      _fail('Could not choose songs: ${e.message}');
    }
  }

  /// The MP3 files directly inside [path], sorted; null if it cannot be read.
  Future<List<String>?> _scan(String path) async {
    final List<String> found;
    try {
      found = [
        await for (final entry in Directory(path).list())
          if (entry is File && entry.path.toLowerCase().endsWith('.mp3'))
            entry.path,
      ];
    } on FileSystemException catch (e) {
      _fail('Could not read the folder: ${e.message}');
      return null;
    }
    found.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    _error = found.isEmpty ? 'No MP3 files in this folder' : null;
    notifyListeners();
    return found;
  }

  /// Makes the songs of folder [path] the playing list, stopped at the first.
  Future<void> openFolder(String path) async {
    final found = await _scan(path);
    if (found == null) return;
    await stop();
    _setTracks(_current, found);
    _forgetSong();
    notifyListeners();
    await _save();
  }

  /// Puts [paths] at the end of playlist [list], leaving out those in it.
  Future<void> addFiles(int list, List<String> paths) async {
    if (list < 0 || list >= _playlists.length) return;
    final old = _playlists[list].tracks;
    final known = old.toSet();
    if (paths.isNotEmpty) _error = null;
    _setTracks(list, [
      ...old,
      for (final path in paths)
        if (known.add(path)) path,
    ]);
    notifyListeners();
    await _save();
  }

  /// Takes the song at [track] out of playlist [list]; the file stays.
  Future<void> removeTrack(int list, int track) async {
    if (list < 0 || list >= _playlists.length) return;
    final songs = [..._playlists[list].tracks];
    if (track < 0 || track >= songs.length) return;
    if (list == _current && track == _index) {
      await stop();
      _forgetSong();
      _index = track;
    }
    songs.removeAt(track);
    if (list == _current && (track < _index || _index >= songs.length)) {
      _index = max(0, _index - 1);
    }
    _setTracks(list, songs);
    notifyListeners();
    await _save();
  }

  /// Adds an empty playlist and returns its place; null when there are
  /// [maxPlaylists] already.
  Future<int?> addPlaylist() async {
    if (_playlists.length >= maxPlaylists) return null;
    final names = {for (final list in _playlists) list.name};
    var number = 1;
    while (names.contains('List $number')) {
      number++;
    }
    _playlists = [..._playlists, Playlist('List $number')];
    notifyListeners();
    await _save();
    return _playlists.length - 1;
  }

  Future<void> renamePlaylist(int list, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || list < 0 || list >= _playlists.length) return;
    _playlists = [..._playlists]
      ..[list] = _playlists[list].copyWith(name: trimmed);
    notifyListeners();
    await _save();
  }

  /// Removes playlist [list]. The last one is only emptied.
  Future<void> deletePlaylist(int list) async {
    if (list < 0 || list >= _playlists.length) return;
    final playing = list == _current;
    if (playing) await stop();
    if (_playlists.length == 1) {
      _playlists = const [Playlist('List 1')];
    } else {
      _playlists = [..._playlists]..removeAt(list);
    }
    if (playing) {
      _current = 0;
      _forgetSong();
    } else if (list < _current) {
      _current--;
    }
    notifyListeners();
    await _save();
  }

  /// Plays the song at [track] of playlist [list].
  Future<void> playTrack(int list, int track) async {
    if (list < 0 || list >= _playlists.length) return;
    if (track < 0 || track >= _playlists[list].tracks.length) return;
    _current = list;
    _queue.clear();
    await _start(track, play: true);
  }

  void _setTracks(int list, List<String> songs) {
    _playlists = [..._playlists]
      ..[list] = _playlists[list].copyWith(tracks: songs);
    if (list == _current) _queue.clear();
  }

  /// Back to the start of the playing list, with nothing loaded.
  void _forgetSong() {
    _index = 0;
    _loaded = false;
    _duration = Duration.zero;
    _queue.clear();
  }

  /// Play / pause. With no songs yet it asks for a folder first.
  Future<void> togglePlay() async {
    if (tracks.isEmpty) {
      await pickFolder();
      if (tracks.isEmpty) return;
    }
    if (_playing) {
      await _guard(_backend.pause);
      _setPlaying(false);
    } else if (_loaded) {
      // An older message, e.g. about a folder, says nothing about this play.
      _error = null;
      await _guard(_backend.play);
      _setPlaying(_error == null);
    } else {
      await _start(_index, play: true);
    }
  }

  Future<void> stop() async {
    _request++;
    if (_loaded) await _guard(_backend.stop);
    _position = Duration.zero;
    _setPlaying(false);
  }

  /// The following song, wrapping at the end. [autoplay] starts it even when
  /// nothing was playing.
  Future<void> next({bool autoplay = false}) => _skip(1, autoplay);

  /// The song before. On the first one it starts that song again.
  Future<void> previous() => _skip(-1, false);

  Future<void> _skip(int by, bool autoplay) async {
    if (tracks.isEmpty) return;
    var index = by < 0 && _index == 0 ? 0 : (_index + by) % tracks.length;
    if (autoplay && _repeat) {
      index = _index;
    } else if (by > 0 && _shuffle && tracks.length > 1) {
      _fillQueue(1);
      index = _queue.removeAt(0);
    }
    await _start(index, play: autoplay || _playing);
  }

  Future<void> toggleShuffle() async {
    _shuffle = !_shuffle;
    _queue.clear();
    notifyListeners();
    await _save();
  }

  Future<void> toggleRepeat() async {
    _repeat = !_repeat;
    notifyListeners();
    await _save();
  }

  Future<void> changeVolume(double delta) async {
    await setVolume(((_volume + delta) * 10).round() / 10);
    await saveVolume();
  }

  /// Sets the volume (0..1) without writing it, for a knob being dragged.
  Future<void> setVolume(double value) async {
    _volume = value.clamp(0.0, 1.0);
    notifyListeners();
    await _guard(() => _backend.setVolume(_volume));
  }

  Future<void> saveVolume() => _save();

  /// Silences the player, or brings back the volume it had.
  Future<void> toggleMute() async {
    if (_volume > 0) _unmuted = _volume;
    await setVolume(_volume > 0 ? 0 : _unmuted);
    await saveVolume();
  }

  /// The equalizer (when on) plus the BASS key.
  List<double> get _heardGains => [
    for (var i = 0; i < _gains.length; i++)
      (_eqOn ? _gains[i] : 0) + (_bass ? _bassBoost[i] : 0),
  ];

  Future<void> _applyEqualizer() async {
    notifyListeners();
    await _guard(() => _backend.setEqualizer(_heardGains));
  }

  /// Moves one band without writing it, for a slider being dragged. Turns the
  /// equalizer on, so the move is heard.
  Future<void> setEqBand(int band, double gain) async {
    final value = gain.roundToDouble().clamp(-eqRange, eqRange);
    if (_eqOn && _gains[band] == value) return;
    _gains = [..._gains]..[band] = value;
    _eqOn = true;
    await _applyEqualizer();
  }

  Future<void> saveEqualizer() => _save();

  Future<void> setEqPreset(String name) async {
    final preset = eqPresets[name];
    if (preset == null) return;
    _gains = preset;
    _eqOn = true;
    await _applyEqualizer();
    await _save();
  }

  Future<void> toggleEq() async {
    _eqOn = !_eqOn;
    await _applyEqualizer();
    await _save();
  }

  Future<void> toggleBass() async {
    _bass = !_bass;
    await _applyEqualizer();
    await _save();
  }

  /// Jumps to [fraction] (0..1) of the current song.
  Future<void> seekTo(double fraction) async {
    if (!_loaded || _duration == Duration.zero) return;
    _position = _duration * fraction.clamp(0.0, 1.0);
    notifyListeners();
    await _guard(() => _backend.seek(_position));
  }

  /// What the visualizer draws; empty when there is nothing to show.
  Future<List<double>> spectrum() async {
    if (!_playing) return const <double>[];
    try {
      return await _backend.spectrum();
    } on PlatformException catch (e) {
      debugPrint('MusicService: no spectrum: ${e.message}');
    } on MissingPluginException {
      debugPrint('MusicService: no spectrum until the app is restarted');
    }
    return const <double>[];
  }

  Future<void> _start(int index, {required bool play}) async {
    final request = ++_request;
    _index = index;
    _loaded = false;
    _position = Duration.zero;
    _duration = Duration.zero;
    _error = null;
    _setPlaying(false);
    try {
      await _backend.setVolume(_volume);
      await _backend.setEqualizer(_heardGains);
      final length = await _backend.load(tracks[index]);
      if (request != _request) return;
      _duration = length;
      _loaded = true;
      if (play) await _backend.play();
      if (request != _request) return;
      _setPlaying(play);
      await _save();
    } on PlatformException catch (e) {
      if (request == _request) _fail('Could not play $title: ${e.message}');
    } on MissingPluginException {
      _fail('Music playback needs a full restart of the app');
    }
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on PlatformException catch (e) {
      _fail('Player error: ${e.message}');
    } on MissingPluginException {
      _fail('Music playback needs a full restart of the app');
    }
  }

  void _setPlaying(bool value) {
    _playing = value;
    _ticker?.cancel();
    _ticker = value
        ? Timer.periodic(const Duration(milliseconds: 500), (_) async {
            await _guard(() async {
              final position = await _backend.position();
              if (!_playing) return;
              _position = position;
              notifyListeners();
            });
          })
        : null;
    notifyListeners();
  }

  void _fail(String message) {
    _error = message;
    debugPrint('MusicService: $message');
    _setPlaying(false);
  }

  Future<File?> _settingsFile() async {
    final provider = _directoryProvider;
    if (provider == null && Platform.environment.containsKey('FLUTTER_TEST')) {
      return null;
    }
    final dir = await (provider ?? getApplicationSupportDirectory)();
    return File('${dir.path}/$_fileName');
  }

  /// Writes the settings, one write at a time.
  Future<void> _save() => _saving = _saving.then((_) => _write());

  Future<void> _write() async {
    try {
      final file = await _settingsFile();
      await file?.writeAsString(
        jsonEncode({
          'playlists': [for (final list in _playlists) list.toJson()],
          'current': _current,
          'song': _index,
          'volume': _volume,
          'shuffle': _shuffle,
          'repeat': _repeat,
          'bass': _bass,
          'eqOn': _eqOn,
          'eq': _gains,
        }),
      );
    } on FileSystemException catch (e) {
      debugPrint('MusicService: could not save settings: $e');
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _backend.onCompleted = null;
    super.dispose();
  }
}
