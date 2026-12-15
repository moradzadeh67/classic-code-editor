import 'package:classic_code_editor/models/syntax_scheme.dart';
import 'package:classic_code_editor/utils/multi_language_highlighter.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Earth is a third, persisted scheme with its own keyword color', () {
    expect(SyntaxScheme.fromId('earth'), SyntaxScheme.earth);
    final earth = MultiLanguageHighlighter.getThemeStyles(SyntaxScheme.earth);
    final standard = MultiLanguageHighlighter.getThemeStyles();
    final colorful = MultiLanguageHighlighter.getThemeStyles(
      SyntaxScheme.colorful,
    );
    expect(earth['keyword']!.color, isNot(standard['keyword']!.color));
    expect(earth['keyword']!.color, isNot(colorful['keyword']!.color));
    // Like Colorful, Earth styles `///` doc comments.
    expect(earth['doctag'], isNotNull);
  });

  test('Earth: numbers stand apart, all brackets share one color', () {
    final earth = MultiLanguageHighlighter.getThemeStyles(SyntaxScheme.earth);
    final number = earth['number']!.color;
    expect(number, isNot(earth['operator']!.color));
    expect(number, isNot(earth['punctuation']!.color));
    expect(earth['curlyBrace']!.color, earth['punctuation']!.color);
    expect(earth['squareBracket']!.color, earth['punctuation']!.color);
  });

  test('boldKeywords: false keeps the color but drops the weight', () {
    for (final scheme in SyntaxScheme.values) {
      final bold = MultiLanguageHighlighter.getThemeStyles(scheme);
      final light = MultiLanguageHighlighter.getThemeStyles(scheme, false);
      expect(light['keyword']!.color, bold['keyword']!.color);
      expect(light['keyword']!.fontWeight, FontWeight.normal);
      // Only keywords change.
      expect(light['string'], bold['string']);
    }
  });
}
