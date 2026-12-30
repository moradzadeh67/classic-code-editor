import 'package:material_ui/material_ui.dart';

import '../../models/debugger_models.dart';
import '../../services/base_debugger.dart';
import '../../services/editor_settings_service.dart';
import '../../services/theme_service.dart';
import '../../utils/number_format.dart';
import '../retro/panel_text.dart';
import '../retro/retro_border.dart';
import '../retro/retro_button.dart';
import 'live_values_controller.dart';

/// The small values pane next to the Console for `Run > Animate` and every
/// other debug session: one row per variable (`x  1  int`,
/// `p  {x = 1, y = 2}  Point`) and, on top, what the function that just
/// returned returned (`add() → 21`). A value that changed since the previous
/// stop is brighter and bold.
///
/// Integer rows (those whose [Variable.raw] is present) can be shown in DEC,
/// HEX or BIN and open a bit view when clicked. Which rows are open and the
/// previous raw values live in [LiveValuesController], so they survive the
/// switch between the docked pane and the floating window.
///
/// The captured values live in [LiveValuesController]. When built alone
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
        final base = EditorSettingsService.instance.liveValuesBase;

        TextStyle code({
          bool bold = false,
          Color color = ThemeService.liveValuesText,
        }) => PanelText.code.copyWith(
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          color: color,
        );

        Widget variableRow(Variable v) {
          final model = _modelFor(v, base, _controller);
          final changed = _controller.isChanged(v.name);
          final open = model.bits != null && _controller.isBitViewOpen(v.name);
          final rowText =
              '${v.name}  ${model.text}'
              '${v.type.isEmpty ? '' : '  ${v.type}'}';

          final row = Container(
            key: ValueKey<String>('live-${v.name}'),
            constraints: const BoxConstraints(
              minHeight: PanelText.minRowHeight,
            ),
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Tooltip(
              message: rowText,
              child: Text.rich(
                TextSpan(
                  style: code(),
                  children: [
                    TextSpan(text: v.name, style: code()),
                    TextSpan(text: '  ', style: code()),
                    TextSpan(
                      text: model.text,
                      style: changed
                          ? code(
                              bold: true,
                              color: ThemeService.liveValuesChangedText,
                            )
                          : code(),
                    ),
                    if (v.type.isNotEmpty) ...[
                      TextSpan(text: '  ', style: code()),
                      TextSpan(
                        text: v.type,
                        style: code(color: ThemeService.liveValuesTypeText),
                      ),
                    ],
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          );

          final clickable = model.bits != null;
          final tappable = clickable
              ? MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _controller.toggleBitView(v.name),
                    child: row,
                  ),
                )
              : row;

          if (!open) return tappable;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tappable,
              _BitView(
                key: ValueKey<String>('bits-${v.name}'),
                name: v.name,
                model: model.bits!,
              ),
            ],
          );
        }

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
                    _baseSwitch(base),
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
                            for (final v in variables) variableRow(v),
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

/// The DEC | HEX | BIN switch in the title bar; the active button is sunken.
Widget _baseSwitch(NumberBase current) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final base in const <NumberBase>[
        NumberBase.dec,
        NumberBase.hex,
        NumberBase.bin,
      ]) ...[
        if (base != NumberBase.dec) const SizedBox(width: 3),
        RetroButton(
          key: ValueKey<String>('live-values-base-${base.name}'),
          isPressed: base == current,
          height: 20,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
          onPressed: () =>
              EditorSettingsService.instance.setLiveValuesBase(base),
          child: Text(base.name.toUpperCase(), style: PanelText.body),
        ),
      ],
    ],
  );
}

/// One integer row's formatted text and optional bit model.
class _ValueModel {
  const _ValueModel({required this.text, required this.bits});

  final String text;
  final _BitModel? bits;
}

/// The bit pattern of one integer for the bit view.
class _BitModel {
  const _BitModel({
    required this.size,
    required this.setBits,
    required this.changedBits,
  });

  final IntegerSize size;
  final Set<int> setBits;
  final Set<int> changedBits;
}

