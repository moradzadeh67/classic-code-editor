/// Plain-text search and replace for the editor's Find / Replace bar.
library;

RegExp _pattern(String query, bool caseSensitive) =>
    RegExp(RegExp.escape(query), caseSensitive: caseSensitive);

/// The start of every match of [query] in [text], left to right, without
/// overlaps. Each match is `query.length` long.
List<int> findMatches(String text, String query, {bool caseSensitive = false}) {
  if (query.isEmpty) return const <int>[];
  return [
    for (final match in _pattern(query, caseSensitive).allMatches(text))
      match.start,
  ];
}

/// [text] with every match of [query] replaced by [replacement], taken
/// literally.
String replaceAllMatches(
  String text,
  String query,
  String replacement, {
  bool caseSensitive = false,
}) {
  if (query.isEmpty) return text;
  return text.replaceAll(_pattern(query, caseSensitive), replacement);
}
