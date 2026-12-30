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
