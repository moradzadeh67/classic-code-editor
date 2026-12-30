import 'package:material_ui/material_ui.dart';

import '../../models/debugger_models.dart';
import '../../services/base_debugger.dart';
import '../../services/editor_settings_service.dart';
import '../../services/theme_service.dart';
import '../retro/panel_text.dart';
import '../retro/retro_border.dart';
import 'live_values_controller.dart';

/// The small values pane next to the Console for `Run > Animate` and every
/// other debug session: one row per variable (`x  1  int`,
/// `p  {x = 1, y = 2}  Point`) and, on top, what the function that just
/// returned returned (`add() → 21`). A value that changed since the previous
/// stop is brighter and bold.
///
/// The captured values live in [LiveValuesController], so they survive the
/// switch between the docked pane and the floating window. When built alone
/// (without a controller) the panel keeps its own controller. It only reads
/// the debugger; nothing here talks to a process (Rule 2).
class LiveValuesPanel extends StatefulWidget {
  /// Creates the pane for [debugger]; [onClose] is called by the × button.
  const LiveValuesPanel({
    super.key,
    required this.debugger,
    this.controller,
    this.onClose,
    this.onDrag,
  });

  /// The debugger whose variables are shown.
  final BaseDebugger debugger;

  /// Shared state holding the captured values. When null the panel creates
  /// its own controller and attaches it to [debugger].
  final LiveValuesController? controller;

  /// Called when the user presses ×.
  final VoidCallback? onClose;

  /// Called when the title bar is dragged; only the floating window uses it.
  final ValueChanged<Offset>? onDrag;

  @override
  State<LiveValuesPanel> createState() => _LiveValuesPanelState();
}

class _LiveValuesPanelState extends State<LiveValuesPanel> {
  LiveValuesController? _ownController;

  LiveValuesController get _controller => widget.controller ?? _ownController!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _ownController = LiveValuesController()..attach(widget.debugger);
    }
  }

  @override
  void didUpdateWidget(covariant LiveValuesPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller == null) {
      _ownController ??= LiveValuesController();
      if (oldWidget.controller != null ||
          oldWidget.debugger != widget.debugger) {
        _ownController!.attach(widget.debugger);
      }
    } else if (_ownController != null) {
      _ownController!.attach(null);
      _ownController!.dispose();
      _ownController = null;
    }
  }

  @override
  void dispose() {
    _ownController?.attach(null);
    _ownController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Rule 8: theme- and font-size-dependent, so nothing here is const.
    return ListenableBuilder(
      listenable: Listenable.merge([
        _controller,
        ThemeService.instance,
        EditorSettingsService.instance,
      ]),
      builder: (context, _) {
        final ui = ThemeService.instance.uiColors;
        final variables = _controller.variables;
        final returned = _controller.returned;
        final waiting = variables.isEmpty && returned == null;
        final titleColor = ThemeService.instance.colors.dark
            ? ThemeService.instance.colors.selection
            : ThemeService.liveValuesTitle;

        TextStyle code({
          bool bold = false,
          Color color = ThemeService.liveValuesText,
        }) => PanelText.code.copyWith(
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          color: color,
        );

        String rowText(Variable v) => v.type.isEmpty
            ? '${v.name}  ${v.value}'
            : '${v.name}  ${v.value}  ${v.type}';

        return Container(
          decoration: RetroBorder.sunken(backgroundColor: ui['panel']),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: PanelText.titleBarHeight,
                padding: const EdgeInsets.only(left: 8),
                color: PanelText.titleBarFill,
                child: Row(
                  children: [
                    Expanded(
                      child: MouseRegion(
                        cursor: widget.onDrag == null
                            ? MouseCursor.defer
                            : SystemMouseCursors.move,
                        child: GestureDetector(
                          key: const ValueKey<String>('live-values-drag'),
                          behavior: HitTestBehavior.opaque,
                          onPanUpdate: widget.onDrag == null
                              ? null
                              : (details) => widget.onDrag!(details.delta),
                          child: SizedBox(
                            height: PanelText.titleBarHeight,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Live Values',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PanelText.title.copyWith(
                                  color: titleColor,
                                ),
                              ),
                            ),
                          ),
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
                          height: PanelText.titleBarHeight,
                          child: Center(
                            child: Text(
                              '×',
                              style: PanelText.title.copyWith(
                                color: titleColor,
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
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(
                              widget.debugger.state == DebugState.inactive
                                  ? 'No values yet.'
                                  : 'Waiting for the program...',
                              textAlign: TextAlign.center,
                              style: PanelText.body.copyWith(
                                color: ThemeService.liveValuesText,
                              ),
                            ),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          children: [
                            if (returned != null)
                              Container(
                                key: const ValueKey('live-return'),
                                constraints: const BoxConstraints(
                                  minHeight: PanelText.minRowHeight,
                                ),
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                child: Text(
                                  returned.toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: code(bold: true),
                                ),
                              ),
                            for (final v in variables)
                              Container(
                                key: ValueKey<String>('live-${v.name}'),
                                constraints: const BoxConstraints(
                                  minHeight: PanelText.minRowHeight,
                                ),
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                child: Tooltip(
                                  message: rowText(v),
                                  child: Text.rich(
                                    TextSpan(
                                      style: code(),
                                      children: [
                                        TextSpan(text: v.name, style: code()),
                                        TextSpan(text: '  ', style: code()),
                                        TextSpan(
                                          text: v.value,
                                          style: _controller.isChanged(v.name)
                                              ? code(
                                                  bold: true,
                                                  color: ThemeService
                                                      .liveValuesChangedText,
                                                )
                                              : code(),
                                        ),
                                        if (v.type.isNotEmpty) ...[
                                          TextSpan(text: '  ', style: code()),
                                          TextSpan(
                                            text: v.type,
                                            style: code(
                                              color: ThemeService
                                                  .liveValuesTypeText,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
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
