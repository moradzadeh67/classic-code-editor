import 'package:material_ui/material_ui.dart';

import '../../models/debugger_models.dart';
import '../../services/base_debugger.dart';
import '../../services/theme_service.dart';
import '../retro/retro_border.dart';

/// The small values pane next to the Console for `Run > Animate`: one row per
/// variable (`x = 1`, `p = {x = 1, y = 2}`) and, on top, what the function that
/// just returned returned (`add() → 21`).
///
/// It keeps showing the values of the last stop after the session or the
/// animation ended (the debugger clears its own copy then), and only goes away
/// when the user presses its ×. It only reads the debugger; nothing here talks
/// to a process (Rule 2).
class LiveValuesPanel extends StatefulWidget {
  /// Creates the pane for [debugger]; [onClose] is called by the × button.
  const LiveValuesPanel({
    super.key,
    required this.debugger,
    this.onClose,
    this.clearGeneration = 0,
  });

  /// [LiveValuesController.clearGeneration]: a new value empties the pane.
  final int clearGeneration;

  /// The debugger whose variables are shown.
  final BaseDebugger debugger;

  /// Called when the user presses ×.
  final VoidCallback? onClose;

  @override
  State<LiveValuesPanel> createState() => _LiveValuesPanelState();
}

class _LiveValuesPanelState extends State<LiveValuesPanel> {
  List<Variable> _variables = const <Variable>[];
  ReturnValue? _returned;
  DebugState _previousState = DebugState.inactive;

  @override
  void initState() {
    super.initState();
    widget.debugger.addListener(_onDebuggerChanged);
    _capture();
  }

  @override
  void didUpdateWidget(covariant LiveValuesPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.debugger != widget.debugger) {
      oldWidget.debugger.removeListener(_onDebuggerChanged);
      widget.debugger.addListener(_onDebuggerChanged);
      _variables = const <Variable>[];
      _returned = null;
      _capture();
    } else if (oldWidget.clearGeneration != widget.clearGeneration) {
      _variables = const <Variable>[];
      _returned = null;
    }
  }

  @override
  void dispose() {
    widget.debugger.removeListener(_onDebuggerChanged);
    super.dispose();
  }

  /// Copies what the debugger shows at a stop. When the session ends the
  /// debugger empties its lists; this copy is what stays on screen.
  void _capture() {
    final debugger = widget.debugger;
    if (debugger.state == DebugState.running &&
        _previousState == DebugState.inactive) {
      // A new session: the old values no longer apply.
      _variables = const <Variable>[];
      _returned = null;
    }
    if (debugger.state == DebugState.paused) {
      _variables = List<Variable>.of(debugger.variables);
      _returned = debugger.lastReturn ?? _returned;
    }
    _previousState = debugger.state;
  }

  void _onDebuggerChanged() {
    if (!mounted) return;
    setState(_capture);
  }

  @override
  Widget build(BuildContext context) {
    // Rule 8: theme-dependent, so it rebuilds on theme changes and never const.
    return ListenableBuilder(
      listenable: ThemeService.instance,
      builder: (context, _) {
        final ui = ThemeService.instance.uiColors;
        final variables = _variables;
        final returned = _returned;
        final waiting = variables.isEmpty && returned == null;

        TextStyle code({bool bold = false}) => TextStyle(
          fontSize: 12,
          fontFamily: 'Menlo',
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          color: ThemeService.liveValuesText,
        );

        return Container(
          decoration: RetroBorder.panel(backgroundColor: ui['panel']),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 22,
                padding: const EdgeInsets.only(left: 8),
                color: ui['highlight'],
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Live Values',
                        // Not 12: in Arial Bold 12 the dot of the "i"
                        // fuses with its stem and reads as an "l".
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Arial',
                          color: ThemeService.instance.colors.dark
                              ? ThemeService.instance.colors.selection
                              : ThemeService.liveValuesTitle,
                        ),
                      ),
                    ),
                    GestureDetector(
                      key: const ValueKey('live-values-close'),
                      behavior: HitTestBehavior.opaque,
                      onTap: widget.onClose,
                      child: Tooltip(
                        message: 'Close',
                        child: SizedBox(
                          width: 24,
                          height: 22,
                          child: Center(
                            child: Text(
                              '×',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Arial',
                                color: ThemeService.instance.colors.dark
                                    ? ThemeService.instance.colors.selection
                                    : ThemeService.liveValuesTitle,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ColoredBox(
                  color: ThemeService.liveValuesBackground,
                  child: waiting
                      ? Center(
                          child: Text(
                            widget.debugger.state == DebugState.inactive
                                ? 'No values yet.'
                                : 'Waiting for the program...',
                            style: TextStyle(
                              fontSize: 11,
                              fontFamily: 'Arial',
                              color: ThemeService.liveValuesText.withValues(
                                alpha: 0.7,
                              ),
                            ),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          children: [
                            if (returned != null)
                              Padding(
                                key: const ValueKey('live-return'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                child: Text(
                                  returned.toString(),
                                  style: code(bold: true),
                                ),
                              ),
                            for (final v in variables)
                              Padding(
                                key: ValueKey<String>('live-${v.name}'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                child: Text(
                                  '${v.name} = ${v.value}',
                                  style: code(),
                                ),
                              ),
                          ],
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
