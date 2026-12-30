import 'package:flutter/foundation.dart';

import 'base_debugger.dart';

/// Holds the user's watch expressions for the debug session, in memory only.
///
/// The list is pushed to the attached [BaseDebugger] immediately on
/// [attach] and after every change, so the runtime always knows the current
/// expressions.
class WatchService extends ChangeNotifier {
  final List<String> _expressions = <String>[];
  BaseDebugger? _debugger;

  /// The current watch expressions, in entry order.
  List<String> get expressions => List.unmodifiable(_expressions);

  /// Adds [expression] after trimming; an empty expression is ignored.
  void add(String expression) {
    final trimmed = expression.trim();
    if (trimmed.isEmpty) return;
    _expressions.add(trimmed);
    _sync();
    notifyListeners();
  }

  /// Replaces the expression at [index] after trimming; an empty expression
  /// removes the entry instead. Out-of-range indexes are ignored.
  void replaceAt(int index, String expression) {
    if (index < 0 || index >= _expressions.length) return;
    final trimmed = expression.trim();
    if (trimmed.isEmpty) {
      _expressions.removeAt(index);
    } else {
      _expressions[index] = trimmed;
    }
    _sync();
    notifyListeners();
  }

  /// Removes the expression at [index]; an out-of-range index is ignored.
  void removeAt(int index) {
    if (index < 0 || index >= _expressions.length) return;
    _expressions.removeAt(index);
    _sync();
    notifyListeners();
  }

  /// Attaches [debugger] and gives it the current expressions at once.
  ///
  /// Passing null detaches the current debugger without changing the list.
  void attach(BaseDebugger? debugger) {
    _debugger = debugger;
    _sync();
  }

  void _sync() {
    _debugger?.setWatchExpressions(List<String>.of(_expressions));
  }
}
