import 'package:material_ui/material_ui.dart';

import '../../models/chip_profile.dart';
import '../../services/chip_memory_service.dart';
import '../../services/theme_service.dart';
import '../../utils/c_heap_calls.dart';
import '../../utils/struct_layout.dart';
import '../retro/panel_text.dart';
import 'memory_style.dart';

/// The three sections under the symbol lists of a successful measurement: the
/// stack per function, the heap calls and the struct layouts.
///
/// [onGoToLine] is `null` unless the result is current, so the rows stay inert
/// for an outdated measurement.
class MemorySections extends StatelessWidget {
  /// Creates the sections for [result], measured on [content].
  const MemorySections({
    super.key,
    required this.result,
    required this.content,
    this.onGoToLine,
  });

  /// The successful measurement shown.
  final ChipMeasurement result;

  /// The measured text, used to find heap calls.
  final String content;

  /// Jumps the editor to a line; `null` keeps the rows inert.
  final void Function(int line)? onGoToLine;

  /// How many functions the stack list shows.
  static const int _maxStackRows = 20;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [..._stackSection(), ..._heapSection(), ..._structSection()],
    );
  }

  /// Largest stack frames first; left out when there are none.
  List<Widget> _stackSection() {
    final usages = [...result.stack]
      ..sort((a, b) => b.bytes.compareTo(a.bytes));
    if (usages.isEmpty) return <Widget>[];
    final chip = result.chip;
    return <Widget>[
      _gap,
      _header('Stack per function'),
      Text(
        'One call each, not the deepest call chain. Interrupts come on top.',
        style: PanelText.secondary,
      ),
      for (final usage in usages.take(_maxStackRows))
        _ClickRow(
          onTap: usage.file == result.sourceName && onGoToLine != null
              ? () => onGoToLine!(usage.line)
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      usage.function,
                      style: PanelText.code,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      usage.kind,
                      style: PanelText.secondary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('${usage.bytes} B', style: PanelText.body, maxLines: 1),
                ],
              ),
              if (_stackMarks(usage, chip) case final marks
                  when marks.isNotEmpty)
                Text(marks.join('  '), style: PanelText.error),
            ],
          ),
        ),
    ];
  }

  /// Warnings for one frame: a dynamic frame, or one above a tenth of the RAM.
  static List<String> _stackMarks(StackUsage usage, ChipProfile chip) => [
    if (usage.kind.contains('dynamic')) 'DYNAMIC',
    if (usage.bytes > chip.ramBytes / 10) 'OVER 10% OF RAM',
  ];

  /// Heap calls of the measured text; always shown, with a note when empty.
  List<Widget> _heapSection() {
    final name = result.sourceName ?? '';
    final calls = findHeapCalls(
      content,
      cpp: !name.toLowerCase().endsWith('.c'),
    );
    return <Widget>[
      _gap,
      _header('Heap calls'),
      Text(
        'Small chips avoid the heap: little RAM fragments quickly and an '
        'allocation can fail at run time.',
        style: PanelText.secondary,
      ),
      if (calls.isEmpty) Text('None in this file.', style: PanelText.secondary),
      for (final call in calls)
        _ClickRow(
          onTap: onGoToLine == null ? null : () => onGoToLine!(call.line),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  call.name,
                  style: PanelText.code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Text('line ${call.line}', style: PanelText.body, maxLines: 1),
            ],
          ),
        ),
    ];
  }

  /// Struct layouts, which depend on the chip: none on AVR, not read on
  /// ESP32, and from the ARM build otherwise.
  List<Widget> _structSection() {
    final head = <Widget>[_gap, _header('Struct layout')];
    final arch = result.chip.arch;
    if (arch == ChipArch.avr) {
      return <Widget>[
        ...head,
        Text(
          'No padding on this 8-bit chip: members follow each other.',
          style: PanelText.secondary,
        ),
      ];
    }
    if (arch == ChipArch.xtensa) {
      return <Widget>[
        ...head,
        Text('Not available for ESP32.', style: PanelText.secondary),
      ];
    }

    final note = result.structNote;
    return <Widget>[
      ...head,
      if (note != null) Text(note, style: PanelText.secondary),
      if (result.structs.isEmpty && note == null)
        Text('No struct in this file.', style: PanelText.secondary),
      for (final report in result.structs) ...[
        const SizedBox(height: 4),
        _structTitle(report.layout),
        Text(
          report.sortedSize == null
              ? 'Ordered size not computed.'
              : 'Ordered by size: ${report.sortedSize} bytes '
                    '(saves ${report.layout.size - report.sortedSize!})',
          style: PanelText.body,
        ),
        for (final entry in report.layout.entries) _entryRow(entry),
      ],
    ];
  }

  Widget _structTitle(StructLayout layout) => Text(
    '${layout.name}: ${layout.size} bytes, '
    '${layout.holeBytes} bytes of holes',
    style: MemoryStyle.headingText,
  );

  /// One member, hole or padding: offset, size and text, indented by depth.
  Widget _entryRow(StructEntry entry) {
    final warn = entry.kind != StructEntryKind.member;
    final style = warn
        ? PanelText.code.copyWith(color: ThemeService.warningCountColor)
        : PanelText.code;
    return Padding(
      padding: EdgeInsets.only(left: entry.depth * 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 36, child: Text('${entry.offset}', style: style)),
          SizedBox(width: 36, child: Text('${entry.size}', style: style)),
          const SizedBox(width: 6),
          Expanded(child: Text(entry.text, style: style)),
        ],
      ),
    );
  }

  static const Widget _gap = SizedBox(height: 8);

  static Widget _header(String text) =>
      Text(text, style: MemoryStyle.headingText);
}

/// A row that jumps on click when [onTap] is set and is inert otherwise.
class _ClickRow extends StatelessWidget {
  const _ClickRow({required this.onTap, required this.child});

  /// Called on a click; `null` keeps the row inert.
  final VoidCallback? onTap;

  /// The row content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tap = onTap;
    if (tap == null) return child;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tap,
        child: child,
      ),
    );
  }
}
