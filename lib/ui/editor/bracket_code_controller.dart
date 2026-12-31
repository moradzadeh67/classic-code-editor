import 'package:flutter/services.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';
import 'package:highlight/languages/cpp.dart';
import 'package:highlight/languages/python.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/editor_settings_service.dart';
import '../../services/theme_service.dart';
import '../../utils/bracket_match.dart';
import '../../utils/multi_language_highlighter.dart';
import '../../utils/text_search.dart';
import '../../utils/wrap_indent.dart';

/// A [CodeController] that colors nested brackets by depth, lights up the
/// bracket pair at the caret and paints wrapped lines with a hanging indent (see `wrap_indent.dart`).
///
/// The bracket pair only gets a background, so no metric of the editor moves.
class BracketCodeController extends CodeController {
  BracketCodeController({super.text, super.language});

  /// The package's own search box is never shown: the app has its Find bar.
  @override
  void showSearch() {}

  String _query = '';
  bool _caseSensitive = false;
  Object? _matchesKey;
  List<int> _matches = const <int>[];

  /// What the Find bar looks for. Empty marks nothing.
  String get searchQuery => _query;

  /// Marks every match of [query] in the text.
  void setSearch(String query, {required bool caseSensitive}) {
    if (query == _query && caseSensitive == _caseSensitive) return;
    _query = query;
    _caseSensitive = caseSensitive;
    notifyListeners();
  }

  /// Where the matches of [searchQuery] start in the current text.
  List<int> get searchMatches {
    final key = (text, _query, _caseSensitive);
    if (key != _matchesKey) {
      _matchesKey = key;
      _matches = findMatches(text, _query, caseSensitive: _caseSensitive);
    }
    return _matches;
  }

  /// Index in [searchMatches] of the match that is selected, or -1.
  int get currentSearchMatch {
    if (_query.isEmpty || selection.end - selection.start != _query.length) {
      return -1;
    }
    return searchMatches.indexOf(selection.start);
  }

  String? _matchedText;
  int? _matchedCaret;
  String? _matchedLanguage;
  BracketPair? _match;

  Map<int, int> _depths = const <int, int>{};
  Object? _depthsKey;

  /// Width the field wraps the code at, set by the panel before the field is
  /// built. Null leaves wrapping to the renderer, without a hanging indent.
  double? wrapWidth;

  List<WrapBreak> _breaks = const <WrapBreak>[];
  Object? _breaksKey;

