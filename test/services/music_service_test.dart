import 'dart:io';

import 'package:classic_code_editor/services/music_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records what the service asks of the audio engine.
class _FakeBackend implements MusicBackend {
  final List<String> calls = <String>[];
  VoidCallback? completed;

  @override
  Future<Duration> load(String path) async {
    calls.add('load ${path.split('/').last}');
    return const Duration(minutes: 4, seconds: 5);
  }

  @override
  Future<void> play() async => calls.add('play');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  Future<void> seek(Duration position) async =>
      calls.add('seek ${position.inSeconds}');

  @override
  Future<void> setVolume(double volume) async => calls.add('volume $volume');

  @override
  Future<Duration> position() async => Duration.zero;

  List<double> gains = const <double>[];

  @override
  Future<void> setEqualizer(List<double> value) async => gains = value;

  @override
  Future<List<double>> spectrum() async => const <double>[0.5, 1];

  @override
  set onCompleted(VoidCallback? callback) => completed = callback;
}

void main() {
  test('play after pause shows as playing despite an older error', () async {
    final service = MusicService(backend: _FakeBackend());
    addTearDown(service.dispose);
    await service.addFiles(0, ['/m/a.mp3']);
    await service.togglePlay();
    await service.togglePlay();
    await service.openFolder('/no/such/folder');
    expect(service.error, isNotNull);
    await service.togglePlay();
    expect(service.isPlaying, isTrue);
  });

  late Directory folder;
  late _FakeBackend backend;
  late MusicService service;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('music_test_');
    for (final name in ['b.mp3', 'A.MP3', 'notes.txt']) {
      await File('${folder.path}/$name').writeAsString('x');
    }
    backend = _FakeBackend();
    service = MusicService(backend: backend);
    await service.openFolder(folder.path);
  });

  tearDown(() async {
    service.dispose();
    await folder.delete(recursive: true);
  });

  test('lists only the MP3 files, sorted, and does not start', () {
    expect(service.tracks.map((p) => p.split('/').last), ['A.MP3', 'b.mp3']);
    expect(service.title, 'A');
    expect(service.isPlaying, isFalse);
  });

  test('play, pause and resume load the song once', () async {
    await service.togglePlay();
    await service.togglePlay();
    await service.togglePlay();
    expect(backend.calls.where((c) => c.startsWith('load')), ['load A.MP3']);
    expect(service.isPlaying, isTrue);
  });

  test('previous stays on the first song, a finished last one wraps', () async {
    await service.previous();
    expect(service.title, 'A');
    expect(service.isPlaying, isFalse);

    await service.next();
    await service.togglePlay();
    backend.completed!();
    await pumpEventQueue();
    expect(service.title, 'A');
    expect(service.isPlaying, isTrue);
  });

  test('volume stays between 0 and 1 and seek follows the fraction', () async {
    for (var i = 0; i < 12; i++) {
      await service.changeVolume(MusicService.volumeStep);
    }
    expect(service.volume, 1);
    await service.togglePlay();
    await service.seekTo(0.5);
    expect(backend.calls.last, 'seek 122');
  });

  test('equalizer presets, the off switch and the bass key', () async {
    await service.setEqPreset('ROCK');
    expect(service.eqPreset, 'ROCK');
    expect(backend.gains.first, 5);

    await service.setEqBand(0, 20);
    expect(service.eqPreset, 'CUSTOM');
    expect(backend.gains.first, MusicService.eqRange);

    await service.toggleEq();
    await service.toggleBass();
    expect(backend.gains.first, 6);
    expect(backend.gains.last, 0);
  });

  test('up to ten playlists, renamed and deleted', () async {
    for (var i = 1; i < MusicService.maxPlaylists; i++) {
      expect(await service.addPlaylist(), i);
    }
    expect(await service.addPlaylist(), isNull);

    await service.renamePlaylist(1, ' Calm ');
    expect(service.playlists[1].name, 'Calm');

    await service.addFiles(1, ['/x/one.mp3', '/x/one.mp3', '/x/two.mp3']);
    expect(service.playlists[1].tracks, ['/x/one.mp3', '/x/two.mp3']);
    await service.playTrack(1, 1);
    expect(service.title, 'two');

    await service.deletePlaylist(0);
    expect(service.currentPlaylist, 0);
    expect(service.title, 'two');
  });

  test('the upcoming songs are the ones that then play', () async {
    await service.addFiles(0, ['/x/c.mp3', '/x/d.mp3', '/x/e.mp3']);
    expect(service.upcoming(), [1, 2, 3]);

    await service.toggleShuffle();
    for (var i = 0; i < 12; i++) {
      final coming = service.upcoming();
      await service.next();
      expect(service.index, coming.first);
      expect(service.upcoming().take(2), coming.skip(1));
    }
  });

  test('removing the current song keeps a valid one', () async {
    await service.playTrack(0, 1);
    await service.removeTrack(0, 1);
    expect(service.title, 'A');
    expect(service.isPlaying, isFalse);
  });

  test('a folder without MP3 files says so', () async {
    final empty = await Directory.systemTemp.createTemp('music_empty_');
    addTearDown(() => empty.delete(recursive: true));
    await service.openFolder(empty.path);
    expect(service.error, 'No MP3 files in this folder');
    expect(service.title, isNull);
  });
}
