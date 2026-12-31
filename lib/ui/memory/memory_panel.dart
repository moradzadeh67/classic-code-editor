import 'package:material_ui/material_ui.dart';

import '../../models/chip_profile.dart';
import '../../models/tab_file.dart';
import '../../services/chip_memory_service.dart';
import '../../services/editor_settings_service.dart';
import '../../services/file_service.dart';
import '../../services/memory_controller.dart';
import '../../services/theme_service.dart';
import '../../utils/chip_symbols.dart';
import '../retro/panel_text.dart';
import '../retro/retro_border.dart';
import '../retro/retro_button.dart';
import 'memory_sections.dart';
import 'memory_style.dart';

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
  MemoryPanel({
    super.key,
    required this.controller,
    required this.fileService,
    this.onGoToLine,
  });

  /// Holds the chip, the last result and the running state.
  final MemoryController controller;

  /// The open tabs; the active one is measured.
  final FileService fileService;

  /// Jumps the editor to a line; a click on one of the user's symbol rows calls
  /// it. Null keeps the rows inert.
  final void Function(int line)? onGoToLine;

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
              // A frame around the name and its arrow, so the pair reads as
              // one drop-down list and not as a title.
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: RetroBorder.sunken(
                  backgroundColor: MemoryStyle.current.box,
                ),
                child: DropdownButton<String>(
                  key: const Key('memory-chip-picker'),
                  value: chip.id,
                  isExpanded: true,
                  isDense: true,
                  borderRadius: BorderRadius.zero,
                  underline: const SizedBox.shrink(),
                  style: PanelText.body,
                  dropdownColor: MemoryStyle.current.box,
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
              ),
              const SizedBox(height: 4),
              RetroButton(
                key: const Key('memory-measure'),
                height: MemoryStyle.buttonHeight,
                faceColor: MemoryStyle.current.button,
                onPressed: measuring
                    ? null
                    : () => controller.measure(fileService.activeTab),
                child: Text(
                  measuring ? 'Measuring...' : 'Measure',
                  style: PanelText.body.copyWith(
                    fontSize: PanelText.body.fontSize! + 1,
                    fontWeight: FontWeight.bold,
                    color: MemoryStyle.buttonText,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: DecoratedBox(
                  decoration: RetroBorder.sunken(
                    backgroundColor: MemoryStyle.current.box,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: SingleChildScrollView(
                      child: _Results(
                        controller: controller,
                        tab: tab,
                        onGoToLine: onGoToLine,
                      ),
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
  const _Results({
    required this.controller,
    required this.tab,
    required this.onGoToLine,
  });

  final MemoryController controller;
  final TabFile? tab;
  final void Function(int line)? onGoToLine;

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
      children.addAll(_symbolGroups(result, tab));
      children.add(
        MemorySections(
          result: result,
          content: snapshot.content,
          onGoToLine: controller.isCurrent(tab) ? onGoToLine : null,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  /// The two symbol groups under the bars: the user's own symbols (clickable
  /// while the result is current) and the runtime, libraries and headers. An
  /// empty group is left out.
  List<Widget> _symbolGroups(ChipMeasurement result, TabFile? tab) {
    final sourceName = result.sourceName;
    bool isOwn(ChipSymbol symbol) =>
        sourceName != null && symbol.file == sourceName;
    final own = result.symbols.where(isOwn).take(kMemoryOwnSymbolRows).toList();
    final other = result.symbols
        .where((symbol) => !isOwn(symbol))
        .take(kMemoryOtherSymbolRows)
        .toList();
    // Only a current result may jump the editor or claim a hint about the text.
    final liveTab = controller.isCurrent(tab) ? tab : null;

    final widgets = <Widget>[];
    if (own.isNotEmpty) {
      widgets.add(const SizedBox(height: 8));
      widgets.add(Text('Largest in your file', style: MemoryStyle.headingText));
      for (final symbol in own) {
        final section = sectionOf(symbol.type);
        final line = symbol.line;
        final hint =
            liveTab != null &&
                section == ChipSection.initialized &&
                // C only: C++ can write through a reference (`int &r = n`,
                // `cin >> n`) that the check cannot see.
                sourceName!.toLowerCase().endsWith('.c') &&
                isNeverWritten(liveTab.content, symbol.name)
            ? _neverWrittenHint(result.chip.arch)
            : null;
        widgets.add(
          _SymbolRow(
            symbol: symbol,
            section: section,
            hint: hint,
            onTap: liveTab != null && onGoToLine != null && line != null
                ? () => onGoToLine!(line)
                : null,
          ),
        );
      }
    }
    if (other.isNotEmpty) {
      widgets.add(const SizedBox(height: 8));
      widgets.add(
        Text('Runtime, libraries and headers', style: MemoryStyle.headingText),
      );
      for (final symbol in other) {
        widgets.add(
          _SymbolRow(symbol: symbol, section: sectionOf(symbol.type)),
        );
      }
    }
    return widgets;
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

/// How many of the user's own symbols the Memory tab lists.
const int kMemoryOwnSymbolRows = 20;

/// How many runtime, library and header symbols the Memory tab lists.
const int kMemoryOtherSymbolRows = 10;

/// Hint for a variable in RAM that the code never writes, per chip architecture.
String _neverWrittenHint(ChipArch arch) => arch == ChipArch.avr
    ? 'Never written here: PROGMEM would keep it out of RAM (read it with pgm_read_*).'
    : 'Never written here: const would keep it out of RAM.';

/// One symbol row: the name (cut with an ellipsis), the section word and the
/// size in bytes, with an optional hint line under it. A row with [onTap] gets
/// the click cursor.
class _SymbolRow extends StatelessWidget {
  const _SymbolRow({
    required this.symbol,
    required this.section,
    this.hint,
    this.onTap,
  });

  /// The symbol shown.
  final ChipSymbol symbol;

  /// Its section, shown as a word.
  final ChipSection section;

  /// Secondary line under the row, or `null` for none.
  final String? hint;

  /// Called on a click; `null` keeps the row inert.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: PanelText.minRowHeight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  symbol.name,
                  style: PanelText.code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Text(section.name, style: PanelText.secondary, maxLines: 1),
              const SizedBox(width: 6),
              Text('${symbol.size} B', style: PanelText.body, maxLines: 1),
            ],
          ),
          if (hint != null) Text(hint!, style: PanelText.secondary),
        ],
      ),
    );
    final tap = onTap;
    if (tap == null) return row;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tap,
        child: row,
      ),
    );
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
    final fill = switch (level) {
      MemoryLevel.normal => MemoryStyle.current.fill,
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
        Text(label, style: MemoryStyle.headingText),
        Text(
          '$used / $total bytes   ${percent.toStringAsFixed(1)} %   $word',
          style: PanelText.body,
        ),
        const SizedBox(height: 3),
        Container(
          height: 14,
          padding: const EdgeInsets.all(2),
          decoration: RetroBorder.sunken(
            backgroundColor: MemoryStyle.current.track,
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
