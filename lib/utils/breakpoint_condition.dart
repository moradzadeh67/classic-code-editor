/// Pure helpers that sanitize a breakpoint condition before it is sent to a
/// debugger.
library;

import 'dart:convert';

import 'watch_expression.dart';

/// Returns null when [condition] may be sent to a debugger for [language], or
/// a short English reason why it must be refused.
///
/// The condition is trimmed first. It is refused when it is empty, longer than
/// 200 characters, contains any newline or other control character, or
/// contains a backtick (which lldb would execute). Any remaining expression
/// must also pass [watchRefusal].
String? conditionRefusal(String condition, WatchLanguage language) {
  final trimmed = condition.trim();
  if (trimmed.isEmpty) {
    return 'Breakpoint condition is empty.';
  }
  if (trimmed.length > 200) {
    return 'Breakpoint condition is longer than 200 characters.';
  }
  for (final code in trimmed.codeUnits) {
    if (code < 0x20 ||
        code == 0x7F ||
        code == 0x85 ||
        code == 0x2028 ||
        code == 0x2029) {
      return 'Breakpoint condition cannot contain line breaks or control characters.';
    }
  }
  if (trimmed.contains('`')) {
    return 'Breakpoint condition cannot contain a backtick.';
  }
  return watchRefusal(trimmed, language);
}

/// Wraps [condition] in double quotes for an lldb command line, escaping
/// backslashes and then double quotes with a backslash.
String quoteLldbCondition(String condition) {
  final escaped = condition
      .replaceAll(r'\', r'\\')
      .replaceAll('"', r'\"');
  return '"$escaped"';
}

/// Returns [condition] as lowercase hexadecimal of its UTF-8 bytes.
String encodePythonCondition(String condition) {
  final buffer = StringBuffer();
  for (final byte in utf8.encode(condition)) {
    buffer.write(byte.toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}
