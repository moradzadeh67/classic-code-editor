import 'package:material_ui/material_ui.dart';

import '../../models/debugger_models.dart';
import '../../services/base_debugger.dart';
import '../../services/bytes_service.dart';
import '../../services/editor_settings_service.dart';
import '../../services/theme_service.dart';
import '../../utils/byte_view.dart';
import '../retro/panel_text.dart';
import '../retro/retro_border.dart';
import '../retro/retro_button.dart';
import 'watch_panel.dart' show kWatchFieldLabel;

/// The Bytes tab of the debugger sidebar: 64 bytes of memory at an expression
/// or address, as offset, hex and ASCII.
///
/// The request lives in [bytes] and the result in [debugger]. Bytes appear
/// only while the debugger is paused and only for the request it was given.
/// Addresses are those of this Mac's program, not of a chip. This panel never
/// attaches the service itself: the shell does, outside of build.
class BytesPanel extends StatefulWidget {
  /// Creates the Bytes tab for [debugger], showing the request of [bytes].
  const BytesPanel({super.key, required this.debugger, required this.bytes});

  /// The debugger that reads the memory.
  final BaseDebugger debugger;

  /// The expression, page offset and word size of the view.
  final BytesService bytes;

  @override
  State<BytesPanel> createState() => _BytesPanelState();
}

class _BytesPanelState extends State<BytesPanel> {
  /// Starts with the service's expression, so a tab switch shows the request
  /// that is really in effect.
  late final TextEditingController _controller = TextEditingController(
    text: widget.bytes.expression,
  );

  /// Shares the Watch field label so global shortcuts do not fire while a
  /// key is typed here.
  final FocusNode _focus = FocusNode(debugLabel: kWatchFieldLabel);

