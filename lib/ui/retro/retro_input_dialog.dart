import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import 'retro_border.dart';
import 'retro_button.dart';

/// Turns the prompt into a whole-number one: `−` / `+` buttons around the
/// field and a `Default` button. [onStep] gets every value they produce, so the
/// caller can apply it while the dialog is still open (and undo it on Cancel).
class RetroStepper {
  /// Creates the stepper for [min]..[max].
  const RetroStepper({
    required this.min,
    required this.max,
    required this.defaultValue,
    required this.onStep,
  });

  final int min;
  final int max;
  final int defaultValue;
  final ValueChanged<int> onStep;
}

/// Shows a retro one-line text prompt (New File…, Rename…).
///
/// [validator] returns an error for the typed text (shown under the field,
/// the dialog stays open) or null to accept it. When [selectBaseName] is true
/// the text before the last `.` is pre-selected, like Finder's rename, so the
/// extension survives typing a new name.
///
/// [quickPicks] adds a row of small buttons above the field (Font Size...):
/// clicking one accepts that value at once, through the same [validator]. The
/// pick equal to [initialValue] is drawn pressed, so the current value shows.
///
/// [stepper] adds [RetroStepper]'s buttons, [previewBuilder] a sample under
/// the field that follows the field's text, and [textSize] enlarges the whole
/// dialog's text.
///
/// Returns the accepted text, or null when cancelled.
Future<String?> showRetroInputDialog(
  BuildContext context, {
  required String title,
  required String label,
  String initialValue = '',
  String okLabel = 'OK',
  bool selectBaseName = false,
  String? Function(String value)? validator,
  List<String> quickPicks = const <String>[],
  RetroStepper? stepper,
  Widget Function(String value)? previewBuilder,
  double textSize = 12,
}) {
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => _RetroInputDialog(
      title: title,
      label: label,
      initialValue: initialValue,
      okLabel: okLabel,
      selectBaseName: selectBaseName,
      validator: validator,
      quickPicks: quickPicks,
      stepper: stepper,
      previewBuilder: previewBuilder,
      textSize: textSize,
    ),
  );
}

class _RetroInputDialog extends StatefulWidget {
  const _RetroInputDialog({
    required this.title,
    required this.label,
    required this.initialValue,
    required this.okLabel,
    required this.selectBaseName,
    required this.validator,
    required this.quickPicks,
    required this.stepper,
    required this.previewBuilder,
    required this.textSize,
  });

  final String title;
  final String label;
  final String initialValue;
  final String okLabel;
  final bool selectBaseName;
  final String? Function(String value)? validator;
  final List<String> quickPicks;
  final RetroStepper? stepper;
  final Widget Function(String value)? previewBuilder;
  final double textSize;

  @override
  State<_RetroInputDialog> createState() => _RetroInputDialogState();
}

class _RetroInputDialogState extends State<_RetroInputDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );
  String? _error;

  @override
  void initState() {
    super.initState();
    final text = widget.initialValue;
    final dot = text.lastIndexOf('.');
    final end = widget.selectBaseName && dot > 0 ? dot : text.length;
    _controller.selection = TextSelection(baseOffset: 0, extentOffset: end);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => _accept(_controller.text);

  void _accept(String value) {
    final error = widget.validator?.call(value);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop<String>(value);
  }

  /// Puts [value] (clamped to the stepper's range) in the field and reports it.
  void _step(int value) {
    final stepper = widget.stepper!;
    final next = value.clamp(stepper.min, stepper.max);
    setState(() {
      _error = null;
      _controller.value = TextEditingValue(
        text: '$next',
        selection: TextSelection.collapsed(offset: '$next'.length),
      );
    });
    stepper.onStep(next);
  }

  @override
  Widget build(BuildContext context) {
    // Rule 8: colors come from the live theme, so nothing here is const.
    final colors = ThemeService.instance.colors;
    final textStyle = TextStyle(
      fontFamily: 'Arial',
      fontSize: widget.textSize,
      height: 1.2,
      color: colors.text,
    );

    final stepper = widget.stepper;
    final current =
        int.tryParse(_controller.text.trim()) ??
        int.tryParse(widget.initialValue);

    Widget stepButton(String key, String label, int delta) {
      final enabled =
          current != null &&
          (delta < 0 ? current > stepper!.min : current < stepper!.max);
      return RetroButton(
        key: ValueKey<String>(key),
        // Read again at the tap: two quick taps must count twice.
        onPressed: enabled
            ? () => _step(
                (int.tryParse(_controller.text.trim()) ?? current) + delta,
              )
            : null,
        child: Text(
          label,
          style: textStyle.copyWith(
            fontWeight: FontWeight.bold,
            color: enabled ? colors.text : colors.shadow,
          ),
        ),
      );
    }

    final field = Container(
      decoration: RetroBorder.sunken(backgroundColor: colors.editorBackground),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: TextField(
        key: const ValueKey<String>('retro-input-field'),
        controller: _controller,
        autofocus: true,
        maxLines: 1,
        style: textStyle.copyWith(color: colors.editorText),
        cursorColor: colors.editorText,
        decoration: const InputDecoration(
          border: InputBorder.none,
          isDense: true,
        ),
        // Rebuilds for the pressed pick, the step buttons and the preview.
        onChanged: (_) => setState(() => _error = null),
        onSubmitted: (_) => _submit(),
      ),
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: SizedBox(
        width: widget.textSize > 12 ? 370 : 320,
        child: Container(
          decoration: RetroBorder.popup(backgroundColor: colors.panel),
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.title,
                style: textStyle.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(widget.label, style: textStyle),
              const SizedBox(height: 6),
              if (widget.quickPicks.isNotEmpty) ...[
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final pick in widget.quickPicks)
                      RetroButton(
                        key: ValueKey<String>('retro-input-pick-$pick'),
                        isPressed: pick == _controller.text.trim(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        onPressed: () => _accept(pick),
                        child: Text(pick, style: textStyle),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              if (stepper == null)
                field
              else
                Row(
                  children: [
                    stepButton('retro-input-minus', '−', -1),
                    const SizedBox(width: 6),
                    Expanded(child: field),
                    const SizedBox(width: 6),
                    stepButton('retro-input-plus', '+', 1),
                  ],
                ),
              if (widget.previewBuilder != null) ...[
                const SizedBox(height: 8),
                widget.previewBuilder!(_controller.text),
              ],
              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(
                  _error!,
                  style: textStyle.copyWith(
                    color: colors.error,
                    fontSize: widget.textSize - 1,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (stepper != null) ...[
                    RetroButton(
                      key: const ValueKey<String>('retro-input-default'),
                      onPressed: () => _step(stepper.defaultValue),
                      child: Text('Default', style: textStyle),
                    ),
                    const Spacer(),
                  ],
                  RetroButton(
                    onPressed: _submit,
                    child: Text(widget.okLabel, style: textStyle),
                  ),
                  const SizedBox(width: 6),
                  RetroButton(
                    onPressed: () => Navigator.of(context).pop<String>(null),
                    child: Text('Cancel', style: textStyle),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
