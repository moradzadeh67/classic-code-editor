import 'package:classic_code_editor/utils/watch_expression.dart';
import 'package:flutter_test/flutter_test.dart';

/// Expects [cases] to map each expression to null when allowed or to a
/// lower-case fragment of the refusal reason when refused.
void expectCases(WatchLanguage language, Map<String, String?> cases) {
  for (final entry in cases.entries) {
    final result = watchRefusal(entry.key, language);
    if (entry.value == null) {
      expect(result, isNull, reason: '$language should allow <${entry.key}>');
    } else {
      expect(
        result,
        isNotNull,
        reason: '$language should refuse <${entry.key}>',
      );
      expect(
        result!.toLowerCase(),
        contains(entry.value),
        reason: 'reason for <${entry.key}>',
      );
    }
  }
}

void main() {
  group('C/C++ watch refusal', () {
    test('allows safe expressions and comparisons', () {
      expectCases(WatchLanguage.c, <String, String?>{
        'x': null,
        'str[i]': null,
        'p.t': null,
        'reg & (1 << 2)': null,
        'f(1, 2)': null,
        'a == b': null,
        'a != b': null,
        'a <= b': null,
        'a >= b': null,
        'a <=> b': null,
        '"a = b"': null,
        '"a \\" = b"': null,
        "'='": null,
        "1'000": null,
        "1'000'000 + x": null,
      });
    });

    test('refuses assignments, increment, comments and bad strings', () {
      expectCases(WatchLanguage.c, <String, String?>{
        'i = 9': 'assignment',
        'i += 1': 'assignment',
        'i -= 1': 'assignment',
        'i *= 2': 'assignment',
        'i /= 2': 'assignment',
        'i %= 2': 'assignment',
        'i &= 1': 'assignment',
        'i |= 1': 'assignment',
        'i ^= 1': 'assignment',
        'i <<= 1': 'assignment',
        'i >>= 1': 'assignment',
        "1'000 + x = 5": 'assignment',
        '++i': 'increment',
        'i++': 'increment',
        '--i': 'increment',
        'i--': 'increment',
        'y // comment': 'comment',
        '/* comment */ y': 'comment',
        "y // ' hidden assignment = 1": 'comment',
        '"abc': 'unterminated',
        "'abc": 'unterminated',
        '"abc\\"': 'unterminated',
        'R"(x = 1)"': 'raw',
      });
    });
  });

  group('Python watch refusal', () {
    test('allows safe expressions, raw/f-strings and floor division', () {
      expectCases(WatchLanguage.python, <String, String?>{
        'x + y': null,
        'a // b': null,
        '--x': null,
        '++x': null,
        'a == b': null,
        'a != b': null,
        'a <= b': null,
        'a >= b': null,
        '"a = b"': null,
        '"a \\" = b"': null,
        "r'x = 1'": null,
        "f'{x}'": null,
        "f'{x == 5}'": null,
        "f'{x + y}'": null,
        "f'{x:.2f}'": null,
        "f'{{x = 1}}'": null,
        "rf'{x}'": null,
        "f\"{'x = 1'}\"": null,
        "'''a = b'''": null,
      });
    });

    test('refuses assignments, comments, f-string code and bad strings', () {
      expectCases(WatchLanguage.python, <String, String?>{
        'x = 1': 'assignment',
        'x += 1': 'assignment',
        'x -= 1': 'assignment',
        'x *= 2': 'assignment',
        'x /= 2': 'assignment',
        'x %= 2': 'assignment',
        'x &= 1': 'assignment',
        'x |= 1': 'assignment',
        'x ^= 1': 'assignment',
        'x <<= 1': 'assignment',
        'x >>= 1': 'assignment',
        'x **= 2': 'assignment',
        'x //= 2': 'assignment',
        'x @= y': 'assignment',
        'x := 1': 'assignment',
        'x # comment': 'comment',
        '# x': 'comment',
        "'abc": 'unterminated',
        '"abc': 'unterminated',
        "r'abc": 'unterminated',
        "f'{count = 5}'": 'assignment',
        "f'{count += 1}'": 'assignment',
        "f'{ count := 5 }'": 'assignment',
        "f'{{{x = 5}}}'": 'assignment',
      });
    });
  });

  group('Dart watch refusal', () {
    test('allows safe expressions, interpolation and raw strings', () {
      expectCases(WatchLanguage.dart, <String, String?>{
        'x': null,
        'str[i]': null,
        'a == b': null,
        'a != b': null,
        'a <= b': null,
        'a >= b': null,
        "'a = b'": null,
        '"a = b"': null,
        r"""'${count}'""": null,
        r"""'${count == 5}'""": null,
        r"""'$count'""": null,
        r"""'${'x = 1'}'""": null,
        r"""r'${count = 5}'""": null,
        r"""'\${count = 5}'""": null,
      });
    });

    test('refuses assignments, interpolation code, comments and strings', () {
      expectCases(WatchLanguage.dart, <String, String?>{
        'x = 1': 'assignment',
        'x += 1': 'assignment',
        'x -= 1': 'assignment',
        'x *= 2': 'assignment',
        'x /= 2': 'assignment',
        'x %= 2': 'assignment',
        'x &= 1': 'assignment',
        'x |= 1': 'assignment',
        'x ^= 1': 'assignment',
        'x <<= 1': 'assignment',
        'x >>= 1': 'assignment',
        'x ~/= 2': 'assignment',
        'x ??= 2': 'assignment',
        'x >>>= 2': 'assignment',
        '++x': 'increment',
        'x++': 'increment',
        '--x': 'increment',
        'x--': 'increment',
        r"""'${count = 5}'""": 'assignment',
        r"""'${count += 1}'""": 'assignment',
        r"""'${'${count = 5}'}'""": 'assignment',
        r"""'${foo(count = 5)}'""": 'assignment',
        'y // comment': 'comment',
        '/* comment */ y': 'comment',
        '"abc': 'unterminated',
        "'abc": 'unterminated',
        r"""'${count""": 'unterminated',
      });
    });
  });

  test('a u8 char literal is not a digit separator', () {
    const hidden = r"""u8'a' + (x = 1) + "'" + '"'""";
    expect(watchRefusal(hidden, WatchLanguage.c), isNotNull);
    expect(watchRefusal("1'000'000 + 0xFF'FF", WatchLanguage.c), isNull);
  });

  test('a Dart arrow is not an assignment', () {
    const language = WatchLanguage.dart;
    expect(watchRefusal('xs.map((e) => e * 2)', language), isNull);
    expect(watchRefusal('xs.map((e) => n = e)', language), isNotNull);
  });
}
