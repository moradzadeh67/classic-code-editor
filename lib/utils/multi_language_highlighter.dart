import 'package:material_ui/material_ui.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';
import 'package:highlight/highlight.dart';
import 'package:highlight/languages/cpp.dart';
import 'package:highlight/languages/dart.dart';
import 'package:highlight/languages/python.dart';

import '../models/language_config.dart';
import '../models/syntax_scheme.dart';
import '../ui/editor/bracket_code_controller.dart';

void registerHighlightLanguages() {
  MultiLanguageHighlighter.patchSymbolModes();
}

class MultiLanguageHighlighter {
  static const Color keywordColor = Color(0xFFC842F5);
  static const Color preprocessorColor = Color(0xFF7B1FA2);
  static const Color typeColor = Color(0xFF00796B);
  static const Color stringColor = Color(0xFFC62828);
  static const Color methodColor = Color(0xFF0D47A1);
  static const Color numberColor = Color(0xFFFC8403);

  /// `///` and `/** */` documentation comments in Standard.
  static const Color docCommentColor = Color(0xFF3F5FBF);

  /// `@override` (Dart) / `@decorator` (Python) in Standard.
  static const Color annotationColor = Color(0xFF9C6500);

  /// `$name` / `${expr}` inside a string in Standard.
  static const Color interpolationColor = Color(0xFF0277BD);

  /// Backslash escapes (`\n`, `\t`, `\\`) inside a string in Standard.
  static const Color escapeColor = Color(0xFF1A1AFF);

  /// `true` / `false` / `null` in Standard (numbers had this color before).
  static const Color literalColor = Color(0xFFE65100);
  static const Color commentColor = Color(0xFF8F8F8F);

  /// Operators and separators (`= + - * / , . ; :` ...) in Standard.
  static const Color operatorColor = Color(0xFF04C494);

  /// `( )`, `{ }` and `[ ]` in Standard (Colorful and Earth keep their own).
  static const Color bracketColor = Color(0xFF7204C7);
  static const Color variableColor = Color(0xFF1A237E);

  /// Every bracket of Nordic, and of any scheme on the dark editor.
  static const Color redBracketColor = Color(0xFFAB3232);

  /// `main`, its `( )` and its `{ }`, bold, the same in every scheme.
  static const Color entryPointColor = Color(0xFF00B6BD);

  /// The palette category a token class belongs to.
  ///
  /// A scheme only has to describe these categories; every language then picks
  /// its colors through one shared mapping. That is why Assembly needs no
  /// palette work of its own: registers are tagged `built_in` (the built-in
  /// category), directives `meta` (preprocessor) and labels `title`
  /// (functions).
  /// New token classes the grammars start emitting are added to
  /// [_categoryByClass] only — never to a scheme's color list.
  static const Map<String, _SyntaxCategory> _categoryByClass = {
    // Order mirrors the classic palette so Standard keeps the exact same map.
    // `meta` is `#include` / `#define` and assembler directives; the Dart and
    // Python annotation modes are renamed `annotation` in [patchSymbolModes].
    'meta': _SyntaxCategory.preprocessor,
    'meta-keyword': _SyntaxCategory.preprocessor,
    'annotation': _SyntaxCategory.annotation,
    'meta-string': _SyntaxCategory.string,
    'keyword': _SyntaxCategory.keyword,
    'selector-tag': _SyntaxCategory.keyword,
    'built_in': _SyntaxCategory.builtIn,
    'type': _SyntaxCategory.type,
    'class': _SyntaxCategory.className,
    'string': _SyntaxCategory.string,
    'quote': _SyntaxCategory.string,
    // String interpolation expressions ($variable or ${expression}) emit 'subst',
    // with their own color so they stand out from the string around them.
    'subst': _SyntaxCategory.interpolation,
    // The `$` / `${` `}` (Python: `{` `}`) around it (see
    // [_patchInterpolationModes]).
    'interpolationMark': _SyntaxCategory.operator,
    // `\n`, `\t`, `\x41` ... (see [_patchEscapeModes]).
    'escape': _SyntaxCategory.escape,
    'title': _SyntaxCategory.functionTitle,
    'title.function': _SyntaxCategory.functionTitle,
    'function': _SyntaxCategory.function,
    'number': _SyntaxCategory.number,
    'literal': _SyntaxCategory.literal,
    'comment': _SyntaxCategory.comment,
    'variable': _SyntaxCategory.variable,
    'params': _SyntaxCategory.params,
    'operator': _SyntaxCategory.operator,
    'punctuation': _SyntaxCategory.punctuation,
    'symbol': _SyntaxCategory.operator,
    // Brackets split out of punctuation: curly and square get their own
    // Colorful colors; Standard keeps the old bracket/punctuation color.
    'bracket': _SyntaxCategory.punctuation,
    '{': _SyntaxCategory.curlyBrace,
    '}': _SyntaxCategory.curlyBrace,
    '[': _SyntaxCategory.squareBracket,
    ']': _SyntaxCategory.squareBracket,
    // The patched single-character bracket rules below emit these class names
    // so curly braces and square brackets win their own Colorful colors.
    'curlyBrace': _SyntaxCategory.curlyBrace,
    'squareBracket': _SyntaxCategory.squareBracket,
    // `TODO:` / `FIXME:` / `NOTE:` / `BUG:` / `XXX:` markers inside a comment
    // (not doc comments - those are `docComment`). Standard leaves the marker
    // unstyled, so it shows in the color of the comment around it (see
    // [_unstyledInStandard]).
    'doctag': _SyntaxCategory.comment,
    // `///` and `/** */`, renamed from `comment` in [patchSymbolModes].
    'docComment': _SyntaxCategory.docComment,
    // `main(` in Dart / C / C++ (see `entryPoint` in [patchSymbolModes]).
    'entryPoint': _SyntaxCategory.entryPoint,
  };

  /// Classes that Standard deliberately leaves without a style, exactly as
  /// before this setting existed.
  static const Set<String> _unstyledInStandard = {'doctag'};

