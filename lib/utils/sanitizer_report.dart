/// A parsed AddressSanitizer or UndefinedBehaviorSanitizer problem.
class SanitizerSummary {
  /// Creates a summary for [kind], optionally with the source [line].
  const SanitizerSummary({required this.kind, this.line});

  /// The sanitizer's short problem name, such as `heap-buffer-overflow`.
  final String kind;

  /// The first known source line, or null when the report has none.
  final int? line;

  /// The summary as console text: `kind, line N`, or just the kind.
  String get text => line == null ? kind : '$kind, line $line';
}

final RegExp _asanHeader = RegExp(
  r'^\s*==\d+==ERROR: AddressSanitizer:\s*(.+?)\s*$',
);
final RegExp _asanFrame = RegExp(
  r'^\s*#\d+\s+0x[0-9A-Fa-f]+\s+in\s+\S+\s+(.+)$',
);
final RegExp _sourceLocation = RegExp(r'^(.+?):(\d+)(?::(\d+))?$');
final RegExp _ubsanLine = RegExp(
  r'^(.+?):(\d+)(?::(\d+))?:\s*runtime error:\s*(.*)$',
);
final RegExp _asanKindToken = RegExp(r'^([^\s:]+)');
final RegExp _doubleFree = RegExp(r'^attempting\s+double-free\b');

/// Finds the problem to summarize in [output] that belongs to
/// [sourceFileName].
///
/// An AddressSanitizer report wins over an earlier UndefinedBehaviorSanitizer
/// line: it stops the program and names the memory error, while UBSan describes
/// the same access with raw addresses. A `SEGV` is the exception, because the
/// UBSan line before it says why (a null pointer, for example).
///
/// [sourceFileName] is a base name such as `main.c`. Stack frames and UBSan
/// locations in other files are ignored, and null is returned when there is no
/// matching report.
SanitizerSummary? parseSanitizerReport(
  String output, {
  required String sourceFileName,
}) {
  final lines = output.split('\n');
  SanitizerSummary? firstUbsan;
  for (var i = 0; i < lines.length; i++) {
    final asan = _asanHeader.firstMatch(lines[i]);
    if (asan != null) {
      final kind = _asanKind(asan.group(1)!);
      if (kind == 'SEGV' && firstUbsan != null) return firstUbsan;
      return SanitizerSummary(
        kind: kind,
        line: _asanLine(lines, i + 1, sourceFileName),
      );
    }

    if (firstUbsan != null) continue;
    final ubsan = _ubsanLine.firstMatch(lines[i].trim());
    if (ubsan != null && _isSourceFile(ubsan.group(1)!, sourceFileName)) {
      final message = ubsan.group(4)!.trim();
      final colon = message.indexOf(':');
      final kind = (colon == -1 ? message : message.substring(0, colon)).trim();
      firstUbsan = SanitizerSummary(
        kind: kind,
        line: int.parse(ubsan.group(2)!),
      );
    }
  }
  return firstUbsan;
}

String _asanKind(String description) {
  final text = description.trim();
  if (_doubleFree.hasMatch(text)) return 'double-free';
  return _asanKindToken.firstMatch(text)?.group(1) ?? text;
}

int? _asanLine(List<String> lines, int start, String sourceFileName) {
  for (var i = start; i < lines.length; i++) {
    final raw = lines[i];
    if (_asanHeader.hasMatch(raw) || _ubsanLine.hasMatch(raw.trim())) break;

    final frame = _asanFrame.firstMatch(raw);
    if (frame == null) continue;
    final location = _sourceLocation.firstMatch(frame.group(1)!.trim());
    if (location == null) continue;
    if (_isSourceFile(location.group(1)!, sourceFileName)) {
      return int.parse(location.group(2)!);
    }
  }
  return null;
}

bool _isSourceFile(String path, String sourceFileName) {
  final normalized = path.replaceAll('\\', '/');
  final slash = normalized.lastIndexOf('/');
  final base = slash == -1 ? normalized : normalized.substring(slash + 1);
  return base == sourceFileName;
}
