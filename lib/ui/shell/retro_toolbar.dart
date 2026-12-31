import 'package:material_ui/material_ui.dart';

import '../../services/dart_runner_service.dart';
import '../../services/file_service.dart';
import '../../services/analyzer_service.dart';
import '../../services/theme_service.dart';
import '../../services/window_pin_service.dart';
import '../../services/base_debugger.dart';
import '../../services/debug_animator.dart';
import '../../models/debugger_models.dart';
import '../../models/language_config.dart';
import '../retro/pin_icon.dart';
import '../retro/retro_border.dart';
import '../retro/retro_separator.dart';
import '../retro/retro_colors.dart';
import '../retro/retro_toolbar_icons.dart';
import '../debugger/live_values_controller.dart';
import 'theme_menu.dart';

class RetroToolbar extends StatelessWidget {
  final VoidCallback? onNew;
  final VoidCallback? onOpen;
  final VoidCallback? onSave;
  final VoidCallback? onAnalyze;
  final VoidCallback? onRun;
  final VoidCallback? onStop;

  /// Edit buttons; each runs the same action as its keyboard shortcut.
  final VoidCallback? onUndo;
  final VoidCallback? onRedo;
  final VoidCallback? onCut;
  final VoidCallback? onCopy;
  final VoidCallback? onPaste;
  final BaseDebugger? debugger;

  /// Drives `Animate` (slow-motion Step Into); null hides the button.
  final DebugAnimator? animator;

  /// Opens / closes the Live Values pane (works with any debug session, not
  /// only Animate); null hides the button.
  final LiveValuesController? liveValues;

  final FileService? fileService;
  final AnalyzerService? analyzerService;
  final DartRunnerService? dartRunnerService;

  const RetroToolbar({
    super.key,
    this.onNew,
    this.onOpen,
    this.onSave,
    this.onAnalyze,
    this.onRun,
    this.onStop,
    this.onUndo,
    this.onRedo,
    this.onCut,
    this.onCopy,
    this.onPaste,
    this.debugger,
    this.animator,
    this.liveValues,
    this.fileService,
    this.analyzerService,
    this.dartRunnerService,
  });

