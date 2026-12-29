/// Indentation for ARM64 assembly, which has no standard formatter.
library;

/// Spaces before an instruction or directive.
const int kAsmIndentWidth = 4;

final RegExp _label = RegExp(r'^(?:[A-Za-z_.$0-9][A-Za-z0-9_.$]*|"[^"]*"):');
final RegExp _preprocessor = RegExp(
  r'^#\s*(include|define|undef|if|ifdef|ifndef|elif|else|endif|error|pragma)\b',
);
final RegExp _string = RegExp(r'"(?:\\.|[^"\\])*"');

/// Puts labels and preprocessor lines in column 0 and everything else at
/// [kAsmIndentWidth]. A comment line keeps column 0 if it was there. Only the
/// leading whitespace changes; block comment bodies are left as typed.
String formatAsm(String source) {
  var inBlockComment = false;
  return source
      .split('\n')
      .map((line) {
        final text = line.trimLeft();
        final wasInComment = inBlockComment;
        inBlockComment = _endsInBlockComment(line, inBlockComment);
        if (wasInComment) return line;
        if (text.isEmpty) return line.endsWith('\r') ? '\r' : '';
        if (_label.hasMatch(text) || _preprocessor.hasMatch(text)) return text;
        final comment =
            text.startsWith('//') ||
            text.startsWith('/*') ||
            text.startsWith(';');
        if (comment && text.length == line.length) return line;
        return '${' ' * kAsmIndentWidth}$text';
      })
      .join('\n');
}

bool _endsInBlockComment(String line, bool inside) {
  final code = line.replaceAll(_string, '""');
  var i = 0;
  while (i < code.length) {
    if (inside) {
      final end = code.indexOf('*/', i);
      if (end < 0) return true;
      inside = false;
      i = end + 2;
    } else {
      final start = code.indexOf('/*', i);
      final lineComment = code.indexOf('//', i);
      if (start < 0 || (lineComment >= 0 && lineComment < start)) return false;
      inside = true;
      i = start + 2;
    }
  }
  return inside;
}