_ValueModel _modelFor(
  Variable variable,
  NumberBase base,
  LiveValuesController controller,
) {
  final raw = variable.raw;
  if (raw == null) return _ValueModel(text: variable.value, bits: null);
  final value = BigInt.tryParse(raw.trim());
  if (value == null) return _ValueModel(text: variable.value, bits: null);

  final pointer = _isPointer(variable);
  final spec = _specFor(variable, value, pointer: pointer);
  final fits =
      spec != null && fitsInteger(value, size: spec.size, signed: spec.signed);
  final text = _displayText(
    variable,
    value,
    base,
    spec: spec,
    fits: fits,
    pointer: pointer,
  );
  if (!fits) return _ValueModel(text: text, bits: null);

  final setBits = setBitIndexes(
    value,
    size: spec.size,
    signed: spec.signed,
  ).toSet();
  var changedBits = <int>{};
  final previous = controller.previousRaw(variable.name);
  if (previous != null) {
    final mask = spec.size.mask;
    changedBits = changedBitIndexes(
      previous & mask,
      value & mask,
      size: spec.size,
      signed: false,
    ).toSet();
  }
  return _ValueModel(
    text: text,
    bits: _BitModel(
      size: spec.size,
      setBits: setBits,
      changedBits: changedBits,
    ),
  );
}

bool _isPointer(Variable variable) => variable.type.trim().endsWith('*');

bool _isPlainChar(Variable variable) => variable.type.trim() == 'char';

IntegerSize? _integerSizeForBytes(int? bytes) => switch (bytes) {
  1 => IntegerSize.bits8,
  2 => IntegerSize.bits16,
  4 => IntegerSize.bits32,
  8 => IntegerSize.bits64,
  _ => null,
};

/// The size and signedness of an integer, or null when a number without a
/// declared size does not fit 64 bits.
_IntegerSpec? _specFor(
  Variable variable,
  BigInt value, {
  required bool pointer,
}) {
  final declared = _integerSizeForBytes(variable.size);
  if (declared != null) {
    final signed = pointer ? false : (variable.signed ?? value < BigInt.zero);
    return _IntegerSpec(size: declared, signed: signed);
  }
  final signed = pointer ? false : value < BigInt.zero;
  final inferred = _smallestSize(value, signed: signed);
  if (inferred == null) return null;
  return _IntegerSpec(size: inferred, signed: signed);
}

class _IntegerSpec {
  const _IntegerSpec({required this.size, required this.signed});

  final IntegerSize size;
  final bool signed;
}

/// The smallest of 8, 16, 32 and 64 bits that holds [value].
IntegerSize? _smallestSize(BigInt value, {required bool signed}) {
  for (final size in IntegerSize.values) {
    if (fitsInteger(value, size: size, signed: signed)) return size;
  }
  return null;
}

String _displayText(
  Variable variable,
  BigInt value,
  NumberBase base, {
  required _IntegerSpec? spec,
  required bool fits,
  required bool pointer,
}) {
  if (pointer) {
    if (variable.value.trim() == 'NULL' || value == BigInt.zero) return 'NULL';
    if (base == NumberBase.dec || base == NumberBase.hex) {
      return variable.value;
    }
    if (spec != null && fits) {
      final formatted = formatInteger(
        value,
        size: spec.size,
        signed: spec.signed,
        base: NumberBase.bin,
      );
      if (formatted.isValid) return formatted.value!;
    }
    return _signAndMagnitude(value, NumberBase.bin);
  }

  if (base == NumberBase.dec) {
    final oneByte = variable.size == 1;
    if (oneByte && !_isPlainChar(variable)) {
      if (spec != null && fits) {
        final formatted = formatInteger(
          value,
          size: spec.size,
          signed: spec.signed,
          base: NumberBase.dec,
        );
        if (formatted.isValid) return formatted.value!;
      }
      return value.toString();
    }
    return variable.value;
  }

  if (spec != null && fits) {
    final formatted = formatInteger(
      value,
      size: spec.size,
      signed: spec.signed,
      base: base,
    );
    if (formatted.isValid) return formatted.value!;
  }
  return _signAndMagnitude(value, base);
}

