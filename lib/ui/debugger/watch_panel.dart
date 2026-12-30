import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/debugger_models.dart';
import '../../services/base_debugger.dart';
import '../../services/editor_settings_service.dart';
import '../../services/theme_service.dart';
import '../../services/watch_service.dart';
import '../../utils/number_format.dart';
import '../retro/panel_text.dart';
import '../retro/retro_border.dart';
import '../retro/retro_button.dart';
import 'live_values_panel.dart' show formatIntegerRaw;

/// The `debugLabel` of every Watch text field. The shell checks it so that
/// keys typed in a Watch field do not also run global shortcuts (Cmd+S,
/// Cmd+Z, F5 and the rest).
const String kWatchFieldLabel = 'watch-expression-field';

/// The Watch tab: the user's expressions with their value and type at the
/// current stop.
///
/// The expressions come from [WatchService] and the results from [debugger].
/// Values and types appear only while the debugger is paused, and only when
/// the debugger was given the same expressions. This panel never attaches the
/// service itself: the shell does, outside of build.
class WatchPanel extends StatefulWidget {
  /// Creates the Watch tab for [debugger], showing the expressions of [watch].
  const WatchPanel({super.key, required this.debugger, required this.watch});

  /// The debugger that evaluates the expressions.
  final BaseDebugger debugger;

  /// The user's expressions, in entry order.
  final WatchService watch;

  @override
  State<WatchPanel> createState() => _WatchPanelState();
}

class _WatchPanelState extends State<WatchPanel> {
  final TextEditingController _addController = TextEditingController();
  final FocusNode _addFocus = FocusNode(debugLabel: kWatchFieldLabel);

  /// The row being edited, with its controller and focus. Null when no row is
  /// in edit mode.
  int? _editingIndex;
  TextEditingController? _editController;
  FocusNode? _editFocus;

  @override
  void dispose() {
    _addController.dispose();
    _addFocus.dispose();
    _editFocus?.removeListener(_onEditFocusChanged);
    _editController?.dispose();
    _editFocus?.dispose();
    super.dispose();
  }

  void _submitAdd(String text) {
    widget.watch.add(text);
    _addController.clear();
  }

  /// Starts editing the row at [index]. A row already in edit mode is
  /// confirmed first.
  void _startEdit(int index) {
    _finishEdit(commit: true);
    final expressions = widget.watch.expressions;
    if (index < 0 || index >= expressions.length) return;
    final focus = FocusNode(debugLabel: kWatchFieldLabel)
      ..addListener(_onEditFocusChanged);
    setState(() {
      _editingIndex = index;
      _editController = TextEditingController(text: expressions[index]);
      _editFocus = focus;
    });
  }

