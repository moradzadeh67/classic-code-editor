/// Represents a breakpoint in the debugger.
class Breakpoint {
  final String filePath;
  final int line;
  final bool verified;

  Breakpoint({
    required this.filePath,
    required this.line,
    this.verified = false,
  });

  @override
  String toString() => 'Breakpoint($filePath:$line, verified: $verified)';
}

/// Represents a variable in the debugger's scope.
class Variable {
  final String name;
  final String value;
  final String type;
  final List<Variable> children;

  /// The exact integer value as a decimal string, when the engine provided one.
  final String? raw;

  /// Byte size of the integer type, when the engine knows it.
  final int? size;

  /// Whether [raw] is a signed two's complement integer, when known.
  final bool? signed;

  Variable({
    required this.name,
    required this.value,
    required this.type,
    this.children = const [],
    this.raw,
    this.size,
    this.signed,
  });

  @override
  String toString() {
    final prefix = '  $type [$name]';
    if (children.isEmpty) {
      return '$prefix = "$value"';
    }
    return '$prefix {\n'
        '  ${children.map((c) => c.toString()).join('\n')}\n'
        '}';
  }
}

/// The result of one watch expression at a debugger stop.
///
/// [value] and [type] stay empty until the engine answers; [error] carries
/// either the refusal reason or the engine's evaluation error.
class WatchResult {
  /// The expression exactly as the user entered it.
  final String expression;

  /// Display text of the evaluated value.
  final String value;

  /// Type reported by the engine, when it knows one.
  final String type;

  /// The exact integer value as a decimal string, when the engine provided one.
  final String? raw;

  /// Byte size of the integer type, when the engine knows it.
  final int? size;

  /// Whether [raw] is a signed two's complement integer, when known.
  final bool? signed;

  /// Why the expression was refused or failed to evaluate, or null.
  final String? error;

  const WatchResult({
    required this.expression,
    this.value = '',
    this.type = '',
    this.raw,
    this.size,
    this.signed,
    this.error,
  });

  @override
  String toString() {
    final suffix = error != null ? ' error=$error' : ' = "$value"';
    return 'WatchResult($expression$suffix)';
  }
}

/// How many bytes the Bytes view shows per page.
const int kMemoryPageSize = 64;

/// A block of raw memory read at a debugger stop for the Bytes view.
///
/// [address] is the address of the first byte in [bytes], with [offset]
/// already applied. [bytes] may be shorter than [kMemoryPageSize] when the
/// engine could read only part of the range. [error] carries the refusal
/// reason or the engine's read error; then [bytes] stays empty.
class MemoryBytes {
  /// The expression exactly as the user entered it (trimmed).
  final String expression;

  /// The byte offset the user asked for, relative to [expression].
  final int offset;

  /// The address of the first byte in [bytes], or null when unknown.
  final int? address;

  /// The bytes read, in address order.
  final List<int> bytes;

  /// Why the read was refused or failed, or null.
  final String? error;

  const MemoryBytes({
    required this.expression,
    this.offset = 0,
    this.address,
    this.bytes = const <int>[],
    this.error,
  });

  @override
  String toString() =>
      'MemoryBytes($expression+$offset, ${bytes.length} bytes'
      '${error != null ? ', error=$error' : ''})';
}

/// What a function returned, shown by the Live Values panel as
/// `add() → 21`.
class ReturnValue {
  final String function;
  final String value;

  const ReturnValue({required this.function, required this.value});

  @override
  String toString() => '$function() → $value';
}

/// Represents a stack frame in the call stack.
class StackFrame {
  final String name;
  final String filePath;
  final int line;
  final int column;

  StackFrame({
    required this.name,
    required this.filePath,
    required this.line,
    required this.column,
  });

  @override
  String toString() => 'StackFrame($name at $filePath:$line:$column)';
}

/// The current state of the debugger.
enum DebugState { inactive, running, paused, stopped }
