import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Hanging indent for wrapped code lines.
///
/// Flutter's text field has no hanging indent, so it is painted: the space where
/// a row ends is drawn as a line break, and the first character of the next row
/// is drawn inside a padded [WidgetSpan]. Both stay one code unit long, so every
/// offset in the buffer is unchanged and the file itself is never touched.

/// Extra columns a continuation row gets on top of its line's own indentation.
const int kWrapIndentColumns = 4;

/// One painted break: the space at [space] ends a row, and the next row starts
/// [indent] pixels in.
typedef WrapBreak = ({int space, double indent});

final RegExp _ascii = RegExp(r'^[\x00-\x7F]*$');

/// Where [text] has to be broken to fit [maxWidth] when painted in [style].
///
/// A row is only broken at a space. Where the next word is too long for an
/// indented row, or starts with a character that cannot be drawn on its own
/// (right-to-left letters, surrogate pairs), that row is left to the renderer's
/// own wrapping, without an indent.
List<WrapBreak> computeWrapBreaks({
  required String text,
  required double maxWidth,
  required TextStyle style,
  required TextScaler textScaler,
}) {
  final breaks = <WrapBreak>[];
  if (!maxWidth.isFinite || maxWidth <= 0 || text.isEmpty) return breaks;

  final painter = TextPainter(
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
  );
  painter.text = TextSpan(text: '0000000000', style: style);
  painter.layout();
  final advance = painter.width / 10;

  var lineStart = 0;
  for (final line in text.split('\n')) {
    // A short ASCII line cannot wrap; skip its layout. Other scripts come from
    // fallback fonts and may be wider than the advance.
    if (line.length * advance > maxWidth || !_ascii.hasMatch(line)) {
      _breakLine(painter, line, lineStart, maxWidth, style, advance, breaks);
    }
    lineStart += line.length + 1;
  }
  painter.dispose();
  return breaks;
}

void _breakLine(
  TextPainter painter,
  String line,
  int lineStart,
  double maxWidth,
  TextStyle style,
  double advance,
  List<WrapBreak> out,
) {
  final leading = line.length - line.trimLeft().length;
  final indent = math.min(
    (leading + kWrapIndentColumns) * advance,
    (maxWidth / 2).floorToDouble(),
  );

  var start = 0;
  var width = maxWidth;
  while (start < line.length) {
    final rest = line.substring(start);
    painter.text = TextSpan(text: rest, style: style);
    painter.layout(maxWidth: width);
    final end = painter.getLineBoundary(const TextPosition(offset: 0)).end;
    if (end <= 0 || end >= rest.length) return;

    // The last space of the row that is followed by a word; never one inside
    // the leading indentation.
    final first = start == 0 ? leading : 0;
    var space = math.min(end, rest.length - 2);
    while (space > first && !(rest[space] == ' ' && rest[space + 1] != ' ')) {
      space--;
    }

    if (space > first &&
        _canStandAlone(rest.codeUnitAt(space + 1)) &&
        _wordFits(painter, rest, space + 1, style, maxWidth - indent)) {
      out.add((space: lineStart + start + space, indent: indent));
      start += space + 1;
      width = maxWidth - indent;
    } else {
      // The renderer wraps this row on its own; later rows may indent again.
      start += end;
      width = maxWidth;
    }
  }
}

/// Whether the word at [from] fits a row [width] wide. The padded first
/// character is a break opportunity, so a longer word would leave it stranded
/// on a row of its own.
bool _wordFits(
  TextPainter painter,
  String text,
  int from,
  TextStyle style,
  double width,
) {
  final space = text.indexOf(' ', from);
  painter.text = TextSpan(
    text: text.substring(from, space < 0 ? text.length : space),
    style: style,
  );
  painter.layout();
  // One pixel for the padded character's width being rounded up.
  return painter.width + 1 <= width;
}

bool _canStandAlone(int unit) {
  final rightToLeft =
      (unit >= 0x0590 && unit <= 0x08FF) ||
      (unit >= 0xFB1D && unit <= 0xFDFF) ||
      (unit >= 0xFE70 && unit <= 0xFEFF);
  final surrogate = unit >= 0xD800 && unit <= 0xDFFF;
  return !rightToLeft && !surrogate;
}