  @override
  void didUpdateWidget(covariant BytesPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bytes != widget.bytes) {
      _controller.text = widget.bytes.expression;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit(String text) => widget.bytes.show(text);

  @override
  Widget build(BuildContext context) {
    // Rule 8: theme- and font-size-dependent, so nothing here is const.
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.bytes,
        widget.debugger,
        ThemeService.instance,
        EditorSettingsService.instance,
      ]),
      builder: (context, _) {
        return Container(
          decoration: RetroBorder.sunken(
            backgroundColor: PanelText.debuggerBackground,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _inputRow(),
              _controlRow(),
              _labelRow(),
              Expanded(child: _body()),
            ],
          ),
        );
      },
    );
  }

  /// What the field takes: assembly has no expressions to evaluate.
  String get _what => widget.debugger.showsRegisters
      ? 'sp, x0, a label or 0x'
      : 'a variable, an expression or 0x';

  Widget _inputRow() {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Container(
        decoration: RetroBorder.sunken(
          backgroundColor: PanelText.debuggerField,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: TextField(
          key: const ValueKey<String>('bytes-expression'),
          controller: _controller,
          focusNode: _focus,
          style: PanelText.code,
          maxLines: 1,
          onSubmitted: _submit,
          decoration: InputDecoration(
            border: InputBorder.none,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 4),
            hintText: 'Enter $_what...',
            hintStyle: PanelText.secondary,
          ),
        ),
      ),
    );
  }

  /// Previous and next page, then the word size choice (1, 2 or 4).
  Widget _controlRow() {
    final service = widget.bytes;
    final hasRequest = service.expression.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
      child: Row(
        children: [
          RetroButton(
            key: const ValueKey<String>('bytes-previous'),
            height: 20,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
            onPressed: hasRequest ? service.previousPage : null,
            child: Text('<', style: PanelText.body),
          ),
          const SizedBox(width: 4),
          RetroButton(
            key: const ValueKey<String>('bytes-next'),
            height: 20,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
            onPressed: hasRequest ? service.nextPage : null,
            child: Text('>', style: PanelText.body),
          ),
          const Spacer(),
          Text('Word', style: PanelText.secondary),
          const SizedBox(width: 4),
          for (final size in const <int>[1, 2, 4]) ...[
            RetroButton(
              key: ValueKey<String>('bytes-word-$size'),
              isPressed: service.wordSize == size,
              height: 20,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
              onPressed: () => service.setWordSize(size),
              child: Text('$size', style: PanelText.body),
            ),
            const SizedBox(width: 2),
          ],
        ],
      ),
    );
  }

  /// States the memory model and the byte order, so the numbers are not
  /// mistaken for a chip's memory.
  Widget _labelRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
      child: Text(
        'Mac memory, little endian',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: PanelText.secondary,
      ),
    );
  }

  Widget _body() {
    final service = widget.bytes;
    final debugger = widget.debugger;

    if (!debugger.supportsBytes) {
      return _message('Bytes are not available for this language.');
    }
    if (service.expression.isEmpty) {
      return _message('Enter $_what... and press Enter.');
    }
    if (debugger.state != DebugState.paused) {
      return _message('Pause the program to read its memory.');
    }
    // The result belongs to the request the debugger was given. Until the two
    // match, nothing is shown.
    final synced =
        debugger.bytesExpression == service.expression &&
        debugger.bytesOffset == service.offset;
    final result = synced ? debugger.bytesResult : null;
    if (result == null) {
      return _message('No bytes read yet.');
    }

    final error = result.error;
    final address = formatByteAddress(result.address);
    final changed = debugger.changedByteIndexes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
          child: Text(
            'Start $address',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PanelText.code,
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
            child: Text(
              error,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: PanelText.error,
            ),
          ),
        if (result.bytes.isEmpty && error == null)
          _message('No bytes at this address.')
        else
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final rows = buildByteRows(
                  result,
                  changed: changed,
                  wordSize: service.wordSize,
                  bytesPerRow: _bytesPerRowFor(
                    constraints.maxWidth,
                    service.wordSize,
                  ),
                );
                return _dump(rows);
              },
            ),
          ),
      ],
    );
  }

  /// Horizontal padding of the dump (6 on each side).
  static const double _dumpPadding = 12;

  /// Eight bytes per row when a whole row fits in [availableWidth], otherwise
  /// four. Both are multiples of every word size.
  int _bytesPerRowFor(double availableWidth, int wordSize) {
    final fits =
        _rowWidth(kBytesPerRow, wordSize) <= availableWidth - _dumpPadding;
    return fits ? kBytesPerRow : kBytesPerRow ~/ 2;
  }

  /// The measured width of one row of [bytesPerRow] bytes: offset, hex words
  /// and ASCII. The widest glyphs stand in for every byte, as Menlo is
  /// monospaced.
  double _rowWidth(int bytesPerRow, int wordSize) {
    final groups = bytesPerRow ~/ wordSize;
    final hex = List<String>.filled(groups, 'F' * (2 * wordSize)).join(' ');
    final text = '+0000  $hex  ${'M' * bytesPerRow}';
    final painter = TextPainter(
      text: TextSpan(text: text, style: PanelText.code),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// The dump scrolls sideways only when even four bytes do not fit, so
  /// nothing overflows.
  Widget _dump(List<ByteRow> rows) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < rows.length; i++)
              Text.rich(
                _rowSpan(rows[i]),
                key: ValueKey<String>('bytes-row-$i'),
                maxLines: 1,
                softWrap: false,
              ),
          ],
        ),
      ),
    );
  }

  /// One row as offset, hex words and ASCII. A changed word or byte is bold
  /// and underlined on the title-bar color, so the mark does not depend on
  /// color alone.
  TextSpan _rowSpan(ByteRow row) {
    final plain = PanelText.code;
    final changed = plain.copyWith(
      fontWeight: FontWeight.bold,
      decoration: TextDecoration.underline,
      backgroundColor: PanelText.titleBarFill,
    );
    final offsetStyle = plain.copyWith(color: PanelText.secondaryColor);
    return TextSpan(
      children: [
        TextSpan(text: '${row.offsetLabel}  ', style: offsetStyle),
        for (var g = 0; g < row.groups.length; g++) ...[
          if (g > 0) TextSpan(text: ' ', style: plain),
          TextSpan(
            text: row.groups[g].hex,
            style: row.groups[g].changed ? changed : plain,
          ),
        ],
        TextSpan(text: '  ', style: plain),
        for (final cell in row.cells)
          TextSpan(
            text: asciiChar(cell.value ?? 0x3F),
            style: cell.changed ? changed : plain,
          ),
      ],
    );
  }

  Widget _message(String text) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          text,
          style: PanelText.secondary,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
