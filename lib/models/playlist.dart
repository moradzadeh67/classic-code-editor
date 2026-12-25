/// A named list of songs of the music player.
class Playlist {
  const Playlist(this.name, [this.tracks = const <String>[]]);

  final String name;

  /// Paths of the MP3 files, in playing order.
  final List<String> tracks;

  Playlist copyWith({String? name, List<String>? tracks}) =>
      Playlist(name ?? this.name, tracks ?? this.tracks);

  Map<String, Object> toJson() => {'name': name, 'tracks': tracks};

  /// Null when [json] is not a playlist.
  static Playlist? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final name = json['name'];
    final tracks = json['tracks'];
    if (name is! String || tracks is! List) return null;
    return Playlist(name, tracks.whereType<String>().toList());
  }
}
