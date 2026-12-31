import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/dart_runner_service.dart';
import '../../services/editor_settings_service.dart';
import '../../services/theme_service.dart';
import '../retro/canvas_pattern.dart';
import '../retro/panel_text.dart';
import '../retro/retro_border.dart';
import '../retro/retro_button.dart';

class ConsolePanel extends StatefulWidget {
  final DartRunnerService dartRunnerService;
  final String? currentLanguage; // NEW: language badge info

  /// Opens the file that ran a memory check at [line] (the shell switches to
  /// its tab). Null keeps the memory-check bar inert.
  final void Function(String path, int line)? onOpenMemoryLine;

  const ConsolePanel({
    super.key,
    required this.dartRunnerService,
    this.currentLanguage,
    this.onOpenMemoryLine,
  });

  /// Whether [line] (trimmed) is one of the IDE's own Console messages
  /// (`[Running Dart...]`, `[Process exited with code: 0]`,
  /// `[C++ program exited ...]`), painted blue, rather than program output.
  ///
  /// They all open with `[`, a capitalised word and a space (or the closing
  /// bracket). Program output that merely *looks* bracketed — a printed list
  /// such as `[4, 16, 36]`, `[Apple, Banana]` or `[]` — does not, so it stays
  /// green like every other output line. `[lldb ...]` is the one IDE message
  /// that starts lower-case.
  static bool isIdeStatusLine(String line) =>
      line.endsWith(']') && _ideStatusShape.hasMatch(line);

  static final RegExp _ideStatusShape = RegExp(
    r'^\[(?:[A-Z][A-Za-z0-9+]*|lldb)[ \]]',
  );

  @override
  State<ConsolePanel> createState() => _ConsolePanelState();
}

class _ConsolePanelState extends State<ConsolePanel> {
  final List<String> _outputLines = [];
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _inputController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  StreamSubscription<String>? _subscription;
  StreamSubscription<void>? _clearSubscription;

  @override
  void initState() {
    super.initState();
    debugPrint('ConsolePanel initState, listening to outputStream...');

    _subscription = widget.dartRunnerService.outputStream.listen((line) {
      debugPrint('ConsolePanel received: $line');
      if (!mounted) return;
      setState(() {
        _outputLines.add(line);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
        }
      });
    });

