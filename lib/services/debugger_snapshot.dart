import 'dart:convert';

import 'package:flutter/foundation.dart' hide StackFrame;

import '../models/debugger_models.dart';

/// A language-agnostic "the program just stopped here" snapshot.
///
/// Both the Python tracer driver and the LLDB helper script emit the exact same
/// JSON shape:
///
///     { "file": ..., "line": ..., "reason": ...,
///       "vars":  [{ "name": ..., "value": ..., "type": ...,
///                   "raw": "165", "size": 4, "signed": true }, ...],
///       "stack": [{ "name": ..., "file": ..., "line": ... }, ...] }
///
/// `raw`, `size` and `signed` are optional so old payloads still parse.
///
/// Sharing a single decoder keeps the two protocols honest and makes the
/// parsing path unit-testable without spawning any runtime.
class DebugSnapshot {
  const DebugSnapshot({
    required this.filePath,
    required this.line,
    required this.reason,
    required this.variables,
    required this.stack,
    this.returned,
    this.watches,
    this.bytes,
  });

  /// The function that returned just before this stop, if the runtime told us
  /// (`"returned": {"function": ..., "value": ...}`).
  final ReturnValue? returned;

  /// Evaluated watch expressions, or null when the payload has no `watches`
  /// key (which stays different from a present but empty list).
  final List<WatchResult>? watches;

  /// The Bytes view memory read at this stop, or null when the payload has no
  /// `bytes` key (no Bytes expression was set).
  final MemoryBytes? bytes;

  final String filePath;
  final int line;
  final String reason;
  final List<Variable> variables;
  final List<StackFrame> stack;

  /// Matches a decimal integer: optional minus, digits, nothing else.
  static final RegExp _decimalInteger = RegExp(r'^-?\d+$');

  /// Parses the `bytes` object of a decoded payload (`{"bytes": {...}}`).
  ///
  /// Returns null when [decoded] is not a map or has no `bytes` object. The
  /// object is `{"expr", "offset", "address", "data", "error"}`: `address` is a
  /// decimal string, `data` is lower-case hex. Malformed hex is reported as an
  /// error rather than shown as bytes.
  static MemoryBytes? parseBytes(Object? decoded) {
    if (decoded is! Map) return null;
    final entry = decoded['bytes'];
    if (entry is! Map) return null;
    final expression = entry['expr'];
    if (expression is! String) return null;
    final offset = entry['offset'];
    final address = entry['address'];
    final data = entry['data'];
    final error = entry['error'];
    final bytes = data is String ? _hexBytes(data) : const <int>[];
    final parsedAddress = address is String ? int.tryParse(address) : null;
    return MemoryBytes(
      expression: expression,
      offset: offset is int ? offset : 0,
      address: parsedAddress != null && parsedAddress > 0
          ? parsedAddress
          : null,
      bytes: bytes ?? const <int>[],
      error: error is String
          ? error
          : (bytes == null ? 'malformed memory data' : null),
    );
  }

  /// Decodes lower- or upper-case hex pairs; null when [text] is not valid hex.
  static List<int>? _hexBytes(String text) {
    if (text.length.isOdd) return null;
    final out = <int>[];
    for (var i = 0; i < text.length; i += 2) {
      final value = int.tryParse(text.substring(i, i + 2), radix: 16);
      if (value == null) return null;
      out.add(value);
    }
    return out;
  }

  /// Parses the optional `watches` array from a decoded payload.
  ///
  /// Returns null when [decoded] is not a map or has no `watches` key. An entry
  /// without a string `expr` is skipped, and a malformed optional field drops
  /// only that field.
  static List<WatchResult>? parseWatches(Object? decoded) {
    if (decoded is! Map || !decoded.containsKey('watches')) return null;
    final rawWatches = decoded['watches'];
    final watches = <WatchResult>[];
    if (rawWatches is List) {
      for (final entry in rawWatches) {
        if (entry is! Map) continue;
        final expression = entry['expr'];
        if (expression is! String) continue;
        final value = entry['value'];
        final type = entry['type'];
        final raw = entry['raw'];
        final size = entry['size'];
        final signed = entry['signed'];
        final error = entry['error'];
        watches.add(
          WatchResult(
            expression: expression,
            value: value is String ? value : '',
            type: type is String ? type : '',
            raw: raw is String && _decimalInteger.hasMatch(raw) ? raw : null,
            size: size is int && size > 0 ? size : null,
            signed: signed is bool ? signed : null,
            error: error is String ? error : null,
          ),
        );
      }
    }
    return watches;
  }

  /// Decodes a snapshot payload; returns `null` when it is missing or malformed
  /// so callers can report it gracefully instead of throwing in a callback.
  static DebugSnapshot? tryParse(String payload) {
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map) return null;

      final file = decoded['file'] as String? ?? '';
      final line = (decoded['line'] as num?)?.toInt() ?? 0;
      final reason = decoded['reason'] as String? ?? 'stopped';

      final variables = <Variable>[];
      final rawVariables = decoded['vars'];
      if (rawVariables is List) {
        for (final entry in rawVariables) {
          if (entry is Map) {
            final raw = entry['raw'];
            final size = entry['size'];
            final signed = entry['signed'];
            variables.add(
              Variable(
                name: entry['name'] as String? ?? '?',
                value: entry['value'] as String? ?? '',
                type: entry['type'] as String? ?? '',
                // A wrong type in one of the optional fields drops only that
                // field, never the variable or the whole snapshot.
                raw: raw is String && _decimalInteger.hasMatch(raw)
                    ? raw
                    : null,
                size: size is int && size > 0 ? size : null,
                signed: signed is bool ? signed : null,
              ),
            );
          }
        }
      }

      final stack = <StackFrame>[];
      final rawStack = decoded['stack'];
      if (rawStack is List) {
        for (final entry in rawStack) {
          if (entry is Map) {
            stack.add(
              StackFrame(
                name: entry['name'] as String? ?? '<unknown>',
                // `path` (full path, C/C++) wins over the bare `file` name.
                filePath:
                    entry['path'] as String? ??
                    entry['file'] as String? ??
                    file,
                line: (entry['line'] as num?)?.toInt() ?? 0,
                column: 0,
              ),
            );
          }
        }
      }

      ReturnValue? returned;
      final rawReturned = decoded['returned'];
      if (rawReturned is Map &&
          rawReturned['function'] is String &&
          rawReturned['value'] is String) {
        returned = ReturnValue(
          function: rawReturned['function'] as String,
          value: rawReturned['value'] as String,
        );
      }

      return DebugSnapshot(
        filePath: file,
        line: line,
        reason: reason,
        variables: variables,
        stack: stack,
        returned: returned,
        watches: parseWatches(decoded),
        bytes: parseBytes(decoded),
      );
    } catch (e) {
      debugPrint('[DebugSnapshot] Malformed payload: $e');
      return null;
    }
  }
}
