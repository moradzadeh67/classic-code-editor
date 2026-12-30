import 'package:material_ui/material_ui.dart';

import '../../models/chip_profile.dart';
import '../../models/tab_file.dart';
import '../../services/editor_settings_service.dart';
import '../../services/file_service.dart';
import '../../services/memory_controller.dart';
import '../../services/theme_service.dart';
import '../retro/panel_text.dart';
import '../retro/retro_border.dart';
import '../retro/retro_button.dart';

/// Flash or RAM use above this share of the chip is a warning.
const double kMemoryWarningPercent = 75;

/// Flash or RAM use above this share of the chip is an error.
const double kMemoryErrorPercent = 90;

/// How full a memory bar is, from the percent of the chip in use.
enum MemoryLevel { normal, warning, error }

/// The level for [percent] (which may exceed 100).
MemoryLevel memoryLevelFor(double percent) {
  if (percent > kMemoryErrorPercent) return MemoryLevel.error;
  if (percent > kMemoryWarningPercent) return MemoryLevel.warning;
  return MemoryLevel.normal;
}

/// The Memory tab: picks a chip, measures the active C or C++ buffer and shows
/// flash and static RAM as bars.
///
/// The state comes from [controller], so the last result survives tab
/// switches. The panel rebuilds when [fileService] changes, and marks the
/// result as outdated when the tab, its text or the chip no longer match.
class MemoryPanel extends StatelessWidget {
  /// Creates the Memory tab for [controller], measuring the tabs of
  /// [fileService].
  // Not const: the build reads the theme (Rule 8), so no canonical instance.
  // ignore: prefer_const_constructors_in_immutables
  MemoryPanel({super.key, required this.controller, required this.fileService});

  /// Holds the chip, the last result and the running state.
  final MemoryController controller;

  /// The open tabs; the active one is measured.
  final FileService fileService;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        controller,
        fileService,
        ThemeService.instance,
        EditorSettingsService.instance,
      ]),
      builder: (context, _) {
        final tab = fileService.activeTab;
        final chip = controller.chip;
        final measuring = controller.isMeasuring;
        // The panel color is opaque: the chip name must stay readable on the
        // dark and paper themes.
        return Container(
          color: ThemeService.instance.colors.panel,
          padding: const EdgeInsets.all(6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButton<String>(
                key: const Key('memory-chip-picker'),
                value: chip.id,
                isExpanded: true,
                isDense: true,
                borderRadius: BorderRadius.zero,
                underline: const SizedBox.shrink(),
                style: PanelText.body,
                dropdownColor: ThemeService.instance.colors.panel,
                items: [
                  for (final profile in ChipProfile.all)
                    DropdownMenuItem<String>(
                      value: profile.id,
                      child: Text(profile.name, style: PanelText.body),
                    ),
                ],
                onChanged: measuring
                    ? null
                    : (value) {
                        if (value != null) {
                          controller.setChip(ChipProfile.byId(value));
                        }
                      },
              ),
              const SizedBox(height: 4),
              RetroButton(
                key: const Key('memory-measure'),
                onPressed: measuring
                    ? null
                    : () => controller.measure(fileService.activeTab),
                child: Text(
                  measuring ? 'Measuring...' : 'Measure',
                  style: PanelText.body,
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: DecoratedBox(
                  decoration: RetroBorder.sunken(
                    backgroundColor: ThemeService.instance.colors.panel,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: SingleChildScrollView(
                      child: _Results(controller: controller, tab: tab),
                    ),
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

/// The text and bars under the chip row: a hint before any measurement, the
/// outdated mark, then either the error or the two bars.
class _Results extends StatelessWidget {
  const _Results({required this.controller, required this.tab});

  final MemoryController controller;
  final TabFile? tab;

  @override
  Widget build(BuildContext context) {
    final result = controller.result;
    final snapshot = controller.snapshot;
    if (result == null || snapshot == null) {
      return Text(
        'Press Measure to read flash and static RAM of the active C or C++ '
        'file. Nothing is measured while you type.',
        style: PanelText.secondary,
      );
    }

    final children = <Widget>[];
    if (!controller.isCurrent(tab)) {
      children.add(
        Text(_outdatedText(controller, snapshot, tab), style: PanelText.error),
      );
      children.add(const SizedBox(height: 6));
    }

    final sizes = result.sizes;
    final errorText = result.errorText;
    if (errorText != null || sizes == null) {
      // A failed measurement never shows old bars as current.
      children.add(
        SelectableText(
          errorText ?? 'The measurement gave no sizes.',
          style: PanelText.code.copyWith(color: PanelText.errorColor),
        ),
      );
    } else {
      final chip = result.chip;
      if (chip.arch != ChipArch.avr) {
        children.add(
          Text(
            'Your code only, without startup and libraries.',
            style: PanelText.secondary,
          ),
        );
        children.add(const SizedBox(height: 6));
      }
      children.add(
        _MemoryBar(
          label: 'Flash (code + data)',
          used: sizes.flash,
          total: chip.flashBytes,
        ),
      );
      children.add(const SizedBox(height: 8));
      children.add(
        _MemoryBar(
          label: 'RAM (static RAM: data + bss)',
          used: sizes.staticRam,
          total: chip.ramBytes,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  /// Names what changed: another file, another chip, or the same file edited.
  static String _outdatedText(
    MemoryController controller,
    MemorySnapshot snapshot,
    TabFile? tab,
  ) {
    if (snapshot.chip.id != controller.chip.id) {
      return 'OUTDATED: measured for ${snapshot.chip.name}.';
    }
    if (tab == null || !identical(snapshot.tab, tab)) {
      return 'OUTDATED: measured on ${snapshot.tab.fileName}.';
    }
    return 'OUTDATED: the code changed after this measurement.';
  }
}

/// One used/total bar with its label, bytes, percent and a word for the level.
class _MemoryBar extends StatelessWidget {
  const _MemoryBar({
    required this.label,
    required this.used,
    required this.total,
  });

  final String label;
  final int used;
  final int total;

  @override
  Widget build(BuildContext context) {
    final percent = total <= 0 ? 0.0 : used * 100 / total;
    final level = memoryLevelFor(percent);
    final colors = ThemeService.instance.colors;
    final fill = switch (level) {
      MemoryLevel.normal => colors.highlight,
      MemoryLevel.warning => ThemeService.warningCountColor,
      MemoryLevel.error => ThemeService.errorCountColor,
    };
    final word = switch (level) {
      MemoryLevel.normal => 'OK',
      MemoryLevel.warning => 'WARNING',
      MemoryLevel.error => percent > 100 ? 'DOES NOT FIT' : 'NEARLY FULL',
    };
    final shareOfBar = (percent / 100).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: PanelText.columnHeader),
        Text(
          '$used / $total bytes   ${percent.toStringAsFixed(1)} %   $word',
          style: PanelText.body,
        ),
        const SizedBox(height: 3),
        Container(
          height: 14,
          padding: const EdgeInsets.all(2),
          decoration: RetroBorder.sunken(
            backgroundColor: colors.editorBackground,
          ),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: shareOfBar,
            child: ColoredBox(color: fill),
          ),
        ),
      ],
    );
  }
}