  @override
  set value(TextEditingValue newValue) {
    if (_breaks.isEmpty) {
      super.value = newValue;
      return;
    }
    final keyboard = HardwareKeyboard.instance;
    super.value = mendWordAtBreaks(
      value,
      newValue,
      _breaks,
      altPressed: keyboard.isAltPressed,
      keyPressed: keyboard.logicalKeysPressed.isNotEmpty,
    );
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    bool? withComposing,
  }) {
    final span = super.buildTextSpan(
      context: context,
      style: style,
      withComposing: withComposing,
    );
    // Offsets are only meaningful when the spans spell out the buffer.
    if (span.toPlainText() != text) {
      _breaks = const <WrapBreak>[];
      _breaksKey = null;
      return span;
    }
    final nested = _paintDepths(span);
    final pair = _pairAtCaret();
    final bracketed = pair == null ? nested : _paint(nested, pair, 0).$1;
    final painted = searchMatches.isEmpty
        ? bracketed
        : _mark(bracketed, currentSearchMatch, 0).$1;
    return applyWrapBreaks(painted, _wrapBreaks(context, style));
  }

  List<WrapBreak> _wrapBreaks(BuildContext context, TextStyle? style) {
    final width = wrapWidth;
    if (width == null || style == null) {
      _breaksKey = null;
      return _breaks = const <WrapBreak>[];
    }
    final scaler =
        MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    // The color has no say in where a row ends.
    final key = (
      text,
      width,
      style.fontFamily,
      style.fontSize,
      style.letterSpacing,
      scaler,
    );
    if (key != _breaksKey) {
      _breaksKey = key;
      _breaks = computeWrapBreaks(
        text: text,
        maxWidth: width,
        style: style,
        textScaler: scaler,
      );
    }
    return _breaks;
  }

  /// The name [bracketDepths] and [findBracketPair] know [language] by.
  String? get _languageName {
    final mode = language;
    if (mode == null) return null;
    return identical(mode, python)
        ? 'python'
        : identical(mode, cpp)
        ? 'cpp'
        : identical(mode, MultiLanguageHighlighter.arm64Asm)
        ? 'armasm'
        : 'dart';
  }

  TextSpan _paintDepths(TextSpan span) {
    final name = _languageName;
    if (name == null) return span;
    final key = (text, name);
    if (key != _depthsKey) {
      _depthsKey = key;
      _depths = bracketDepths(text, name);
    }
    if (_depths.isEmpty) return span;
    final colors = MultiLanguageHighlighter.nestedBracketColors(
      EditorSettingsService.instance.syntaxScheme,
      ThemeService.instance.colors.dark,
    );
    return _nest(span, colors, null, 0).$1;
  }

  /// Rebuilds [span], which starts at [offset], with every nested bracket in
  /// the color of its depth. [inherited] is the color the span's parent gives.
  (TextSpan, int) _nest(
    TextSpan span,
    List<Color> colors,
    Color? inherited,
    int offset,
  ) {
    final color = span.style?.color ?? inherited;
    final children = <InlineSpan>[];
    var end = offset;
    var changed = false;

    final own = span.text;
    if (own != null) {
      var from = 0;
      // `main` keeps its own color on its brackets.
      if (color != MultiLanguageHighlighter.entryPointColor) {
        for (var at = 0; at < own.length; at++) {
          // Level 0 of each round keeps the scheme's own color.
          final level = (_depths[offset + at] ?? 0) % (colors.length + 1);
          if (level == 0) continue;
          if (at > from) children.add(TextSpan(text: own.substring(from, at)));
          children.add(
            TextSpan(
              text: own[at],
              style: TextStyle(color: colors[level - 1]),
            ),
          );
          from = at + 1;
          changed = true;
        }
      }
      if (from < own.length) children.add(TextSpan(text: own.substring(from)));
      end += own.length;
    }

    for (final child in span.children ?? const <InlineSpan>[]) {
      if (child is TextSpan) {
        final (painted, next) = _nest(child, colors, color, end);
        changed = changed || !identical(painted, child);
        children.add(painted);
        end = next;
      } else {
        children.add(child);
        end++;
      }
    }

    if (!changed) return (span, end);
    return (TextSpan(style: span.style, children: children), end);
  }

  BracketPair? _pairAtCaret() {
    final name = _languageName;
    if (name == null || !selection.isValid || !selection.isCollapsed) {
      return null;
    }
    final caret = selection.start;
    if (_matchedText != text ||
        _matchedCaret != caret ||
        _matchedLanguage != name) {
      _matchedText = text;
      _matchedCaret = caret;
      _matchedLanguage = name;
      _match = findBracketPair(text: text, caret: caret, language: name);
    }
    return _match;
  }

  /// Rebuilds [span], which starts at [offset], with a background behind every
  /// search match; the one at index [current] stands out. Like the bracket
  /// pair, it moves no metric of the editor.
  (TextSpan, int) _mark(TextSpan span, int current, int offset) {
    final children = <InlineSpan>[];
    var end = offset;
    var changed = false;

    final own = span.text;
    if (own != null) {
      final length = _query.length;
      var from = 0;
      // The first match that ends after this span starts.
      var low = 0;
      var high = _matches.length;
      while (low < high) {
        final middle = (low + high) ~/ 2;
        if (_matches[middle] + length <= offset) {
          low = middle + 1;
        } else {
          high = middle;
        }
      }
      for (var i = low; i < _matches.length; i++) {
        var start = _matches[i] - offset;
        if (start >= own.length) break;
        if (start < from) start = from;
        var stop = _matches[i] + length - offset;
        if (stop > own.length) stop = own.length;
        if (start > from) {
          children.add(TextSpan(text: own.substring(from, start)));
        }
        children.add(
          TextSpan(
            text: own.substring(start, stop),
            style: TextStyle(
              backgroundColor: i == current
                  ? ThemeService.searchCurrent
                  : ThemeService.searchMatch,
              color: const Color(0xFF000000),
            ),
          ),
        );
        from = stop;
        changed = true;
      }
      if (from < own.length) children.add(TextSpan(text: own.substring(from)));
      end += own.length;
    }

    for (final child in span.children ?? const <InlineSpan>[]) {
      if (child is TextSpan) {
        final (painted, next) = _mark(child, current, end);
        changed = changed || !identical(painted, child);
        children.add(painted);
        end = next;
      } else {
        children.add(child);
        end++;
      }
    }

    if (!changed) return (span, end);
    return (TextSpan(style: span.style, children: children), end);
  }

  /// Rebuilds [span], which starts at [offset], with the two brackets of [pair]
  /// marked. Returns it with the offset where it ends.
  (TextSpan, int) _paint(TextSpan span, BracketPair pair, int offset) {
    final color = switch (pair.kind) {
      BracketKind.round => ThemeService.bracketPairRound,
      BracketKind.curly => ThemeService.bracketPairCurly,
      BracketKind.square => ThemeService.bracketPairSquare,
    };
    final children = <InlineSpan>[];
    var end = offset;
    var changed = false;

    final own = span.text;
    if (own != null) {
      var from = 0;
      for (final target in [pair.open, pair.close]) {
        final at = target - offset;
        if (at < 0 || at >= own.length) continue;
        if (at > from) children.add(TextSpan(text: own.substring(from, at)));
        children.add(
          TextSpan(
            text: own[at],
            // Black, so the bracket reads on its highlight in every syntax
            // scheme (`main`'s teal would not).
            style: TextStyle(
              backgroundColor: color,
              color: const Color(0xFF000000),
              // A thickened bracket (see `getThemeStyles`) turns black as a
              // whole.
              shadows: [
                for (final shadow in span.style?.shadows ?? const <Shadow>[])
                  Shadow(color: const Color(0xFF000000), offset: shadow.offset),
              ],
            ),
          ),
        );
        from = at + 1;
        changed = true;
      }
      if (from < own.length) children.add(TextSpan(text: own.substring(from)));
      end += own.length;
    }

    for (final child in span.children ?? const <InlineSpan>[]) {
      if (child is TextSpan) {
        final (painted, next) = _paint(child, pair, end);
        changed = changed || !identical(painted, child);
        children.add(painted);
        end = next;
      } else {
        children.add(child);
        end++;
      }
    }

    if (!changed) return (span, end);
    return (TextSpan(style: span.style, children: children), end);
  }
}