  /// Colors of the classic (Standard) palette, per category.
  ///
  /// These values are what `View > Syntax Colors > Standard` renders; change
  /// them only on an explicit request (numbers `#FC8403`, operators `#04C494`,
  /// brackets `#7204C7` and comments `#8F8F8F` were). Several categories share
  /// a color on purpose.
  static const Map<_SyntaxCategory, TextStyle> _standardStyleByCategory = {
    _SyntaxCategory.keyword: TextStyle(
      color: keywordColor,
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.literal: TextStyle(
      color: literalColor,
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.string: TextStyle(color: stringColor),
    // Numbers and operators are never bold, in any scheme or font; brackets
    // only get bold from [getThemeStyles] at the small sizes. Every bold word uses the real Bold weight (never w600), so all five
    // fonts embolden exactly the same words.
    _SyntaxCategory.number: TextStyle(color: numberColor),
    _SyntaxCategory.type: TextStyle(
      color: typeColor,
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.builtIn: TextStyle(
      color: typeColor,
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.className: TextStyle(
      color: Color(0xFF006699),
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.function: TextStyle(color: methodColor),
    _SyntaxCategory.functionTitle: TextStyle(
      color: methodColor,
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.params: TextStyle(color: Color(0xFF283593)),
    _SyntaxCategory.operator: TextStyle(color: operatorColor),
    _SyntaxCategory.punctuation: TextStyle(color: bracketColor),
    _SyntaxCategory.curlyBrace: TextStyle(color: bracketColor),
    _SyntaxCategory.squareBracket: TextStyle(color: bracketColor),
    _SyntaxCategory.comment: TextStyle(
      color: commentColor,
      fontStyle: FontStyle.italic,
    ),
    _SyntaxCategory.docComment: TextStyle(
      color: docCommentColor,
      fontStyle: FontStyle.italic,
    ),
    // `#include` and assembler directives keep the classic purple.
    _SyntaxCategory.preprocessor: TextStyle(
      color: preprocessorColor,
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.annotation: TextStyle(
      color: annotationColor,
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.variable: TextStyle(color: variableColor),
    _SyntaxCategory.interpolation: TextStyle(color: interpolationColor),
    _SyntaxCategory.escape: TextStyle(color: escapeColor),
    // The one deliberate addition to the classic palette (Rule 13): only
    // `main(` uses it, every other token is unchanged.
    _SyntaxCategory.entryPoint: TextStyle(
      color: entryPointColor,
      fontWeight: FontWeight.bold,
    ),
  };

  /// The Colorful scheme: accent colors tuned for the shared `#e9e9e8`
  /// editor background (see `kEditorBackgroundColor`).
  ///
  /// Identifiers and parameter lists keep the default text color, which is what
  /// the editor paints when a category has no color of its own.
  static const Map<_SyntaxCategory, TextStyle> _colorfulStyleByCategory = {
    _SyntaxCategory.keyword: TextStyle(
      color: Color(0xFFA800E0),
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.literal: TextStyle(
      color: Color(0xFF8F5A00),
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.string: TextStyle(color: colorfulStringColor),
    _SyntaxCategory.number: TextStyle(color: Color(0xFFB34A00)),
    _SyntaxCategory.type: TextStyle(color: Color(0xFF00718F)),
    _SyntaxCategory.builtIn: TextStyle(color: Color(0xFFC2185B)),
    _SyntaxCategory.className: TextStyle(color: Color(0xFF00718F)),
    _SyntaxCategory.function: TextStyle(color: Color(0xFF0050E6)),
    _SyntaxCategory.functionTitle: TextStyle(color: Color(0xFF0050E6)),
    _SyntaxCategory.preprocessor: TextStyle(color: Color(0xFF4B3FE0)),
    _SyntaxCategory.annotation: TextStyle(color: Color(0xFF9C6500)),
    _SyntaxCategory.docComment: TextStyle(
      color: Color(0xFF3F5FBF),
      fontStyle: FontStyle.italic,
    ),
    _SyntaxCategory.interpolation: TextStyle(color: Color(0xFFB71C1C)),
    _SyntaxCategory.escape: TextStyle(color: Color(0xFFD6006E)),
    _SyntaxCategory.operator: TextStyle(color: colorfulOperatorColor),
    _SyntaxCategory.punctuation: TextStyle(color: Color(0xFF031CFC)),
    _SyntaxCategory.curlyBrace: TextStyle(color: colorfulCurlyBraceColor),
    _SyntaxCategory.squareBracket: TextStyle(color: colorfulSquareBracketColor),
    _SyntaxCategory.comment: TextStyle(
      color: colorfulCommentColor,
      fontStyle: FontStyle.italic,
    ),
    // Plain identifiers. Written out instead of relying on inheritance, because
    // a parameter list nests inside the (colored) function node.
    _SyntaxCategory.params: TextStyle(color: Color(0xFF000000)),
    _SyntaxCategory.variable: TextStyle(color: Color(0xFF000000)),
    _SyntaxCategory.entryPoint: TextStyle(
      color: entryPointColor,
      fontWeight: FontWeight.bold,
    ),
  };

  /// The Earth scheme: saturated tones — `#FF0059` keywords, `#0800FF`
  /// literals, magenta types, `#8800FF` built-in functions (`print`),
  /// `#5C5239` numbers, olive-green strings, burnt-brown calls, `#FF00F2`
  /// operators and separators (`;` `:` `,` `.`) and one `#3C00FF` for every
  /// bracket.
  /// Identifiers are pure black. Shown on the same `#e9e9e8` editor
  /// background.
  static const Map<_SyntaxCategory, TextStyle> _earthStyleByCategory = {
    _SyntaxCategory.keyword: TextStyle(
      color: Color(0xFFFF0059),
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.literal: TextStyle(color: Color(0xFF0800FF)),
    _SyntaxCategory.string: TextStyle(color: Color(0xFF5C7A00)),
    // Orange: well apart from the pink operators and the brown brackets.
    _SyntaxCategory.number: TextStyle(color: Color(0xFF5C5239)),
    _SyntaxCategory.type: TextStyle(color: Color(0xFF9C1C8C)),
    // Built-in functions such as `print` / `printf`.
    _SyntaxCategory.builtIn: TextStyle(color: Color(0xFF8800FF)),
    _SyntaxCategory.className: TextStyle(
      color: Color(0xFF9C1C8C),
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.function: TextStyle(color: Color(0xFFA24B08)),
    _SyntaxCategory.functionTitle: TextStyle(
      color: Color(0xFFA24B08),
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.preprocessor: TextStyle(color: Color(0xFFB8860B)),
    _SyntaxCategory.annotation: TextStyle(color: Color(0xFF006E78)),
    _SyntaxCategory.docComment: TextStyle(
      color: Color(0xFF6B5B8A),
      fontStyle: FontStyle.italic,
    ),
    _SyntaxCategory.interpolation: TextStyle(color: Color(0xFF0277BD)),
    _SyntaxCategory.escape: TextStyle(color: Color(0xFFC25A00)),
    _SyntaxCategory.operator: TextStyle(color: Color(0xFFFF00F2)),
    _SyntaxCategory.punctuation: TextStyle(color: Color(0xFF3C00FF)),
    // Braces and square brackets share the parentheses' blue.
    _SyntaxCategory.curlyBrace: TextStyle(color: Color(0xFF3C00FF)),
    _SyntaxCategory.squareBracket: TextStyle(color: Color(0xFF3C00FF)),
    _SyntaxCategory.comment: TextStyle(
      color: Color(0xFF8A7056),
      fontStyle: FontStyle.italic,
    ),
    // Identifiers are pure black.
    _SyntaxCategory.params: TextStyle(color: Color(0xFF000000)),
    _SyntaxCategory.variable: TextStyle(color: Color(0xFF000000)),
    _SyntaxCategory.entryPoint: TextStyle(
      color: entryPointColor,
      fontWeight: FontWeight.bold,
    ),
  };

  /// The Nordic scheme: calm, cool, muted tones (indigo keywords, jade strings,
  /// rose numbers, teal types, slate operators) with near-black identifiers.
  /// Bold words are the same as in every other scheme.
  static const Map<_SyntaxCategory, TextStyle> _nordicStyleByCategory = {
    _SyntaxCategory.keyword: TextStyle(
      color: Color(0xFF2F4F9E),
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.literal: TextStyle(
      color: Color(0xFF7A4FA0),
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.string: TextStyle(color: Color(0xFF2E8B6F)),
    _SyntaxCategory.number: TextStyle(color: Color(0xFFC2587A)),
    _SyntaxCategory.type: TextStyle(
      color: Color(0xFF1F7F99),
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.builtIn: TextStyle(
      color: Color(0xFF6A5ACD),
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.className: TextStyle(
      color: Color(0xFF1F7F99),
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.function: TextStyle(color: Color(0xFF2C6FBB)),
    _SyntaxCategory.functionTitle: TextStyle(
      color: Color(0xFF2C6FBB),
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.preprocessor: TextStyle(
      color: Color(0xFF8A6BB8),
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.annotation: TextStyle(
      color: Color(0xFF9A7B2F),
      fontWeight: FontWeight.bold,
    ),
    _SyntaxCategory.docComment: TextStyle(
      color: Color(0xFF5F8AA8),
      fontStyle: FontStyle.italic,
    ),
    _SyntaxCategory.interpolation: TextStyle(color: Color(0xFFD1495B)),
    _SyntaxCategory.escape: TextStyle(color: Color(0xFFB4558C)),
    _SyntaxCategory.operator: TextStyle(color: Color(0xFF5A7D9A)),
    _SyntaxCategory.punctuation: TextStyle(color: Color(0xFF4A5568)),
    _SyntaxCategory.curlyBrace: TextStyle(color: Color(0xFF6B7FA3)),
    _SyntaxCategory.squareBracket: TextStyle(color: Color(0xFF6B7FA3)),
    _SyntaxCategory.comment: TextStyle(
      color: Color(0xFF7C8B99),
      fontStyle: FontStyle.italic,
    ),
    _SyntaxCategory.params: TextStyle(color: Color(0xFF1F2933)),
    _SyntaxCategory.variable: TextStyle(color: Color(0xFF1F2933)),
    _SyntaxCategory.entryPoint: TextStyle(
      color: entryPointColor,
      fontWeight: FontWeight.bold,
    ),
  };

  // The same four schemes in neon chalk, for a dark editor. Only the colors
  // differ; weights and italics stay those of the light palettes.

  static const Map<_SyntaxCategory, Color> _standardChalkColors = {
    _SyntaxCategory.keyword: Color(0xFFFF5CE1),
    _SyntaxCategory.literal: Color(0xFFFF7D4D),
    _SyntaxCategory.string: Color(0xFFFFF06A),
    _SyntaxCategory.number: Color(0xFFFF9F1C),
    _SyntaxCategory.type: Color(0xFF00F5C4),
    _SyntaxCategory.builtIn: Color(0xFF00F5C4),
    _SyntaxCategory.className: Color(0xFF8FD8FF),
    _SyntaxCategory.function: Color(0xFF45AAFF),
    _SyntaxCategory.functionTitle: Color(0xFF45AAFF),
    _SyntaxCategory.params: Color(0xFFA9C0FF),
    _SyntaxCategory.operator: Color(0xFF39FF14),
    _SyntaxCategory.punctuation: Color(0xFFB78CFF),
    _SyntaxCategory.curlyBrace: Color(0xFFB78CFF),
    _SyntaxCategory.squareBracket: Color(0xFFB78CFF),
    _SyntaxCategory.comment: Color(0xFF77776F),
    _SyntaxCategory.docComment: Color(0xFF6F86D6),
    _SyntaxCategory.annotation: Color(0xFFFFC98A),
    _SyntaxCategory.preprocessor: Color(0xFFFF7070),
    _SyntaxCategory.variable: Color(0xFFDCE6FF),
  };

  static const Map<_SyntaxCategory, Color> _colorfulChalkColors = {
    _SyntaxCategory.keyword: Color(0xFFCB7DFF),
    _SyntaxCategory.literal: Color(0xFFFFCF99),
    _SyntaxCategory.string: Color(0xFF3DFFA2),
    _SyntaxCategory.number: Color(0xFFFF8552),
    _SyntaxCategory.type: Color(0xFF2EE6D6),
    _SyntaxCategory.builtIn: Color(0xFFFF5AA5),
    _SyntaxCategory.className: Color(0xFF2EE6D6),
    _SyntaxCategory.function: Color(0xFF8CB4FF),
    _SyntaxCategory.functionTitle: Color(0xFF8CB4FF),
    _SyntaxCategory.params: Color(0xFFF4F1EA),
    _SyntaxCategory.operator: Color(0xFFFFE600),
    _SyntaxCategory.punctuation: Color(0xFF00BFFF),
    _SyntaxCategory.curlyBrace: Color(0xFF8CF5FF),
    _SyntaxCategory.squareBracket: Color(0xFF8CF5FF),
    _SyntaxCategory.comment: Color(0xFF77776F),
    _SyntaxCategory.docComment: Color(0xFF6F86D6),
    _SyntaxCategory.annotation: Color(0xFFFFC247),
    _SyntaxCategory.preprocessor: Color(0xFFA79BFF),
    _SyntaxCategory.variable: Color(0xFFF4F1EA),
  };

  static const Map<_SyntaxCategory, Color> _earthChalkColors = {
    _SyntaxCategory.keyword: Color(0xFFFF5F85),
    _SyntaxCategory.literal: Color(0xFF6FC3FF),
    _SyntaxCategory.string: Color(0xFFC6FF3D),
    _SyntaxCategory.number: Color(0xFFEADCA6),
    _SyntaxCategory.type: Color(0xFFFFB5F2),
    _SyntaxCategory.builtIn: Color(0xFFC795FF),
    _SyntaxCategory.className: Color(0xFFFFB5F2),
    _SyntaxCategory.function: Color(0xFFFFA35C),
    _SyntaxCategory.functionTitle: Color(0xFFFFA35C),
    _SyntaxCategory.params: Color(0xFFF4F1EA),
    _SyntaxCategory.operator: Color(0xFFFF55E9),
    _SyntaxCategory.punctuation: Color(0xFF98A1FF),
    _SyntaxCategory.curlyBrace: Color(0xFF98A1FF),
    _SyntaxCategory.squareBracket: Color(0xFF98A1FF),
    _SyntaxCategory.comment: Color(0xFF8A7056),
    _SyntaxCategory.docComment: Color(0xFF9079BE),
    _SyntaxCategory.annotation: Color(0xFF3DF5C6),
    _SyntaxCategory.preprocessor: Color(0xFFFFD23F),
    _SyntaxCategory.variable: Color(0xFFF4F1EA),
  };

  static const Map<_SyntaxCategory, Color> _nordicChalkColors = {
    _SyntaxCategory.keyword: Color(0xFF78A6FF),
    _SyntaxCategory.literal: Color(0xFFD592FF),
    _SyntaxCategory.string: Color(0xFF4DFFC3),
    _SyntaxCategory.number: Color(0xFFFF86B4),
    _SyntaxCategory.type: Color(0xFF38D9FF),
    _SyntaxCategory.builtIn: Color(0xFFAFA2FF),
    _SyntaxCategory.className: Color(0xFF38D9FF),
    _SyntaxCategory.function: Color(0xFFA3D2FF),
    _SyntaxCategory.functionTitle: Color(0xFFA3D2FF),
    _SyntaxCategory.params: Color(0xFFF4F1EA),
    _SyntaxCategory.operator: Color(0xFF7FE8D0),
    _SyntaxCategory.punctuation: Color(0xFFE3E9FF),
    _SyntaxCategory.curlyBrace: Color(0xFFA9BCE8),
    _SyntaxCategory.squareBracket: Color(0xFFA9BCE8),
    _SyntaxCategory.comment: Color(0xFF6E7F8E),
    _SyntaxCategory.docComment: Color(0xFF5C8AAA),
    _SyntaxCategory.annotation: Color(0xFFFFD87A),
    _SyntaxCategory.preprocessor: Color(0xFFCFAEFF),
    _SyntaxCategory.variable: Color(0xFFF4F1EA),
  };

  /// The colors of nested brackets, from the second level on. The outermost
  /// pair keeps the scheme's own bracket color, and the cycle then repeats.
  static List<Color> nestedBracketColors(SyntaxScheme scheme, bool dark) =>
      switch (scheme) {
        SyntaxScheme.standard =>
          dark
              ? const [Color(0xFF45AAFF), Color(0xFFFF5CE1), Color(0xFFFFD23F)]
              : const [Color(0xFF1565C0), Color(0xFFC2185B), Color(0xFFB26A00)],
        SyntaxScheme.colorful =>
          dark
              ? const [Color(0xFFFF5AA5), Color(0xFF3DFFA2), Color(0xFFFFCF99)]
              : const [Color(0xFFD81B60), Color(0xFF00897B), Color(0xFFE65100)],
        SyntaxScheme.earth =>
          dark
              ? const [Color(0xFFC6FF3D), Color(0xFF6FC3FF), Color(0xFFFFB5F2)]
              : const [Color(0xFF2E7D32), Color(0xFF1565C0), Color(0xFF8E24AA)],
        SyntaxScheme.nordic =>
          dark
              ? const [Color(0xFF78A6FF), Color(0xFF4DFFC3), Color(0xFFD592FF)]
              : const [Color(0xFF2F6F9F), Color(0xFF2F8F6F), Color(0xFF7A5AA6)],
      };

  static Color? _chalk(SyntaxScheme scheme, _SyntaxCategory category) =>
      switch (scheme) {
        SyntaxScheme.standard => _standardChalkColors,
        SyntaxScheme.colorful => _colorfulChalkColors,
        SyntaxScheme.earth => _earthChalkColors,
        SyntaxScheme.nordic => _nordicChalkColors,
      }[category];

  static Map<_SyntaxCategory, TextStyle> _stylesFor(SyntaxScheme scheme) =>
      switch (scheme) {
        SyntaxScheme.standard => _standardStyleByCategory,
        SyntaxScheme.colorful => _colorfulStyleByCategory,
        SyntaxScheme.earth => _earthStyleByCategory,
        SyntaxScheme.nordic => _nordicStyleByCategory,
      };

  /// Whether brackets are drawn bold at [fontSize]: sizes 11 to 16.
  static bool boldBracketsAt(double fontSize) =>
      fontSize >= 11 && fontSize <= 16;

  /// Token-class styles for the editor, built from one class → category mapping.
  ///
  /// [scheme] defaults to [SyntaxScheme.standard] so existing callers (and
  /// tests) keep the classic palette without passing anything. With
  /// [boldKeywords] false the keyword category keeps its color but is painted
  /// at normal weight; the editor passes false for Menlo and Recursive Mono
  /// Casual (their bold faces read too heavy) and true only for Monaco.
  /// With [boldBrackets] every `( )`, `[ ]` and `{ }` is bold (see
  /// [boldBracketsAt]).
  static Map<String, TextStyle> getThemeStyles([
    SyntaxScheme scheme = SyntaxScheme.standard,
    bool boldKeywords = true,
    bool dark = false,
    bool boldBrackets = false,
  ]) {
    final standard = scheme == SyntaxScheme.standard;
    final byCategory = _stylesFor(scheme);

    final styles = <String, TextStyle>{};
    _categoryByClass.forEach((className, category) {
      if (standard && _unstyledInStandard.contains(className)) return;
      var style = byCategory[category];
      if (style == null) return;
      if (dark) {
        style = style.copyWith(color: _chalk(scheme, category) ?? style.color);
      }
      if ((dark || scheme == SyntaxScheme.nordic) &&
          (category == _SyntaxCategory.punctuation ||
              category == _SyntaxCategory.curlyBrace ||
              category == _SyntaxCategory.squareBracket)) {
        style = style.copyWith(color: redBracketColor);
      }
      if (boldBrackets &&
          (category == _SyntaxCategory.punctuation ||
              category == _SyntaxCategory.curlyBrace ||
              category == _SyntaxCategory.squareBracket)) {
        style = style.copyWith(fontWeight: FontWeight.bold);
      }
      if (!boldKeywords && category == _SyntaxCategory.keyword) {
        style = style.copyWith(fontWeight: FontWeight.normal);
      }
      styles[className] = style;
    });
    return styles;
  }

  /// The colour [scheme] paints for one of the token classes the completion
  /// badges use (`function`, `number`, `type`, `keyword`, `variable`).
  ///
  /// Resolved from exactly the same per-category styles the editor renders, so
  /// a badge can never drift from the code it describes, and switching
  /// `View > Syntax Colors` repaints both at once.
  static Color completionColor(SyntaxScheme scheme, String tokenClass) {
    final byCategory = _stylesFor(scheme);
    final category = switch (tokenClass) {
      'function' => _SyntaxCategory.function,
      'number' => _SyntaxCategory.number,
      'type' => _SyntaxCategory.type,
      'keyword' => _SyntaxCategory.keyword,
      _ => _SyntaxCategory.variable,
    };
    return byCategory[category]?.color ?? typeColor;
  }

  /// Minimal ARM64 (AArch64) grammar for `.s` files.
  ///
  /// `highlight` 0.7 does ship an `armasm` grammar, but it targets 32-bit ARM:
  /// it has no `x0`..`x30` / `w0`..`w30` registers and no `//` comments, both of
  /// which every clang-assembled Apple Silicon file uses. This grammar is built
  /// here instead (no extra package) and reuses the shared palette classes.
  static final Mode arm64Asm = _buildArm64Asm();

  static Mode _buildArm64Asm() {
    final registers = <String>[
      for (var i = 0; i <= 30; i++) 'x$i',
      for (var i = 0; i <= 30; i++) 'w$i',
      'sp',
      'fp',
      'lr',
      'pc',
      'xzr',
      'wzr',
      'cpsr',
    ].join(' ');

    return Mode(
      case_insensitive: true,
      lexemes: r'[a-zA-Z_.$][\w.$]*',
      keywords: {
        'keyword':
            'adc add adds adr adrp and asr b b.eq b.ne b.lt b.le b.gt b.ge '
            'b.hi b.lo b.hs b.cs b.cc b.mi b.pl b.vs b.vc b.al bl blr br brk '
            'cbz cbnz cmn cmp csel eor eret hlt ldp ldr ldur lsl lsr madd '
            'mov movk movn movz msub mul mvn neg nop orr ret rev sdiv smaddl '
            'smulh stp str stur sub subs svc sxtb sxth sxtw tbnz tbz udiv '
            'umaddl uxtb uxth uxtw',
        'meta':
            '.align .ascii .asciz .balign .byte .data .double .equ .file '
            '.float .globl .global .hidden .include .long .p2align .quad '
            '.section .set .short .skip .space .text .type .weak .word '
            '.private_extern .subsections_via_symbols',
        'built_in': registers,
      },
      contains: [
        // Clang accepts both comment forms; `//` is what Apple's own examples
        // and this project's sample file use.
        Mode(className: 'comment', begin: '//', end: r'$', relevance: 0),
        Mode(className: 'comment', begin: r'/\*', end: r'\*/', relevance: 0),
        Mode(className: 'string', begin: '"', end: '"', illegal: r'\n'),
        // Immediates, decimal and hexadecimal, with or without the `#`.
        // The lookbehind keeps the digits of `x19` / `w0` out of this rule:
        // without it the mode starts mid-identifier and `x19` never reaches
        // the keyword pass as a whole lexeme.
        Mode(
          className: 'number',
          begin: r'(?<![\w.$])#?-?0x[0-9a-fA-F]+',
          relevance: 0,
        ),
        Mode(className: 'number', begin: r'(?<![\w.$])#?-?\d+', relevance: 0),
        // A label is anything followed by a colon at the start of a line. It is
        // `title` (the palette's function/label blue), not `symbol`, which is
        // the operator green — that made every label look like an operator
        // while the real separators stayed black.
        Mode(className: 'title', begin: r'^[A-Za-z_.$][\w.$]*:', relevance: 0),
        // Separators the stock grammar leaves in the default text color.
        Mode(className: 'operator', begin: r'[,!]', relevance: 0),
        Mode(className: 'punctuation', begin: r'[()]', relevance: 0),
        Mode(className: 'curlyBrace', begin: r'[\{\}]', relevance: 0),
        Mode(className: 'squareBracket', begin: r'[\[\]]', relevance: 0),
      ],
    );
  }

  static bool _symbolsPatched = false;

  /// highlight 0.7's Dart / C / C++ / Python grammars emit no
  /// `operator` / `punctuation` classes of their own, so symbols used to
  /// render in the default editor text color. These single-character rules
  /// are appended to each grammar once (before any controller compiles it)
  /// so operators pick up `operatorColor` and brackets `bracketColor`.
  static void patchSymbolModes() {
    if (_symbolsPatched) return;
    _symbolsPatched = true;

    final fatArrow = Mode(begin: '=>', className: 'operator', relevance: 0);
    final parenBrackets = Mode(
      begin: r'[()]',
      className: 'punctuation',
      relevance: 0,
    );
    final curlyBraces = Mode(
      begin: r'[\{\}]',
      className: 'curlyBrace',
      relevance: 0,
    );
    final squareBrackets = Mode(
      begin: r'[\[\]]',
      className: 'squareBracket',
      relevance: 0,
    );
    final operators = Mode(
      begin: r'[!@#\$%^&*+=\-~<>/|?:;.,\\`]',
      className: 'operator',
      relevance: 0,
    );

    // A `contains` rule always wins over the enclosing mode's own `end` match,
    // so a mode that ends on one of these characters must never receive a rule
    // that can match it: the mode would never close and would swallow the rest
    // of the file (that is exactly what used to happen to C++ function bodies).
    // Hence one explicit rule set per context instead of one shared set.
    final operatorsNoColon = Mode(
      begin: r'[!@#\$%^&*+=\-~<>/|?;.,\\`]',
      className: 'operator',
      relevance: 0,
    );
    // Inside `main(...)`: every operator, never a parenthesis (the closing
    // `)` belongs to the entry-point rule).
    final operatorsNoParens = Mode(
      begin: r'[!@#\$%^&*+=\-~<>/|?:;.,\\`]',
      className: 'operator',
      relevance: 0,
    );
    final operatorsNoSemiEq = Mode(
      begin: r'[!@#\$%^&*+\-~<>/|?:.,\\`]',
      className: 'operator',
      relevance: 0,
    );

    /// The rules a removed `params` mode used to provide, minus anything that
    /// owns parentheses again (`Mode(self: true)` and nested `( ... )` modes) —
    /// re-adding one of those would put the delimiters back under a mode.
    List<Mode> contentRulesOf(Mode? mode) => [
      for (final m in mode?.contains ?? const <Mode?>[])
        if (m != null &&
            m.self != true &&
            m.className != 'params' &&
            m.begin != r'\(')
          m,
    ];

    Mode? firstWhereOrNull(List<Mode?>? list, bool Function(Mode) test) {
      for (final m in list ?? const <Mode?>[]) {
        if (m != null && test(m)) return m;
      }
      return null;
    }

    void patch(Mode mode) {
      final contains = List<Mode?>.from(mode.contains ?? const <Mode?>[]);
      // Replace the stock plain `=>` rule so the fat arrow is colored too.
      for (var i = 0; i < contains.length; i++) {
        final m = contains[i];
        if (m != null && m.begin == '=>' && m.className == null) {
          contains[i] = fatArrow;
        }
      }
      contains.add(parenBrackets);
      contains.add(curlyBraces);
      contains.add(squareBrackets);
      contains.add(operators);
      mode.contains = contains;
      mode.compiled = false; // force a recompile including the new rules
    }

    patch(dart);
    patch(python);
    patch(cpp);

    // python fix: the grammar's `\b(print|exec)\(` rule carries no className
    // (and `print`/`exec` are keywords, not `built_in`), so calls to the
    // common builtins rendered in the default text color. A rule placed first
    // in `contains` wins over that bare rule, exactly like the symbol rules.
    final pyBuiltins = Mode(
      begin:
          r'\b(print|exec|len|range|str|int|float|bool|list|dict|set|tuple|'
          r'open|input|enumerate|zip|sorted|sum|min|max|abs|type|isinstance|'
          r'super|self|repr|map|filter)\b',
      className: 'built_in',
      relevance: 0,
    );
    python.contains = <Mode?>[pyBuiltins, ...?python.contains];
    python.compiled = false;

    // python fix: `def f(self, name)` opened a `params` mode that owned its own
    // parentheses (`begin: "\\(", end: "\\)"`), so a signature's `(` and `)`
    // were painted in the params color instead of the bracket color while every
    // other paren in the file was blue. Dropping that mode lets the shared
    // bracket rule color them too; the literals it used to color inside a
    // signature are inlined so `x=1` / `y="s"` keep their colors.
    final pyDefinition = firstWhereOrNull(
      python.contains,
      (m) => m.end == ':' && m.variants != null,
    );
    final pyParams = firstWhereOrNull(
      pyDefinition?.contains,
      (m) => m.className == 'params',
    );
    if (pyDefinition != null && pyParams != null) {
      pyDefinition.contains =
          List<Mode?>.from(pyDefinition.contains ?? const <Mode?>[])
            ..remove(pyParams)
            ..addAll(contentRulesOf(pyParams))
            // The definition mode ends at `:`, so `:` stays out of its operator
            // rules or the mode could never close.
            ..add(parenBrackets)
            ..add(operatorsNoColon);
      // `,` and `=` are legal in a signature and only survived because the
      // params mode swallowed them; without relaxing this the whole `def`
      // would be rejected as illegal and lose its keyword color.
      pyDefinition.illegal = r'[\$\n;]';
      pyDefinition.compiled = false;
    }

    // cpp fix: the generated grammar opens swallowing variants on
    // `Mode(begin: "=", end: ";")` / `Mode(begin: "(", end: ")")` whose own
    // `contains` never include the symbol rules above, so operators and
    // brackets inside assignments / calls stayed uncolored (user-visible in
    // real C++ files even though `mode.contains` carried the rules).
    // Those variants only boost highlight.js relevance — their keyword lists
    // duplicate the top-level ones — so dropping that element lets the
    // patched top-level rules color symbols everywhere.
    cpp.contains = List<Mode?>.from(cpp.contains ?? const <Mode?>[])
      ..removeWhere(
        (m) =>
            m != null &&
            m.className == null &&
            m.begin == null &&
            m.beginKeywords == null &&
            m.variants != null,
      );

    // cpp fix: a signature's parameter list was a `params` mode owning its
    // parentheses (and recursing into itself for calls like `f(g())`), so those
    // `(` `)` were params-colored instead of blue. The function mode ends at
    // one of `{ ; =`, so those characters stay out of the rules added to it.
    final functionMode = firstWhereOrNull(
      cpp.contains,
      (m) => m.className == 'function',
    );
    final paramsMode = firstWhereOrNull(
      functionMode?.contains,
      (m) => m.className == 'params',
    );
    if (functionMode != null && paramsMode != null) {
      functionMode.contains =
          List<Mode?>.from(functionMode.contains ?? const <Mode?>[])
            ..remove(paramsMode)
            ..addAll(contentRulesOf(paramsMode))
            ..add(parenBrackets)
            ..add(squareBrackets)
            ..add(operatorsNoSemiEq);
      // The stock rule forbids anything but word characters, spaces, `* & : < >`
      // inside a signature; commas, parentheses and `=` are ordinary there, and
      // a rejected character makes the whole declaration lose its colors, so
      // the same conservative illegal marker the grammar uses at top level is
      // applied instead.
      functionMode.illegal = '</';
      functionMode.compiled = false;
    }

    // block-opener fix (Dart/C++ `class`, C++ function): the mode ends on `{`
    // (C++ class: `{ ; :`, C++ function: `{ ; =`).
    // highlight 0.7 never re-lexes that end character: it is either swallowed
    // by the class mode or, with `excludeEnd`, appended to the parent's buffer
    // as plain text. Either way the opening brace stayed in the default text
    // color and not bold, while the closing `}` got the curly-brace rule, so
    // `class A {}` showed two different braces. `returnEnd` closes the mode
    // without consuming the character, so the parent's shared rules (curly
    // brace, operator for `;` and `:`) paint it. It must NOT be combined with
    // `excludeEnd`, which would also queue the character as plain text and
    // print it twice.
    for (final (language, className) in <(Mode, String)>[
      (dart, 'class'),
      (cpp, 'class'),
      (cpp, 'function'),
    ]) {
      final opener = firstWhereOrNull(
        language.contains,
        (m) => m.className == className,
      );
      if (opener != null) {
        opener.excludeEnd = false;
        opener.returnEnd = true;
        opener.compiled = false;
      }
    }

    // doc comments: the Dart grammar's `///` and `/** */` modes are plain
    // `comment`s; renamed so they get the `docComment` category. Their own
    // children (`TODO:` markers) keep their classes.
    for (final m in dart.contains ?? const <Mode?>[]) {
      if (m != null &&
          m.className == 'comment' &&
          (m.begin == r'///+\s*' || m.begin == r'/\*\*')) {
        m.className = 'docComment';
      }
    }
    // C / C++ have no doc-comment mode at all: `/** */` is added ahead of the
    // ordinary block comment (`/**/`, an empty comment, is not one).
    cpp.contains = <Mode?>[
      Mode(
        className: 'docComment',
        begin: r'/\*\*(?!/)',
        end: r'\*/',
        relevance: 0,
        contains: <Mode?>[
          Mode(
            className: 'doctag',
            begin: '(?:TODO|FIXME|NOTE|BUG|XXX):',
            relevance: 0,
          ),
        ],
      ),
      ...?cpp.contains,
    ];

    // annotations vs preprocessor: Dart `@override` and Python `@decorator`
    // are emitted as `meta`, the same class as C's `#include`. Renamed to
    // `annotation` so the two get their own colors; `meta` stays the
    // preprocessor (and the assembler directives).
    for (final (language, begin) in <(Mode, String)>[
      (dart, '@[A-Za-z]+'),
      (python, r'^[\t ]*@'),
    ]) {
      for (final m in language.contains ?? const <Mode?>[]) {
        if (m != null && m.className == 'meta' && m.begin == begin) {
          m.className = 'annotation';
        }
      }
    }
    python.compiled = false;

    // entry point: `main(` ... `)` { ... } is where a Dart / C / C++ program
    // starts. `main`, its two parentheses and the two braces of its body get
    // the `entryPoint` color; whatever is between them keeps its own colors.
    //
    // highlight 0.7 re-tests a rule against the bare lexeme, so a lookahead
    // (`main(?=\s*\()`) never matches; `main\s*\(` puts the `(` *in* the
    // lexeme instead. The closing `)` is a child rule with `endsParent`, so it
    // closes this mode (Rule 13: a `contains` rule wins over `end`, which is
    // exactly what is wanted here). One instance per grammar: a compiled mode
    // records its parent, so a shared object would end the wrong mode.
    //
    // [body] (`starts`) begins right after that `)`: it lets `async`/`sync*`
    // and whitespace through, paints the next `{` and its *matching* `}`, and
    // ends on any other character (`;` of a prototype, `=>` of an arrow body),
    // which the enclosing mode then lexes as usual.
    Mode entryPointCall(
      Object? keywords, {
      String begin = r'\bmain\s*\(',
      Mode? body,
    }) => Mode(
      begin: begin,
      returnBegin: true,
      end: r'\)',
      keywords: keywords,
      relevance: 0,
      starts: body,
      contains: <Mode?>[
        Mode(className: 'entryPoint', begin: r'\bmain\s*\(', relevance: 0),
        Mode(
          className: 'entryPoint',
          begin: r'\)',
          endsParent: true,
          relevance: 0,
        ),
        squareBrackets,
        operatorsNoParens,
      ],
    );

    /// The body of `main`: `{` and its matching `}` in the entry-point color,
    /// nested blocks in between tracked so an inner `}` never closes it.
    ///
    /// Every brace opens a child whose `starts` is the block content, and
    /// that content holds a closing `}` rule with `endsParent` plus the
    /// opening rule again - the nesting lives on the runtime mode stack
    /// (`Mode.inherit(mode)..parent = top`), not on the compiled parent. The
    /// content rules are the language's own top-level rules minus the plain
    /// brace rule (Rule 13: a `}` rule there would win over `endsParent`);
    /// they are filled in with [fill] once the grammar's list is final.
    ({Mode body, void Function(Iterable<Mode?> rules) fill}) entryPointBody(
      Object? keywords,
    ) {
      final innerContent = Mode(end: r'\}', keywords: keywords, relevance: 0);
      final innerOpen = Mode(
        className: 'curlyBrace',
        begin: r'\{',
        starts: innerContent,
        relevance: 0,
      );
      final innerClose = Mode(
        className: 'curlyBrace',
        begin: r'\}',
        endsParent: true,
        relevance: 0,
      );
      final mainContent = Mode(
        end: r'\}',
        // The matching `}` also closes [body]: nothing of main is left open.
        endsParent: true,
        keywords: keywords,
        relevance: 0,
      );
      final mainOpen = Mode(
        className: 'entryPoint',
        begin: r'\{',
        starts: mainContent,
        relevance: 0,
      );
      final mainClose = Mode(
        className: 'entryPoint',
        begin: r'\}',
        endsParent: true,
        relevance: 0,
      );
      final body = Mode(
        end: r'[^\s{]',
        returnEnd: true,
        keywords: keywords,
        relevance: 0,
        contains: <Mode?>[
          Mode(
            className: 'keyword',
            begin: r'\b(?:async|sync)\*?',
            relevance: 0,
          ),
          mainOpen,
        ],
      );
      void fill(Iterable<Mode?> rules) {
        final content = [
          for (final m in rules)
            if (m != null && !identical(m, curlyBraces)) m,
        ];
        mainContent.contains = <Mode?>[mainClose, innerOpen, ...content];
        innerContent.contains = <Mode?>[innerClose, innerOpen, ...content];
      }

      return (body: body, fill: fill);
    }

    final dartBody = entryPointBody(dart.keywords);
    dart.contains = <Mode?>[
      entryPointCall(dart.keywords, body: dartBody.body),
      ...?dart.contains,
    ];
    dartBody.fill(dart.contains!);

    // C / C++: `int main(` (any return type words on the same line) is caught
    // here, before the function mode can claim it, so the body is lexed at top
    // level exactly as every other function body is.
    final cppBody = entryPointBody(cpp.keywords);
    cpp.contains = <Mode?>[
      entryPointCall(
        cpp.keywords,
        begin: r'\b(?:[A-Za-z_]\w*[ \t*&]+)*main\s*\(',
        body: cppBody.body,
      ),
      ...?cpp.contains,
    ];
    cppBody.fill(cpp.contains!);
    // Fallback for a `main(` the rule above did not see (return type on the
    // previous line): lexed inside the C/C++ function mode, where it would
    // otherwise be the plain function title. Only `main( )` is colored there.
    if (functionMode != null) {
      functionMode.contains = <Mode?>[
        entryPointCall(functionMode.keywords),
        for (final m in functionMode.contains ?? const <Mode?>[]) m,
      ];
      functionMode.compiled = false;
    }

    _patchEscapeModes();
    _patchInterpolationModes();

    for (final grammar in [dart, cpp, python, arm64Asm]) {
      _keepErrorsOnTheirLine(grammar);
    }
  }

  /// Keeps a typing mistake from recoloring the rest of the file.
  ///
  /// highlight 0.7 answers any `illegal` lexeme (a newline inside `'...'`
  /// after its closing quote was deleted) by returning the **whole** source as
  /// plain text, so every `illegal` rule is dropped. A mode that must not
  /// outlive its line - a one-line string, a Python `def` / `class` header -
  /// ends at the line end instead. Block comments, triple-quoted and raw
  /// multi-line strings are left alone: unclosed, they really do run on.
  static void _keepErrorsOnTheirLine(Mode grammar) {
    final seen = <Mode>{};
    void visit(Mode? mode, String? inherited) {
      if (mode == null) return;
      if (mode.ref != null) return visit(grammar.refs![mode.ref!], inherited);
      if (!seen.add(mode)) return;
      final className = mode.className ?? inherited;
      final isString = className == 'string' || className == 'meta-string';
      final end = mode.end;
      if ((isString && (end == "'" || end == '"')) ||
          (end == ':' && (mode.illegal?.contains(r'\n') ?? false))) {
        mode.end = '$end|\$';
      }
      mode.illegal = null;
      mode.illegalRe = null;
      mode.cached_variants = null;
      mode.compiled = false;
      for (final child in mode.contains ?? const <Mode?>[]) {
        visit(child, null);
      }
      for (final variant in mode.variants ?? const <Mode?>[]) {
        visit(variant, className);
      }
      visit(mode.starts, null);
    }

    visit(grammar, null);
    for (final shared in grammar.refs?.values ?? const <Mode>[]) {
      visit(shared, null);
    }
  }

  /// Gives the delimiters of a string interpolation (`$`, `${` `}` in Dart,
  /// `{` `}` in a Python f-string) their own `interpolationMark` class, so
  /// they stand apart from the name or expression between them.
  ///
  /// `returnBegin` hands the opening lexeme to the child rules; the closing
  /// one is a child with `endsParent`, which wins over `end` (Rule 13). Every
  /// parent gets its own rule objects: a compiled mode records its parent.
  static void _patchInterpolationModes() {
    Mode mark(String begin, {bool endsParent = false}) => Mode(
      className: 'interpolationMark',
      begin: begin,
      endsParent: endsParent,
      relevance: 0,
    );

    void delimit(Mode mode, String open, String close) {
      mode
        ..variants = null
        ..begin = open
        ..end = close
        ..returnBegin = true
        ..contains = <Mode?>[
          mark(open),
          mark(close, endsParent: true),
          ...?mode.contains,
        ];
    }

    // Dart `$name`: the name ends the mode and keeps its `subst` color.
    const name = '[A-Za-z0-9_]+';
    dart.refs!['~contains~0~variants~4~contains~1']!
      ..variants = null
      ..begin = r'\$' + name
      ..returnBegin = true
      ..contains = <Mode?>[
        mark(r'\$'),
        Mode(begin: name, endsParent: true, relevance: 0),
      ];
    delimit(dart.refs!['~contains~0~variants~4~contains~2']!, r'\$\{', r'\}');
    delimit(python.refs!['~contains~3~variants~2~contains~3']!, r'\{', r'\}');
  }

  /// Gives backslash escapes inside strings their own `escape` class.
  ///
  /// The stock grammars already match them (so `\"` does not close a string)
  /// but leave the rule unnamed, so it rendered in the string color. Raw
  /// strings (`r'...'`) have no escapes and keep the string color.
  static void _patchEscapeModes() {
    const stockEscape = r'\\[\s\S]';
    final escape = Mode(
      className: 'escape',
      begin:
          r'\\(?:x[0-9A-Fa-f]{1,2}|u\{[0-9A-Fa-f]{1,6}\}|u[0-9A-Fa-f]{4}|'
          r'U[0-9A-Fa-f]{8}|N\{[A-Za-z0-9 \-]+\}|[0-7]{1,3}|[\s\S])',
      relevance: 0,
    );

    List<Mode?>? named(List<Mode?>? rules) => rules == null
        ? null
        : [
            for (final m in rules)
              m != null && m.className == null && m.begin == stockEscape
                  ? escape
                  : m,
          ];

    // Variants are copied: some are objects shared with other grammars
    // (`QUOTE_STRING_MODE`).
    void nameEscapes(Mode string) {
      string.contains = named(string.contains);
      string.variants = [
        for (final v in string.variants!)
          v == null || v.contains == null
              ? v
              : (Mode.inherit(v)..contains = named(v.contains)),
      ];
    }

    nameEscapes(dart.refs!['~contains~0']!);

    // Python's raw prefixes share their rules with the cooked ones, so raw
    // variants keeping the unnamed escape are put ahead of the stock list.
    final pyString = python.refs!['~contains~3']!;
    final stock = Mode(begin: stockEscape, relevance: 0);
    final prompt = Mode(ref: '~contains~0');
    final braces = [
      Mode(ref: '~contains~3~variants~2~contains~2'),
      Mode(ref: '~contains~3~variants~2~contains~3'),
    ];
    final rawVariants = <Mode>[
      for (final (prefix, rules) in [
        (r'(?:[uUbB]?[rR]|[rR][bB])', <Mode>[]),
        (r'(?:[fF][rR]|[rR][fF])', braces),
      ])
        for (final quote in const ["'''", '"""', "'", '"'])
          Mode(
            begin: '$prefix$quote',
            end: quote,
            contains: [stock, if (quote.length == 3) prompt, ...rules],
          ),
    ];
    nameEscapes(pyString);
    pyString.variants = [...rawVariants, ...pyString.variants!];

    nameEscapes(cpp.refs!['~contains~0~contains~4']!);
    final cppString = cpp.refs!['~contains~0~contains~4~variants~0']!;
    cppString.contains = named(cppString.contains);

    // `'\n'`: the stock rule takes the whole literal as one lexeme. Here the
    // opening quote is consumed first, then `starts` lexes the escape and the
    // closing quote, which ends the literal too.
    final charBody = Mode(end: "'", endsParent: true, contains: [escape]);
    cpp.refs!['~contains~0~contains~4']!.variants!.insert(
      0,
      Mode(
        begin:
            r"(?:u8?|U|L)?'\\(?:x[0-9A-Fa-f]{1,2}|u[0-9A-Fa-f]{4}|"
            r"U[0-9A-Fa-f]{8}|[0-7]{1,3}|\S)'",
        returnBegin: true,
        end: "'",
        contains: [
          Mode(begin: r"(?:u8?|U|L)?'", starts: charBody, relevance: 0),
        ],
      ),
    );
  }

  static Mode getModeForLanguage(String highlightLanguage) {
    patchSymbolModes();
    switch (highlightLanguage) {
      case 'c':
      case 'cpp':
        return cpp;
      case 'python':
        return python;
      case 'dart':
        return dart;
      case 'armasm':
        return arm64Asm;
      default:
        return dart;
    }
  }

  static CodeController createController({
    required String text,
    String? filePath,
    String preferredLanguage = 'Auto',
  }) {
    // One resolver shared with the runner and the logo (see
    // `LanguageConfig.resolveTab`): the colors can never disagree with them.
    // [preferredLanguage] is the tab's own dropdown value, so an explicit
    // choice re-colors the buffer instead of being overridden by the extension.
    final config = LanguageConfig.resolve(
      filePath,
      text,
      preferredLanguage: preferredLanguage,
    ).language;
    final mode = getModeForLanguage(config.highlightLanguage);
    return BracketCodeController(text: text, language: mode);
  }
}

// Retain DartHighlighter for backwards compatibility
class DartHighlighter {
  static Map<String, TextStyle> get themeStyles =>
      MultiLanguageHighlighter.getThemeStyles();

  static CodeController createController({required String text}) {
    return MultiLanguageHighlighter.createController(text: text);
  }
}

/// One slot of a syntax palette.
///
/// This is a color concept, not a language concept: every token class the five
/// grammars emit resolves to one of these through
/// `MultiLanguageHighlighter._categoryByClass`, so a scheme only ever lists
/// colors once, and no language needs its own palette.
/// Shared named colors for schemes that split the classic palette further.
/// They are declared in one place so changing the Colorful accent colors is a
/// single edit.
const Color colorfulOperatorColor = Color(0xFFF78C00); // #f78c00
const Color colorfulCurlyBraceColor = Color(
  0xFF1e64d8,
); // #1e64d8 (bold braces)
const Color colorfulStringColor = Color(
  0xFF409175,
); // #409175 (green strings, Colorful only)

/// Square brackets share the curly braces' blue.
const Color colorfulSquareBracketColor = colorfulCurlyBraceColor;

/// Colorful comments: neutral grey, italic (the same grey as Standard).
const Color colorfulCommentColor = Color(0xFF8F8F8F); // #8f8f8f (italic)

enum _SyntaxCategory {
  keyword,
  literal,
  string,
  number,
  type,
  builtIn,
  className,
  function,
  functionTitle,
  params,
  operator,
  punctuation,
  curlyBrace,
  squareBracket,
  comment,

  /// `///` and `/** */` documentation comments (Dart, C, C++).
  docComment,

  /// `@override` (Dart) and `@decorator` (Python).
  annotation,

  /// `#include` / `#define` (C, C++) and assembler directives (`.globl`).
  preprocessor,
  variable,

  /// `$name` and `${expr}` (Dart) / `{expr}` (Python f-strings) in strings.
  interpolation,

  /// Backslash escapes inside strings (`\n`).
  escape,

  /// `main` where a Dart / C / C++ program starts.
  entryPoint,
}
