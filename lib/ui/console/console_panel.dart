import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/dart_runner_service.dart';
import '../../services/editor_settings_service.dart';
import '../../services/theme_service.dart';
import '../retro/retro_border.dart';
import '../retro/canvas_pattern.dart';
import '../retro/retro_button.dart';
import '../retro/retro_theme.dart';

class ConsolePanel extends StatefulWidget {
  final DartRunnerService dartRunnerService;
  final String? currentLanguage; // NEW: language badge info

  const ConsolePanel({
    super.key,
    required this.dartRunnerService,
    this.currentLanguage,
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
      return Colors.red;
    }

    // System / Status / Compilation message line
    if (ConsolePanel.isIdeStatusLine(trimmed)) {
      // Blue for system status messages.
      return dark ? const Color(0xFF45AAFF) : const Color(0xFF0055CC);
    }

    // Normal program output - Richer, bolder green
    return dark ? const Color(0xFFCCFF00) : const Color(0xFF006600);
  }

  void _copyAll() {
    final text = _outputLines.join('\n');
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Copied to clipboard',
          style: TextStyle(fontFamily: 'Tahoma', fontSize: 11),
        ),
      ),
    );
  }

  void _copyErrors() {
    final errors = _outputLines
        .where((line) {
          final trimmed = line.trim().toLowerCase();
          return trimmed.contains('error') ||
              trimmed.contains('fatal') ||
              trimmed.contains('exception') ||
              _getLineColor(line) == Colors.red;
        })
        .join('\n');
    Clipboard.setData(
      ClipboardData(text: errors.isNotEmpty ? errors : 'No errors found'),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Errors copied',
          style: TextStyle(fontFamily: 'Tahoma', fontSize: 11),
        ),
      ),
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
    child: Text(
      text,
      // A button's own 12, plus the theme's extra.
      style: TextStyle(
        fontSize: 12 + ThemeService.instance.colors.consoleTextBump,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    // Rule 8: the font size is live state, so nothing below may be const.
    return ListenableBuilder(
      listenable: EditorSettingsService.instance,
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
              child: Row(
                children: [
                  Text(
                    'Console',
                    style: RetroTheme.heading(
                      TextStyle(
                        fontSize: 13 + bump,
                        fontWeight: FontWeight.bold,
                        color:
                            ThemeService.instance.colors.consoleHeaderText ??
                            ThemeService.instance.uiColors['text'],
                      ),
                    ),
                  ),
                  const Spacer(),
                  RetroButton(
                    shadow: true,
                    shadowColor:
                        ThemeService.instance.colors.consoleHeaderShadow,
                    height: buttonHeight,
                    onPressed: _copyAll,
                    child: _headerLabel('Copy All'),
                  ),
                  SizedBox(width: 4 + buttonGap),
                  RetroButton(
                    shadow: true,
                    shadowColor:
                        ThemeService.instance.colors.consoleHeaderShadow,
                    height: buttonHeight,
                    onPressed: _copyErrors,
                    child: _headerLabel('Copy Errors'),
                  ),
                  SizedBox(width: 8 + buttonGap),
                  RetroButton(
                    shadow: true,
                    shadowColor:
                        ThemeService.instance.colors.consoleHeaderShadow,
                    height: buttonHeight,
                    onPressed: () {
                      setState(() {
                        _outputLines.clear();
                      });
                    },
                    child: _headerLabel('Clear'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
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

                        return Padding(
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
                    Text(
                      'Input > ',
                      style: TextStyle(
                        fontSize: inputSize,
                        fontFamily: 'Courier New',
                        fontWeight: FontWeight.bold,
                        color: isRunning
                            ? (colors.dark
                                  ? colors.selection
                                  : const Color(0xFF0000CC))
                            : const Color(0xFF808080),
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
                          hintStyle: TextStyle(
                            fontSize: 11 + bump,
                            fontFamily: 'Courier New',
                            color: Color(0xFFA0A0A0),
                          ),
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