    // A new run wipes the previous program's output (and its banner) first.
    _clearSubscription = widget.dartRunnerService.clearStream.listen((_) {
      if (!mounted) return;
      setState(_outputLines.clear);
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _clearSubscription?.cancel();
    _scrollController.dispose();
    _inputController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  Color _getLineColor(String line) {
    final trimmed = line.trim();
    final dark = ThemeService.instance.colors.dark;

    // User input echo line
    if (trimmed.startsWith('> ')) {
      // Navy blue for user input.
      return dark ? const Color(0xFF00E5FF) : const Color(0xFF0000CC);
    }

    // Error / exception line
    if (trimmed.toLowerCase().contains('error') ||
        trimmed.toLowerCase().contains('exception') ||
        trimmed.toLowerCase().contains('failed') ||
        trimmed.startsWith('[Process exited with code: 1]') ||
        trimmed.startsWith('[Process exited with code: 254]')) {
      return PanelText.errorColor;
    }

    // System / Status / Compilation message line
    if (ConsolePanel.isIdeStatusLine(trimmed)) {
      // Blue for system status messages.
      return dark ? const Color(0xFF45AAFF) : const Color(0xFF0055CC);
    }

    // Normal program output - Richer, bolder green
    return dark ? const Color(0xFFCCFF00) : const Color(0xFF006600);
  }

  /// The memory-check summary above the output: `Memory check: kind, line N`.
  /// A click opens that line when the report has one.
  Widget _buildMemoryBar() {
    return ListenableBuilder(
      listenable: widget.dartRunnerService,
      builder: (context, _) {
        final summary = widget.dartRunnerService.memoryReport;
        if (summary == null) return const SizedBox.shrink();
        final path = widget.dartRunnerService.memoryReportPath;
        final line = summary.line;
        final onOpen = widget.onOpenMemoryLine;
        void Function()? open;
        if (line != null && path != null && onOpen != null) {
          open = () => onOpen(path, line);
        }
        final label = Text(
          'Memory check: ${summary.text}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: PanelText.error.copyWith(fontWeight: FontWeight.bold),
        );
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: RetroBorder.sunken(
              backgroundColor: ThemeService.instance.colors.editorBackground,
            ),
            child: open == null
                ? label
                : MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: open,
                      child: label,
                    ),
                  ),
          ),
        );
      },
    );
  }

  void _copyAll() {
    final text = _outputLines.join('\n');
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied to clipboard', style: PanelText.body)),
    );
  }

  void _copyErrors() {
    final errors = _outputLines
        .where((line) {
          final trimmed = line.trim().toLowerCase();
          return trimmed.contains('error') ||
              trimmed.contains('fatal') ||
              trimmed.contains('exception') ||
              _getLineColor(line) == PanelText.errorColor;
        })
        .join('\n');
    Clipboard.setData(
      ClipboardData(text: errors.isNotEmpty ? errors : 'No errors found'),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Errors copied', style: PanelText.body)),
    );
  }

  /// Cmd/Ctrl + mouse wheel resizes the console text.
  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final keyboard = HardwareKeyboard.instance;
    if (!keyboard.isMetaPressed && !keyboard.isControlPressed) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      final settings = EditorSettingsService.instance;
      if (event.scrollDelta.dy < 0) {
        settings.increaseConsole();
      } else if (event.scrollDelta.dy > 0) {
        settings.decreaseConsole();
      }
    });
  }

  /// A header button label. The hand-drawn frames leave it sitting low, so
  /// there it is lifted by [lift] px.
  Widget _headerLabel(String text, {double lift = 2}) => Transform.translate(
    offset: ThemeService.instance.colors.frame.isBrutalist
        ? Offset(0, -lift)
        : Offset.zero,
    child: Text(text, style: PanelText.body),
  );

  @override
  Widget build(BuildContext context) {
    // Rule 8: the font size is live state, so nothing below may be const.
    return ListenableBuilder(
      listenable: Listenable.merge([
        ThemeService.instance,
        EditorSettingsService.instance,
      ]),
      builder: (context, _) => _buildPanel(context),
    );
  }

  Widget _buildPanel(BuildContext context) {
    final settings = EditorSettingsService.instance;
    final bump = ThemeService.instance.colors.consoleTextBump;
    final outputSize = settings.consoleFontSize + bump;
    final inputSize =
        (settings.consoleFontSize - 1).clamp(
          EditorSettingsService.minFontSize,
          EditorSettingsService.maxFontSize,
        ) +
        bump;
    // Larger labels need taller boxes to stay clear of the hand-drawn lines.
    final buttonHeight = kRetroHeaderButtonHeight + 4 * bump;
    // The chalk frames and shadows need more air between the buttons.
    final buttonGap = ThemeService.instance.colors.frame.chalk ? 3.0 : 0.0;
    return Container(
      decoration: RetroBorder.panel(
        backgroundColor:
            ThemeService.instance.colors.innerFill ??
            ThemeService.instance.uiColors['panel'],
        // The chalk board keeps this one frame without a shadow.
        flat: ThemeService.instance.colors.frame.chalk,
      ),
      padding: const EdgeInsets.all(4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ColoredBox(
            color:
                ThemeService.instance.colors.consoleHeader ??
                const Color(0x00000000),
            child: Padding(
              // A colored title band gets some room around its content.
              padding: ThemeService.instance.colors.consoleHeader == null
                  ? EdgeInsets.zero
                  : EdgeInsets.fromLTRB(
                      3,
                      ThemeService.instance.colors.solidShadows ? 4 : 2,
                      0,
                      // 4 below on both banded themes (Quest, Neon Concrete).
                      4,
                    ),
              // A `Wrap` rather than a scrolling `Row`: the panel can be
              // dragged very narrow and the three buttons have no way to
              // shrink, so they move to a second line instead of being
              // clipped (a scroll view also cut their shadows).
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: 4,
                  children: [
                    Text(
                      'Console',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PanelText.title.copyWith(
                        color:
                            ThemeService.instance.colors.consoleHeaderText ??
                            PanelText.titleColor,
                      ),
                    ),
                    Wrap(
                      spacing: 4 + buttonGap,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        RetroButton(
                          shadow: true,
                          shadowColor:
                              ThemeService.instance.colors.consoleHeaderShadow,
                          height: buttonHeight,
                          onPressed: _copyAll,
                          child: _headerLabel('Copy All'),
                        ),
                        RetroButton(
                          shadow: true,
                          shadowColor:
                              ThemeService.instance.colors.consoleHeaderShadow,
                          height: buttonHeight,
                          onPressed: _copyErrors,
                          child: _headerLabel('Copy Errors'),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: RetroButton(
                            shadow: true,
                            shadowColor: ThemeService
                                .instance
                                .colors
                                .consoleHeaderShadow,
                            height: buttonHeight,
                            onPressed: () {
                              setState(() {
                                _outputLines.clear();
                              });
                            },
                            child: _headerLabel('Clear'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          _buildMemoryBar(),
          Expanded(
            child: Listener(
              onPointerSignal: _onPointerSignal,
              child: Container(
                decoration: RetroBorder.sunken(
                  backgroundColor:
                      ThemeService.instance.colors.editorBackground,
                ),
                child: CustomPaint(
                  painter: CanvasPatternPainter(
                    pattern: ThemeService.instance.colors.consolePattern,
                    color: ThemeService.instance.colors.dotColor,
                    cell: kDotSpacing,
                    origin: const Offset(7, 7),
                    scroll: _scrollController,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: ListView.builder(
                      controller: _scrollController,
                      itemCount: _outputLines.length,
                      itemBuilder: (context, index) {
                        final line = _outputLines[index];
                        final textColor = _getLineColor(line);

                        return Container(
                          constraints: const BoxConstraints(
                            minHeight: PanelText.minRowHeight,
                          ),
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          child: SelectableText(
                            line,
                            style: TextStyle(
                              fontSize: outputSize,
                              fontFamily: 'Courier New',
                              color: textColor,
                              // Program output is w600; the blue `[Running ...]` /
                              // `[Compiling ...]` guide lines were the only normal
                              // weight text and read as washed out, so they sit one
                              // step up (w500) - enough to be legible, still lighter
                              // than the output they introduce.
                              fontWeight: line.trim().startsWith('> ')
                                  ? FontWeight.bold
                                  : (!ConsolePanel.isIdeStatusLine(line.trim())
                                        ? FontWeight.w600
                                        : FontWeight.w500),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          // Interactive Stdin Input Bar
          ListenableBuilder(
            listenable: widget.dartRunnerService,
            builder: (context, _) {
              // A Run process or a C/C++ debug session waiting for stdin.
              final isRunning = widget.dartRunnerService.acceptsInput;
              final colors = ThemeService.instance.colors;
              final flat = colors.frame.isBrutalist
                  ? colors.editorBackground
                  : null;
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: RetroBorder.sunken(
                  backgroundColor: isRunning
                      ? (flat ?? const Color(0xFFEDEDED))
                      : (flat ?? const Color(0xFFDFDFDF)),
                ),
                child: Row(
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 80),
                      child: Text(
                        'Input > ',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PanelText.body.copyWith(
                          fontWeight: FontWeight.bold,
                          color: isRunning
                              ? (colors.dark
                                    ? colors.selection
                                    : const Color(0xFF0000CC))
                              : PanelText.secondaryColor,
                        ),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        focusNode: _inputFocusNode,
                        enabled: isRunning,
                        style: TextStyle(
                          fontSize: inputSize,
                          fontFamily: 'Courier New',
                          color: colors.editorText,
                        ),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                          hintText: isRunning
                              ? 'Type input for stdin and press Enter...'
                              : 'Program is not running',
                          hintStyle: PanelText.secondary,
                        ),
                        onSubmitted: (value) {
                          if (value.isNotEmpty && isRunning) {
                            widget.dartRunnerService.sendInput(value);
                            _inputController.clear();
                            _inputFocusNode.requestFocus();
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 4),
                    RetroButton(
                      shadow: true,
                      height: buttonHeight,
                      onPressed: isRunning
                          ? () {
                              final value = _inputController.text;
                              if (value.isNotEmpty) {
                                widget.dartRunnerService.sendInput(value);
                                _inputController.clear();
                                _inputFocusNode.requestFocus();
                              }
                            }
                          : null,
                      child: _headerLabel('Send', lift: 1),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
