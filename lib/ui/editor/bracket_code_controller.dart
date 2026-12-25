import 'package:flutter_code_editor/flutter_code_editor.dart';
import 'package:highlight/languages/cpp.dart';
import 'package:highlight/languages/python.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import '../../utils/bracket_match.dart';
import '../../utils/multi_language_highlighter.dart';

/// A [CodeController] that lights up the bracket pair at the caret.
///
/// Only the two characters get a background, so no metric of the editor moves.
class BracketCodeController extends CodeController {
  BracketCodeController({super.text, super.language});

  String? _matchedText;
  int? _matchedCaret;
  String? _matchedLanguage;
  BracketPair? _match;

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
    final pair = _pairAtCaret();
    // The offsets are only meaningful when the spans spell out the buffer.
    if (pair == null || span.toPlainText() != text) return span;
    return _paint(span, pair, 0).$1;
  }

  BracketPair? _pairAtCaret() {
    final mode = language;
    if (mode == null || !selection.isValid || !selection.isCollapsed) {
      return null;
    }
    final name = identical(mode, python)
        ? 'python'
        : identical(mode, cpp)
        ? 'cpp'
        : identical(mode, MultiLanguageHighlighter.arm64Asm)
        ? 'armasm'
        : 'dart';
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
