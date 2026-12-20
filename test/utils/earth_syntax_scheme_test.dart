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

  test('Earth: the chosen keyword, literal, operator, bracket, built-in', () {
    final earth = MultiLanguageHighlighter.getThemeStyles(SyntaxScheme.earth);
    expect(earth['keyword']!.color, const Color(0xFFFF0059));
    expect(earth['literal']!.color, const Color(0xFF0800FF));
    // `;` `:` `,` `.` are emitted as `operator` by the patched grammars.
    expect(earth['operator']!.color, const Color(0xFFFF00F2));
    // `( )`, `{ }` and `[ ]` share one color.
    for (final bracket in ['punctuation', 'curlyBrace', 'squareBracket']) {
      expect(earth[bracket]!.color, const Color(0xFF3C00FF), reason: bracket);
    }
    expect(earth['number']!.color, const Color(0xFF5C5239));
    // Built-in functions (`print`, `printf`) have their own color now.
    expect(earth['built_in']!.color, const Color(0xFF8800FF));
    expect(earth['built_in']!.color, isNot(earth['type']!.color));
  });

  test('main(){ } is #00B6BD bold in every scheme', () {
    for (final scheme in SyntaxScheme.values) {
      final entry = MultiLanguageHighlighter.getThemeStyles(
        scheme,
      )['entryPoint']!;
      expect(entry.color, const Color(0xFF00B6BD), reason: scheme.id);
      expect(entry.fontWeight, FontWeight.bold, reason: scheme.id);
    }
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