/// The HEX or BIN text of an integer given as the decimal string [raw], in the
/// same format Live Values uses. [bytes] is the declared size when the engine
/// knows it; otherwise the smallest size that holds the value is used. Returns
/// null when [raw] is not an integer. Shared with the Watch panel.
String? formatIntegerRaw(
  String raw, {
  int? bytes,
  bool? signed,
  required NumberBase base,
}) {
  final value = BigInt.tryParse(raw.trim());
  if (value == null) return null;
  final isSigned = signed ?? value < BigInt.zero;
  final size =
      _integerSizeForBytes(bytes) ?? _smallestSize(value, signed: isSigned);
  if (size != null) {
    final formatted = formatInteger(
      value,
      size: size,
      signed: isSigned,
      base: base,
    );
    if (formatted.isValid) return formatted.value;
  }
  return _signAndMagnitude(value, base);
}

/// A number that does not fit 64 bits: sign and magnitude, never cut.
String _signAndMagnitude(BigInt value, NumberBase base) {
  final negative = value.isNegative;
  final magnitude = value.abs();
  final (prefix, digits) = switch (base) {
    NumberBase.hex => ('0x', magnitude.toRadixString(16).toUpperCase()),
    NumberBase.oct => ('0o', magnitude.toRadixString(8)),
    NumberBase.bin => ('0b', _groupBinary(magnitude.toRadixString(2))),
    NumberBase.dec => ('', magnitude.toString()),
  };
  return '${negative ? '-' : ''}$prefix$digits';
}

String _groupBinary(String bits) {
  final first = bits.length % 4;
  final parts = <String>[];
  var index = 0;
  if (first != 0) {
    parts.add(bits.substring(0, first));
    index = first;
  }
  while (index < bits.length) {
    parts.add(bits.substring(index, index + 4));
    index += 4;
  }
  return parts.join('_');
}

/// Bit numbers above the bits, set bits highlighted and changed bits marked
/// with a `*` and a border, not by color alone.
class _BitView extends StatelessWidget {
  const _BitView({super.key, required this.name, required this.model});

  final String name;
  final _BitModel model;

  @override
  Widget build(BuildContext context) {
    final totalBits = model.size.bits;
    final totalBytes = totalBits ~/ 8;
    final minCellWidth = PanelText.codeSize * 1.2 + 6;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final available = constraints.maxWidth;
          var bytesPerRow = 1;
          for (final candidate in const <int>[2, 4, 8]) {
            if (candidate <= totalBytes &&
                available >= candidate * 8 * minCellWidth) {
              bytesPerRow = candidate;
            }
          }
          final bitsPerRow = bytesPerRow * 8;
          final rowCount = totalBits ~/ bitsPerRow;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var row = 0; row < rowCount; row++)
                _bitRow(
                  totalBits - 1 - row * bitsPerRow,
                  totalBits - row * bitsPerRow - bitsPerRow,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _bitRow(int highBit, int lowBit) {
    final headerStyle = PanelText.secondary.copyWith(
      color: ThemeService.liveValuesTypeText,
      fontWeight: FontWeight.bold,
    );
    final headers = <Widget>[];
    final cells = <Widget>[];
    for (var bit = highBit; bit >= lowBit; bit--) {
      headers.add(
        Expanded(
          child: Text(
            '$bit',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
            textAlign: TextAlign.center,
            style: headerStyle,
          ),
        ),
      );
      cells.add(
        Expanded(
          child: _bitCell(
            bit,
            isSet: model.setBits.contains(bit),
            changed: model.changedBits.contains(bit),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: headers),
          Row(children: cells),
        ],
      ),
    );
  }

  Widget _bitCell(int bit, {required bool isSet, required bool changed}) {
    final background = isSet ? ThemeService.liveValuesText : null;
    final foreground = isSet
        ? ThemeService.liveValuesBackground
        : changed
        ? ThemeService.liveValuesChangedText
        : ThemeService.liveValuesTypeText;
    final markerColor = isSet
        ? ThemeService.liveValuesBackground
        : ThemeService.liveValuesChangedText;
    final text = '${isSet ? '1' : '0'}${changed ? '*' : ''}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 1),
      child: Container(
        key: ValueKey<String>('bit-$name-$bit'),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.zero,
          border: changed ? Border.all(color: markerColor, width: 1) : null,
        ),
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.clip,
          style: PanelText.code.copyWith(
            color: foreground,
            fontWeight: isSet || changed ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}
