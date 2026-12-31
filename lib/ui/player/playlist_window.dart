import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../services/music_service.dart';
import '../../services/theme_service.dart';
import '../retro/retro_confirm_dialog.dart';
import '../retro/retro_input_dialog.dart';
import 'player_view.dart';
import 'player_widgets.dart';

/// The playlists of the music player: a numbered key for each, its songs, and
/// the three songs that come next.
class PlaylistWindow extends StatelessWidget {
  const PlaylistWindow({
    super.key,
    required this.service,
    required this.onDrag,
  });

  final MusicService service;

  /// The title bar was dragged by this much.
  final ValueChanged<Offset> onDrag;

  static const double width = 360;
  static const double height = 430;
  static const double _rowHeight = 22;

  Future<void> _rename(BuildContext context, int list) async {
    final name = await showRetroInputDialog(
      context,
      title: 'Rename Playlist',
      label: 'Name:',
      initialValue: service.playlists[list].name,
    );
    if (name != null) await service.renamePlaylist(list, name);
  }

  Future<void> _delete(BuildContext context, int list) async {
    final confirmed = await showRetroConfirmDialog(
      context,
      message: 'Delete "${service.playlists[list].name}"?',
      detail: 'The music files stay where they are.',
      confirmLabel: 'Delete',
    );
    if (!confirmed) return;
    PlayerViewController.instance.showList(null);
    await service.deletePlaylist(list);
  }

  Future<void> _add() async {
    final list = await service.addPlaylist();
    if (list != null) PlayerViewController.instance.showList(list);
  }