  @override
  Widget build(BuildContext context) {
    final newCallback =
        onNew ??
        () {
          debugPrint('New button clicked');
          fileService?.createNewFile();
        };
    final openCallback = onOpen ?? () => fileService?.openFile();
    final saveCallback =
        onSave ?? () => fileService?.saveFile(fileService?.fileContent ?? '');
    final analyzeCallback =
        onAnalyze ??
        () {
          final path = fileService?.currentFilePath;
          if (path != null) {
            analyzerService?.analyzeFile(path);
          }
        };
    final runCallback =
        onRun ??
        () async {
          await dartRunnerService?.beforeRun?.call();
          final path = fileService?.currentFilePath;
          final content =
              fileService?.activeTab?.content ?? fileService?.fileContent ?? '';
          if (content.isEmpty) {
            debugPrint('No code to run');
            return;
          }
          debugPrint('Run button clicked, executing code...');
          // The active tab's own selection, so another tab's dropdown value
          // can never leak into this buffer.
          dartRunnerService?.runCode(
            path,
            content,
            preferredLanguage:
                fileService?.activeTab?.languageOverride ?? 'Auto',
          );
        };
    final stopCallback =
        onStop ??
        () {
          debugPrint('Stop button clicked');
          dartRunnerService?.stopExecution();
          debugger?.stopDebugging();
        };

    // 28px tall ≈ Delphi 6 toolbar (22px buttons + borders/padding). No
    // vertical padding; the 2px border leaves a 24px content region.
    return ListenableBuilder(
      listenable: Listenable.merge([
        ?debugger,
        ?animator,
        ?liveValues,
        ThemeService.instance,
        WindowPinService.instance,
      ]),
      builder: (context, _) {
        final isDebugging = debugger?.state != DebugState.inactive;
        final animating = animator?.isAnimating ?? false;
        // A pencil or chalk theme spreads its buttons a little more: their
        // hand-drawn frames and shadows would otherwise run together.
        final frame = ThemeService.instance.colors.frame;
        final extra = frame.pencilFill || frame.chalk ? 3.0 : 0.0;
        final animateButton =
            animator != null && debugger != null && debugger!.supportsAnimation
            ? <Widget>[
                SizedBox(width: 3 + extra),
                _toolbarButton(
                  iconType: animating
                      ? RetroToolbarIconType.pauseAnimation
                      : RetroToolbarIconType.animate,
                  tooltip: animating ? 'Pause Animation' : 'Animate',
                  onPressed: animating
                      ? animator!.pause
                      : () => animator!.start(
                          debugger!,
                          startSession: () =>
                              _startDebugSession(animated: true),
                        ),
                ),
              ]
            : const <Widget>[];

        // A top shade gets its own height, so it takes no room from the rest.
        final shade = ThemeService.instance.colors.toolbarTopShade;
        final shadeHeight = shade == null ? 0.0 : 3.0;

        return Container(
          // The chalk board's toolbar is roomier, with room below for the chalk
          // shadows.
          height: ThemeService.instance.colors.frame.chalk
              ? 43
              // Room for the buttons' shadows without shrinking their faces.
              : ThemeService.instance.colors.frame.shadowsOnRequest
              ? 39
              : 35 + shadeHeight,
          color:
              ThemeService.instance.colors.toolbarColor ?? RetroColors.chrome,
          foregroundDecoration: shade == null
              ? null
              : BoxDecoration(
                  border: Border(
                    top: BorderSide(color: shade, width: shadeHeight),
                  ),
                ),
          // Uneven on purpose: the panel layout below adds its own 2px top
          // padding, while the menu bar's dark bottom edge above eats one.
          // 4 above + 1 below leaves the buttons a visible 3px from both
          // lines (measured in the running app).
          padding:
              (ThemeService.instance.colors.frame.chalk
                      ? const EdgeInsets.fromLTRB(4, 6, 4, 7)
                      : const EdgeInsets.fromLTRB(4, 4, 4, 1))
                  .add(
                    EdgeInsets.only(
                      left: ThemeService.instance.colors.leftInset,
                      top: shadeHeight,
                    ),
                  ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The button strip scrolls sideways when the window is
              // narrower than all the buttons; the theme button stays pinned
              // to the right.
              Expanded(
                child: SingleChildScrollView(
                  key: const ValueKey<String>('toolbar-scroll'),
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _toolbarButton(
                        iconType: RetroToolbarIconType.newFile,
                        tooltip: 'New File',
                        onPressed: newCallback,
                      ),
                      SizedBox(width: 3 + extra),
                      _toolbarButton(
                        iconType: RetroToolbarIconType.open,
                        tooltip: 'Open File',
                        onPressed: openCallback,
                      ),
                      SizedBox(width: 3 + extra),
                      _toolbarButton(
                        iconType: RetroToolbarIconType.save,
                        tooltip: 'Save File',
                        onPressed: saveCallback,
                      ),
                      SizedBox(width: 3 + extra),
                      _toolbarButton(
                        iconType: RetroToolbarIconType.analyze,
                        tooltip: 'Analyze Code',
                        onPressed: analyzeCallback,
                      ),
                      SizedBox(width: 5 + extra),
                      _buildSeparator(),
                      SizedBox(width: 5 + extra),
                      _toolbarButton(
                        iconType: RetroToolbarIconType.cut,
                        tooltip: 'Cut',
                        onPressed: onCut,
                      ),
                      SizedBox(width: 3 + extra),
                      _toolbarButton(
                        iconType: RetroToolbarIconType.copy,
                        tooltip: 'Copy',
                        onPressed: onCopy,
                      ),
                      SizedBox(width: 3 + extra),
                      _toolbarButton(
                        iconType: RetroToolbarIconType.paste,
                        tooltip: 'Paste',
                        onPressed: onPaste,
                      ),
                      SizedBox(width: 5 + extra),
                      _buildSeparator(),
                      SizedBox(width: 5 + extra),
                      _toolbarButton(
                        iconType: RetroToolbarIconType.undo,
                        tooltip: 'Undo',
                        onPressed: onUndo,
                      ),
                      SizedBox(width: 3 + extra),
                      _toolbarButton(
                        iconType: RetroToolbarIconType.redo,
                        tooltip: 'Redo',
                        onPressed: onRedo,
                      ),
                      SizedBox(width: 5 + extra),
                      _buildSeparator(),
                      SizedBox(width: 5 + extra),
                      _toolbarButton(
                        iconType: RetroToolbarIconType.run,
                        tooltip: 'Run Code',
                        onPressed: runCallback,
                      ),
                      SizedBox(width: 3 + extra),
                      _toolbarButton(
                        iconType: RetroToolbarIconType.stop,
                        tooltip: 'Stop Execution',
                        onPressed: stopCallback,
                      ),
                      SizedBox(width: 5 + extra),
                      _buildSeparator(),
                      SizedBox(width: 5 + extra),
                      // Debug buttons
                      if (debugger != null) ...[
                        if (!isDebugging)
                          _toolbarButton(
                            iconType: RetroToolbarIconType.debug,
                            tooltip: 'Start Debugging',
                            onPressed: () => _startDebugSession(),
                          )
                        else ...[
                          // Any manual debugger command takes over from
                          // Animate.
                          _toolbarButton(
                            iconType: RetroToolbarIconType.stop,
                            tooltip: 'Stop Debugging',
                            onPressed: () {
                              animator?.pause();
                              debugger?.stopDebugging();
                            },
                          ),
                          SizedBox(width: 3 + extra),
                          _toolbarButton(
                            iconType: RetroToolbarIconType.stepOver,
                            tooltip: 'Step Over',
                            onPressed: () {
                              animator?.pause();
                              debugger?.stepOver();
                            },
                          ),
                          SizedBox(width: 3 + extra),
                          _toolbarButton(
                            iconType: RetroToolbarIconType.stepInto,
                            tooltip: 'Step Into',
                            onPressed: () {
                              animator?.pause();
                              debugger?.stepInto();
                            },
                          ),
                          SizedBox(width: 3 + extra),
                          _toolbarButton(
                            iconType: RetroToolbarIconType.stepOut,
                            tooltip: 'Step Out',
                            onPressed: () {
                              animator?.pause();
                              debugger?.stepOut();
                            },
                          ),
                          SizedBox(width: 3 + extra),
                          _toolbarButton(
                            iconType: RetroToolbarIconType.resume,
                            tooltip: 'Continue',
                            onPressed: () {
                              animator?.pause();
                              debugger?.continueExecution();
                            },
                          ),
                        ],
                        ...animateButton,
                      ],
                      if (liveValues != null) ...[
                        SizedBox(width: 5 + extra),
                        _buildSeparator(),
                        SizedBox(width: 5 + extra),
                        _toolbarButton(
                          iconType: RetroToolbarIconType.liveValues,
                          tooltip: liveValues!.isOpen
                              ? 'Hide Live Values'
                              : 'Show Live Values',
                          onPressed: liveValues!.toggle,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SizedBox(width: 3 + extra),
              _pinButton(),
              SizedBox(width: 6 + extra),
              _themeButton(),
            ],
          ),
        );
      },
    );
  }

  /// Keeps the window above other apps. Sunken while the window is pinned.
  Widget _pinButton() {
    final pinned = WindowPinService.instance.isPinned;
    return Tooltip(
      message: pinned ? 'Unpin Window' : 'Pin Window on Top',
      child: RetroToolbarButton(
        key: const ValueKey<String>('toolbar-pin'),
        isPressed: pinned,
        onPressed: WindowPinService.instance.toggle,
        child: PinIcon(pinned: pinned),
      ),
    );
  }

  /// Opens the theme list right below itself, at the right end of the bar.
  Widget _themeButton() {
    return Builder(
      builder: (context) => Tooltip(
        message: 'Select Theme',
        child: RetroToolbarButton(
          key: const ValueKey<String>('toolbar-theme'),
          onPressed: () {
            final button = context.findRenderObject()! as RenderBox;
            final overlay =
                Overlay.of(context).context.findRenderObject()! as RenderBox;
            final corner = button.localToGlobal(
              Offset(0, button.size.height),
              ancestor: overlay,
            );
            showThemeMenu(
              context,
              RelativeRect.fromLTRB(
                corner.dx,
                corner.dy,
                overlay.size.width - corner.dx - button.size.width,
                0,
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Theme ▾',
              style: TextStyle(
                fontSize: 12,
                height: 1.0,
                color: ThemeService.instance.colors.text,
              ),
            ),
          ),
        ),
      ),
    );
  }

  bool _startDebugSession({bool animated = false}) {
    final debugger = this.debugger;
    if (debugger == null) return false;
    return startDebugSession(
      debugger: debugger,
      fileService: fileService,
      dartRunnerService: dartRunnerService,
      animated: animated,
    );
  }

  /// Starts a debug session for the active tab (the Debug button, and the
  /// first press of Animate from the toolbar or the Run menu). Returns false
  /// when there is nothing to debug.
  static bool startDebugSession({
    required BaseDebugger debugger,
    FileService? fileService,
    DartRunnerService? dartRunnerService,
    bool animated = false,
  }) {
    // Untitled/unsaved buffers have no path; fall back to the displayed file
    // name so they are debuggable too.
    final String? path = fileService?.currentFilePath ?? fileService?.fileName;
    final content =
        fileService?.activeTab?.content ?? fileService?.fileContent ?? '';
    if (path == null || content.trim().isEmpty) {
      debugPrint('Nothing to debug: no file or empty buffer');
      return false;
    }
    // A buffer whose content clearly belongs to another language is never
    // compiled: same one-line answer as Run, from the same resolver.
    final resolution = LanguageConfig.resolveTab(fileService?.activeTab);
    if (resolution.hasMismatch) {
      dartRunnerService?.clearConsole();
      dartRunnerService?.emitOutput(
        resolution.mismatchMessage(fileName: path.split(RegExp(r'[\\/]')).last),
      );
      return false;
    }
    // Printed so the IDE log shows which engine handles the file (AsmDebugger
    // for .s, DartDebugger for .dart).
    debugPrint('Debug button clicked: ${debugger.runtimeType} -> $path');
    // A debug session writes to the same Console: start it from a clean slate
    // like Run does.
    dartRunnerService?.clearConsole();
    // Set first: it decides how the session's very first output lines read.
    debugger.animatedSession = animated;
    debugger.startDebugging(path, content: content);
    return true;
  }

  /// One flat toolbar button with its pixel icon and tooltip.
  Widget _toolbarButton({
    required RetroToolbarIconType iconType,
    required String tooltip,
    VoidCallback? onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: RetroToolbarButton(
        key: ValueKey<String>('toolbar-${iconType.name}'),
        onPressed: onPressed,
        child: RetroToolbarIcon(iconType),
      ),
    );
  }

  Widget _buildSeparator() => RetroSeparator();
}

/// A classic 3D toolbar button: always raised, its own separate frame, sunken
/// while it is pressed.
class RetroToolbarButton extends StatefulWidget {
  const RetroToolbarButton({
    super.key,
    required this.child,
    this.onPressed,
    this.isPressed = false,
  });

  final Widget child;
  final VoidCallback? onPressed;

  /// Holds the button sunken while its state is on (a pin that is set).
  final bool isPressed;

  @override
  State<RetroToolbarButton> createState() => _RetroToolbarButtonState();
}

class _RetroToolbarButtonState extends State<RetroToolbarButton>
    with
        SingleTickerProviderStateMixin<RetroToolbarButton>,
        RetroPressMixin<RetroToolbarButton> {
  @override
  bool get latchedDown => widget.isPressed;

  static Offset _wholePixels(Offset offset) =>
      Offset(offset.dx.truncateToDouble(), offset.dy.truncateToDouble());

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => pressDown(),
      onTapCancel: pressUp,
      onTapUp: (_) => pressUp(),
      onTap: widget.onPressed,
      child: AnimatedBuilder(
        animation: pressAnimation,
        // Rule 8: theme colors are read here, never captured in a const widget.
        builder: (context, _) {
          final panel = ThemeService.instance.uiColors['panel'];
          final shadow = ThemeService.instance.colors.frame.shadowsOnRequest;
          return Container(
            constraints: const BoxConstraints(minWidth: 28),
            alignment: Alignment.center,
            padding: const EdgeInsets.all(4),
            decoration: pressDecoration(
              RetroBorder.raised(backgroundColor: panel, shadow: shadow),
              RetroBorder.pressed(backgroundColor: panel, shadow: shadow),
            ),
            // The pressed icon moves 1px down-right, like a real 9x button.
            // Whole pixels only: the pixel icons are drawn without smoothing,
            // and on a 1x screen half a pixel makes their thin lines uneven.
            child: Transform.translate(
              offset: _wholePixels(
                pressOffset(
                  RetroBorder.contentShift(shadow: shadow),
                  RetroBorder.contentShift(
                    pressed: true,
                    classicPressed: const Offset(1, 1),
                    shadow: shadow,
                  ),
                ),
              ),
              child: widget.child,
            ),
          );
        },
      ),
    );
  }
}
