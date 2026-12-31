import 'package:material_ui/material_ui.dart';

import '../../models/debugger_models.dart';
import '../../services/base_debugger.dart';
import '../../services/editor_settings_service.dart';
import '../../services/theme_service.dart';
import '../retro/panel_text.dart';
import '../retro/retro_border.dart';

/// Parses a register value string into a [BigInt].
///
/// lldb reports registers as hexadecimal (`0x0000000000000000`) and some
/// runtimes use plain decimal; both are accepted. [BigInt] keeps all 64 bits,
/// so a value above `0x7fffffffffffffff` is never cut or treated as signed.
/// Returns null when [raw] is neither form, so the panel can show it as-is.
BigInt? parseRegisterValue(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  var body = text;
  var negative = false;
  if (body.startsWith('-')) {
    negative = true;
    body = body.substring(1);
  } else if (body.startsWith('+')) {
    body = body.substring(1);
  }
  BigInt? value;
  if (body.startsWith('0x') || body.startsWith('0X')) {
    final digits = body.substring(2);
    if (digits.isNotEmpty) value = BigInt.tryParse(digits, radix: 16);
  } else if (RegExp(r'^[0-9]+$').hasMatch(body)) {
    value = BigInt.tryParse(body);
  }
  if (value == null) return null;
  return negative ? -value : value;
}

/// The negative number [value] stands for, or null when it has none to show:
/// a 64-bit value with its top bit set, or (as `w`) a 32-bit one in the low
/// half of the register.
String? signedRegisterValue(BigInt value) {
  if (value >= BigInt.one << 63 && value < BigInt.one << 64) {
    return '${value - (BigInt.one << 64)}';
  }
  if (value >= BigInt.one << 31 && value < BigInt.one << 32) {
    return 'w: ${value - (BigInt.one << 32)}';
  }
  return null;
}

/// The condition flags held in the top four bits of `cpsr`.
String conditionFlags(BigInt cpsr) {
  String bit(int index) => ((cpsr >> index) & BigInt.one).toString();
  return 'N ${bit(31)}   Z ${bit(30)}   C ${bit(29)}   V ${bit(28)}';
}

/// What changed at this stop is bold and underlined on the title-bar color, as
/// in the Bytes view, so the mark does not depend on color alone.
TextStyle _valueStyle(bool changed) => changed
    ? PanelText.code.copyWith(
        fontWeight: FontWeight.bold,
        decoration: TextDecoration.underline,
        backgroundColor: PanelText.titleBarFill,
      )
    : PanelText.code;

/// Shows the CPU registers captured at a stop: one row per register with its
/// name, hexadecimal value and unsigned decimal value.
///
/// The values come from [BaseDebugger.variables] (ARM64 assembly fills them
/// with registers). Rows use the panel's monospace style, align name/value
/// columns and scale down long 64-bit values instead of overflowing at the
/// sidebar's 200 px minimum width.
class RegistersPanel extends StatelessWidget {
  final BaseDebugger debugger;

  const RegistersPanel({super.key, required this.debugger});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        debugger,
        ThemeService.instance,
        EditorSettingsService.instance,
      ]),
      builder: (context, _) {
        final isActive = debugger.state != DebugState.inactive;
        final registers = debugger.variables;

        return Container(
          decoration: RetroBorder.sunken(
            backgroundColor: PanelText.debuggerBackground,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: PanelText.titleBarHeight,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                color: PanelText.debuggerTitleFill,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Registers',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PanelText.title,
                ),
              ),
              Expanded(
                child: !isActive
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            'No active debug session.',
                            textAlign: TextAlign.center,
                            style: PanelText.secondary,
                          ),
                        ),
                      )
                    : registers.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            'No registers available.',
                            textAlign: TextAlign.center,
                            style: PanelText.secondary,
                          ),
                        ),
                      )
                    : _rows(registers),
              ),
            ],
          ),
        );
      },
    );
  }

  /// The condition flags, the registers, then the top of the stack.
  Widget _rows(List<Variable> registers) {
    final changed = debugger.changedRegisters;
    final cpsr = registers
        .where((r) => r.name == 'cpsr')
        .map((r) => parseRegisterValue(r.value))
        .firstOrNull;
    final rows = <Widget>[
      if (cpsr != null)
        Padding(
          key: const ValueKey<String>('registers-flags'),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              conditionFlags(cpsr),
              maxLines: 1,
              style: _valueStyle(changed.contains('cpsr')),
            ),
          ),
        ),
      for (final register in registers)
        _RegisterRow(
          register: register,
          changed: changed.contains(register.name),
        ),
      if (debugger.stackWords.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 2),
          child: Text('Stack (from sp)', style: PanelText.secondary),
        ),
      for (final word in debugger.stackWords)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '+${word.offset.toString().padRight(3)} ',
                    style: PanelText.code,
                  ),
                  TextSpan(text: word.value, style: _valueStyle(word.changed)),
                ],
              ),
              maxLines: 1,
            ),
          ),
        ),
    ];
    return ListView(children: rows);
  }
}

class _RegisterRow extends StatelessWidget {
  const _RegisterRow({required this.register, required this.changed});

  final Variable register;
  final bool changed;

  @override
  Widget build(BuildContext context) {
    final raw = register.value;
    final parsed = parseRegisterValue(raw);
    final hex = parsed == null ? raw : '0x${parsed.toRadixString(16)}';
    final decimal = parsed?.toString();
    final signed = parsed == null ? null : signedRegisterValue(parsed);
    final nameWidth = PanelText.codeSize * 2.7;

    return Container(
      constraints: const BoxConstraints(minHeight: PanelText.minRowHeight),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: nameWidth,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                register.name,
                maxLines: 1,
                softWrap: false,
                style: PanelText.code,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    hex,
                    maxLines: 1,
                    softWrap: false,
                    style: _valueStyle(changed),
                  ),
                ),
                if (decimal != null)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      decimal,
                      maxLines: 1,
                      softWrap: false,
                      style: PanelText.code,
                    ),
                  ),
                if (signed != null && register.name != 'cpsr')
                  Text(signed, maxLines: 1, style: PanelText.code),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
