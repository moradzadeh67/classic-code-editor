import 'package:flutter/foundation.dart';

import '../models/debugger_models.dart';
import 'base_debugger.dart';

/// Holds the Bytes view state (expression, page offset and word size), in
/// memory only.
///
/// The expression and offset are pushed to the attached [BaseDebugger] through
/// [BaseDebugger.setBytesRequest] immediately on [attach] and after every
/// [show], [nextPage] or [previousPage]. [setWordSize] is view-only and does
/// not touch the debugger.
class BytesService extends ChangeNotifier {
  String _expression = '';
  int _offset = 0;
  int _wordSize = 1;
  BaseDebugger? _debugger;

  /// The expression the Bytes view reads, trimmed; empty when none is set.
  String get expression => _expression;

  /// The byte offset from [expression] for the current page.
  int get offset => _offset;

  /// Bytes per displayed group: 1, 2 or 4.
  int get wordSize => _wordSize;

  /// Shows [expression] (trimmed) from its first byte, offset 0.
  void show(String expression) {
    _expression = expression.trim();
    _offset = 0;
    _sync();
    notifyListeners();
  }

  /// Moves the page forward by [kMemoryPageSize] bytes.
  ///
  /// Ignored when no expression is set.
  void nextPage() {
    if (_expression.isEmpty) return;
    _offset += kMemoryPageSize;
    _sync();
    notifyListeners();
  }

  /// Moves the page back by [kMemoryPageSize] bytes. Negative offsets are
  /// allowed.
  ///
  /// Ignored when no expression is set.
  void previousPage() {
    if (_expression.isEmpty) return;
    _offset -= kMemoryPageSize;
    _sync();
    notifyListeners();
  }

  /// Sets the word size to 1, 2 or 4; other values are ignored.
  ///
  /// Does not change the attached debugger.
  void setWordSize(int size) {
    if (size != 1 && size != 2 && size != 4) return;
    _wordSize = size;
    notifyListeners();
  }

  /// Attaches [debugger] and gives it the current request at once.
  ///
  /// Passing null detaches the current debugger without changing the state.
  void attach(BaseDebugger? debugger) {
    _debugger = debugger;
    _sync();
  }

  void _sync() {
    _debugger?.setBytesRequest(_expression, _offset);
  }
}
