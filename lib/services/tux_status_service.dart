import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/tux_state.dart';

/// Holds the Tux status monitor's current state and message.
///
/// The monitor widget only listens; whoever knows what happened (runner,
/// analyzer, idle timer) calls [setTuxState]. Nothing here touches the UI.
class TuxStatusService extends ChangeNotifier {
  /// Creates a service. Tests pass a seeded [random]; the app uses [instance].
  TuxStatusService({Random? random}) : _random = random ?? Random() {
    _message = _pickMessage(_state);
  }

  /// The single instance the app feeds and the monitor listens to.
  static final TuxStatusService instance = TuxStatusService();

  final Random _random;

  TuxState _state = TuxState.idle;

  /// The current state.
  TuxState get state => _state;

  /// `null` only while the constructor picks the first message.
  String? _message;

  /// The message shown next to Tux: one of [TuxState.messages], or the
  /// override last passed to [setTuxState] (the wake-up messages).
  String get message => _message!;

  bool _enabled = true;

  /// Whether the active tab is in a language the monitor covers. Python and
  /// ARM64 assembly are not covered: the strip is hidden and no sound plays.
  bool get enabled => _enabled;

  /// Set by the shell whenever the active tab (or its language) changes.
  set enabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    notifyListeners();
  }

  /// Whether the monitor covers a tab whose highlight language is
  /// [highlightLanguage] (`LanguageConfig.highlightLanguage`).
  static bool coversLanguage(String highlightLanguage) =>
      highlightLanguage != 'python' && highlightLanguage != 'armasm';

  int _shakeCount = 0;

  /// Grows by one every time the monitor should shake, i.e. whenever the
  /// state *switches* to one where [TuxState.shakes] is true.
  int get shakeCount => _shakeCount;

  /// Switches to [state] with a fresh random message, or with [message] when
  /// one is given.
  ///
  /// Setting the state it already has only refreshes the message when
  /// [refreshMessage] is true (or a [message] is given), so repeated reports
  /// (one per keystroke) do not make the text flicker.
  void setTuxState(
    TuxState state, {
    bool refreshMessage = false,
    String? message,
  }) {
    if (state == _state && !refreshMessage && message == null) return;
    final switched = state != _state;
    _state = state;
    _message = message ?? _pickMessage(state);
    if (switched && state.shakes) _shakeCount++;
    notifyListeners();
  }

  /// Same as [setTuxState], by name (`'syntax_error'`).
  ///
  /// Throws an [ArgumentError] for a name that is not a [TuxState.id].
  void setTuxStateByName(String stateName) {
    final state = TuxState.fromId(stateName);
    if (state == null) {
      throw ArgumentError.value(stateName, 'stateName', 'Unknown Tux state');
    }
    setTuxState(state);
  }

  /// Shows another random message for the current state (e.g. a normal idle
  /// message once a wake-up message has had its moment).
  void showNextMessage() => setTuxState(_state, refreshMessage: true);

  /// A random message of [state], never the one on screen when there is a
  /// choice.
  String _pickMessage(TuxState state) {
    final pool = state.messages;
    if (pool.length == 1) return pool.first;
    String picked;
    do {
      picked = pool[_random.nextInt(pool.length)];
    } while (picked == _message);
    return picked;
  }
}
