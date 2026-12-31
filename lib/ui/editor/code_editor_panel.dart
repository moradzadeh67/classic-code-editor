import 'dart:async';

import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';

import '../../models/debugger_models.dart';
import '../../models/diagnostic.dart';
import '../../models/language_config.dart';
import '../../models/lsp_models.dart';
import 'editor_metrics.dart';
import '../../services/file_service.dart';
import '../../services/lsp_service.dart';
import '../../services/shortcut_service.dart';
import '../../services/theme_service.dart';
import '../../utils/shortcut_registry.dart';
import '../../services/editor_settings_service.dart';
import '../../services/base_debugger.dart';
import '../../utils/completion_filter.dart';
import '../../utils/completion_docs.dart';
import '../../utils/completion_edit_applier.dart';
import '../../utils/completion_insert.dart';
import '../../utils/completion_retry.dart';
import '../../utils/dart_snippets.dart';
import '../../utils/angle_pair.dart';
import '../../utils/line_edit.dart';
import '../../utils/toggle_comment.dart';
import '../../utils/text_search.dart';

// Not exported by the package; needed to replace its Ctrl+/ action.
// ignore: implementation_imports
import 'package:flutter_code_editor/src/code_field/actions/comment_uncomment.dart';
// ignore: implementation_imports
import 'package:flutter_code_editor/src/code_field/actions/search.dart';

import '../../utils/multi_language_highlighter.dart';
import '../retro/canvas_pattern.dart';
import '../retro/notebook_paper.dart';
import '../retro/retro_border.dart';
import 'autocomplete_popup.dart';
import 'bracket_code_controller.dart';
import 'completion_doc_panel.dart';
import 'editor_context_menu.dart';
import 'find_replace_bar.dart';
import 'hover_tooltip.dart';
import '../retro/pencil_textures.dart';
import '../debugger/breakpoint_condition_dialog.dart';

/// Font size of the code editor's text.
///
/// Shared with the gutter so its rows line up exactly with the code.
/// Default-13px constants (kept untouched so existing tests reference them).
/// Live values come from [EditorMetrics.forFontSize] via [EditorSettingsService].
const double editorFontSize = 13.0;

/// Height of one rendered line of code, in logical pixels.
///
/// Flutter rounds a paragraph's line height to the nearest **whole** logical
/// pixel, so a nominal `13 * 1.45 = 18.85` actually paints as `19`. Using the
/// nominal value made every gutter row 0.15px shorter than the code line beside
/// it, and the error accumulated (~1.4px by line 10, ~4.5px by line 30) until
/// the numbers visibly detached from their lines.
const double editorLineHeight = 19.0;

/// Line-height multiplier passed to `TextStyle.height` / `StrutStyle.height`.
///
/// Derived from [editorLineHeight] so the multiplier and the gutter's row
/// height can never disagree.
const double editorLineHeightFactor = editorLineHeight / editorFontSize;

/// Caret width in logical pixels. Flutter's default is 2.0.
///
/// Only the thickness is customised: the built-in `EditableText` caret is used
/// for the blink itself. Its speed is not configurable in Flutter (a private
/// 500 ms half period), and the custom overlay that replaced it to get 300 ms
/// did not paint at all in the release build, so the default blink is back.
const double kEditorCaretWidth = 5.0;

/// When the process (and therefore the editor) started, used by the one-line
/// completion log so a slow first answer can be timed from launch.
final DateTime _appStartTime = DateTime.now();

/// How long the popup waits for the first server answer before it shows the
/// built-in keyword/word list instead.
///
/// A warm server answers in a few dozen milliseconds, but a cold one (or one
/// whose workspace root is wrong) can take seconds or never answer at all. The
/// local list appears after this grace period and `CompletionRetry` upgrades it
/// as soon as the server's real answer arrives, so a slow or stuck server can
/// never look like "autocomplete is broken".
const Duration kCompletionServerGrace = Duration(milliseconds: 700);

/// Size of the square diagnostic marker painted at the gutter's inner edge.
const double kGutterMarkerSize = 8;

/// Diagnostic marker colors: errors are red, warnings amber. A line that has
/// both shows the error.
const Color kGutterErrorMarkerColor = Color(0xFFD32F2F);
const Color kGutterWarningMarkerColor = Color(0xFFF9A825);

/// Key of the diagnostic marker on [line] (1-based), for widget tests.
Key gutterMarkerKey(int line) => ValueKey<String>('gutter-marker-$line');

/// A retro-styled tooltip for the gutter's diagnostic markers.
///
/// Deliberately not a `Tooltip`: it must never take focus or a gesture, so the
/// row's tap (toggle breakpoint) keeps working underneath it.
class GutterDiagnosticTooltip extends StatelessWidget {
  const GutterDiagnosticTooltip({
    super.key,
    required this.lines,
    required this.position,
  });

  /// Already truncated messages, error before warning, at most three.
  final List<String> lines;

