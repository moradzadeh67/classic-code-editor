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
        final uiColors = ThemeService.instance.uiColors;
        final isActive = debugger.state != DebugState.inactive;
        final registers = debugger.variables;

        return Container(
          decoration: RetroBorder.sunken(backgroundColor: uiColors['panel']),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: PanelText.titleBarHeight,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                color: PanelText.titleBarFill,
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
                    : ListView.builder(
                        itemCount: registers.length,
                        itemBuilder: (context, index) {
                          return _RegisterRow(register: registers[index]);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RegisterRow extends StatelessWidget {
  const _RegisterRow({required this.register});

  final Variable register;

  @override
  Widget build(BuildContext context) {
    final raw = register.value;
    final parsed = parseRegisterValue(raw);
    final hex = parsed == null ? raw : '0x${parsed.toRadixString(16)}';
    final decimal = parsed?.toString();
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
                    style: PanelText.code,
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}