/// Rebuilds [span] with the painted [breaks]. [span] must spell out the buffer
/// the breaks were computed for, and [breaks] must be in ascending order.
TextSpan applyWrapBreaks(TextSpan span, List<WrapBreak> breaks) {
  if (breaks.isEmpty) return span;
  var offset = 0;
  var next = 0;

  TextSpan visit(TextSpan node, TextStyle inherited) {
    final effective = inherited.merge(node.style);
    final children = <InlineSpan>[];
    var changed = false;

    final own = node.text;
    // The highlighter leaves empty spans behind (a mode that ends on `{`). One
    // right after a break's space would pass for the span ending on that space
    // and paint the break a second time.
    if (own != null && own.isNotEmpty) {
      var from = 0;
      while (next < breaks.length) {
        final at = breaks[next].space - offset;
        // The character after the space may start the following span.
        if (at + 1 >= own.length) break;
        if (at >= 0) {
          if (at > from) children.add(TextSpan(text: own.substring(from, at)));
          children.add(const TextSpan(text: '\n'));
        }
        children.add(_indented(own[at + 1], effective, breaks[next].indent));
        from = at + 2;
        next++;
        changed = true;
      }
      // A break whose space is the last character of this span.
      if (next < breaks.length &&
          breaks[next].space - offset == own.length - 1) {
        if (own.length - 1 > from) {
          children.add(TextSpan(text: own.substring(from, own.length - 1)));
        }
        children.add(const TextSpan(text: '\n'));
        from = own.length;
        changed = true;
      }
      if (from < own.length) children.add(TextSpan(text: own.substring(from)));
      offset += own.length;
    }

    for (final child in node.children ?? const <InlineSpan>[]) {
      if (child is TextSpan) {
        final rebuilt = visit(child, effective);
        changed = changed || !identical(rebuilt, child);
        children.add(rebuilt);
      } else {
        children.add(child);
        offset++;
      }
    }

    if (!changed) return node;
    return TextSpan(style: node.style, children: children);
  }

  return visit(span, const TextStyle());
}

WidgetSpan _indented(String character, TextStyle style, double indent) {
  return WidgetSpan(
    alignment: PlaceholderAlignment.baseline,
    baseline: TextBaseline.alphabetic,
    child: Padding(
      padding: EdgeInsets.only(left: indent),
      child: Text(character, style: style, textScaler: TextScaler.noScaling),
    ),
  );
}

final RegExp _wordUnit = RegExp(r'[A-Za-z0-9_]');

/// Repairs word commands around a painted break.
///
/// The renderer sees the padded first character of a continuation row as a word
/// of its own, so a double click, ⌥←/→ and ⌥⌫ would stop one character into
/// the word. Returns [next] with that character taken in.
///
/// The same offset is a legal place for a click or a plain arrow, so ⌥ repairs
/// need [altPressed], and the double click repair needs no key held at all.
TextEditingValue mendWordAtBreaks(
  TextEditingValue previous,
  TextEditingValue next,
  List<WrapBreak> breaks, {
  required bool altPressed,
  required bool keyPressed,
}) {
  final selection = next.selection;
  if (!selection.isValid || !previous.selection.isValid) return next;
  final old = previous.text;

  for (final wrap in breaks) {
    final head = wrap.space + 1;
    final inner = head + 1;
    if (inner >= old.length) continue;
    if (!_wordUnit.hasMatch(old[head]) || !_wordUnit.hasMatch(old[inner])) {
      continue;
    }
    var wordEnd = inner;
    while (wordEnd < old.length && _wordUnit.hasMatch(old[wordEnd])) {
      wordEnd++;
    }

    if (next.text != old) {
      // ⌥⌫ from further into the word left its first character behind.
      final removed = old.length - next.text.length;
      if (altPressed &&
          removed > 0 &&
          selection.isCollapsed &&
          selection.baseOffset == inner &&
          previous.selection.isCollapsed &&
          previous.selection.baseOffset == inner + removed &&
          next.text == old.replaceRange(inner, inner + removed, '')) {
        return next.copyWith(
          text: next.text.replaceRange(head, inner, ''),
          selection: TextSelection.collapsed(offset: head),
          composing: TextRange.empty,
        );
      }
    } else if (altPressed) {
      final from = previous.selection.extentOffset;
      if (selection.extentOffset == inner && from != inner) {
        final to = from > inner ? head : wordEnd;
        return next.copyWith(
          selection: selection.isCollapsed
              ? TextSelection.collapsed(offset: to)
              : selection.copyWith(extentOffset: to),
        );
      }
    } else if (!keyPressed && !selection.isCollapsed) {
      // Double click on the word, or on its first character.
      if ((selection.start == inner && selection.end == wordEnd) ||
          (selection.start == head &&
              selection.end == inner &&
              previous.selection.isCollapsed)) {
        return next.copyWith(
          selection: TextSelection(baseOffset: head, extentOffset: wordEnd),
        );
      }
    }
  }
  return next;
}