  @override
  Widget build(BuildContext context) {
    final view = PlayerViewController.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([service, view]),
      builder: (context, _) {
        final count = service.playlists.length;
        final shown = (view.shownList ?? service.currentPlaylist).clamp(
          0,
          count - 1,
        );
        return TapRegion(
          groupId: kPlaylistTapGroup,
          // A click anywhere else closes the window; the click still reaches
          // what is under it. Clicks in its own dialogs do not count.
          onTapOutside: (_) {
            if (ModalRoute.of(context)?.isCurrent ?? true) {
              view.closePlaylist();
            }
          },
          child: Container(
            width: width,
            height: height,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: PlayerPalette.ice,
              border: Border.all(color: PlayerPalette.black, width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _titleBar(view),
                const SizedBox(height: 4),
                _tabs(view, shown),
                const SizedBox(height: 4),
                _nameRow(context, shown),
                const SizedBox(height: 4),
                Expanded(child: _songs(shown)),
                const SizedBox(height: 4),
                _upNext(),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _wordKey(
                      'songs',
                      '+ SONGS',
                      () => unawaited(service.pickSongs(shown)),
                    ),
                    _wordKey(
                      'folder',
                      '+ FOLDER',
                      () => unawaited(service.pickFolder(shown)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _wordKey(String key, String text, VoidCallback onTap) => PlayerKey(
    key: ValueKey<String>('playlist-$key'),
    width: 110,
    height: 24,
    shadedAll: true,
    onTap: onTap,
    child: PlayerWords(text, size: 13, centered: true),
  );

  Widget _titleBar(PlayerViewController view) {
    return Container(
      height: 20,
      color: PlayerPalette.titleBar,
      padding: const EdgeInsets.only(left: 6),
      child: Row(
        children: [
          Expanded(
            child: MouseRegion(
              cursor: SystemMouseCursors.move,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (details) => onDrag(details.delta),
                child: const SizedBox(
                  height: 20,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: PlayerWords(
                      'Playlists',
                      size: 12,
                      color: PlayerPalette.white,
                      centered: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
          GestureDetector(
            key: const ValueKey<String>('playlist-close'),
            behavior: HitTestBehavior.opaque,
            onTap: view.togglePlaylist,
            child: const SizedBox(
              width: 22,
              height: 20,
              child: Icon(
                Icons.close_sharp,
                size: 14,
                color: PlayerPalette.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// One numbered key per playlist, the playing one green, and "+".
  Widget _tabs(PlayerViewController view, int shown) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 3,
      children: [
        for (var i = 0; i < service.playlists.length; i++)
          Tooltip(
            message: service.playlists[i].name,
            child: PlayerKey(
              key: ValueKey<String>('playlist-tab-$i'),
              width: 28,
              pressed: i == shown,
              face: i == service.currentPlaylist
                  ? PlayerPalette.green
                  : i == shown
                  ? PlayerPalette.yellow
                  : PlayerPalette.keyFace,
              onTap: () => view.showList(i),
              child: PlayerWords('${i + 1}', size: 12, centered: true),
            ),
          ),
        if (service.playlists.length < MusicService.maxPlaylists)
          Tooltip(
            message: 'New playlist',
            child: PlayerKey(
              key: const ValueKey<String>('playlist-new'),
              width: 28,
              onTap: () => unawaited(_add()),
              child: const PlayerWords('+', size: 14, centered: true),
            ),
          ),
      ],
    );
  }

  Widget _nameRow(BuildContext context, int shown) {
    final list = service.playlists[shown];
    Widget key(String name, IconData icon, String tip, VoidCallback onTap) =>
        Tooltip(
          message: tip,
          child: PlayerKey(
            key: ValueKey<String>('playlist-$name'),
            width: 26,
            height: 20,
            onTap: onTap,
            child: Icon(icon, size: 13, color: PlayerPalette.black),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        spacing: 3,
        children: [
          Expanded(
            child: PlayerWords(
              '${list.name}  (${list.tracks.length})',
              size: 13,
            ),
          ),
          key(
            'rename',
            Icons.edit_sharp,
            'Rename',
            () => unawaited(_rename(context, shown)),
          ),
          key(
            'delete',
            Icons.delete_sharp,
            'Delete playlist',
            () => unawaited(_delete(context, shown)),
          ),
        ],
      ),
    );
  }

  Widget _songs(int shown) {
    final songs = service.playlists[shown].tracks;
    return Container(
      color: PlayerPalette.black,
      child: songs.isEmpty
          ? const Center(
              child: PlayerWords(
                'Empty. Add songs or a folder below.',
                size: 12,
                color: PlayerPalette.amber,
              ),
            )
          : ListView.builder(
              // A list of its own per playlist, so each starts at its top.
              key: ValueKey<int>(shown),
              itemExtent: _rowHeight,
              itemCount: songs.length,
              itemBuilder: (context, i) => _song(shown, i, songs[i]),
            ),
    );
  }

  Widget _song(int list, int i, String path) {
    final playing = list == service.currentPlaylist && i == service.index;
    final color = playing ? PlayerPalette.black : PlayerPalette.green;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: ValueKey<String>('playlist-song-$i'),
        behavior: HitTestBehavior.opaque,
        onTap: () => unawaited(service.playTrack(list, i)),
        child: Container(
          color: playing ? PlayerPalette.green : null,
          padding: const EdgeInsets.only(left: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${i + 1}. ${MusicService.songName(path)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Arial',
                    fontSize: 12,
                    color: color,
                  ),
                ),
              ),
              GestureDetector(
                key: ValueKey<String>('playlist-remove-$i'),
                behavior: HitTestBehavior.opaque,
                onTap: () => unawaited(service.removeTrack(list, i)),
                child: SizedBox(
                  width: 24,
                  height: _rowHeight,
                  child: Icon(Icons.close_sharp, size: 12, color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The next three songs of the playing list.
  Widget _upNext() {
    final coming = service.upcoming();
    return Container(
      height: 74,
      color: PlayerPalette.titleBar,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlayerWords(
            service.repeat
                ? 'UP NEXT (repeat is on: this song plays again)'
                : service.shuffle
                ? 'UP NEXT (shuffled)'
                : 'UP NEXT',
            color: PlayerPalette.yellow,
          ),
          const SizedBox(height: 3),
          for (final i in coming)
            Text(
              '${i + 1}. ${MusicService.songName(service.tracks[i])}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Arial',
                fontSize: 11,
                height: 1.3,
                color: PlayerPalette.white,
              ),
            ),
        ],
      ),
    );
  }
}