  /// Leaving the edit field by a click elsewhere confirms it, as Enter does.
  /// The check waits for the frame, because focus can change during a build.
  void _onEditFocusChanged() {
    if (_editFocus?.hasFocus ?? true) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _finishEdit(commit: true);
    });
  }

  /// Ends the edit. With [commit] the text replaces the expression (an empty
  /// text removes it); without it the expression stays as it was.
  void _finishEdit({required bool commit}) {
    final index = _editingIndex;
    if (index == null) return;
    final text = _editController?.text ?? '';
    final controller = _editController;
    final focus = _editFocus;
    focus?.removeListener(_onEditFocusChanged);
    setState(() {
      _editingIndex = null;
      _editController = null;
      _editFocus = null;
    });
    if (commit) widget.watch.replaceAt(index, text);
    // The field is gone after this frame; its nodes can be released then.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller?.dispose();
      focus?.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Rule 8: theme- and font-size-dependent, so nothing here is const.
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.watch,
        widget.debugger,
        ThemeService.instance,
        EditorSettingsService.instance,
      ]),
      builder: (context, _) {
        final ui = ThemeService.instance.uiColors;
        final base = EditorSettingsService.instance.liveValuesBase;
        final debugger = widget.debugger;
        final expressions = widget.watch.expressions;
        final paused = debugger.state == DebugState.paused;
        // Results belong to the expressions the debugger was given. Until the
        // two lists match, no row shows a value.
        final synced = listEquals(debugger.watchExpressions, expressions);
        final results = synced ? debugger.watchResults : const <WatchResult>[];

        Widget body;
        if (!debugger.supportsWatch) {
          body = Center(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                'Watch is not available for this language (ARM64).',
                style: PanelText.secondary,
                textAlign: TextAlign.center,
              ),
            ),
          );
        } else {
          body = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _addRow(ui),
              _columns(
                ui: ui,
                expression: Text(
                  'Expression',
                  style: PanelText.columnHeader,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                value: Text(
                  'Value',
                  style: PanelText.columnHeader,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                type: Text(
                  'Type',
                  style: PanelText.columnHeader,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Expanded(
                child: expressions.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          'Type an expression above and press Enter. In '
                          'Python and Dart an expression can call functions '
                          'and change the program.',
                          style: PanelText.secondary,
                        ),
                      )
                    : ListView.builder(
                        itemCount: expressions.length,
                        itemBuilder: (context, index) {
                          final result = index < results.length
                              ? results[index]
                              : null;
                          return _row(
                            index: index,
                            expression: expressions[index],
                            result: paused ? result : null,
                            error: result?.error,
                            base: base,
                            ui: ui,
                          );
                        },
                      ),
              ),
            ],
          );
        }

        return Container(
          decoration: RetroBorder.sunken(backgroundColor: ui['panel']),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _titleBar(base),
              Expanded(child: body),
            ],
          ),
        );
      },
    );
  }

  Widget _titleBar(NumberBase base) {
    return Container(
      height: PanelText.titleBarHeight,
      padding: const EdgeInsets.only(left: 8),
      color: PanelText.titleBarFill,
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Watch',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PanelText.title,
              ),
            ),
          ),
          _baseSwitch(base),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  /// The DEC | HEX | BIN choice, the same setting as Live Values.
  Widget _baseSwitch(NumberBase current) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final base in const <NumberBase>[
          NumberBase.dec,
          NumberBase.hex,
          NumberBase.bin,
        ])
          RetroButton(
            key: ValueKey<String>('watch-base-${base.name}'),
            isPressed: base == current,
            height: 20,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
            onPressed: () =>
                EditorSettingsService.instance.setLiveValuesBase(base),
            child: Text(base.name.toUpperCase(), style: PanelText.body),
          ),
      ],
    );
  }

  Widget _addRow(Map<String, Color> ui) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Container(
        decoration: RetroBorder.sunken(backgroundColor: ui['panel']),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: TextField(
          key: const ValueKey<String>('watch-add'),
          controller: _addController,
          focusNode: _addFocus,
          style: PanelText.code,
          maxLines: 1,
          onSubmitted: _submitAdd,
          decoration: InputDecoration(
            border: InputBorder.none,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 4),
            hintText: 'Add an expression and press Enter',
            hintStyle: PanelText.secondary,
          ),
        ),
      ),
    );
  }

  /// One table line: expression, value, type and a trailing [trailing] slot.
  /// Every cell is one line and clips with an ellipsis, so narrow widths and
  /// long values never overflow.
  Widget _columns({
    required Map<String, Color> ui,
    required Widget expression,
    required Widget value,
    required Widget type,
    Widget? trailing,
  }) {
    return Container(
      color: ui['panel'],
      constraints: const BoxConstraints(minHeight: PanelText.minRowHeight),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      child: Row(
        children: [
          Expanded(flex: 3, child: expression),
          Expanded(flex: 3, child: value),
          Expanded(flex: 2, child: type),
          SizedBox(width: 26, child: trailing ?? const SizedBox.shrink()),
        ],
      ),
    );
  }

  Widget _row({
    required int index,
    required String expression,
    required WatchResult? result,
    required String? error,
    required NumberBase base,
    required Map<String, Color> ui,
  }) {
    final editing =
        _editingIndex == index && _editController != null && _editFocus != null;

    final Widget expressionCell = editing
        ? Focus(
            onKeyEvent: (node, event) {
              if (event is KeyDownEvent &&
                  event.logicalKey == LogicalKeyboardKey.escape) {
                _finishEdit(commit: false);
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: TextField(
              key: const ValueKey<String>('watch-edit'),
              controller: _editController,
              focusNode: _editFocus,
              autofocus: true,
              style: PanelText.body,
              maxLines: 1,
              onSubmitted: (_) => _finishEdit(commit: true),
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          )
        : GestureDetector(
            behavior: HitTestBehavior.opaque,
            onDoubleTap: () => _startEdit(index),
            child: Text(
              expression,
              style: PanelText.body,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          );

    final String valueText;
    if (error != null) {
      valueText = error;
    } else if (result != null) {
      valueText = _valueText(result, base);
    } else {
      valueText = '';
    }
    final Widget valueCell = Tooltip(
      message: valueText,
      child: Text(
        valueText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: error != null ? PanelText.error : PanelText.code,
      ),
    );

    final typeCell = Text(
      result?.error == null ? (result?.type ?? '') : '',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: PanelText.secondary,
    );

    return Container(
      key: ValueKey<String>('watch-row-$index'),
      alignment: Alignment.centerLeft,
      child: _columns(
        ui: ui,
        expression: expressionCell,
        value: valueCell,
        type: typeCell,
        trailing: RetroButton(
          key: ValueKey<String>('watch-delete-$index'),
          height: 20,
          padding: EdgeInsets.zero,
          onPressed: () => widget.watch.removeAt(index),
          child: Text('×', style: PanelText.body),
        ),
      ),
    );
  }

  /// The value text at the current base. Integers use the Live Values format;
  /// other values keep the engine's own text.
  String _valueText(WatchResult result, NumberBase base) {
    final raw = result.raw;
    if (raw == null || base == NumberBase.dec) return result.value;
    return formatIntegerRaw(
          raw,
          bytes: result.size,
          signed: result.signed,
          base: base,
        ) ??
        result.value;
  }
}
