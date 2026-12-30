import 'package:classic_code_editor/services/editor_settings_service.dart';
import 'package:material_ui/material_ui.dart';

/// Pure value class that computes all editor/gutter metrics from a single
/// [fontSize] and [family]. Every measurement is a whole logical pixel so the
/// gutter's `itemExtent` and the code's line-height stay pixel-identical.
@immutable
class EditorMetrics {
  final double fontSize;
  final double lineHeight;
  final double lineHeightFactor;
  final double letterSpacing;
  final double gutterWidth;
  final double markerSlotWidth;
  final double markerFontSize;
  final double lineNumberFontSize;
  final TextStyle textStyle;
  final StrutStyle strutStyle;

  /// The choice this metrics object was built for (persisted id, menu label).
  final EditorFontFamily family;

  /// The family name Flutter resolves, i.e. [EditorFontFamily.fontFamily].
  final String fontFamily;

  const EditorMetrics({
    required this.fontSize,
    required this.lineHeight,
    required this.lineHeightFactor,
    required this.letterSpacing,
    required this.gutterWidth,
    required this.markerSlotWidth,
    required this.markerFontSize,
    required this.lineNumberFontSize,
    required this.textStyle,
    required this.strutStyle,
    required this.family,
    required this.fontFamily,
  });

  /// Code ligatures are off for Menlo and Monaco.
  ///
  /// Those system faces keep `--`, `->`, `!=` and `<=` as separate glyphs, so
  /// the paragraph's width stays a whole multiple of one advance.
  static const List<FontFeature> noLigatures = <FontFeature>[
    FontFeature.disable('calt'),
    FontFeature.disable('liga'),
  ];

  /// Every ligature feature is on for the faces with
  /// [EditorFontFamily.ligatures]: Recursive Mono Casual, Liga Comic Mono and
  /// Fira Code.
  ///
  /// Recursive ships its code ligatures (`=>`, `===`, `!=`, `->`, `>=`, `++`,
  /// `//`, ...) under `dlig`; Fira Code and Liga Comic Mono (whose ligatures
  /// were copied from Fira Code) ship them under contextual alternates
  /// (`calt`). One list enables all three tags, plus standard ligatures
  /// (`liga`); a tag a face does not have is simply ignored. They are set on
  /// the base [textStyle] only: syntax spans carry no `fontFeatures` of their
  /// own, so they inherit these. Gutter rows are measured from the renderer
  /// (AGENTS.md Rule 10), never predicted from a character count, so a ligated
  /// run cannot shift them.
  static const List<FontFeature> codeLigatures = <FontFeature>[
    FontFeature.enable('calt'),
    FontFeature.enable('liga'),
    FontFeature.enable('dlig'),
  ];

  /// The OpenType features the code is rendered with for [family].
  static List<FontFeature> fontFeaturesFor(EditorFontFamily family) =>
      family.ligatures ? codeLigatures : noLigatures;

  /// Menlo is the last-resort glyph fallback; its macOS family name is used
  /// directly and it is never bundled.
  static const String fallbackFamily = 'Menlo';

  /// Gap between the breakpoint dot and the diagnostic square in the strip.
  static const double markerGap = 4;

  /// Side of the diagnostic square. Must equal `kGutterMarkerSize` in
  /// `code_editor_panel.dart`.
  static const double diagnosticSquareSize = 8;

  /// Advance of one line-number digit, as a share of its font size (the
  /// monospace digits of the bundled and system faces are about 0.6 em).
  static const double _digitAdvance = 0.62;

  /// Clear space between the numbers and the gutter's right edge.
  static const double _numbersRightPadding = 10;

  /// Diameter of the breakpoint dot: 70% of a row.
  static double markerDiameterFor(double lineHeight) => lineHeight * 0.7;

  /// Side of the slot that holds the paused arrow and the breakpoint dot: the
  /// arrow is drawn on top of the dot, centred, so the slot is as big as the
  /// larger of the two.
  static double markerSlotExtentFor(double markerFont, double lineHeight) {
    final dot = markerDiameterFor(lineHeight);
    return markerFont > dot ? markerFont : dot;
  }

  /// Width of the breakpoint strip: the arrow/dot slot, the gap and the
  /// diagnostic square, side by side.
  static double stripWidthFor(double markerFont, double lineHeight) =>
      (markerSlotExtentFor(markerFont, lineHeight) +
              markerGap +
              diagnosticSquareSize)
          .ceilToDouble();

  /// The arrow/dot slot's side at this size.
  double get markerSlotExtent =>
      markerSlotExtentFor(markerFontSize, lineHeight);

  /// The dot's diameter at this size.
  double get markerDiameter => markerDiameterFor(lineHeight);

  /// The breakpoint strip's width at this size.
  double get stripWidth => stripWidthFor(markerFontSize, lineHeight);

