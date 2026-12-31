import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import '../../utils/number_format.dart';
import '../fx/genie_dialog.dart';
import '../fx/panel_fx.dart';
import 'panel_text.dart';
import 'retro_border.dart';
import 'retro_button.dart';

/// Shows the retro "Base Converter" window: type a number as decimal, hex,
/// octal or binary and see DEC, HEX, OCT and BIN for the chosen size and
/// signedness at once.
Future<void> showBaseConverterDialog(BuildContext context) {
  return showGenieDialog(
    context,
    anchorSlot: FxSlot.baseConverter,
    builder: (boxKey) => BaseConverterDialog(boxKey: boxKey),
  );
}

/// The base converter's dialog body. It needs no debug session and belongs to
/// no language: it only talks to [parseInteger], [formatInteger] and the theme.
class BaseConverterDialog extends StatefulWidget {
  /// Creates the base converter window.
  const BaseConverterDialog({super.key, this.boxKey});

  /// Marks the window's box for the opening animation.
  final Key? boxKey;

  @override
  State<BaseConverterDialog> createState() => _BaseConverterDialogState();
}

class _BaseConverterDialogState extends State<BaseConverterDialog> {
  final TextEditingController _controller = TextEditingController();
  IntegerSize _size = IntegerSize.bits32;
  bool _signed = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setSize(IntegerSize size) {
    if (_size == size) return;
    setState(() => _size = size);
  }

  void _setSigned(bool signed) {
    if (_signed == signed) return;
    setState(() => _signed = signed);
  }

  @override
  Widget build(BuildContext context) {
    // Rule 8: the dialog follows the live theme and font setting.
    return ListenableBuilder(
      listenable: ThemeService.instance,
      builder: (context, _) => _buildDialog(context),
    );
  }

  Widget _buildDialog(BuildContext context) {
    final colors = ThemeService.instance.colors;
    final text = _controller.text.trim();
    BigInt? value;
    String? error;
    if (text.isNotEmpty) {
      final parsed = parseInteger(text, size: _size, signed: _signed);
      if (parsed.isValid) {
        value = parsed.value;
      } else {
        error = parsed.error;
      }
    }

    final outputs = <(String, String, String)>[];
    if (value != null) {
      const bases = <(String, String, NumberBase)>[
        ('DEC', 'dec', NumberBase.dec),
        ('HEX', 'hex', NumberBase.hex),
        ('OCT', 'oct', NumberBase.oct),
        ('BIN', 'bin', NumberBase.bin),
      ];
      for (final (label, key, base) in bases) {
        final formatted = formatInteger(
          value,
          size: _size,
          signed: _signed,
          base: base,
        );
        if (formatted.isValid) {
          outputs.add((label, key, formatted.value!));
        } else {
          error = formatted.error;
        }
      }
      // Never show a partial result next to an error.
      if (error != null) outputs.clear();
    }

    final titleStyle = PanelText.title.copyWith(color: colors.menuActiveText);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(20),
      child: SizedBox(
        key: widget.boxKey,
        width: 540,
        child: Container(
          decoration: RetroBorder.popup(backgroundColor: colors.panel),
          padding: const EdgeInsets.all(4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: PanelText.titleBarHeight,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                color: colors.selection,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Base Converter',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: titleStyle,
                      ),
                    ),
                    GestureDetector(
                      key: const ValueKey<String>('base-converter-close'),
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: RetroBorder.raised(
                          backgroundColor: colors.panel,
                        ),
                        child: Center(
                          child: Transform.translate(
                            offset: RetroBorder.contentShift(),
                            // Drawn: a "×" glyph sits off the middle of
                            // its line box.
                            child: CustomPaint(
                              size: const Size.square(11),
                              painter: _CrossPainter(colors.text),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Number (decimal, 0x, 0o or 0b):',
                        style: PanelText.body,
                      ),
                      const SizedBox(height: 4),
                      Container(
                        constraints: const BoxConstraints(minHeight: 24),
                        decoration: RetroBorder.sunken(
                          backgroundColor: colors.editorBackground,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        alignment: Alignment.centerLeft,
                        child: TextField(
                          key: const ValueKey<String>('base-converter-input'),
                          controller: _controller,
                          autofocus: true,
                          maxLines: 1,
                          style: PanelText.code.copyWith(
                            color: colors.editorText,
                          ),
                          cursorColor: colors.editorCursor,
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            isDense: true,
                            hintText: 'e.g. 165, -91, 0xA5, 0b1010_0101, 0o245',
                            hintStyle: PanelText.secondary,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _choiceRow(
                        'Size',
                        children: [
                          for (final size in IntegerSize.values)
                            RetroButton(
                              key: ValueKey<String>(
                                'base-converter-size-${size.bits}',
                              ),
                              isPressed: _size == size,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 1,
                              ),
                              onPressed: () => _setSize(size),
                              child: Text(
                                '${size.bits}',
                                style: PanelText.body,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _choiceRow(
                        'Type',
                        children: [
                          RetroButton(
                            key: const ValueKey<String>(
                              'base-converter-signed',
                            ),
                            isPressed: _signed,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 1,
                            ),
                            onPressed: () => _setSigned(true),
                            child: Text('Signed', style: PanelText.body),
                          ),
                          RetroButton(
                            key: const ValueKey<String>(
                              'base-converter-unsigned',
                            ),
                            isPressed: !_signed,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 1,
                            ),
                            onPressed: () => _setSigned(false),
                            child: Text('Unsigned', style: PanelText.body),
                          ),
                        ],
                      ),
                      if (error != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          error,
                          key: const ValueKey<String>('base-converter-error'),
                          style: PanelText.error,
                        ),
                      ],
                      if (outputs.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        for (var i = 0; i < outputs.length; i++) ...[
                          if (i > 0) const SizedBox(height: 4),
                          _resultRow(
                            label: outputs[i].$1,
                            keyName: outputs[i].$2,
                            value: outputs[i].$3,
                            editorBackground: colors.editorBackground,
                            editorText: colors.editorText,
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// One labeled row of push buttons; the chosen button is drawn sunken.
  Widget _choiceRow(String label, {required List<Widget> children}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(width: 44, child: Text(label, style: PanelText.body)),
        Expanded(child: Wrap(spacing: 4, runSpacing: 4, children: children)),
      ],
    );
  }

  /// One base readout in a sunken box. The value is selectable and wraps
  /// instead of clipping (a 64-bit binary value needs two lines).
  Widget _resultRow({
    required String label,
    required String keyName,
    required String value,
    required Color editorBackground,
    required Color editorText,
  }) {
    return Container(
      key: ValueKey<String>('base-converter-$keyName'),
      decoration: RetroBorder.sunken(backgroundColor: editorBackground),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 40,
            child: Text(label, style: PanelText.columnHeader),
          ),
          Expanded(
            child: SelectableText(
              value,
              key: ValueKey<String>('base-converter-$keyName-value'),
              style: PanelText.code.copyWith(color: editorText),
            ),
          ),
        ],
      ),
    );
  }
}

/// The close mark of the title bar, centred whatever the font.
class _CrossPainter extends CustomPainter {
  _CrossPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..strokeWidth = 2.4;
    canvas.drawLine(Offset.zero, size.bottomRight(Offset.zero), pen);
    canvas.drawLine(
      size.topRight(Offset.zero),
      size.bottomLeft(Offset.zero),
      pen,
    );
  }

  @override
  bool shouldRepaint(_CrossPainter old) => old.color != color;
}