  /// Top-left corner in the editor Stack's coordinates.
  final Offset position;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: position.dx,
      top: position.dy,
      child: ListenableBuilder(
        listenable: ThemeService.instance,
        builder: (context, _) {
          final uiColors = ThemeService.instance.uiColors;
          return IgnorePointer(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 340),
              padding: const EdgeInsets.all(6),
              decoration: RetroBorder.popup(
                backgroundColor: uiColors['editorBackground'],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final line in lines)
                    Text(
                      line,
                      style: TextStyle(
                        fontSize: 12,
                        fontFamily: 'Menlo',
                        color: uiColors['editorText'],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// [CodeField] merges its `textStyle` onto the ambient Material `bodyLarge`
/// style, which contributes `letterSpacing: 0.5`. That extra half pixel per
/// character is *not* part of a default `TextStyle`, so measuring wrap width
/// with a bare `TextStyle(fontFamily: 'Menlo', fontSize: 13)` under-reported
/// each character as 7.827px instead of the 8.327px the editor really paints.
/// The gutter then believed ~92 characters fit on a line while the editor
/// wrapped at ~87, so every long line gained an invisible extra row and pushed
/// the numbering below it out of step. Pinned explicitly so the value cannot
/// drift again and so the gutter can measure with it.
const double editorLetterSpacing = 0.5;

/// The one text style the code is measured *and* rendered with.
///
/// Both the gutter's wrap measurement and the editor field must use this, so
/// the two can never disagree about how wide a character is.
const TextStyle editorTextStyle = TextStyle(
  fontFamily: 'Menlo',
  fontSize: editorFontSize,
  height: editorLineHeightFactor,
  letterSpacing: editorLetterSpacing,
);

/// The strut that pins every line to exactly [editorLineHeight].
const StrutStyle editorStrutStyle = StrutStyle(
  fontFamily: 'Menlo',
  fontSize: editorFontSize,
  height: editorLineHeightFactor,
  forceStrutHeight: true,
);

/// Gutter width and the gap between the gutter and the editor surface.
const double gutterWidth = 52.0;
const double gutterGap = 9.0;

/// The colour of [a] or [b] with the higher contrast against [background].
Color _higherContrast(Color background, Color a, Color b) =>
    _contrastRatio(background, a) >= _contrastRatio(background, b) ? a : b;

/// WCAG contrast ratio between two colours (1 to 21).
double _contrastRatio(Color x, Color y) {
  final lx = x.computeLuminance();
  final ly = y.computeLuminance();
  final hi = lx > ly ? lx : ly;
  final lo = lx > ly ? ly : lx;
  return (hi + 0.05) / (lo + 0.05);
}

/// Width of the gutter's breakpoint strip, the darker column left of the
/// numbers: wide enough for the paused arrow, the breakpoint dot and the
/// diagnostic square at their own size (see [EditorMetrics.stripWidth]).
double gutterStripWidth(EditorMetrics metrics) => metrics.stripWidth;

/// Font size of the gutter's line numbers.
const double lineNumberFontSize = 11.0;

/// Memoised wrap measurement for the gutter (see `_gutterRows`).
///
/// The font family is part of the key: two families at the same size measure a
/// different character advance, so a family switch that kept the cached rows
/// would leave the gutter predicting the wrong number of wrapped rows.
class _GutterRowsCache {
  final String text;
  final double maxWidth;
  final TextScaler scaler;
  final List<int> rows;
  final double fontSize;
  final String fontFamily;

  /// True when [rows] came from the renderer's own line metrics. A cache built
  /// by the first-frame prediction is replaced as soon as the renderer can be
  /// measured (see `_queueGutterRowsRebuild`).
  final bool fromRenderer;

  const _GutterRowsCache(
    this.text,
    this.maxWidth,
    this.scaler,
    this.rows,
    this.fontSize,
    this.fontFamily, {
    this.fromRenderer = false,
  });
}

/// Edit commands sent to the editor from the toolbar and the Edit menu.
enum EditorCommand { undo, redo, cut, copy, paste }

/// The main code-editor area.
class CodeEditorPanel extends StatefulWidget {
  final FileService fileService;
  final LspService lspService;
  final BaseDebugger? debugger;
  final CodeController? controller;

  /// The active tab's own toolbar language selection ("Auto" by default).
  ///
  /// Only the grammar is affected here: choosing Dart on a `.s` buffer keeps
  /// its text, caret and scroll position and just re-highlights it.
  final String languageOverride;

  /// Called with the 1-based logical line and column whenever the caret moves,
  /// so the shell can show `Ln 12, Col 5` in the status bar.
  final void Function(int line, int column)? onCaretChanged;

  const CodeEditorPanel({
    super.key,
    required this.fileService,
    required this.lspService,
    this.debugger,
    this.controller,
    this.languageOverride = 'Auto',
    this.onCaretChanged,
  });

  @override
  State<CodeEditorPanel> createState() => CodeEditorPanelState();
}

/// Public so the shell can drive the caret/scroll for "Go to Line"
/// (`GlobalKey<CodeEditorPanelState>`).
class CodeEditorPanelState extends State<CodeEditorPanel> {
  late final CodeController _controller;
  final FocusNode _focusNode = FocusNode();
  final GlobalKey _editorKey = GlobalKey();

  /// The panel's own Stack: popups are positioned in *its* coordinates, not in
  /// window coordinates (a `Positioned` inside a Stack is relative to it).
  final GlobalKey _editorStackKey = GlobalKey();

  bool _findOpen = false;
  bool _replaceShown = false;
  bool _matchCase = false;
  final TextEditingController _findController = TextEditingController();
  final TextEditingController _replaceController = TextEditingController();
  late final FocusNode _findFocus = _findFieldFocus();
  late final FocusNode _replaceFocus = _findFieldFocus();

  Offset _cursorScreenOffset = Offset.zero;
  List<CompletionItem> _completionItems = [];

  /// Index of the highlighted completion row, or `-1` when the popup is open
  /// but nothing is highlighted.
  ///
  /// The popup deliberately opens with **no** row selected, so `Enter`/`Tab`
  /// can never insert a suggestion the user did not ask for: `Down`/`Tab`
  /// moves the highlight onto the first row (see [_moveSelection]), `Escape`
  /// dismisses the popup, and a bare `Enter` just types a newline.
  int _selectedCompletionIndex = -1;

  /// Read-only view of [_selectedCompletionIndex] for widget tests.
  @visibleForTesting
  int get debugSelectedCompletionIndex => _selectedCompletionIndex;

  HoverInfo? _hoverInfo;

  Timer? _completionDebounce;

  /// Re-query timer while the popup is open but no server items have arrived
  /// yet (the server may still be starting).
  Timer? _completionRetry;
  int _completionRetryAttempt = 0;
  DateTime? _completionRetryDeadline;
  String? _completionRetryPrefix;
  Timer? _hoverDebounce;
  Timer? _typingTimer;
  bool _isTyping = false;
  int _completionRequestId = 0;
  String? _programmaticText;

  /// Debounce for *resolving* the highlighted completion item. Deliberately
  /// short: the resolved docs and `additionalTextEdits` must be cached before
  /// the user accepts. Showing the panel waits for [kCompletionDocPanelDelay].
  static const Duration _docDebounceDelay = Duration(milliseconds: 150);
  Timer? _docDebounce;

  /// Waits for the idle period before the documentation panel is shown.
  Timer? _docPanelTimer;

  /// Documentation shown beside the completion list (plain text, already
  /// truncated by `formatCompletionDocumentation`).
  String? _completionDoc;

  /// Guards against a slow `completionItem/resolve` for an older selection
  /// overwriting the documentation of the current one.
  int _docRequestId = 0;

  /// Resolved items for the current popup (documentation + additional edits).
  final Map<CompletionItem, ResolvedCompletionItem> _resolvedItems = {};
  final Map<CompletionItem, Future<ResolvedCompletionItem?>> _resolveRequests =
      {};

  /// True while an accept is waiting for `completionItem/resolve`, so a second
  /// Enter/Tab cannot insert the item twice.
  bool _acceptingCompletion = false;

  /// Last buffer contents seen by [_onTextChanged], so a selection-only change
  /// (a mouse click) never opens the completion popup.
  String? _lastCompletionText;

  /// Kept in sync with the editor so the gutter never scrolls out of step.
  final ScrollController _editorScrollController = ScrollController();
  final ScrollController _gutterScrollController = ScrollController();

  /// Memoised result of the last gutter wrap measurement.
  _GutterRowsCache? _gutterRowsCache;

  /// Measured advance of one monospace character, and the size/family/scale it
  /// was measured at. See `_charAdvance`.
  double? _charAdvanceCache;
  TextScaler? _charAdvanceScaler;
  double? _charAdvanceFontSize;
  String? _charAdvanceFontFamily;

  /// 1-based logical line the caret currently sits on, used to paint the
  /// "current line" band behind the code.
  int _caretLine = 1;

  bool get _showAutocomplete => _completionItems.isNotEmpty;
  bool get _showHover => _hoverInfo != null;
  String get _filePath =>
      widget.fileService.currentFilePath ?? widget.fileService.fileName;

  /// Path the connected language server actually has the document open under.
  ///
  /// An Untitled buffer is registered with the server under its virtual temp
  /// path (`.../untitled.dart`), never under the tab's display name. Sending a
  /// position-based request for `Untitled` makes the server answer for a
  /// document it does not have: no completion items, nothing to resolve, and
  /// therefore no documentation panel.
  String get _lspDocumentPath {
    if (!widget.lspService.isConnected) return _filePath;
    return widget.lspService.activeDocumentPath ?? _filePath;
  }

  int? _lastActiveTabIndex;

  /// True while a grammar swap is being applied. Assigning
  /// [CodeController.language] notifies every listener, and that notification
  /// must never be mistaken for a text edit (it would write the buffer back to
  /// [FileService] in the middle of a build).
  bool _swappingLanguage = false;

  /// Swaps only the grammar, keeping text, caret and scroll position.
  void _applyGrammar(String highlightLanguage) {
    final mode = MultiLanguageHighlighter.getModeForLanguage(highlightLanguage);
    if (mode == _controller.language) return;
    _swappingLanguage = true;
    try {
      _controller.language = mode;
    } finally {
      _swappingLanguage = false;
    }
  }

  @override
  void initState() {
    super.initState();
    registerHighlightLanguages();
    _controller =
        widget.controller ??
        MultiLanguageHighlighter.createController(
          text: widget.fileService.fileContent,
          filePath: _filePath,
          preferredLanguage: widget.languageOverride,
        );
    // CodeField binds Ctrl/Cmd + `/` and F to its own comment action and search
    // box. Both are switched off: the keys are the user's to change, and
    // _handleKeyEvent handles them.
    _controller.actions[CommentUncommentIntent] =
        _DisabledAction<CommentUncommentIntent>();
    _controller.actions[SearchIntent] = _DisabledAction<SearchIntent>();
    _findController.addListener(_onFindQueryChanged);
    // A controller handed in by the shell (`CodeController()` with no language)
    // renders every token in the default text color, so the initial file needs
    // its grammar applied here — not only on the next tab switch.
    _applyGrammar(
      LanguageConfig.resolve(
        _filePath,
        widget.fileService.fileContent,
        preferredLanguage: widget.languageOverride,
      ).language.highlightLanguage,
    );
    // A controller handed in by the shell arrives empty, so a tab that was
    // already open before this panel was built would paint as a blank document
    // until the next tab switch. Seed it here so the first frame already shows
    // the file.
    //
    // Two guards, both load-bearing:
    //  * Only an **empty** controller is seeded. A controller this panel built
    //    itself already holds the file; re-assigning a non-empty text makes
    //    flutter_code_editor diff two similar texts and resolve the read-only
    //    range from a `-1` line, which throws RangeError.
    //  * The value carries a real caret. `text =` puts offset -1 in the
    //    selection, and the same range resolution then starts from -1.
    final initialContent = widget.fileService.fileContent;
    if (_controller.text.isEmpty && initialContent.isNotEmpty) {
      _programmaticText = initialContent;
      _controller.value = TextEditingValue(
        text: initialContent,
        selection: const TextSelection.collapsed(offset: 0),
      );
    }
    _controller.addListener(_onTextChanged);
    _controller.addListener(_onCaretMoved);
    _controller.addListener(_queueBandUpdate);
    _editorScrollController.addListener(_syncGutterScroll);
    _editorScrollController.addListener(_queueBandUpdate);
    _focusNode.addListener(_onEditorFocusChanged);
    widget.lspService.addListener(_onDiagnosticsChanged);
    widget.fileService.addListener(_onFileServiceChanged);
    widget.debugger?.addListener(_onDebuggerChanged);
    EditorSettingsService.instance.addListener(_onEditorSettingsChanged);
    _lastActiveTabIndex = widget.fileService.activeTabIndex;
    // The caret rect is measured from the renderer, so it needs one layout pass.
    _queueBandUpdate();
    // The editor is this app's default input target: without this a fresh
    // launch (and every new tab) leaves the field unfocused, so the custom
    // caret is not painted (`active` is false) and keys go nowhere until the
    // user clicks - the exact "no caret" report from a release build.
    _requestFocusAfterFrame();
  }

  /// Focuses the editor after the next frame.
  ///
  /// Post-frame rather than inline because the field must be laid out and
  /// attached to the focus tree first; the extra `scheduleFrame` makes sure a
  /// frame is produced even when nothing else is animating.
  void _requestFocusAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // A field with an invalid selection jumps to the end of the document the
      // moment it is focused; give the caret a real position first so a fresh
      // launch starts at the top of the buffer and an opened tab keeps the
      // position it was given.
      if (!_controller.selection.isValid) {
        // The selection is also a controller change, and _onTextChanged treats
        // any controller change as an edit. Marking the text as programmatic
        // keeps this from writing an empty buffer over the open tab.
        _programmaticText = _controller.text;
        _controller.selection = const TextSelection.collapsed(offset: 0);
      }
      _focusNode.requestFocus();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// True while [didUpdateWidget] runs, i.e. while the tree is being built.
  bool _inWidgetUpdate = false;

  @override
  void didUpdateWidget(covariant CodeEditorPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _inWidgetUpdate = true;
    try {
      _applyWidgetUpdate(oldWidget);
    } finally {
      _inWidgetUpdate = false;
    }
  }

  void _applyWidgetUpdate(CodeEditorPanel oldWidget) {
    // The shell swaps the active debugger when the language changes; keep our
    // listener attached to the current one so the gutter keeps repainting.
    if (oldWidget.debugger != widget.debugger) {
      oldWidget.debugger?.removeListener(_onDebuggerChanged);
      widget.debugger?.addListener(_onDebuggerChanged);
    }
    // A dropdown change only swaps the grammar: the text, caret and scroll
    // position stay exactly where they are.
    if (oldWidget.languageOverride != widget.languageOverride) {
      _applyGrammar(
        LanguageConfig.resolve(
          _filePath,
          _controller.text,
          preferredLanguage: widget.languageOverride,
        ).language.highlightLanguage,
      );
    }
    if (oldWidget.fileService != widget.fileService ||
        oldWidget.lspService != widget.lspService) {
      oldWidget.fileService.removeListener(_onFileServiceChanged);
      widget.fileService.addListener(_onFileServiceChanged);
      _updateControllerText();
    }
    if (oldWidget.lspService != widget.lspService) {
      oldWidget.lspService.removeListener(_onDiagnosticsChanged);
      widget.lspService.addListener(_onDiagnosticsChanged);
    }
  }

  @override
  void dispose() {
    _completionDebounce?.cancel();
    _completionRetry?.cancel();
    _hoverDebounce?.cancel();
    _typingTimer?.cancel();
    _docDebounce?.cancel();
    _docPanelTimer?.cancel();
    _controller.removeListener(_onTextChanged);
    _controller.removeListener(_onCaretMoved);
    widget.fileService.removeListener(_onFileServiceChanged);
    widget.debugger?.removeListener(_onDebuggerChanged);
    EditorSettingsService.instance.removeListener(_onEditorSettingsChanged);
    _editorScrollController.dispose();
    _gutterScrollController.dispose();
    _controller.dispose();
    _findController.dispose();
    _replaceController.dispose();
    _findFocus.dispose();
    _replaceFocus.dispose();
    widget.lspService.removeListener(_onDiagnosticsChanged);
    _focusNode.removeListener(_onEditorFocusChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    // A grammar swap notifies the controller too; it is not a text edit.
    if (_swappingLanguage) return;
    if (_programmaticText != null && _controller.text == _programmaticText) {
      _programmaticText = null;
      return;
    }

    final newText = _controller.text;
    widget.fileService.updateContent(newText);

    // An untitled buffer has no extension, so its grammar can only come from
    // the content: keep re-sniffing while it is typed instead of staying on the
    // Dart fallback (which painted Python as plain text).
    _applyGrammar(
      LanguageConfig.resolve(
        _filePath,
        newText,
        preferredLanguage: widget.languageOverride,
      ).language.highlightLanguage,
    );

    // Auto-clean breakpoints when text is cleared or lines are deleted
    if (widget.debugger != null) {
      if (newText.trim().isEmpty) {
        // A tab switch sets text *and* selection; the second notification
        // lands here while didUpdateWidget is still running, so the debugger
        // (PanelLayout listens) must not be notified mid-build.
        final debugger = widget.debugger!;
        final path = _filePath;
        _outsideBuild(() => debugger.clearBreakpointsForFile(path));
      } else {
        final lineCount = newText.split('\n').length;
        widget.debugger!.breakpoints.removeWhere(
          (bp) =>
              (bp.filePath == _filePath ||
                  bp.filePath == widget.fileService.currentFilePath ||
                  bp.filePath == widget.fileService.fileName) &&
              bp.line > lineCount,
        );
      }
    }

    // A mouse click only changes the SELECTION, but the controller notifies on
    // every value change — which used to pop the completion list wherever the
    // caret landed. Only real text edits may trigger completion.
    final text = _controller.text;
    final textChanged = text != _lastCompletionText;
    _lastCompletionText = text;
    if (!textChanged) {
      _dismissHover();
      return;
    }

    setState(() {
      _isTyping = true;
    });
    // A new prefix starts a new 20 s retry budget.
    _resetCompletionRetry();
    // The text changed, so the wrap model must be re-measured from the renderer
    // (a new long line can re-wrap every row below it).
    _queueGutterRowsRebuild();

    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          _isTyping = false;
        });
      }
    });

    // Check whether the last change was a trigger character that requires an
    // immediate completion request (no debounce).  Use the same logic as
    // CompletionFilter.decide() so the behavior matches.
    final selection = _controller.selection;
    final offset =
        (selection.isValid && selection.isCollapsed && selection.start >= 0)
        ? selection.start
        : _controller.text.length;

    final lspConnected = widget.lspService.isConnected;
    final decision = CompletionFilter.decide(
      text: _controller.text,
      offset: offset,
      language: LanguageConfig.fromPathOrContent(
        _filePath,
        _controller.text,
      ).highlightLanguage,
      lspConnected: lspConnected,
      triggerCharacters: lspConnected
          ? widget.lspService.triggerCharacters
          : const <String>{},
    );

    if (decision.immediate || _offersDirectives(offset)) {
      // Request immediately and set state without the 150ms debounce.
      _completionDebounce?.cancel();
      _completionDebounce = null;
      _requestCompletion();
      return;
    }

    _completionDebounce?.cancel();
    _completionDebounce = Timer(const Duration(milliseconds: 150), () {
      _requestCompletion();
    });

    _dismissHover();
  }

  /// Tracks the caret so the current-line band follows clicks, arrow keys and
  /// typing. Only the logical line is stored; the wrap-aware row is resolved in
  /// `build`, where the gutter rows for the current width are known.
  void _onCaretMoved() {
    final selection = _controller.selection;
    if (!selection.isValid) return;
    if (!mounted) return;
    final text = _controller.text;
    final offset = selection.extentOffset.clamp(0, text.length);
    var line = 1;
    var lineStart = 0;
    for (var i = 0; i < offset; i++) {
      if (text.codeUnitAt(i) == 0x0A) {
        line++;
        lineStart = i + 1;
      }
    }
    if (line != _caretLine) {
      setState(() => _caretLine = line);
    }
    final column = offset - lineStart + 1;
    // The shell's status bar rebuilds on this; a text swap from
    // didUpdateWidget moves the caret mid-build (see [_outsideBuild]).
    _outsideBuild(() => widget.onCaretChanged?.call(line, column));
    _queueBandUpdate();
  }

  /// Runs [notify] now, or right after the current frame when called while the
  /// widget tree is being built.
  ///
  /// Switching to a tab of another language hands the panel a new
  /// [LspService] and the text is applied in [didUpdateWidget], i.e. in the
  /// middle of a build. Anything that makes an *ancestor* rebuild from there -
  /// the caret callback (status bar Ln/Col in `IDEShell`) or a debugger
  /// notification (`PanelLayout` listens) - would throw "setState() or
  /// markNeedsBuild() called during build". The panel's own state is updated
  /// at once; only those outward notifications wait for the frame to end
  /// (`editor_language_switch_rebuild_test.dart`).
  void _outsideBuild(VoidCallback notify) {
    // [_inWidgetUpdate] covers a rebuild that runs outside a frame (a test's
    // pumpWidget); the phase check covers every build inside one.
    final building =
        _inWidgetUpdate ||
        SchedulerBinding.instance.schedulerPhase ==
            SchedulerPhase.persistentCallbacks;
    if (!building) {
      notify();
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) notify();
    });
  }

  /// Offset of the first character of the logical line containing [offset].
  int _lineStartOffset(int offset) {
    final text = _controller.text;
    final clamped = offset.clamp(0, text.length);
    var start = clamped;
    while (start > 0 && text.codeUnitAt(start - 1) != 0x0A) {
      start--;
    }
    return start;
  }

  /// The custom caret is only painted while the editor really owns the caret:
  /// focused, and with a collapsed selection (a selection paints its highlight
  /// instead of a caret, exactly like the built-in one).
  void _onEditorFocusChanged() {
    if (!mounted) return;
    setState(() {});
  }

  /// Diagnostics of the **active document**, grouped by 1-based logical line.
  ///
  /// Read from the per-URI map the language server already fills; this never
  /// starts an analysis of its own. Errors sort before warnings, so the marker
  /// colour and the tooltip both pick the error when a line has both.
  Map<int, List<Diagnostic>> _diagnosticsByLine() {
    final byLine = <int, List<Diagnostic>>{};
    for (final diagnostic in widget.lspService.activeDiagnostics) {
      if (diagnostic.line < 1) continue;
      (byLine[diagnostic.line] ??= <Diagnostic>[]).add(diagnostic);
    }
    for (final list in byLine.values) {
      list.sort((a, b) => _severityRank(a).compareTo(_severityRank(b)));
    }
    return byLine;
  }

  static int _severityRank(Diagnostic diagnostic) {
    if (diagnostic.severity == 'error') return 0;
    if (diagnostic.severity == 'warning') return 1;
    return 2;
  }

  /// Red for an error, amber for a warning, null when the line is clean.
  static Color? _markerColorFor(List<Diagnostic>? diagnostics) {
    if (diagnostics == null || diagnostics.isEmpty) return null;
    final worst = diagnostics.first.severity;
    if (worst == 'error') return kGutterErrorMarkerColor;
    if (worst == 'warning') return kGutterWarningMarkerColor;
    return null;
  }

  /// Shows the retro tooltip for [diagnostics], anchored at the pointer.
  void _showGutterTooltip(List<Diagnostic> diagnostics, Offset global) {
    final lines = <String>[
      for (final diagnostic in diagnostics.take(3))
        _ellipsize(diagnostic.message, 60),
    ];
    if (lines.isEmpty) return;
    final stackBox =
        _editorStackKey.currentContext?.findRenderObject() as RenderBox?;
    final local = stackBox == null ? global : stackBox.globalToLocal(global);
    final bounds = _editorBounds();
    setState(() {
      _gutterTooltipLines = lines;
      _gutterTooltipPosition = Offset(
        local.dx + 12,
        (local.dy + 12).clamp(
          0.0,
          (bounds.height - 24).clamp(0.0, double.infinity),
        ),
      );
    });
  }

  void _hideGutterTooltip() {
    if (_gutterTooltipLines == null) return;
    setState(() {
      _gutterTooltipLines = null;
      _gutterTooltipPosition = null;
    });
  }

  static String _ellipsize(String text, int max) {
    final single = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (single.length <= max) return single;
    return '${single.substring(0, max - 1)}…';
  }

  /// Keeps the gutter markers in step with `textDocument/publishDiagnostics`.
  void _onDiagnosticsChanged() {
    if (!mounted) return;
    setState(() {
      // A line that lost its diagnostics must lose its tooltip too.
      if (widget.lspService.activeDiagnostics.isEmpty) {
        _gutterTooltipLines = null;
        _gutterTooltipPosition = null;
      }
    });
  }

  /// Recomputes the band position in a post-frame callback.
  ///
  /// The position must come from the frame's **final** layout: when a click or
  /// an edit makes the field reveal the caret (`scrollPadding`), the internal
  /// scroll offset changes after `build`, so a value measured during build is a
  /// row off - the band then sits below/above the caret it is highlighting.
  void _queueBandUpdate() {
    if (_bandUpdateQueued) return;
    _bandUpdateQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bandUpdateQueued = false;
      if (!mounted) return;
      final rect = _bandRectForCaret(_metrics.lineHeight);
      final sameTop =
          (rect.top - (_bandTop ?? double.negativeInfinity)).abs() < 0.01;
      final sameHeight =
          (rect.height - (_bandHeight ?? double.negativeInfinity)).abs() < 0.01;
      if (sameTop && sameHeight) return;
      setState(() {
        _bandTop = rect.top;
        _bandHeight = rect.height;
      });
    });
  }

  /// Global position of the last secondary click, so the context menu can open
  /// exactly under the pointer.
  Offset? _contextMenuPointer;

  bool _bandUpdateQueued = false;
  double? _bandTop;
  double? _bandHeight;

  /// Messages of the gutter marker under the mouse, or null when no tooltip.
  List<String>? _gutterTooltipLines;

  /// Where that tooltip is painted, in the editor Stack's coordinates.
  Offset? _gutterTooltipPosition;

  /// Geometry of the current-line band, in the editor Stack's local coords.
  ///
  /// * The **row** comes from the renderer (so a stale row cache can never move
  ///   the band), but the position is snapped to the row grid
  ///   (`row * lineHeight`) instead of using the caret rect's own `top`:
  ///   Flutter inflates that rect ~1px above its line box, so a band built from
  ///   it sat one pixel higher than the gutter numbers of the very same row
  ///   (measured in the app: `numberRow - caretRow = +1` at 8/13/32, both fonts).
  /// * The **height** covers every visual row of the logical line, the way
  ///   desktop editors highlight a wrapped line as a whole instead of marking
  ///   only its first segment.
  ({double top, double height}) _bandRectForCaret(double lineHeight) {
    if (lineHeight <= 0) return (top: 0, height: 0);
    final editable = _renderEditable();
    final selection = _controller.selection;
    var row = -1;
    var span = 1;
    if (editable != null &&
        editable.hasSize &&
        !editable.debugNeedsLayout &&
        selection.isValid) {
      final text = _controller.text;
      Rect caretAt(int offset) => editable.getLocalRectForCaret(
        TextPosition(offset: offset.clamp(0, text.length)),
      );

      final first = caretAt(0);
      final lineStart = _lineStartOffset(selection.extentOffset);
      final start = caretAt(lineStart);
      // The caret inflation is identical on every rect, so both differences are
      // true pixel distances between rows.
      row = ((start.top - first.top) / lineHeight).round();

      // The first character *after* this line's newline: its caret sits on the
      // first row below the whole line, wrapped rows included. (The offset of
      // the `\n` itself belongs to the line's last row.)
      final newline = text.indexOf('\n', lineStart);
      final end = newline < 0 ? caretAt(text.length) : caretAt(newline + 1);
      span = ((end.top - start.top) / lineHeight).round().clamp(1, 1000);
    }
    if (row < 0) {
      // Before the first layout: the wrap-aware rows of the gutter cache.
      final rows = _gutterRowsCache?.rows ?? const <int>[];
      row = _visualRowForLine(rows, _caretLine);
      var i = row + 1;
      span = 1;
      while (i < rows.length && rows[i] == 0) {
        span++;
        i++;
      }
    }
    final scrollOffset = _editorScrollController.hasClients
        ? _editorScrollController.offset
        : 0.0;
    return (top: row * lineHeight - scrollOffset, height: span * lineHeight);
  }

  /// Makes sure the right-click menu can open, even in an empty editor.
  ///
  /// `EditableText` only shows its context menu through a selection overlay,
  /// and it creates that overlay the first time the *user* changes the
  /// selection. A fresh tab (only the `// Type code here...` hint) has its
  /// caret at 0 already, a right-click selects nothing new, so no overlay was
  /// ever created and the menu silently did not open until a character was
  /// typed. Flipping the caret's affinity is a user selection change at the
  /// same offset: nothing visible moves, the text is untouched, and the
  /// overlay exists by the time the secondary tap asks for the menu.
  void _primeContextMenu() {
    final delegate = _renderEditable()?.textSelectionDelegate;
    if (delegate == null) return;
    final value = delegate.textEditingValue;
    final selection = value.selection;
    if (!selection.isValid || !selection.isCollapsed) return;
    final flipped = selection.copyWith(
      affinity: selection.affinity == TextAffinity.downstream
          ? TextAffinity.upstream
          : TextAffinity.downstream,
    );
    delegate.userUpdateTextEditingValue(
      value.copyWith(selection: flipped),
      SelectionChangedCause.tap,
    );
  }

  /// The live [RenderEditable] of the editor, used to position the
  /// current-line band from the caret the renderer actually painted.
  RenderEditable? _renderEditable() {
    final root = _editorKey.currentContext?.findRenderObject();
    if (root == null) return null;
    RenderEditable? found;
    void walk(RenderObject node) {
      if (found != null) return;
      if (node is RenderEditable) {
        found = node;
        return;
      }
      node.visitChildren(walk);
    }

    walk(root);
    return found;
  }

  /// Visual row of [line] in the wrap-aware [rows] produced by `_gutterRows`.
  ///
  /// [rows] holds the logical line number on the first visual row of a line and
  /// `0` on every continuation row, so the index of [line] is its first row.
  static int _visualRowForLine(List<int> rows, int line) {
    final index = rows.indexOf(line);
    if (index >= 0) return index;
    return rows.isEmpty ? 0 : rows.length - 1;
  }

  FocusNode _findFieldFocus() => FocusNode(
    debugLabel: kFindFieldLabel,
    onKeyEvent: (_, event) => _handleFindKey(event),
  );

  /// Keys typed in the Find bar's fields.
  KeyEventResult _handleFindKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      closeFind();
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (_replaceFocus.hasFocus) {
        replaceCurrent();
      } else {
        findNext(backwards: keyboard.isShiftPressed);
      }
    } else if (_tryFindCommand(ShortcutService.instance.commandFor(event))) {
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.tab && _replaceShown) {
      (_findFocus.hasFocus ? _replaceFocus : _findFocus).requestFocus();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  bool _tryFindCommand(AppCommand? command) {
    switch (command) {
      case AppCommand.find:
        openFind();
      case AppCommand.replace:
        openFind(replace: true);
      case AppCommand.findNext:
        findNext();
      case AppCommand.findPrevious:
        findNext(backwards: true);
      default:
        return false;
    }
    return true;
  }

  /// Opens the Find bar, with the Replace row when [replace] is set. A
  /// selection on one line becomes the text to look for.
  void openFind({bool replace = false}) {
    final selection = _controller.selection;
    if (selection.isValid && !selection.isCollapsed) {
      final selected = selection.textInside(_controller.text);
      if (!selected.contains('\n')) _findController.text = selected;
    }
    _dismissCompletion();
    setState(() {
      _findOpen = true;
      _replaceShown = _replaceShown || replace;
    });
    _applySearch();
    _findController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _findController.text.length,
    );
    _findFocus.requestFocus();
  }

  /// Closes the Find bar and hands the keyboard back to the code.
  void closeFind() {
    setState(() {
      _findOpen = false;
      _replaceShown = false;
    });
    _applySearch();
    _focusNode.requestFocus();
  }

  void _applySearch() {
    final controller = _controller;
    if (controller is! BracketCodeController) return;
    controller.setSearch(
      _findOpen ? _findController.text : '',
      caseSensitive: _matchCase,
    );
  }

  /// The last text looked for, so that moving the caret in the Find field
  /// does not jump through the matches.
  String _lastFindQuery = '';

  void _onFindQueryChanged() {
    if (_findController.text == _lastFindQuery) return;
    _lastFindQuery = _findController.text;
    if (!_findOpen) return;
    _applySearch();
    // Search as you type, from where the selection starts.
    final selection = _controller.selection;
    _selectMatchFrom(selection.isValid ? selection.start : 0);
  }

  /// Selects the next (or previous) match, wrapping at both ends. Opens the
  /// bar when there is nothing to look for yet.
  void findNext({bool backwards = false}) {
    final controller = _controller;
    if (controller is! BracketCodeController) return;
    if (!_findOpen || controller.searchQuery.isEmpty) {
      openFind();
      return;
    }
    final selection = controller.selection;
    final from = !selection.isValid
        ? 0
        : backwards
        ? selection.start
        : selection.end;
    _selectMatchFrom(from, backwards: backwards);
  }

  void _selectMatchFrom(int from, {bool backwards = false}) {
    final controller = _controller;
    if (controller is! BracketCodeController) return;
    final matches = controller.searchMatches;
    if (matches.isEmpty) return;
    final start = backwards
        ? matches.lastWhere((m) => m < from, orElse: () => matches.last)
        : matches.firstWhere((m) => m >= from, orElse: () => matches.first);
    controller.selection = TextSelection(
      baseOffset: start,
      extentOffset: start + controller.searchQuery.length,
    );
    _revealOffset(start);
  }

  /// Scrolls so that the row of [offset] is in view and not under the bar.
  void _revealOffset(int offset) {
    if (!_editorScrollController.hasClients) return;
    final line =
        '\n'.allMatches(_controller.text.substring(0, offset)).length + 1;
    final rows = _gutterRowsCache?.rows ?? const <int>[];
    final row = rows.isEmpty ? line - 1 : _visualRowForLine(rows, line);
    final lineHeight = _metrics.lineHeight;
    final position = _editorScrollController.position;
    final top = row * lineHeight - position.pixels;
    if (top >= 72 && top + lineHeight * 2 <= position.viewportDimension) return;
    _editorScrollController.jumpTo(
      (row * lineHeight - position.viewportDimension / 3).clamp(
        0.0,
        position.maxScrollExtent,
      ),
    );
  }

  /// Replaces the selected match and moves to the next one. Without a selected
  /// match it only moves to one.
  void replaceCurrent() {
    final controller = _controller;
    if (controller is! BracketCodeController) return;
    if (controller.currentSearchMatch < 0) {
      findNext();
      return;
    }
    final selection = controller.selection;
    final replacement = _replaceController.text;
    final end = selection.start + replacement.length;
    _editText(
      controller.text.replaceRange(selection.start, selection.end, replacement),
      end,
    );
    _selectMatchFrom(end);
  }

  /// Replaces every match as one edit, so one Undo brings them all back.
  void replaceAll() {
    final controller = _controller;
    if (controller is! BracketCodeController) return;
    if (controller.searchMatches.isEmpty) return;
    final text = replaceAllMatches(
      controller.text,
      controller.searchQuery,
      _replaceController.text,
      caseSensitive: _matchCase,
    );
    final caret = controller.selection.isValid ? controller.selection.start : 0;
    _editText(text, caret.clamp(0, text.length));
  }

  /// A real edit (not `_programmaticText`): the tab must see it. It is not
  /// typing, so no completion follows.
  void _editText(String text, int caret) {
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: caret),
    );
    _dismissCompletion();
  }

  Widget _buildFindBar() => Positioned(
    top: 4,
    right: 18,
    child: ListenableBuilder(
      listenable: Listenable.merge([_controller, _findController]),
      builder: (context, _) {
        final controller = _controller;
        final search = controller is BracketCodeController ? controller : null;
        return FindReplaceBar(
          queryController: _findController,
          replaceController: _replaceController,
          queryFocus: _findFocus,
          replaceFocus: _replaceFocus,
          showReplace: _replaceShown,
          caseSensitive: _matchCase,
          current: (search?.currentSearchMatch ?? -1) + 1,
          total: search?.searchMatches.length ?? 0,
          onNext: findNext,
          onPrevious: () => findNext(backwards: true),
          onReplace: replaceCurrent,
          onReplaceAll: replaceAll,
          onToggleCase: () {
            setState(() => _matchCase = !_matchCase);
            _applySearch();
          },
          onToggleReplace: () => setState(() => _replaceShown = !_replaceShown),
          onClose: closeFind,
        );
      },
    ),
  );

  /// Total number of logical lines in the buffer.
  int get lineCount => '\n'.allMatches(_controller.text).length + 1;

  /// Moves the caret to the start of the 1-based [line], scrolls it into view
  /// (about one third from the top) and gives focus back to the editor.
  ///
  /// The scroll offset is `visualRow * lineHeight` with the *live*
  /// [EditorMetrics] and the wrap-aware gutter rows, so the gutter (which
  /// follows the same controller through `_syncGutterScroll`) stays aligned.
  void goToLine(int line) {
    final target = line.clamp(1, lineCount);
    final text = _controller.text;

    var offset = 0;
    for (var current = 1; current < target; current++) {
      final next = text.indexOf('\n', offset);
      if (next < 0) break;
      offset = next + 1;
    }
    _controller.selection = TextSelection.collapsed(offset: offset);

    final cache = _gutterRowsCache;
    final rows = cache?.rows ?? const <int>[];
    final row = rows.isEmpty ? target - 1 : _visualRowForLine(rows, target);
    final lineHeight = _metrics.lineHeight;

    if (_editorScrollController.hasClients) {
      final position = _editorScrollController.position;
      final desired = (row * lineHeight - position.viewportDimension / 3).clamp(
        0.0,
        position.maxScrollExtent,
      );
      _editorScrollController.jumpTo(desired);
    }
    _focusNode.requestFocus();
  }

  void _onDebuggerChanged() {
    if (mounted) setState(() {});
  }

  /// Fires for **both** settings that change the metrics: the size and the font
  /// family.
  ///
  /// Every cache is dropped unconditionally rather than compared, because a
  /// stale advance or row list is invisible until the gutter has drifted a few
  /// lines down the file - the exact failure TASK-019 had to chase.
  void _onEditorSettingsChanged() {
    _charAdvanceCache = null;
    _charAdvanceScaler = null;
    _charAdvanceFontSize = null;
    _charAdvanceFontFamily = null;
    _gutterRowsCache = null;
    if (mounted) {
      setState(() {});
      // Schedule scroll sync after layout rebuild, then re-measure the wrap
      // model at the new metrics.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _syncGutterScroll();
        _queueGutterRowsRebuild();
        // Zoom or a font change moves the caret: re-measure it.
        _queueBandUpdate();
      });
    }
  }

  void _onFileServiceChanged() {
    if (widget.fileService.activeTabIndex != _lastActiveTabIndex) {
      _lastActiveTabIndex = widget.fileService.activeTabIndex;
      _updateControllerText();
      // A new/activated tab is what the user wants to type into: focus it so
      // the caret shows and completion works without an extra click.
      _requestFocusAfterFrame();
    } else if (_controller.text != widget.fileService.fileContent) {
      _reloadControllerText();
    }
  }

  void _reloadControllerText() {
    final newContent = widget.fileService.fileContent;
    final oldText = _controller.text;
    final oldSelection = _controller.selection;
    final double oldScrollOffset = _editorScrollController.hasClients
        ? _editorScrollController.offset
        : 0.0;

    final oldOffset = oldSelection.baseOffset.clamp(0, oldText.length);
    final oldLine = oldText.substring(0, oldOffset).split('\n').length - 1;

    final config = LanguageConfig.resolve(
      _filePath,
      newContent,
      preferredLanguage: widget.languageOverride,
    ).language;
    _applyGrammar(config.highlightLanguage);

    _programmaticText = newContent;
    _controller.text = newContent;

    final newLines = newContent.split('\n');
    final targetLine = oldLine.clamp(0, newLines.length - 1);
    int newOffset = 0;
    for (int i = 0; i < targetLine; i++) {
      newOffset += newLines[i].length + 1;
    }
    newOffset = newOffset.clamp(0, newContent.length);
    _controller.selection = TextSelection.collapsed(offset: newOffset);

    if (_editorScrollController.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_editorScrollController.hasClients) {
          final maxExtent = _editorScrollController.position.maxScrollExtent;
          _editorScrollController.jumpTo(oldScrollOffset.clamp(0.0, maxExtent));
        }
      });
    }
  }

  void _updateControllerText() {
    final newContent = widget.fileService.fileContent;
    final config = LanguageConfig.resolve(
      _filePath,
      newContent,
      preferredLanguage: widget.languageOverride,
    ).language;
    _applyGrammar(config.highlightLanguage);
    if (_controller.text != newContent) {
      _programmaticText = newContent;
      _controller.text = newContent;
      _controller.selection = TextSelection.collapsed(
        offset: newContent.length,
      );
    }
    if (widget.debugger != null) {
      if (newContent.trim().isEmpty) {
        // Notifies the debugger's listeners (PanelLayout rebuilds), so never
        // from inside a build (see [_outsideBuild]).
        final debugger = widget.debugger!;
        final path = _filePath;
        _outsideBuild(() => debugger.clearBreakpointsForFile(path));
      } else {
        final lineCount = newContent.split('\n').length;
        widget.debugger!.breakpoints.removeWhere(
          (bp) =>
              (bp.filePath == _filePath ||
                  bp.filePath == widget.fileService.currentFilePath ||
                  bp.filePath == widget.fileService.fileName) &&
              bp.line > lineCount,
        );
      }
    }
    setState(() {});
  }

  bool _hasBreakpoint(int line) => _breakpointsOn(line).isNotEmpty;

  /// The debugger's breakpoints on [line] of this file (same path rule as
  /// [_hasBreakpoint]).
  Iterable<Breakpoint> _breakpointsOn(int line) {
    final path = _filePath;
    final debugger = widget.debugger;
    if (debugger == null) return const <Breakpoint>[];
    return debugger.breakpoints.where(
      (bp) =>
          (bp.filePath == path ||
              bp.filePath == widget.fileService.currentFilePath ||
              bp.filePath == widget.fileService.fileName) &&
          bp.line == line,
    );
  }

  /// The condition of the breakpoint on [line], or null.
  String? _conditionOn(int line) {
    for (final bp in _breakpointsOn(line)) {
      if (bp.condition != null) return bp.condition;
    }
    return null;
  }

  /// Right click on a line with a breakpoint: `Condition...` for it. Nothing
  /// opens for a line without one, or when the debugger takes no conditions.
  Future<void> _onGutterSecondaryTap(int line, Offset globalPosition) async {
    final debugger = widget.debugger;
    if (line <= 0 ||
        debugger == null ||
        !debugger.supportsBreakpointConditions ||
        !_hasBreakpoint(line)) {
      return;
    }
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final local = overlay.globalToLocal(globalPosition);
    final position = RelativeRect.fromRect(
      Rect.fromLTWH(local.dx, local.dy, 0, 0),
      Offset.zero & overlay.size,
    );
    final result = await showBreakpointConditionEditor(
      context,
      position: position,
      current: _conditionOn(line) ?? '',
      language: debugger.watchLanguage,
    );
    if (result == null || !mounted) return;
    final paths = _breakpointsOn(line).map((bp) => bp.filePath).toSet();
    for (final path in paths) {
      debugger.setBreakpointCondition(path, line, result);
    }
    setState(() {});
  }

  void _toggleBreakpoint(int line) {
    // A wrapped line's continuation row carries no line number (`0`); tapping
    // it used to set a breakpoint on line 0 - an entry every debugger rejects.
    if (line <= 0) return;
    final path = _filePath;
    if (widget.debugger == null) return;
    if (_hasBreakpoint(line)) {
      widget.debugger!.removeBreakpoint(path, line);
      if (widget.fileService.currentFilePath != null) {
        widget.debugger!.removeBreakpoint(
          widget.fileService.currentFilePath!,
          line,
        );
      }
    } else {
      widget.debugger!.setBreakpoint(path, line);
    }
    setState(() {});
  }

  Offset _computeCursorScreenPosition() {
    try {
      final RenderBox? box =
          _editorKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return const Offset(100, 100);

      final editorGlobalPosition = box.localToGlobal(Offset.zero);
      final text = _controller.text;
      final selection = _controller.selection;
      final offset = selection.isValid && selection.start >= 0
          ? selection.start
          : 0;
      final (lineNumber, _) = _offsetToLineColumn(text, offset);

      final Offset cursorPosition =
          editorGlobalPosition +
          Offset(8, 8 + lineNumber * _metrics.lineHeight);

      return cursorPosition + const Offset(0, 24);
    } catch (_) {
      return const Offset(100, 100);
    }
  }

  /// Size of the editor area the popups must stay inside.
  Size _editorBounds() {
    final box =
        _editorStackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) return box.size;
    final media = MediaQuery.maybeOf(context);
    return media?.size ?? const Size(800, 600);
  }

  /// The caret rectangle in the editor Stack's coordinates.
  ///
  /// Uses the renderer's own caret rect (the same source as the current-line
  /// band) and converts it from global to Stack-local space, which is what a
  /// `Positioned` child expects.
  Rect _caretAnchorRect() {
    final stackBox =
        _editorStackKey.currentContext?.findRenderObject() as RenderBox?;
    final editable = _renderEditable();
    if (stackBox != null &&
        editable != null &&
        editable.hasSize &&
        !editable.debugNeedsLayout) {
      final selection = _controller.selection;
      final offset = selection.isValid ? selection.start : 0;
      final clamped = offset.clamp(0, _controller.text.length);
      final local = editable.getLocalRectForCaret(
        TextPosition(offset: clamped),
      );
      final global = editable.localToGlobal(local.topLeft);
      final localInStack = stackBox.globalToLocal(global);
      final height = local.height > 0 ? local.height : _metrics.lineHeight;
      return Rect.fromLTWH(
        localInStack.dx,
        localInStack.dy,
        local.width > 0 ? local.width : 1,
        height,
      );
    }

    // Before the first layout: fall back to the estimated caret position.
    final global = _computeCursorScreenPosition();
    final localInStack = stackBox == null
        ? global
        : stackBox.globalToLocal(global);
    return Rect.fromLTWH(
      localInStack.dx,
      localInStack.dy,
      1,
      _metrics.lineHeight,
    );
  }

  void _requestCompletion() async {
    // Only suggest while the user is actually typing. Opening a file (or the
    // first mouse move over the editor) must not pop the list on its own.
    if (!_isTyping) {
      _dismissCompletion();
      return;
    }

    // `#` at the start of a C/C++ line: the directives are a fixed list, so
    // they are shown at once without asking the server.
    final caret = _controller.selection;
    if (caret.isValid && caret.isCollapsed && _offersDirectives(caret.start)) {
      ++_completionRequestId;
      _presentCompletion(
        CompletionFilter.preprocessorCompletions(),
        offset: caret.start,
        // Complete as it is: no retry should replace it with server items.
        fromServer: true,
      );
      return;
    }

    final filePath = _filePath;
    final config = LanguageConfig.fromPathOrContent(filePath, _controller.text);
    final language = config.highlightLanguage;

    final selection = _controller.selection;
    final offset =
        (selection.isValid && selection.isCollapsed && selection.start >= 0)
        ? selection.start
        : _controller.text.length;

    final lspConnected = widget.lspService.isConnected;
    final decision = CompletionFilter.decide(
      text: _controller.text,
      offset: offset,
      language: language,
      lspConnected: lspConnected,
      triggerCharacters: lspConnected
          ? widget.lspService.triggerCharacters
          : const <String>{},
    );

    if (!decision.shouldRequest) {
      _dismissCompletion();
      return;
    }

    // A trigger character (e.g. `.`) must open the list immediately, without
    // waiting for the typing debounce — the caller already skipped the
    // debounce for this case.
    final requestId = ++_completionRequestId;
    final started = DateTime.now();
    final (line, column) = _offsetToLineColumn(_controller.text, offset);

    List<CompletionItem> serverItems = const <CompletionItem>[];
    if (lspConnected) {
      // A connected server is not necessarily a *responsive* one: a server that
      // is still indexing (or rooted at the wrong folder) must not keep the
      // popup empty for the whole JSON-RPC deadline. The local list is shown
      // after [kCompletionServerGrace] and the retry below upgrades it when the
      // real answer arrives; the pending request is simply left to finish.
      serverItems = await widget.lspService
          .requestCompletion(
            _lspDocumentPath,
            line + 1,
            column + 1,
            triggerKind: decision.triggerKind,
            triggerCharacter: decision.triggerCharacter,
          )
          .timeout(
            kCompletionServerGrace,
            onTimeout: () => const <CompletionItem>[],
          );
    }
    if (!mounted || requestId != _completionRequestId) return;

    final usedServer = serverItems.isNotEmpty;
    // Fall back to the offline keyword/token list when no server is attached
    // or the server returned nothing (yet). The retry below upgrades this list
    // as soon as the server has a real answer.
    final items = usedServer
        ? serverItems
        : CompletionFilter.generateFallbackCompletions(
            _controller.text,
            CompletionFilter.currentWord(_controller.text, offset),
            language,
          );
    _presentCompletion(
      items,
      offset: offset,
      fromServer: usedServer,
      started: started,
    );
  }

  /// Shows [items] (already merged with nothing) in the popup.
  ///
  /// Every source goes through here, so snippets, the filter and the retry all
  /// see the same list and the server's `kindInt`/`detail` are never dropped.
  void _presentCompletion(
    List<CompletionItem> items, {
    required int offset,
    required bool fromServer,
    DateTime? started,
  }) {
    final currentWord = CompletionFilter.currentWord(_controller.text, offset);
    final language = LanguageConfig.fromPathOrContent(
      _filePath,
      _controller.text,
    ).highlightLanguage;
    // Built-in snippets (Dart, plus a `main` template for C, C++, Python and
    // ARM64) are offered by both the LSP and the offline path, but never after
    // member access (`.`).
    final merged = mergeSnippets(
      items,
      snippetCompletions(
        prefix: currentWord,
        language: language,
        previousChar: CompletionFilter.previousChar(_controller.text, offset),
      ),
    );
    final List<CompletionItem> filtered = CompletionFilter.filter(
      merged,
      currentWord,
      documentText: _controller.text,
      offset: offset,
      // `stdio.h`, not `stdio.h>`: the closer is handled on accept.
    ).map(CompletionFilter.headerWithoutCloser).toList();

    _logCompletion(
      source: fromServer ? 'lsp' : 'local',
      path: _lspDocumentPath,
      items: filtered,
      started: started,
    );

    if (filtered.isEmpty) {
      _dismissCompletion();
      return;
    }

    _hideCompletionDoc();
    _resolvedItems.clear();
    _resolveRequests.clear();
    setState(() {
      _completionItems = filtered;
      _selectedCompletionIndex = -1;
      _cursorScreenOffset = _computeCursorScreenPosition();
    });
    _scheduleCompletionDoc();
    if (fromServer) {
      _cancelCompletionRetry();
    } else {
      _scheduleCompletionRetry(currentWord);
    }
  }

  /// One lowercase line per completion request (opt-in to read a slow startup).
  void _logCompletion({
    required String source,
    required String path,
    required List<CompletionItem> items,
    DateTime? started,
  }) {
    final elapsed = DateTime.now().difference(_appStartTime).inMilliseconds;
    final took = started == null
        ? 0
        : DateTime.now().difference(started).inMilliseconds;
    final firstThree = items
        .take(3)
        .map(
          (item) =>
              '${item.kindInt ?? '-'}:${item.displayLabel}'
              '${item.detail == null ? '' : ' (${item.detail})'}',
        )
        .join(' | ');
    debugPrint(
      '[completion] +${elapsed}ms ${took}ms path=$path source=$source '
      'items=${items.length} first=$firstThree',
    );
  }

  /// Retries the server while the popup is open and its list is local.
  ///
  /// 300 ms → 1 s → 2 s → every 2 s, giving up 20 s after the first local
  /// answer. A non-empty answer [replaces] the open list; an empty one keeps it
  /// and tries again.
  void _scheduleCompletionRetry(String prefix) {
    if (!mounted || !_showAutocomplete) return;
    final now = DateTime.now();
    final deadline = _completionRetryDeadline ??= now.add(
      CompletionRetry.window,
    );
    if (now.isAfter(deadline)) {
      _cancelCompletionRetry(keepDeadline: false);
      return;
    }
    final delay = CompletionRetry.delayFor(_completionRetryAttempt);
    _completionRetryAttempt++;
    _completionRetryPrefix = prefix;
    _completionRetry?.cancel();
    _completionRetry = Timer(delay, _retryCompletion);
  }

  void _cancelCompletionRetry({bool keepDeadline = false}) {
    _completionRetry?.cancel();
    _completionRetry = null;
    _completionRetryAttempt = 0;
    _completionRetryPrefix = null;
    if (!keepDeadline) _completionRetryDeadline = null;
  }

  Future<void> _retryCompletion() async {
    if (!mounted || !_showAutocomplete) {
      _cancelCompletionRetry();
      return;
    }
    final selection = _controller.selection;
    if (!selection.isValid || !selection.isCollapsed) {
      _cancelCompletionRetry();
      return;
    }
    final offset = selection.start;
    final word = CompletionFilter.currentWord(_controller.text, offset);
    if (word != _completionRetryPrefix) {
      _cancelCompletionRetry();
      return;
    }
    if (!widget.lspService.isConnected || word.isEmpty) {
      _scheduleCompletionRetry(word);
      return;
    }

    final requestId = ++_completionRequestId;
    final started = DateTime.now();
    final (line, column) = _offsetToLineColumn(_controller.text, offset);
    final items = await widget.lspService.requestCompletion(
      _lspDocumentPath,
      line + 1,
      column + 1,
      triggerKind: 1,
    );
    if (!mounted || requestId != _completionRequestId) return;
    if (items.isEmpty) {
      _scheduleCompletionRetry(word);
      return;
    }
    // The prefix is unchanged (checked above), so upgrading the open list
    // cannot disturb typing; focus is never touched.
    _presentCompletion(
      items,
      offset: offset,
      fromServer: true,
      started: started,
    );
  }

  /// Starts the retry clock from scratch for a new prefix.
  void _resetCompletionRetry() {
    _cancelCompletionRetry();
  }

  String _currentWordAtCursor() => CompletionFilter.currentWord(
    _controller.text,
    _controller.selection.start,
  );

  (int, int) _offsetToLineColumn(String text, int offset) {
    int line = 0;
    int lastNewline = -1;
    for (int i = 0; i < offset && i < text.length; i++) {
      if (text[i] == '\n') {
        line++;
        lastNewline = i;
      }
    }
    final column = offset - (lastNewline + 1);
    return (line, column);
  }

  /// Moves the highlighted completion by [delta] rows.
  ///
  /// Arrow keys and Tab pass [wrap], so Up on the first row lands on the last
  /// one and Down on the last row lands on the first.
  void _moveSelection(int delta, {bool wrap = false}) {
    if (_completionItems.isEmpty) return;
    setState(() {
      if (_selectedCompletionIndex < 0) {
        // Nothing is highlighted yet (the popup opens with no selection), so
        // the first arrow press lands on an end of the list: Down → first,
        // Up → last, the way desktop editors behave.
        _selectedCompletionIndex = delta > 0 ? 0 : _completionItems.length - 1;
      } else if (wrap) {
        final count = _completionItems.length;
        _selectedCompletionIndex = (_selectedCompletionIndex + delta) % count;
      } else {
        _selectedCompletionIndex = (_selectedCompletionIndex + delta).clamp(
          0,
          _completionItems.length - 1,
        );
      }
    });
    _scheduleCompletionDoc();
  }

  /// Resolves [item] once per popup and caches the answer.
  ///
  /// Resolving is what brings the automatic import (`additionalTextEdits`) and
  /// the full dartdoc in; when the server does not advertise
  /// `resolveProvider` this returns `null` immediately.
  Future<ResolvedCompletionItem?> _resolveFor(CompletionItem item) {
    final cached = _resolvedItems[item];
    if (cached != null) return Future<ResolvedCompletionItem?>.value(cached);
    final inFlight = _resolveRequests[item];
    if (inFlight != null) return inFlight;

    final future = widget.lspService
        .resolveCompletionItem(item, filePath: _lspDocumentPath)
        .then((value) {
          if (value != null) _resolvedItems[item] = value;
          return value;
        })
        .whenComplete(() {
          _resolveRequests.remove(item);
        });
    _resolveRequests[item] = future;
    return future;
  }

  /// Restarts the documentation pipeline for the selected row.
  ///
  /// Two independent clocks:
  /// * [_docDebounceDelay] (150 ms) resolves the item, so the docs and the
  ///   automatic import are cached well before an accept;
  /// * [kCompletionDocPanelDelay] (2 s) shows the panel, but only if the
  ///   selection is still on the same item and nothing has been pressed.
  ///
  /// Any selection change or key press calls [_hideCompletionDoc] and starts
  /// again from zero.
  void _scheduleCompletionDoc() {
    _hideCompletionDoc();
    if (!mounted ||
        _completionItems.isEmpty ||
        _selectedCompletionIndex < 0 ||
        _selectedCompletionIndex >= _completionItems.length) {
      return;
    }

    final item = _completionItems[_selectedCompletionIndex];
    final requestId = ++_docRequestId;

    _docDebounce = Timer(_docDebounceDelay, () {
      unawaited(
        _resolveFor(item).then((resolved) {
          _debugLogDoc(item, resolved);
        }),
      );
    });

    _docPanelTimer = Timer(kCompletionDocPanelDelay, () async {
      final resolved = await _resolveFor(item);
      if (!mounted || requestId != _docRequestId) return;
      if (_completionItems.isEmpty ||
          _selectedCompletionIndex < 0 ||
          _selectedCompletionIndex >= _completionItems.length ||
          _completionItems[_selectedCompletionIndex] != item) {
        return;
      }
      _setCompletionDoc(_documentationFor(item, resolved));
    });
  }

  /// Hides the panel immediately and invalidates any pending resolve/display.
  ///
  /// The per-popup resolve cache is kept: resolving early is what makes accept
  /// fast, and moving the selection away and back must not need a new request.
  void _hideCompletionDoc() {
    _docDebounce?.cancel();
    _docDebounce = null;
    _docPanelTimer?.cancel();
    _docPanelTimer = null;
    _docRequestId++;
    if (_completionDoc != null && mounted) {
      setState(() => _completionDoc = null);
    }
  }

  /// One line per resolved item, so a missing panel can be traced to the server
  /// answer instead of guessed at.
  void _debugLogDoc(CompletionItem item, ResolvedCompletionItem? resolved) {
    final doc = resolved?.documentation;
    debugPrint(
      '[completion-doc] "${item.displayLabel}" resolved=${resolved != null} '
      'documentation=${doc == null ? 'none' : '${doc.length} chars'} '
      'detail=${resolved?.detail == null ? 'none' : 'present'}',
    );
  }

  /// Plain-text documentation: the resolved docs first, then the server's
  /// `detail` (some items only carry their text there), then whatever came
  /// with the list itself.
  String? _documentationFor(
    CompletionItem item,
    ResolvedCompletionItem? resolved,
  ) {
    final candidates = <String?>[
      resolved?.documentation,
      resolved?.detail,
      item.documentation,
    ];
    for (final raw in candidates) {
      if (raw != null && raw.trim().isNotEmpty) {
        return formatCompletionDocumentation(raw);
      }
    }
    return null;
  }

  void _setCompletionDoc(String? doc) {
    if (_completionDoc == doc) return;
    setState(() => _completionDoc = doc);
  }

  Future<void> _acceptSelected() async {
    if (_acceptingCompletion) return;
    if (_completionItems.isEmpty) return;
    if (_selectedCompletionIndex < 0 ||
        _selectedCompletionIndex >= _completionItems.length) {
      return;
    }

    final item = _completionItems[_selectedCompletionIndex];
    final insertText = item.effectiveInsert;
    if (insertText.isEmpty) return;

    final selection = _controller.selection;
    if (!selection.isValid || !selection.isCollapsed) {
      _dismissCompletion();
      return;
    }

    final text = _controller.text;
    final offset = selection.start;

    final isHeader = CompletionFilter.isHeaderCompletion(item);
    int wordStart = offset;
    if (isHeader) {
      // `stdio.` / `sys/ty`: the whole typed header name is replaced.
      wordStart = CompletionFilter.headerNameStart(text, offset);
    } else {
      while (wordStart > 0) {
        final char = text[wordStart - 1];
        if (RegExp(r'[a-zA-Z0-9_]').hasMatch(char)) {
          wordStart--;
        } else {
          break;
        }
      }
    }

    _acceptingCompletion = true;
    try {
      // The automatic import (if any) only arrives from resolve.
      final resolved = await _resolveFor(item);
      if (!mounted) return;

      // The document moved on while we waited: do not apply a stale edit.
      final currentSelection = _controller.selection;
      if (_controller.text != text ||
          !currentSelection.isValid ||
          !currentSelection.isCollapsed ||
          currentSelection.start != offset) {
        return;
      }

      // 3./4. Snippet expansion and the parentheses rule live in one pure
      // helper so both are table-testable.
      final insertion = buildCompletionInsertion(
        insertText: insertText,
        kindInt: item.kindInt,
        kind: item.kind,
        insertTextFormat: item.insertTextFormat,
        indent: _currentLineIndent(),
        nextCharIsParen: offset < text.length && text[offset] == '(',
        // Server snippets (`if (${1:condition})`, `return ${1:expression};`)
        // describe their holes with words; the built-in templates keep theirs.
        emptyPlaceholders: item.raw != null,
      );

      // 5. Main insertion plus every server edit (the auto-import lands above
      // the caret, so the caret is shifted past it).
      // A header name gets exactly one closer: an existing `>` / `"` right
      // after the caret (the `#include <>` template) is reused, otherwise it
      // is added. Either way the caret lands after it.
      var mainText = insertion.text;
      var mainEnd = offset;
      var mainCaret = insertion.caretOffset;
      if (isHeader) {
        final closer = CompletionFilter.headerCloserFor(text, wordStart);
        if (closer.isNotEmpty) {
          if (offset < text.length && text[offset] == closer) {
            mainEnd = offset + 1;
          }
          mainText = '$mainText$closer';
          mainCaret = mainText.length;
        }
      }
      final edits = <CompletionEdit>[
        CompletionEdit(start: wordStart, end: mainEnd, newText: mainText),
      ];
      final additional = _usableAdditionalEdits(item, resolved);
      for (final edit in additional) {
        edits.add(
          CompletionEdit(
            start: offsetFromLineCharacter(
              text,
              line: edit.startLine,
              character: edit.startCharacter,
            ),
            end: offsetFromLineCharacter(
              text,
              line: edit.endLine,
              character: edit.endCharacter,
            ),
            newText: edit.newText,
          ),
        );
      }

      final (newText, newOffset) = applyCompletionEdits(
        text: text,
        edits: edits,
        primaryIndex: 0,
        caretOffsetInPrimary: mainCaret,
      );

      _programmaticText = newText;
      _controller.text = newText;
      _controller.selection = TextSelection.collapsed(offset: newOffset);

      // Record accepted completion for MRU ranking.
      CompletionFilter.recordCompletion(item.displayLabel);
    } finally {
      _acceptingCompletion = false;
      if (mounted) _dismissCompletion();
    }
  }

  /// The additional (auto-import) edits that are still safe to apply.
  ///
  /// The server computed them for the document version it resolved against.
  /// If the buffer has moved on since, the ranges describe text that no longer
  /// exists, so the import is skipped instead of corrupting the buffer.
  List<CompletionTextEdit> _usableAdditionalEdits(
    CompletionItem item,
    ResolvedCompletionItem? resolved,
  ) {
    final edits = (resolved != null && resolved.additionalTextEdits.isNotEmpty)
        ? resolved.additionalTextEdits
        : item.additionalTextEdits;
    if (edits.isEmpty) return const [];

    final resolvedVersion = resolved?.documentVersion;
    if (resolvedVersion == null) return edits;

    final currentVersion = widget.lspService.documentVersion(_lspDocumentPath);
    if (currentVersion != null && currentVersion != resolvedVersion) {
      return const [];
    }
    return edits;
  }

  /// Returns the indentation (leading whitespace) of the line containing the caret.
  String _currentLineIndent() {
    final text = _controller.text;
    final offset = _controller.selection.start;
    int lineStart = text.lastIndexOf('\n', offset - 1);
    lineStart = (lineStart == -1) ? 0 : lineStart + 1;
    final line = text.substring(lineStart, offset);
    final match = RegExp(r'^[ \t]*').firstMatch(line);
    return match?.group(0) ?? '';
  }

  /// Public entry for the Edit > "Trigger Completion" command and for
  /// the Ctrl+Shift+Space / Ctrl+Space shortcuts.  Ignores the minimum-prefix /
  /// debounce rules, uses `triggerKind = 1` (Invoked) and keeps the existing
  /// stale-response / out-of-focus dismissal.
  void triggerCompletion() {
    setState(() => _isTyping = true);
    _completionDebounce?.cancel();
    // Force an immediate request with an empty/any prefix.
    _requestCompletionWithTrigger(triggerKind: 1);
  }

  /// The menu/shortcut entry point: a menu takes the focus away from the text
  /// field, so the focus is restored first (after the menu has closed) and the
  /// popup then opens at the caret the editor had before it was unfocused.
  void triggerCompletionFromCommand() {
    _focusNode.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusNode.requestFocus();
      triggerCompletion();
    });
    // A post-frame callback only runs when a frame is produced; an idle
    // editor has nothing else to schedule one.
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Whether the text field has the keyboard focus.
  bool get hasEditorFocus => _focusNode.hasFocus;

  /// Runs [command] exactly as its keyboard shortcut would (`Cmd+Z`,
  /// `Cmd+C`, ...): the text field's own intent is invoked, so the toolbar,
  /// the Edit menu and the keyboard share one undo history and one clipboard
  /// path.
  ///
  /// The focus is restored first (a menu or a click elsewhere may have taken
  /// it), then the intent runs after the frame.
  void runEditCommand(EditorCommand command) {
    _focusNode.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // The text field's Focus sits below its Actions and UndoHistory, so the
      // intent resolves to the field's own handlers.
      final target = _focusNode.context;
      if (target == null) return;
      final Intent intent = switch (command) {
        EditorCommand.undo => const UndoTextIntent(
          SelectionChangedCause.toolbar,
        ),
        EditorCommand.redo => const RedoTextIntent(
          SelectionChangedCause.toolbar,
        ),
        EditorCommand.cut => const CopySelectionTextIntent.cut(
          SelectionChangedCause.toolbar,
        ),
        EditorCommand.copy => CopySelectionTextIntent.copy,
        EditorCommand.paste => const PasteTextIntent(
          SelectionChangedCause.toolbar,
        ),
      };
      Actions.maybeInvoke(target, intent);
      _dismissCompletion();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Same code path as automatic triggering but with caller-specified
  /// trigger kind (used by the manual command above).
  void _requestCompletionWithTrigger({required int triggerKind}) async {
    if (!_isTyping) {
      _dismissCompletion();
      return;
    }
    final filePath = _filePath;
    final config = LanguageConfig.fromPathOrContent(filePath, _controller.text);
    final language = config.highlightLanguage;
    final selection = _controller.selection;
    final offset =
        (selection.isValid && selection.isCollapsed && selection.start >= 0)
        ? selection.start
        : _controller.text.length;
    final requestId = ++_completionRequestId;
    final started = DateTime.now();
    final (line, column) = _offsetToLineColumn(_controller.text, offset);

    final lspConnected = widget.lspService.isConnected;
    var items = const <CompletionItem>[];
    var usedServer = false;
    if (lspConnected) {
      items = await widget.lspService.requestCompletion(
        _lspDocumentPath,
        line + 1,
        column + 1,
        triggerKind: triggerKind,
      );
      usedServer = items.isNotEmpty;
      // A connected server that has nothing to offer means "nothing": the
      // manual command must not fill the list with offline keywords the server
      // deliberately did not suggest.
      if (!usedServer) {
        if (mounted && requestId == _completionRequestId) {
          _dismissCompletion();
        }
        return;
      }
    }
    if (!mounted || requestId != _completionRequestId) return;
    if (!usedServer) {
      items = CompletionFilter.generateFallbackCompletions(
        _controller.text,
        CompletionFilter.currentWord(_controller.text, offset),
        language,
      );
    }
    _presentCompletion(
      items,
      offset: offset,
      fromServer: usedServer,
      started: started,
    );
  }

  void _dismissCompletion() {
    _completionRequestId++;
    _completionDebounce?.cancel();
    _cancelCompletionRetry();
    _hideCompletionDoc();
    _resolvedItems.clear();
    _resolveRequests.clear();
    if (_completionItems.isEmpty && _selectedCompletionIndex == -1) return;
    setState(() {
      _completionItems = [];
      _selectedCompletionIndex = -1;
    });
  }

  void _dismissHover() {
    _hoverDebounce?.cancel();
    setState(() {
      _hoverInfo = null;
    });
  }

  void _requestHover() {
    final filePath = widget.fileService.currentFilePath;
    if (filePath == null || !widget.lspService.isConnected) return;

    if (_isTyping || _showAutocomplete) {
      _hoverDebounce?.cancel();
      _dismissHover();
      return;
    }

    _hoverDebounce?.cancel();
    _hoverDebounce = Timer(const Duration(milliseconds: 500), () async {
      if (_isTyping || _showAutocomplete) {
        _dismissHover();
        return;
      }
      if (_controller.selection.isValid && _controller.selection.isCollapsed) {
        final offset = _controller.selection.start;
        final (line, column) = _offsetToLineColumn(_controller.text, offset);

        final hoverInfo = await widget.lspService.requestHover(
          filePath,
          line + 1,
          column + 1,
        );

        if (hoverInfo != null && mounted && !_isTyping && !_showAutocomplete) {
          setState(() {
            _hoverInfo = hoverInfo;
            _cursorScreenOffset = _computeCursorScreenPosition();
          });
        }
      }
    });
  }

  void _handleEnterPressed() {
    final selection = _controller.selection;
    if (!selection.isValid) return;

    final text = _controller.text;
    final start = selection.start;
    final end = selection.end;

    int lineStart = text.lastIndexOf('\n', start - 1);
    lineStart = (lineStart == -1) ? 0 : lineStart + 1;

    final currentLine = text.substring(lineStart, start);
    final match = RegExp(r'^(\s*)').firstMatch(currentLine);
    final currentIndent = match?.group(1) ?? '';

    final trimmed = currentLine.trimRight();
    final shouldIncrease =
        trimmed.endsWith('{') || trimmed.endsWith('(') || trimmed.endsWith('[');

    String newIndent = currentIndent;
    if (shouldIncrease) {
      newIndent += '  ';
    }

    final restOfText = text.substring(end);
    final trimmedRest = restOfText.trimLeft();
    final isBeforeClosingBracket =
        shouldIncrease &&
        (trimmedRest.startsWith('}') ||
            trimmedRest.startsWith(')') ||
            trimmedRest.startsWith(']'));

    String insertContent;
    int newCursorOffset;

    if (isBeforeClosingBracket) {
      insertContent = '\n$newIndent\n$currentIndent';
      newCursorOffset = start + 1 + newIndent.length;
    } else {
      insertContent = '\n$newIndent';
      newCursorOffset = start + insertContent.length;
    }

    final newText = text.replaceRange(start, end, insertContent);
    _programmaticText = newText;
    _controller.text = newText;
    _controller.selection = TextSelection.collapsed(offset: newCursorOffset);

    _dismissCompletion();
    _dismissHover();
  }

  /// Tab / Shift+Tab inside the editor.
  ///
  /// Tab never leaves the editor: it inserts two spaces at the caret, indents
  /// every line of a multi-line selection, or — with Shift — outdents by up to
  /// two spaces. The popup case is handled by the caller (it accepts the
  /// selected item instead).
  void _handleTabPressed({required bool shift}) {
    final text = _controller.text;
    final selection = _controller.selection;
    if (!selection.isValid) return;

    var start = selection.start;
    var end = selection.end;
    if (start > end) {
      final swap = start;
      start = end;
      end = swap;
    }

    final firstLineStart = _lineStartOffset(start);
    var lastLineStart = _lineStartOffset(end);
    // A selection that ends exactly at the start of a line does not include
    // that line.
    if (end > start && lastLineStart == end) {
      lastLineStart = _lineStartOffset(end - 1);
    }

    if (firstLineStart == lastLineStart) {
      if (shift) {
        _outdentLines(text, selection, <int>[firstLineStart]);
      } else if (selection.isCollapsed) {
        _replaceRange(start, end, '  ', caret: start + 2);
        _dismissHover();
      } else {
        // A selection inside one line is replaced by the indentation, like a
        // plain Tab in a text field.
        _replaceRange(start, end, '  ', caret: start + 2);
        _dismissHover();
      }
      return;
    }

    final lineStarts = <int>[];
    var lineStart = firstLineStart;
    while (lineStart <= lastLineStart) {
      lineStarts.add(lineStart);
      final newline = text.indexOf('\n', lineStart);
      if (newline == -1) break;
      lineStart = newline + 1;
    }

    if (shift) {
      _outdentLines(text, selection, lineStarts);
    } else {
      _indentLines(text, selection, lineStarts);
    }
    _dismissHover();
  }

  /// Adds two spaces at every start in [lineStarts] and keeps the selection
  /// covering the same characters (shifted right by the inserted spaces).
  void _indentLines(
    String text,
    TextSelection selection,
    List<int> lineStarts,
  ) {
    var newText = text;
    for (final start in lineStarts.reversed) {
      newText = newText.replaceRange(start, start, '  ');
    }

    var deltaStart = 0;
    var deltaEnd = 0;
    for (final start in lineStarts) {
      if (start <= selection.start) deltaStart += 2;
      if (start <= selection.end) deltaEnd += 2;
    }

    _programmaticText = newText;
    _controller.text = newText;
    _controller.selection = TextSelection(
      baseOffset: (selection.start + deltaStart).clamp(0, newText.length),
      extentOffset: (selection.end + deltaEnd).clamp(0, newText.length),
    );
  }

  /// Removes up to two leading spaces (or one tab) from every start in
  /// [lineStarts], adjusting the selection for the removed characters.
  void _outdentLines(
    String text,
    TextSelection selection,
    List<int> lineStarts,
  ) {
    final removals = <int, int>{}; // lineStart -> characters removed
    for (final start in lineStarts) {
      if (start >= text.length) {
        removals[start] = 0;
      } else if (text.startsWith('\t', start)) {
        removals[start] = 1;
      } else if (text.startsWith('  ', start)) {
        removals[start] = 2;
      } else if (text.startsWith(' ', start)) {
        removals[start] = 1;
      } else {
        removals[start] = 0;
      }
    }

    var newText = text;
    for (final start in lineStarts.reversed) {
      final remove = removals[start]!;
      if (remove > 0) {
        newText = newText.replaceRange(start, start + remove, '');
      }
    }

    var deltaStart = 0;
    var deltaEnd = 0;
    for (final start in lineStarts) {
      final remove = removals[start]!;
      if (remove == 0) continue;
      // Deltas are cumulative, so apply from the first line onwards.
      if (start <= selection.start) deltaStart += remove;
      if (start <= selection.end) deltaEnd += remove;
    }

    _programmaticText = newText;
    _controller.text = newText;
    _controller.selection = TextSelection(
      baseOffset: (selection.start - deltaStart).clamp(0, newText.length),
      extentOffset: (selection.end - deltaEnd).clamp(0, newText.length),
    );
  }

  /// Replaces `[start, end)` with [replacement] and puts the caret at [caret].
  void _replaceRange(
    int start,
    int end,
    String replacement, {
    required int caret,
  }) {
    final text = _controller.text;
    final newText = text.replaceRange(start, end, replacement);
    final newCaret = caret.clamp(0, newText.length);
    _programmaticText = newText;
    _controller.text = newText;
    _controller.selection = TextSelection.collapsed(offset: newCaret);
  }

  bool _tryHandleClosingBracket(String bracket) {
    final selection = _controller.selection;
    if (!selection.isValid || !selection.isCollapsed) return false;

    final text = _controller.text;
    final offset = selection.start;

    int lineStart = text.lastIndexOf('\n', offset - 1);
    lineStart = (lineStart == -1) ? 0 : lineStart + 1;

    final lineBeforeCursor = text.substring(lineStart, offset);

    if (RegExp(r'^\s+$').hasMatch(lineBeforeCursor) &&
        lineBeforeCursor.length >= 2) {
      final dedentedLine = lineBeforeCursor.substring(2) + bracket;
      final newText = text.replaceRange(lineStart, offset, dedentedLine);
      final newOffset = lineStart + dedentedLine.length;

      _programmaticText = newText;
      _controller.text = newText;
      _controller.selection = TextSelection.collapsed(offset: newOffset);

      _dismissCompletion();
      _dismissHover();
      return true;
    }
    return false;
  }

  /// Two-key chords (physical keys, so they work on any keyboard layout). Each
  /// one moves the caret without typing its letters:
  ///  * J + H: to the first character of the current line.
  ///  * J + K: to the end of the current line.
  ///  * J + L: to the code on the next line. A blank line gets the block's
  ///    indentation, and on the last line a new line is opened.
  ///  * F + D: exactly one character forward (onto the next line when the
  ///    caret is at the end of a line).
  ///  * S + D: exactly one character back (onto the previous line when the
  ///    caret is at the start of a line).
  ///  * J + F: moves the closing bracket at the caret past the expression after
  ///    it (see [moveCloserForward]). An active selection is kept as it was.
  static final List<_CaretChord> _caretChords = <_CaretChord>[
    _CaretChord(
      PhysicalKeyboardKey.keyJ,
      PhysicalKeyboardKey.keyH,
      (text, caret) =>
          (text: text, caret: lineCodeStartOffset(text: text, caret: caret)),
    ),
    _CaretChord(
      PhysicalKeyboardKey.keyJ,
      PhysicalKeyboardKey.keyK,
      (text, caret) =>
          (text: text, caret: lineEndOffset(text: text, caret: caret)),
    ),
    _CaretChord(
      PhysicalKeyboardKey.keyJ,
      PhysicalKeyboardKey.keyL,
      (text, caret) => goToNextLine(text: text, caret: caret),
    ),
    _CaretChord(
      PhysicalKeyboardKey.keyJ,
      PhysicalKeyboardKey.keyF,
      (text, caret) => moveCloserForward(text: text, caret: caret),
      keepsSelection: true,
    ),
    _CaretChord(
      PhysicalKeyboardKey.keyF,
      PhysicalKeyboardKey.keyD,
      (text, caret) =>
          (text: text, caret: caret < text.length ? caret + 1 : caret),
    ),
    _CaretChord(
      PhysicalKeyboardKey.keyS,
      PhysicalKeyboardKey.keyD,
      (text, caret) => (text: text, caret: caret > 0 ? caret - 1 : caret),
    ),
  ];

  /// Character each chord key typed when it went down, so the chord can take
  /// the first key's letter back out of the text.
  final Map<PhysicalKeyboardKey, String?> _chordKeyCharacters =
      <PhysicalKeyboardKey, String?>{};

  /// The editor as it was before each chord key typed its letter, so a chord
  /// can give back the selection that letter replaced.
  final Map<PhysicalKeyboardKey, TextEditingValue> _chordKeyValues =
      <PhysicalKeyboardKey, TextEditingValue>{};

  /// Two keys held down together act on the caret (see [_caretChords]).
  ///
  /// Only a real chord counts (the other key is still held when this one goes
  /// down), so typing `k` and then `j` normally is left alone. Returns true
  /// when the key was consumed.
  bool _tryStatementChord(KeyDownEvent event) {
    final key = event.physicalKey;
    if (!_caretChords.any((c) => c.a == key || c.b == key)) return false;
    _chordKeyCharacters[key] = event.character;
    _chordKeyValues[key] = _controller.value;

    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return false;
    }
    // D belongs to two chords: the partner that is held decides which one.
    final held = keyboard.physicalKeysPressed;
    _CaretChord? chord;
    PhysicalKeyboardKey? other;
    for (final c in _caretChords) {
      if (c.a != key && c.b != key) continue;
      final partner = c.a == key ? c.b : c.a;
      if (held.contains(partner)) {
        chord = c;
        other = partner;
        break;
      }
    }
    if (chord == null || other == null) return false;

    final selection = _controller.selection;
    if (!selection.isValid || !selection.isCollapsed) return false;

    final before = _chordKeyValues[other];
    if (chord.keepsSelection &&
        before != null &&
        before.selection.isValid &&
        !before.selection.isCollapsed) {
      _chordKeyCharacters[key] = null;
      _controller.value = before;
      _dismissCompletion();
      _dismissHover();
      return true;
    }

    // Take back the letter the first key already typed.
    var text = _controller.text;
    var caret = selection.start;
    final typed = _chordKeyCharacters[other];
    if (typed != null &&
        typed.isNotEmpty &&
        caret >= typed.length &&
        text.substring(caret - typed.length, caret) == typed) {
      text = text.replaceRange(caret - typed.length, caret, '');
      caret -= typed.length;
    }

    // This key was consumed; it typed nothing to take back later.
    _chordKeyCharacters[key] = null;
    final result = chord.apply(text, caret);
    // A real edit (not `_programmaticText`): the tab must see it.
    _controller.value = TextEditingValue(
      text: result.text,
      selection: TextSelection.collapsed(offset: result.caret),
    );
    _dismissCompletion();
    _dismissHover();
    return true;
  }

  /// Ctrl+D: duplicates the current line (or the selected lines) below it.
  /// Whether the caret at [offset] sits after a line-leading `#` in a buffer
  /// where that means a preprocessor directive: a C/C++ file, or a still
  /// language-less buffer whose first line this is (an empty Untitled tab).
  bool _offersDirectives(int offset) {
    final text = _controller.text;
    if (CompletionFilter.preprocessorPrefix(text, offset) == null) return false;
    final language = LanguageConfig.resolve(
      _filePath,
      text,
      preferredLanguage: widget.languageOverride,
    ).language.highlightLanguage;
    if (language == 'c' || language == 'cpp') return true;
    final lineStart = CompletionFilter.lineStartOf(text, offset);
    return LanguageConfig.fromExtensionOrNull(_filePath) == null &&
        widget.languageOverride == 'Auto' &&
        text.substring(0, lineStart).trim().isEmpty;
  }

  /// Ctrl+/ / Cmd+/: comments or uncomments every line the selection touches,
  /// with the comment prefix of the buffer's resolved language.
  void _toggleCommentInEditor() {
    final selection = _controller.selection;
    if (!selection.isValid) return;
    final language = LanguageConfig.resolve(
      _filePath,
      _controller.text,
      preferredLanguage: widget.languageOverride,
    ).language;
    final prefix = language.commentPrefix;
    if (prefix == null) return;
    final result = toggleComment(
      text: _controller.text,
      selectionStart: selection.start,
      selectionEnd: selection.end,
      overridePrefix: prefix,
    );
    // A real edit (not `_programmaticText`): the tab must see it.
    _controller.value = TextEditingValue(
      text: result.text,
      selection: TextSelection(
        baseOffset: result.selectionStart,
        extentOffset: result.selectionEnd,
      ),
    );
    _dismissCompletion();
  }

  /// Moves the current line (or the selected lines) up or down, or deletes
  /// them.
  bool _tryLineCommand(AppCommand? command) {
    final delete = command == AppCommand.deleteLine;
    final up = command == AppCommand.moveLineUp;
    if (!delete && !up && command != AppCommand.moveLineDown) return false;

    final selection = _controller.selection;
    if (!selection.isValid) return true;
    final result = delete
        ? deleteLines(
            text: _controller.text,
            selectionStart: selection.start,
            selectionEnd: selection.end,
          )
        : moveLines(
            text: _controller.text,
            selectionStart: selection.start,
            selectionEnd: selection.end,
            up: up,
          );
    // A real edit (not `_programmaticText`): the tab must see it.
    _controller.value = TextEditingValue(
      text: result.text,
      selection: TextSelection(
        baseOffset: result.selectionStart,
        extentOffset: result.selectionEnd,
      ),
    );
    _dismissCompletion();
    _dismissHover();
    return true;
  }

  /// F9: sets or removes a breakpoint on the caret's line.
  void toggleBreakpointAtCaret() => _toggleBreakpoint(_caretLine);

  bool _tryDuplicateLine(AppCommand? command) {
    if (command != AppCommand.duplicateLine) return false;
    final selection = _controller.selection;
    if (!selection.isValid) return true;
    final result = duplicateLines(
      text: _controller.text,
      selectionStart: selection.start,
      selectionEnd: selection.end,
    );
    // A real edit (not `_programmaticText`): the tab must see it.
    _controller.value = TextEditingValue(
      text: result.text,
      selection: TextSelection(
        baseOffset: result.selectionStart,
        extentOffset: result.selectionEnd,
      ),
    );
    _dismissCompletion();
    _dismissHover();
    return true;
  }

  KeyEventResult _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent) {
      // Any key press resets the documentation idle clock (and hides the panel
      // at once); navigation keys re-arm it through _scheduleCompletionDoc.
      _hideCompletionDoc();
      final command = ShortcutService.instance.commandFor(event);
      if (_tryFindCommand(command)) return KeyEventResult.handled;
      if (command == AppCommand.toggleComment) {
        _toggleCommentInEditor();
        return KeyEventResult.handled;
      }
      if (_findOpen &&
          !_showAutocomplete &&
          event.logicalKey == LogicalKeyboardKey.escape) {
        closeFind();
        return KeyEventResult.handled;
      }
      // Ctrl+D replaces macOS' "delete forward" inside the editor.
      if (_tryDuplicateLine(command) ||
          _tryLineCommand(command) ||
          _tryStatementChord(event)) {
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.arrowDown &&
          _showAutocomplete) {
        _moveSelection(1, wrap: true);
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.arrowUp &&
          _showAutocomplete) {
        _moveSelection(-1, wrap: true);
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.enter) {
        if (_showAutocomplete) {
          if (_selectedCompletionIndex >= 0) {
            _acceptSelected();
          } else {
            _dismissCompletion();
            _handleEnterPressed();
          }
        } else {
          _handleEnterPressed();
        }
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.tab) {
        // Ctrl+Tab switches tabs: the shell handles it.
        if (HardwareKeyboard.instance.isControlPressed) {
          _dismissCompletion();
          return KeyEventResult.ignored;
        }
        if (_showAutocomplete) {
          // Tab only walks the list (Shift+Tab walks back); Enter or a click
          // accepts the highlighted item.
          _moveSelection(
            HardwareKeyboard.instance.isShiftPressed ? -1 : 1,
            wrap: true,
          );
        } else {
          _handleTabPressed(shift: HardwareKeyboard.instance.isShiftPressed);
        }
        // Tab always belongs to the editor: returning `ignored` here let
        // Flutter's default focus traversal move the caret out of the field.
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.escape &&
          _showAutocomplete) {
        _dismissCompletion();
        return KeyEventResult.handled;
      } else {
        if (_tryAngleKey(event)) return KeyEventResult.handled;
        final char = event.character;
        if (char != null && (char == '}' || char == ')' || char == ']')) {
          if (_tryHandleClosingBracket(char)) {
            return KeyEventResult.handled;
          }
        }
      }
    }
    return KeyEventResult.ignored;
  }

  /// `<` / `>` / Backspace with the angle-bracket pairing of
  /// `angle_pair.dart`: `List<` and `#include <` get their `>`, a typed `>`
  /// steps over it, Backspace in an empty `<>` removes both. Comparisons and
  /// shifts (`a < b`, `cout <<`) are typed as usual.
  bool _tryAngleKey(KeyEvent event) {
    final selection = _controller.selection;
    if (!selection.isValid || !selection.isCollapsed) return false;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isMetaPressed ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed) {
      return false;
    }
    final text = _controller.text;
    final offset = selection.start;
    final AngleEdit? edit;
    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      edit = deleteEmptyAngle(text, offset);
    } else if (event.character == '<') {
      final language = LanguageConfig.resolve(
        _filePath,
        text,
        preferredLanguage: widget.languageOverride,
      ).language.highlightLanguage;
      edit = pairAngle(text, offset, language);
    } else if (event.character == '>') {
      edit = stepOverAngle(text, offset);
    } else {
      return false;
    }
    if (edit == null) return false;
    // A real edit (not `_programmaticText`): the tab and the completion
    // trigger see it, so `#include <` still opens the header list.
    _controller.value = TextEditingValue(
      text: edit.text,
      selection: TextSelection.collapsed(offset: edit.caret),
    );
    return true;
  }

  /// Text metrics shared with the editor. Wrapping must be measured with the
  /// exact style the field renders with — including its letter spacing — or
  /// the gutter predicts the wrong number of wrapped rows.
  /// A school-notebook theme: paper, lines and margin replace the gutter's own
  /// fill and edge.
  bool get _ruled =>
      ThemeService.instance.colors.editorPattern == CanvasPattern.ruled;

  EditorMetrics get _metrics => EditorMetrics.forFontSize(
    EditorSettingsService.instance.fontSize,
    family: EditorSettingsService.instance.fontFamily,
  );

  TextStyle get _editorTextStyle => _metrics.textStyle;

  /// Width the editor gives one character, measured with the exact style the
  /// code is rendered in (see [editorTextStyle]) instead of guessed.
  ///
  /// Menlo is monospace, so this single number lets `_gutterRows` decide which
  /// lines are short enough to skip text layout. Guessing it is what caused the
  /// gutter to drift: a `fontSize * 0.62` estimate gave 8.06px per character
  /// while the editor really paints 8.33px (the glyph advance plus the theme's
  /// 0.5px letter spacing), so a line of, say, 90 characters looked like it fit
  /// on one row when the editor had already wrapped it onto two — and every
  /// line number below it came up one row short.
  ///
  /// Measuring keeps the gate exact even if the font, size or letter spacing
  /// change, because it uses the same style the editor does.
  double _charAdvance(TextScaler scaler) {
    if (_charAdvanceCache != null &&
        _charAdvanceScaler == scaler &&
        _charAdvanceFontSize == _metrics.fontSize &&
        _charAdvanceFontFamily == _metrics.fontFamily) {
      return _charAdvanceCache!;
    }
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    );
    painter.text = TextSpan(text: '0000000000', style: _metrics.textStyle);
    painter.layout();
    final advance = painter.width / 10;
    painter.dispose();
    _charAdvanceCache = advance;
    _charAdvanceScaler = scaler;
    _charAdvanceFontSize = _metrics.fontSize;
    _charAdvanceFontFamily = _metrics.fontFamily;
    return advance;
  }

  /// Flat gutter rows: the logical line number for the first visual row of a
  /// line, and `0` for every continuation row produced by wrapping.
  ///
  /// The editor wraps long logical lines onto several visual rows, so drawing
  /// exactly one gutter row per logical line pushed the code one row further
  /// down for every wrapped line — very visible on long files.
  List<int> _gutterRows(String text, double maxWidth, TextScaler scaler) {
    final cached = _gutterRowsCache;
    if (cached != null &&
        cached.text == text &&
        cached.maxWidth == maxWidth &&
        cached.scaler == scaler &&
        cached.fontSize == _metrics.fontSize &&
        cached.fontFamily == _metrics.fontFamily) {
      // A cache filled by the renderer is authoritative; one filled by the
      // fallback below is only a stopgap until the next post-frame pass.
      if (cached.fromRenderer) return cached.rows;
      return cached.rows;
    }

    return _predictedGutterRows(text, maxWidth, scaler);
  }

  /// Queues an exact rebuild of the gutter rows from the renderer.
  ///
  /// The rows used to be *predicted* here (character advance × line length,
  /// then a `TextPainter` for the long lines). A prediction cannot be exact:
  /// Persian text is set in the fallback font, where a glyph is wider than the
  /// measured monospace advance, and the painter's width is not the TextField's
  /// real text width, so a line predicted as one row could render as two - and
  /// every number below it then sat one row too high. The renderer already knows
  /// the answer: `computeLineMetrics()` returns one entry per visual row, and
  /// each entry says whether it ended in a hard (`\n`) or a soft (wrap) break.
  void _queueGutterRowsRebuild() {
    if (_gutterRebuildQueued) return;
    _gutterRebuildQueued = true;
    _gutterRebuildAttempts = 0;
    _runGutterRowsRebuild();
  }

  /// One post-frame attempt; retries (bounded) while the renderer cannot be
  /// measured yet.
  ///
  /// The retry is the whole point: on the very first frame after the app opens
  /// with a large pasted document the editable is either absent or still
  /// `debugNeedsLayout`, and returning without rescheduling used to freeze the
  /// *predicted* rows - the numbers stayed a row off until any resize threw them
  /// away. Nothing else would ever have rebuilt them.
  void _runGutterRowsRebuild() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _gutterRebuildQueued = false;
        return;
      }
      final editable = _renderEditable();
      final ready =
          editable != null && editable.hasSize && !editable.debugNeedsLayout;
      final rows = ready ? _rowsFromRenderer(editable) : const <int>[];
      if (rows.isEmpty) {
        if (_gutterRebuildAttempts++ < 5) {
          // Ask for another frame, otherwise the callback would never fire.
          WidgetsBinding.instance.ensureVisualUpdate();
          _runGutterRowsRebuild();
          return;
        }
        _gutterRebuildQueued = false;
        return;
      }
      _gutterRebuildQueued = false;
      // The editor's own width is the wrap width, so it doubles as the key.
      final text = _controller.text;
      final scaler = _textScalerFor(_editorKey.currentContext);
      final maxWidth = editable!.size.width;
      final cache = _gutterRowsCache;
      if (cache != null &&
          cache.text == text &&
          cache.maxWidth == maxWidth &&
          cache.scaler == scaler &&
          cache.fontSize == _metrics.fontSize &&
          cache.fontFamily == _metrics.fontFamily &&
          cache.fromRenderer &&
          _sameRows(cache.rows, rows)) {
        return;
      }
      setState(() {
        _gutterRowsCache = _GutterRowsCache(
          text,
          maxWidth,
          scaler,
          rows,
          _metrics.fontSize,
          _metrics.fontFamily,
          fromRenderer: true,
        );
      });
    });
  }

  /// Gives a gutter number a box exactly one row tall, top- and right-aligned.
  ///
  /// `TextPainter` floors the strut's ascent and descent halves, so with Monaco
  /// the digit's own box is 1-3 px shorter than a row. Left to the row's
  /// centering, that put the digit at a half-pixel offset below the code and its
  /// current-line band. A full-row box keeps the digit's top on the row's top
  /// for every font, the way Menlo and Recursive already sit.
  Widget _pinnedToEditorBaseline(Widget digit) {
    return SizedBox(
      height: _metrics.lineHeight,
      child: Align(alignment: Alignment.topRight, child: digit),
    );
  }

  bool _gutterRebuildQueued = false;
  int _gutterRebuildAttempts = 0;

  static TextScaler _textScalerFor(BuildContext? context) {
    if (context == null) return TextScaler.noScaling;
    return MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
  }

  static bool _sameRows(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// The gutter rows exactly as the editor laid them out.
  ///
  /// One entry per visual row: the 1-based logical line number on the first row
  /// of a line, `0` on every continuation row produced by wrapping.
  ///
  /// Both halves come from the renderer, never from a prediction:
  /// * the row *count* is the caret travel from the first to the last offset
  ///   divided by the (uniform) line height;
  /// * the row of each logical line is where that line's caret actually is.
  List<int> _rowsFromRenderer(RenderEditable editable) {
    final text = _controller.text;
    final lineHeight = _metrics.lineHeight;
    if (lineHeight <= 0) return const <int>[1];

    // `getLocalRectForCaret` is in the editor's viewport space, so add the
    // scroll offset back to land in content space (row 0 = first line).
    final scrollOffset = _editorScrollController.hasClients
        ? _editorScrollController.offset
        : 0.0;
    double contentTop(int offset) =>
        editable
            .getLocalRectForCaret(
              TextPosition(offset: offset.clamp(0, text.length)),
            )
            .top +
        scrollOffset;

    final firstTop = contentTop(0);
    final lastTop = contentTop(text.length);
    final totalRows = (((lastTop - firstTop) / lineHeight).round() + 1).clamp(
      1,
      1000000,
    );
    // Sanity check against a stale layout: a line can never occupy less than one
    // row, so fewer rows than logical lines means the renderer is still showing
    // the *previous* text and the caller must retry (see
    // `_runGutterRowsRebuild`).
    final logicalLines = '\n'.allMatches(text).length + 1;
    if (totalRows < logicalLines) return const <int>[];
    final rows = List<int>.filled(totalRows, 0);

    var line = 1;
    var offset = 0;
    while (true) {
      final row = ((contentTop(offset) - firstTop) / lineHeight).round().clamp(
        0,
        totalRows - 1,
      );
      rows[row] = line;
      final next = text.indexOf('\n', offset);
      if (next < 0) break;
      offset = next + 1;
      line++;
    }
    return rows;
  }

  /// First-frame stopgap only: approximate the wrap count with a `TextPainter`.
  ///
  /// `_queueGutterRowsRebuild` replaces this with the renderer's own model on
  /// the next frame.
  List<int> _predictedGutterRows(
    String text,
    double maxWidth,
    TextScaler scaler,
  ) {
    final lines = text.split('\n');
    final rows = <int>[];
    // Menlo is monospace, so a line can only wrap once its character count
    // exceeds what fits; this cheap gate keeps most lines out of text layout.
    // The limit uses the *measured* character advance, so a line this short is
    // guaranteed to fit on one row — over-estimating the advance can only cost
    // a little extra layout, never an unmeasured wrapped line.
    final unwrappedCharLimit = (maxWidth / _charAdvance(scaler)).floor();
    TextPainter? painter;

    for (var i = 0; i < lines.length; i++) {
      // flutter_code_editor converts tabs to 2 spaces for display.
      final line = lines[i].replaceAll('\t', '  ');
      var visualRows = 1;

      if (line.length > unwrappedCharLimit) {
        painter ??= TextPainter(
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        );
        painter.text = TextSpan(
          text: line.isEmpty ? ' ' : line,
          style: _editorTextStyle,
        );
        painter.layout(maxWidth: maxWidth);
        visualRows = painter.computeLineMetrics().length.clamp(1, 1000);
      }

      rows.add(i + 1);
      for (var r = 1; r < visualRows; r++) {
        rows.add(0);
      }
    }
    painter?.dispose();

    _gutterRowsCache = _GutterRowsCache(
      text,
      maxWidth,
      scaler,
      rows,
      _metrics.fontSize,
      _metrics.fontFamily,
    );
    return rows;
  }

  /// Mirrors the editor's scroll offset onto the gutter so the numbers never
  /// scroll out of step with the code.
  void _syncGutterScroll() {
    if (!_gutterScrollController.hasClients ||
        !_editorScrollController.hasClients) {
      return;
    }
    final target = _editorScrollController.offset.clamp(
      _gutterScrollController.position.minScrollExtent,
      _gutterScrollController.position.maxScrollExtent,
    );
    if ((_gutterScrollController.offset - target).abs() > 0.5) {
      _gutterScrollController.jumpTo(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeTab = widget.fileService.activeTab;

    if (activeTab == null) {
      return Container(
        color: ThemeService.instance.colors.editorBackground,
        alignment: Alignment.center,
        child: Text(
          'No file open. Click Open or select a file.',
          style: TextStyle(
            fontSize: 13,
            fontFamily: 'Arial',
            color: ThemeService.instance.colors.editorText.withValues(
              alpha: 0.6,
            ),
          ),
        ),
      );
    }

    return CodeTheme(
      // The palette follows View > Syntax Colors. `CodeThemeData` compares by
      // its style map and the panel rebuilds on every settings notification, so
      // a scheme change repaints the field without recreating the controller
      // (no analysis, cursor or undo history is lost).
      data: CodeThemeData(
        styles: MultiLanguageHighlighter.getThemeStyles(
          EditorSettingsService.instance.syntaxScheme,
          // Keywords are drawn at normal weight in every font, exactly as in
          // Recursive Mono Casual; the same other words are bold in all five.
          false,
          ThemeService.instance.colors.dark,
          MultiLanguageHighlighter.boldBracketsAt(
            EditorSettingsService.instance.fontSize,
          ),
        ),
      ),
      child: Stack(
        key: _editorStackKey,
        children: [
          Container(
            color: ThemeService.instance.colors.editorBackground,
            // Both painters are always there, also for a plain canvas: a theme
            // switch must not move the text field in the tree, or it would lose
            // its undo history. The paper has its own boundary, so scrolling
            // never draws it again.
            child: Stack(
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _ruled ? const NotebookPaperPainter() : null,
                  ),
                ),
                CustomPaint(
                  painter: CanvasPatternPainter(
                    pattern: ThemeService.instance.colors.editorPattern,
                    color: _ruled
                        ? ThemeService.instance.colors.ruleColor!
                        : ThemeService.instance.colors.editorPattern ==
                              CanvasPattern.dots
                        ? ThemeService.instance.colors.dotColor
                        : ThemeService.instance.colors.gridColor,
                    cell: _ruled
                        ? _metrics.lineHeight
                        : ThemeService.instance.colors.editorPattern ==
                              CanvasPattern.grid
                        ? gridCell(_metrics.lineHeight)
                        : kDotSpacing,
                    // The code starts 8 px in, or under the ruled header.
                    origin: Offset(8, _ruled ? kRuledHeaderHeight : 7),
                    scroll: _editorScrollController,
                    // At the right edge of the line numbers.
                    marginX: _ruled ? 8 + _metrics.gutterWidth - 3.4 : null,
                    marginColor: ThemeService.instance.colors.marginColor,
                    headerColor: ThemeService.instance.colors.headerRuleColor,
                    headerHaloColor:
                        ThemeService.instance.colors.headerHaloColor,
                    paperColor: _ruled
                        ? ThemeService.instance.colors.editorBackground
                        : null,
                    drop: (_metrics.fontSize * _metrics.family.ruleDrop)
                        .roundToDouble(),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.max,
                    children: [
                      Expanded(
                        child: Padding(
                          // One padding around gutter and code, so the two
                          // always start on the same row.
                          padding: EdgeInsets.fromLTRB(
                            8,
                            _ruled ? kRuledHeaderHeight : 8,
                            8,
                            8,
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              // How the editor really wraps at this width, so every
                              // visual row gets a gutter row of its own.
                              final metrics = _metrics;
                              final editorWidth =
                                  (constraints.maxWidth -
                                          metrics.gutterWidth -
                                          gutterGap)
                                      .clamp(1.0, double.infinity);
                              // The field keeps 1 px plus the caret free on
                              // the right of every row.
                              final controller = _controller;
                              if (controller is BracketCodeController) {
                                controller.wrapWidth =
                                    editorWidth - kEditorCaretWidth - 1;
                              }
                              // Once the renderer has been measured its width is the
                              // key, so the exact rows survive rebuilds; before that
                              // (first frame) the computed width is the best guess.
                              final measured = _gutterRowsCache;
                              final keyWidth =
                                  measured != null && measured.fromRenderer
                                  ? measured.maxWidth
                                  : editorWidth;
                              final gutterRows = _gutterRows(
                                _controller.text,
                                keyWidth,
                                MediaQuery.textScalerOf(context),
                              );
                              // Diagnostics of the active document, grouped by line.
                              // Read from the per-URI map the server already fills.
                              final diagnosticsByLine = _diagnosticsByLine();
                              // The exact rows come from the renderer's own line
                              // metrics; schedule that pass for every width/text
                              // change (the value above is a one-frame stopgap).
                              //
                              // It is queued on *every* build, not just on text/width
                              // changes: on first open a big paste could be measured
                              // against the width the editor had before the panel
                              // settled, and the retry in `_runGutterRowsRebuild`
                              // plus this unconditional queue is what makes the model
                              // converge without the user resizing the window.
                              _queueGutterRowsRebuild();

                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Gutter for breakpoints & line numbers
                                  Container(
                                    width: metrics.gutterWidth,
                                    color: _ruled
                                        ? null
                                        : ThemeService
                                              .instance
                                              .colors
                                              .editorLineNumberBg,
                                    // Visual C++ style margin: a darker breakpoint
                                    // strip, right-aligned numbers and a sunken edge
                                    // next to the code, all inside the gutter's own
                                    // width, so no metric moves.
                                    child: Stack(
                                      children: [
                                        Positioned(
                                          top: 0,
                                          bottom: 0,
                                          left: 0,
                                          width: gutterStripWidth(metrics),
                                          child: ColoredBox(
                                            color: _ruled
                                                ? Colors.transparent
                                                : Color.alphaBlend(
                                                    ThemeService
                                                        .instance
                                                        .colors
                                                        .borderDark
                                                        .withValues(
                                                          alpha: 0.28,
                                                        ),
                                                    ThemeService
                                                        .instance
                                                        .colors
                                                        .editorLineNumberBg,
                                                  ),
                                          ),
                                        ),
                                        // The gutter never scrolls on its own: it only
                                        // mirrors the editor. A user-scrollable gutter
                                        // used to slide the numbers while the code
                                        // stayed put, so scrolling is disabled here and
                                        // the editor owns the scroll.
                                        ScrollConfiguration(
                                          behavior: ScrollConfiguration.of(
                                            context,
                                          ).copyWith(scrollbars: false),
                                          child: ListView.builder(
                                            controller: _gutterScrollController,
                                            physics:
                                                const NeverScrollableScrollPhysics(),
                                            itemCount: gutterRows.length,
                                            itemExtent: _metrics.lineHeight,
                                            itemBuilder: (context, index) {
                                              final lineNumber =
                                                  gutterRows[index];
                                              if (lineNumber == 0) {
                                                // Continuation row of a wrapped line: keep the
                                                // height so everything below stays aligned.
                                                return SizedBox(
                                                  height: _metrics.lineHeight,
                                                );
                                              }
                                              // `lineNumber` is `0` on the continuation rows
                                              // of a wrapped line: they carry no number, no
                                              // breakpoint and can never be the paused line.
                                              final hasBp =
                                                  lineNumber > 0 &&
                                                  _hasBreakpoint(lineNumber);
                                              final debugger = widget.debugger;
                                              // Keep the marker while the debugger owns a
                                              // paused line and has not been torn down, so it
                                              // also survives a plain `running` step.
                                              final isPausedLine =
                                                  debugger != null &&
                                                  lineNumber > 0 &&
                                                  debugger.currentPausedLine ==
                                                      lineNumber &&
                                                  debugger.state !=
                                                      DebugState.inactive;
                                              // Twice the size the old `●` glyph painted
                                              // (a 12px glyph draws a ~7px dot), kept inside
                                              // one row so it never overlaps its neighbours.
                                              final markerDiameter =
                                                  _metrics.markerDiameter;
                                              final lineDiagnostics =
                                                  diagnosticsByLine[lineNumber];
                                              final markerColor =
                                                  _markerColorFor(
                                                    lineDiagnostics,
                                                  );
                                              // The caret's row is filled with the
                                              // selection colour behind its number; the
                                              // paused line keeps its own colour so the
                                              // two never fight.
                                              final colors =
                                                  ThemeService.instance.colors;
                                              final isCaretRow =
                                                  lineNumber == _caretLine &&
                                                  !isPausedLine;
                                              final gutterTint = isPausedLine
                                                  ? colors.pausedLine
                                                  : isCaretRow
                                                  ? colors.selection
                                                  : null;
                                              // A pencil theme fills the caret's row
                                              // with black pencil instead.
                                              final pencilRow =
                                                  isCaretRow &&
                                                  colors.frame.pencilFill;
                                              final numberColor = isCaretRow
                                                  ? colors.editorSelectionText
                                                  : (lineNumber == _caretLine ||
                                                        markerColor != null ||
                                                        isPausedLine)
                                                  ? colors.editorLineNumberText
                                                  : colors.editorLineNumberText
                                                        .withValues(alpha: 0.8);
                                              final hasMarker =
                                                  isPausedLine ||
                                                  hasBp ||
                                                  markerColor != null;
                                              return GestureDetector(
                                                onTap: () => _toggleBreakpoint(
                                                  lineNumber,
                                                ),
                                                onSecondaryTapUp: hasBp
                                                    ? (details) =>
                                                          _onGutterSecondaryTap(
                                                            lineNumber,
                                                            details
                                                                .globalPosition,
                                                          )
                                                    : null,
                                                behavior:
                                                    HitTestBehavior.opaque,
                                                child: SizedBox(
                                                  height: _metrics.lineHeight,
                                                  child: Row(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .stretch,
                                                    children: [
                                                      // The strip: paused arrow,
                                                      // breakpoint and diagnostic
                                                      // marker, shrunk to fit together.
                                                      SizedBox(
                                                        width: gutterStripWidth(
                                                          metrics,
                                                        ),
                                                        child: !hasMarker
                                                            ? null
                                                            : Center(
                                                                child: FittedBox(
                                                                  fit: BoxFit
                                                                      .scaleDown,
                                                                  child: Row(
                                                                    mainAxisSize:
                                                                        MainAxisSize
                                                                            .min,
                                                                    children: [
                                                                      // One slot: the paused arrow replaces
                                                                      // the dot, whose edges would stick out
                                                                      // around the arrow.
                                                                      if (hasBp ||
                                                                          isPausedLine)
                                                                        SizedBox(
                                                                          width:
                                                                              _metrics.markerSlotExtent,
                                                                          height:
                                                                              _metrics.markerSlotExtent,
                                                                          child: Stack(
                                                                            alignment:
                                                                                Alignment.center,
                                                                            clipBehavior:
                                                                                Clip.none,
                                                                            children: [
                                                                              if (hasBp && !isPausedLine)
                                                                                Container(
                                                                                  width: markerDiameter,
                                                                                  height: markerDiameter,
                                                                                  decoration: BoxDecoration(color: colors.error, shape: BoxShape.circle),
                                                                                ),
                                                                              if (hasBp && !isPausedLine && _conditionOn(lineNumber) != null)
                                                                                Text(
                                                                                  '?',
                                                                                  style: TextStyle(
                                                                                    fontFamily: 'Arial',
                                                                                    color: _higherContrast(colors.error, colors.text, colors.editorBackground),
                                                                                    fontSize: _metrics.markerFontSize,
                                                                                    fontWeight: FontWeight.bold,
                                                                                    height: 1,
                                                                                  ),
                                                                                ),
                                                                              if (isPausedLine)
                                                                                Text(
                                                                                  '▶',
                                                                                  style: TextStyle(
                                                                                    color: colors.frame.isBrutalist ? colors.text : colors.selection,
                                                                                    fontSize: _metrics.markerFontSize,
                                                                                    // One line box, so the arrow
                                                                                    // never makes the strip's row
                                                                                    // taller than a grid row.
                                                                                    height: 1,
                                                                                  ),
                                                                                ),
                                                                            ],
                                                                          ),
                                                                        ),
                                                                      // Diagnostic marker:
                                                                      // a small filled
                                                                      // square. No gesture
                                                                      // handler of its own,
                                                                      // so a tap still
                                                                      // reaches the row's
                                                                      // breakpoint toggle.
                                                                      if (markerColor !=
                                                                          null)
                                                                        Padding(
                                                                          padding: EdgeInsets.only(
                                                                            left:
                                                                                hasBp || isPausedLine
                                                                                ? EditorMetrics.markerGap
                                                                                : 0,
                                                                          ),
                                                                          child: MouseRegion(
                                                                            onEnter: (event) => _showGutterTooltip(
                                                                              lineDiagnostics!,
                                                                              event.position,
                                                                            ),
                                                                            onHover: (event) => _showGutterTooltip(
                                                                              lineDiagnostics!,
                                                                              event.position,
                                                                            ),
                                                                            onExit: (
                                                                              _,
                                                                            ) => _hideGutterTooltip(),
                                                                            child: Container(
                                                                              key: gutterMarkerKey(
                                                                                lineNumber,
                                                                              ),
                                                                              width: kGutterMarkerSize,
                                                                              height: kGutterMarkerSize,
                                                                              color: markerColor,
                                                                            ),
                                                                          ),
                                                                        ),
                                                                    ],
                                                                  ),
                                                                ),
                                                              ),
                                                      ),
                                                      // The number, right-aligned and
                                                      // top-aligned: its line box starts
                                                      // on the same row grid as the code.
                                                      Expanded(
                                                        child: Container(
                                                          color: pencilRow
                                                              ? null
                                                              : gutterTint,
                                                          decoration: pencilRow
                                                              ? PencilTextures.box(
                                                                  const Color(
                                                                    0xFF000000,
                                                                  ),
                                                                )
                                                              : null,
                                                          padding:
                                                              const EdgeInsets.only(
                                                                // 6 px clear of the
                                                                // 4 px sunken edge.
                                                                // The strip already
                                                                // parts them on the
                                                                // left.
                                                                right: 10,
                                                              ),
                                                          alignment: Alignment
                                                              .topRight,
                                                          child: _pinnedToEditorBaseline(
                                                            Text(
                                                              '$lineNumber',
                                                              maxLines: 1,
                                                              softWrap: false,
                                                              // The very same strut the
                                                              // code uses: it fixes the
                                                              // row height AND the
                                                              // baseline position.
                                                              strutStyle: _metrics
                                                                  .strutStyle,
                                                              // Set explicitly so the
                                                              // ambient
                                                              // `TextHeightBehavior`
                                                              // cannot move the digit
                                                              // off the code's baseline.
                                                              textHeightBehavior:
                                                                  const TextHeightBehavior(
                                                                    leadingDistribution:
                                                                        TextLeadingDistribution
                                                                            .even,
                                                                  ),
                                                              style: TextStyle(
                                                                // Same family as the
                                                                // code.
                                                                fontFamily: _metrics
                                                                    .fontFamily,
                                                                fontFamilyFallback:
                                                                    const [
                                                                      EditorMetrics
                                                                          .fallbackFamily,
                                                                    ],
                                                                fontSize: _metrics
                                                                    .lineNumberFontSize,
                                                                height:
                                                                    _metrics
                                                                        .lineHeight /
                                                                    _metrics
                                                                        .lineNumberFontSize,
                                                                fontWeight:
                                                                    lineNumber ==
                                                                        _caretLine
                                                                    ? FontWeight
                                                                          .bold
                                                                    : null,
                                                                color:
                                                                    numberColor,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                        // Sunken edge: the theme's dark border next
                                        // to the gutter, its light border on the code
                                        // side.
                                        if (!_ruled)
                                          Positioned(
                                            top: 0,
                                            bottom: 0,
                                            right: 0,
                                            child: IgnorePointer(
                                              child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                children: [
                                                  Container(
                                                    width: 2,
                                                    color: ThemeService
                                                        .instance
                                                        .colors
                                                        .borderDark,
                                                  ),
                                                  Container(
                                                    width: 2,
                                                    color: ThemeService
                                                        .instance
                                                        .colors
                                                        .borderLight,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: gutterGap),
                                  // Text Editor Area
                                  Expanded(
                                    child: Focus(
                                      onKeyEvent: (node, event) =>
                                          _handleKeyEvent(event),
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.translucent,
                                        onTapUp: (details) {
                                          _focusNode.requestFocus();
                                          _hoverDebounce?.cancel();
                                        },
                                        child: Listener(
                                          // A secondary press (right click, and
                                          // Control+click on macOS) must never be
                                          // swallowed by this GestureDetector: the
                                          // listener is invisible to the gesture
                                          // arena, so the field still receives the
                                          // tap and shows its context menu.
                                          behavior: HitTestBehavior.translucent,
                                          onPointerDown: (event) {
                                            if (event.buttons &
                                                    kSecondaryMouseButton ==
                                                0) {
                                              return;
                                            }
                                            _contextMenuPointer =
                                                event.position;
                                            _dismissCompletion();
                                            _dismissHover();
                                            _focusNode.requestFocus();
                                            _primeContextMenu();
                                          },
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              // Current-line band. Clicking anywhere on
                                              // a row - including the empty space past
                                              // the last character - puts the caret on
                                              // that line, and this paints the whole row
                                              // behind the code so the selection is
                                              // visible across the full editor width.
                                              //
                                              // The row comes from the renderer's own
                                              // caret rect, not from the gutter's wrap
                                              // model: if the cached rows ever lag behind
                                              // the text (an edit, a resize, a paste) the
                                              // band used to be painted a few rows above
                                              // the caret while the numbers still looked
                                              // aligned. Reading the caret rect makes that
                                              // disagreement impossible. Its height spans
                                              // every row of the logical line, so a
                                              // wrapped line is highlighted as a whole.
                                              Positioned.fill(
                                                child: IgnorePointer(
                                                  child: Builder(
                                                    builder: (context) {
                                                      final colors =
                                                          ThemeService
                                                              .instance
                                                              .colors;
                                                      final accent =
                                                          colors.selection;
                                                      // Measured here for an instant
                                                      // response; a post-frame pass
                                                      // corrects it when the field
                                                      // scrolled after build (see
                                                      // _queueBandUpdate).
                                                      final band =
                                                          _bandRectForCaret(
                                                            metrics.lineHeight,
                                                          );
                                                      return Stack(
                                                        clipBehavior:
                                                            Clip.hardEdge,
                                                        children: [
                                                          Positioned(
                                                            left: 0,
                                                            right: 0,
                                                            top: band.top,
                                                            height: band.height,
                                                            // Fill plus a hairline
                                                            // outline, the equivalent
                                                            // of VS Code's
                                                            // `editor.lineHighlightBackground`
                                                            // and
                                                            // `editor.lineHighlightBorder`.
                                                            child: DecoratedBox(
                                                              decoration: BoxDecoration(
                                                                color:
                                                                    colors
                                                                        .lineHighlight ??
                                                                    accent.withValues(
                                                                      alpha:
                                                                          0.14,
                                                                    ),
                                                                border: Border.all(
                                                                  color:
                                                                      colors
                                                                          .lineHighlightBorder ??
                                                                      accent.withValues(
                                                                        alpha:
                                                                            0.45,
                                                                      ),
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      );
                                                    },
                                                  ),
                                                ),
                                              ),
                                              MouseRegion(
                                                onHover: (event) {
                                                  // No manual offset here:
                                                  // `_requestHover` derives the popup
                                                  // anchor from the caret, and this
                                                  // handler used to clobber it with
                                                  // `event.position + 24` before that
                                                  // ran, so a hover that found nothing
                                                  // left the tooltip/autocomplete
                                                  // anchored 24px below the mouse.
                                                  _requestHover();
                                                },
                                                onExit: (event) {
                                                  _hoverDebounce?.cancel();
                                                  Timer(
                                                    const Duration(
                                                      milliseconds: 100,
                                                    ),
                                                    () {
                                                      if (mounted) {
                                                        setState(() {
                                                          _hoverInfo = null;
                                                        });
                                                      }
                                                    },
                                                  );
                                                },
                                                child: TextField(
                                                  key: _editorKey,
                                                  controller: _controller,
                                                  focusNode: _focusNode,
                                                  scrollController:
                                                      _editorScrollController,
                                                  maxLines: null,
                                                  expands: true,
                                                  // Pin every line to exactly
                                                  // [editorLineHeight]; Flutter rounds
                                                  // a paragraph's line height to a whole
                                                  // logical pixel, so the strut keeps
                                                  // the render and the gutter on the
                                                  // same grid.
                                                  strutStyle:
                                                      _metrics.strutStyle,
                                                  // Selected text fills exactly
                                                  // one row per line, like the
                                                  // current-line band. The
                                                  // default spills over by up
                                                  // to a few pixels.
                                                  selectionHeightStyle:
                                                      BoxHeightStyle.strut,
                                                  // The built-in caret is used again:
                                                  // its blink speed is a private
                                                  // Flutter constant (500 ms), so only
                                                  // the thickness is customised.
                                                  cursorWidth:
                                                      kEditorCaretWidth,
                                                  // The app's own retro menu; Flutter
                                                  // shows it for every secondary click
                                                  // at the pointer and the actions run
                                                  // through this field's own
                                                  // EditableTextState.
                                                  contextMenuBuilder:
                                                      (
                                                        context,
                                                        editableTextState,
                                                      ) {
                                                        // The toolbar slot is laid out
                                                        // at the window origin, so the
                                                        // pointer and the window size
                                                        // are used as-is.
                                                        return EditorContextMenu(
                                                          state:
                                                              editableTextState,
                                                          anchor:
                                                              _contextMenuPointer ??
                                                              Offset.zero,
                                                          boundary:
                                                              MediaQuery.sizeOf(
                                                                context,
                                                              ),
                                                        );
                                                      },
                                                  style: _metrics.textStyle
                                                      .copyWith(
                                                        color: ThemeService
                                                            .instance
                                                            .colors
                                                            .editorText,
                                                      ),
                                                  decoration:
                                                      InputDecoration.collapsed(
                                                        hintText: '// Type code here...',
                                                        // One size under the code; the
                                                        // forced strut keeps the row.
                                                        hintStyle: TextStyle(
                                                          fontSize:
                                                              (_metrics
                                                                      .textStyle
                                                                      .fontSize ??
                                                                  14) -
                                                              2,
                                                        ),
                                                      ),
                                                ),
                                              ),
                                              if (_showAutocomplete)
                                                Positioned.fill(
                                                  child: TapRegion(
                                                    onTapOutside: (_) =>
                                                        _dismissCompletion(),
                                                    child:
                                                        const SizedBox.expand(),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_findOpen) _buildFindBar(),
          if (_gutterTooltipLines != null && _gutterTooltipPosition != null)
            GutterDiagnosticTooltip(
              lines: _gutterTooltipLines!,
              position: _gutterTooltipPosition!,
            ),
          if (_showAutocomplete)
            AutocompletePopup(
              items: _completionItems,
              anchor: _caretAnchorRect(),
              bounds: _editorBounds(),
              selectedIndex: _selectedCompletionIndex,
              maxWidth: 300,
              currentWord: _currentWordAtCursor(),
              documentation: _completionDoc,
              onSelect: (index) {
                if (index == _selectedCompletionIndex) {
                  _acceptSelected();
                } else {
                  setState(() {
                    _selectedCompletionIndex = index;
                  });
                  _scheduleCompletionDoc();
                }
              },
              onDismiss: _dismissCompletion,
            ),
          if (_showHover && _hoverInfo != null)
            HoverTooltip(
              hoverInfo: _hoverInfo!,
              position: _cursorScreenOffset,
              maxWidth: 300,
            ),
        ],
      ),
    );
  }
}

/// A two-key caret chord: [a] and [b] held together run [apply], which gets
/// the text and caret after the first key's letter has been taken back and
/// returns the new ones.
class _CaretChord {
  const _CaretChord(this.a, this.b, this.apply, {this.keepsSelection = false});

  final PhysicalKeyboardKey a;
  final PhysicalKeyboardKey b;
  final ({String text, int caret}) Function(String text, int caret) apply;

  /// Whether a selection the first key typed over is put back instead.
  final bool keepsSelection;
}

/// Turns off one of the editor package's own key bindings: a disabled action
/// lets the key travel on.
class _DisabledAction<T extends Intent> extends Action<T> {
  @override
  bool isEnabled(T intent) => false;

  @override
  Object? invoke(T intent) => null;
}