  factory EditorMetrics.forFontSize(
    double fontSize, {
    EditorFontFamily family = EditorFontFamily.defaultFamily,
  }) {
    final lineHeight = (fontSize * 19 / 13).roundToDouble();
    // A small-lettered face is drawn larger (strut included, so digits and
    // code share a baseline); the row height stays that of the chosen size.
    final glyphSize = fontSize * family.glyphScale;
    final lineHeightFactor = lineHeight / glyphSize;
    // The gutter grew from 52 to 58 px (at 13) when the digits went from 11/13
    // of the code size to the full size: four digits are 4 x 1.2 px wider at
    // 13, so the markers keep the room they had.
    final gutterW = (58 * fontSize / 13).roundToDouble();
    final markerSlotW = (22 * fontSize / 13).roundToDouble();
    final markerSlotWidthValue = markerSlotW > 22 ? markerSlotW : 22.0;
    final markerFont = (12 * fontSize / 13).roundToDouble().clamp(10.0, 30.0);
    // The strip must hold the paused arrow, the breakpoint dot and the
    // diagnostic square at their own size (drawn unscaled). The numbers keep
    // room for three digits and their 10 px right padding, so the gutter grows
    // only when the strip needs more than the old width leaves.
    final stripW = stripWidthFor(markerFont, lineHeight);
    final numbersW = 3 * _digitAdvance * glyphSize + _numbersRightPadding;
    final fittedGutterW = (stripW + numbersW).ceilToDouble();
    final gutterBase = gutterW > 58 ? gutterW : 58.0;
    final gutterWidthValue = fittedGutterW > gutterBase
        ? fittedGutterW
        : gutterBase;
    // Line numbers are drawn at the code's own size, so a digit is as tall as
    // the code beside it at every zoom level (at 11/13 they looked shrunken
    // next to large code). Their row height and baseline still come from the
    // code's forced strut (`CodeEditorPanel` passes [strutStyle]), so the size
    // of the glyph can never move a number off its line.
    final lineNumberFont = glyphSize;

    final text = TextStyle(
      fontFamily: family.fontFamily,
      // Menlo is the last resort if a bundled face ever misses a glyph.
      fontFamilyFallback: const <String>[fallbackFamily],
      fontSize: glyphSize,
      height: lineHeightFactor,
      letterSpacing: 0.5,
      fontFeatures: fontFeaturesFor(family),
    );
    // The strut is *always* forced, at the plain `lineHeight / fontSize`
    // factor. See [forceStrutHeight].
    final strut = StrutStyle(
      fontFamily: family.fontFamily,
      fontFamilyFallback: const <String>[fallbackFamily],
      fontSize: glyphSize,
      height: lineHeightFactor,
      // `even` is required for Monaco under the app's real ThemeData: with the
      // default (proportional) split the strut's ascent and descent are
      // rounded separately and Monaco came out 1-3 px short of [lineHeight]
      // (22 instead of 23 at size 16), so the code drifted 1 px per line away
      // from the gutter. Measured with tool/probe_baseline.dart (needs
      // `theme: RetroTheme.theme`); Menlo and Recursive are exact either way.
      leadingDistribution: TextLeadingDistribution.even,
      forceStrutHeight: forceStrutHeight,
    );

    return EditorMetrics(
      fontSize: fontSize,
      lineHeight: lineHeight,
      lineHeightFactor: lineHeightFactor,
      letterSpacing: 0.5,
      gutterWidth: gutterWidthValue,
      markerSlotWidth: markerSlotWidthValue,
      markerFontSize: markerFont,
      lineNumberFontSize: lineNumberFont,
      textStyle: text,
      strutStyle: strut,
      family: family,
      fontFamily: family.fontFamily,
    );
  }

  /// Why the strut is forced for **every** family, at the plain
  /// `lineHeight / fontSize` factor.
  ///
  /// The row height of a code line has to equal [lineHeight], because the
  /// gutter rows, the current-line band, scrolling and click-to-line mapping all
  /// assume it. Two measurements from the real macOS runtime decide this:
  ///
  /// * **Unforced is unsafe.** Without `forceStrutHeight` the row is set by the
  ///   font of whichever glyph is on the line, so a line containing Persian text
  ///   fell back to another face and grew the row (measured: +1 px per such line
  ///   at sizes 8/13 and +2 px at 32). Over a 1000-line file the caret of line
  ///   400 ended up 400-800 px below where the gutter had reserved space - "the
  ///   code drifts away from the gutter".
  /// * **Forced is exact.** With the strut forced, the same documents kept a
  ///   perfectly uniform grid for both families, verified over 1000 lines with
  ///   ASCII, Persian and mixed lines interleaved, at sizes 8/13/32 - see
  ///   `test/ui/editor/editor_font_fallback_drift_test.dart`.
  ///
  /// Do **not** "fix" the strut factor per family: `TextPainter.height` floors
  /// the strut's ascent and descent halves separately, so a painter can report a
  /// forced row 1-3 px shorter than [lineHeight], while the editor's own
  /// `RenderEditable` rounds `fontSize * height` and renders it exactly.
  /// Calibrating the factor for the painter is what once made the editor render
  /// 20 px rows at size 13 and 50 px at size 32 - the drift it meant to cure.
  /// The invariant is asserted at widget level, on a real `EditableText`.
  static const bool forceStrutHeight = true;

  static final EditorMetrics standard = EditorMetrics.forFontSize(13);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EditorMetrics &&
          runtimeType == other.runtimeType &&
          fontSize == other.fontSize &&
          family == other.family;

  @override
  int get hashCode => Object.hash(fontSize, family);

  @override
  String toString() =>
      'EditorMetrics(size: $fontSize, family: ${family.id}, '
      'lineHeight: $lineHeight)';
}
