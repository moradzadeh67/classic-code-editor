/// Pure rules for auto-pairing `<` with `>` (the way `(` gets `)`).
///
/// `flutter_code_editor` pairs `(`, `{`, `[` and quotes unconditionally. `<`
/// cannot work that way: it is also *less than* and *shift* (`a < b`, `i<10`,
/// `cout <<`), so it is paired only where it opens an angle-bracket list:
///
/// * C/C++: `#include <`, `template <`, a known C++ template (`vector<`,
///   `std::map<`, `unique_ptr<`, `static_cast<`) or a capitalised type
///   (`Box<`);
/// * Dart: a capitalised type (`List<`, `Map<`, `Future<`, `Box<`).
///
/// Python and assembly never pair it.
library;

/// The result of an angle-bracket key: the new text and caret.
class AngleEdit {
  const AngleEdit(this.text, this.caret);

  /// The whole buffer after the edit.
  final String text;

  /// The caret offset after the edit.
  final int caret;
}

/// C++ standard templates and casts that are written lower-case.
const Set<String> cppTemplateNames = {
  'array',
  'basic_string',
  'const_cast',
  'deque',
  'dynamic_cast',
  'function',
  'list',
  'map',
  'multimap',
  'multiset',
  'optional',
  'pair',
  'priority_queue',
  'queue',
  'reinterpret_cast',
  'set',
  'shared_ptr',
  'span',
  'stack',
  'static_cast',
  'template',
  'tuple',
  'unique_ptr',
  'unordered_map',
  'unordered_set',
  'variant',
  'vector',
  'weak_ptr',
};

bool _isIdentifierChar(String ch) => RegExp(r'[A-Za-z0-9_]').hasMatch(ch);

int _lineStart(String text, int offset) =>
    offset <= 0 ? 0 : text.lastIndexOf('\n', offset - 1) + 1;

/// Whether typing `<` at [offset] should insert `<>` with the caret inside,
/// for a buffer in [language] (the highlight id: `c`, `cpp`, `dart`, ...).
bool shouldPairAngle(String text, int offset, String language) {
  if (offset < 0 || offset > text.length) return false;
  final cFamily = language == 'c' || language == 'cpp';
  if (!cFamily && language != 'dart') return false;
  // Typing in front of a word (`<|value`): the user is editing, not opening.
  if (offset < text.length && _isIdentifierChar(text[offset])) return false;

  final lineBefore = text.substring(_lineStart(text, offset), offset);
  if (cFamily && RegExp(r'^\s*#\s*include\s*$').hasMatch(lineBefore)) {
    return true;
  }
  // `template <` (with the space) opens a template parameter list.
  if (cFamily && RegExp(r'\btemplate\s+$').hasMatch(lineBefore)) return true;

  // Otherwise the `<` must touch the name it belongs to: `List<`, not `a <`.
  final word = RegExp(r'[A-Za-z_][A-Za-z0-9_]*$').stringMatch(lineBefore);
  if (word == null) return false;
  if (RegExp(r'^[A-Z]').hasMatch(word)) return true;
  return cFamily && cppTemplateNames.contains(word);
}

/// The edit for typing `<` at [offset], or null when it should be typed as a
/// plain character (see [shouldPairAngle]).
AngleEdit? pairAngle(String text, int offset, String language) {
  if (!shouldPairAngle(text, offset, language)) return null;
  return AngleEdit(text.replaceRange(offset, offset, '<>'), offset + 1);
}

/// The edit for typing `>` at [offset]: steps over a `>` that is already
/// there when the line still has an unclosed `<` before the caret (the closer
/// [pairAngle] inserted), so `Map<String, List<int>>` comes out right. Null
/// means type it normally.
AngleEdit? stepOverAngle(String text, int offset) {
  if (offset < 0 || offset >= text.length || text[offset] != '>') return null;
  final lineBefore = text.substring(_lineStart(text, offset), offset);
  final opened = '<'.allMatches(lineBefore).length;
  final closed = '>'.allMatches(lineBefore).length;
  if (opened <= closed) return null;
  return AngleEdit(text, offset + 1);
}

/// The edit for Backspace at [offset] inside an empty `<>`: removes both.
/// Null means a normal Backspace.
AngleEdit? deleteEmptyAngle(String text, int offset) {
  if (offset <= 0 || offset >= text.length) return null;
  if (text[offset - 1] != '<' || text[offset] != '>') return null;
  return AngleEdit(text.replaceRange(offset - 1, offset + 1, ''), offset - 1);
}
