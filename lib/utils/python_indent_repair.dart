/// Best-effort repair of *slightly* wrong Python indentation, so a formatter
/// such as `black` can parse the file and tidy it up.
///
/// It only runs after the formatter rejected the file. The caller must hand the
/// result back to the formatter and keep it only if the formatter accepts it.
///
/// Rules (code lines only; continuation lines inside brackets or triple-quoted
/// strings, blank lines and comment-only lines are never touched):
/// * after a line ending in `:` the next line must be deeper (it becomes
///   4 columns deeper when it is not);
/// * otherwise an unexpected deeper line is pulled back to the current level;
/// * a dedent that matches no open level snaps to the nearest open level.
class PythonIndentRepair {
  const PythonIndentRepair._();

  /// Returns the repaired text, or null when nothing needed changing.
  static String? repair(String source) {
    final lines = source.split('\n');
    final out = <String>[];
    final levels = <int>[0];
    // Level -> first word of the last statement at that level, so `elif` /
    // `else` / `except` / `finally` can find the header they belong to.
    final headers = <int, String>{};
    String? triple; // Open triple-quote delimiter, if any.
    var depth = 0; // Open (, [ or { count.
    var prevOpensBlock = false;
    var changed = false;

    for (final raw in lines) {
      final inContinuation = triple != null || depth > 0;
      final scan = _scan(raw, triple, depth);
      triple = scan.triple;
      depth = scan.depth;

      final trimmed = raw.trim();
      if (inContinuation || trimmed.isEmpty || trimmed.startsWith('#')) {
        out.add(raw);
        continue;
      }

      final leading = raw.substring(0, raw.length - raw.trimLeft().length);
      final indent = leading.replaceAll('\t', '    ').length;
      var target = indent;
      final word = RegExp(r'^[A-Za-z_]+').firstMatch(trimmed)?.group(0) ?? '';
      final owners = _owners[word];
      final candidates = owners == null
          ? const <int>[]
          : levels.where((l) => owners.contains(headers[l])).toList();
      if (prevOpensBlock) {
        if (indent <= levels.last) target = levels.last + 4;
        levels.add(target);
      } else if (candidates.isNotEmpty) {
        // `elif` etc. line up with the header that owns them.
        target = candidates.reduce(
          (a, b) => (indent - a).abs() < (indent - b).abs() ? a : b,
        );
        _popTo(levels, target);
      } else if (indent > levels.last) {
        target = levels.last;
      } else if (!levels.contains(indent)) {
        target = levels.reduce(
          (a, b) => (indent - a).abs() <= (indent - b).abs() ? a : b,
        );
        _popTo(levels, target);
      } else {
        _popTo(levels, indent);
      }
      if (target != indent || leading.contains('\t')) {
        changed = changed || target != indent;
        out.add('${' ' * target}${raw.trimLeft()}');
      } else {
        out.add(raw);
      }
      headers.removeWhere((level, _) => level > target);
      headers[target] = word;
      prevOpensBlock = scan.endsWithColon;
    }
    return changed ? out.join('\n') : null;
  }

  /// Which statements may own a continuation keyword.
  static const Map<String, Set<String>> _owners = <String, Set<String>>{
    'elif': {'if', 'elif'},
    'else': {'if', 'elif', 'for', 'while', 'try', 'except'},
    'except': {'try', 'except'},
    'finally': {'try', 'except', 'else'},
  };

  static void _popTo(List<int> levels, int level) {
    while (levels.length > 1 && levels.last > level) {
      levels.removeLast();
    }
  }

  /// Walks one line: tracks triple-quoted strings and bracket depth, ignores
  /// everything inside strings and after a `#`, and reports whether the code
  /// part ends with a colon.
  static _Scan _scan(String line, String? triple, int depth) {
    var i = 0;
    var lastCode = '';
    while (i < line.length) {
      final c = line[i];
      if (triple != null) {
        if (line.startsWith(triple, i)) {
          i += 3;
          triple = null;
        } else {
          i += c == r'\' ? 2 : 1;
        }
        continue;
      }
      if (c == '#') break;
      if (c == '"' || c == "'") {
        final three = c * 3;
        if (line.startsWith(three, i)) {
          triple = three;
          i += 3;
          continue;
        }
        // Plain string: skip to its closing quote on the same line.
        i++;
        while (i < line.length && line[i] != c) {
          i += line[i] == r'\' ? 2 : 1;
        }
        i++;
        lastCode = 's';
        continue;
      }
      if ('([{'.contains(c)) depth++;
      if (')]}'.contains(c) && depth > 0) depth--;
      if (c.trim().isNotEmpty) lastCode = c;
      i++;
    }
    return _Scan(triple, depth, lastCode == ':' && depth == 0);
  }
}

class _Scan {
  const _Scan(this.triple, this.depth, this.endsWithColon);

  final String? triple;
  final int depth;
  final bool endsWithColon;
}
