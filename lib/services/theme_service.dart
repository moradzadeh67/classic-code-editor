import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../ui/retro/canvas_pattern.dart';
import '../ui/retro/syntax_colors.dart';
import '../ui/retro/theme_frame.dart';

/// The themes of View > Theme, in menu order.
enum ThemeType {
  vc6('vc6', 'VC++ 6.0', 'VC++ 6.0'),
  delphi('delphi', 'Borland Delphi', 'Delphi'),
  vb6('vb6', 'Visual Basic 6.0', 'VB6'),
  turboPascal('turbopascal', 'Turbo Pascal', 'Turbo Pascal'),
  sketchbook('sketchbook', 'Sketchbook Paper', 'Sketchbook'),
  handDrawn('handdrawn', 'Hand Drawn', 'Hand Drawn'),
  neonConcrete('neonconcrete', 'Neon Concrete', 'Neon Concrete'),
  chalkboard('chalkboard', 'Chalkboard', 'Chalkboard'),
  quest('quest', 'Quest', 'Quest');

  const ThemeType(this.id, this.label, this.shortName);

  /// What the settings file stores. Never change one: a saved choice would be
  /// lost.
  final String id;

  /// The name in the View menu.
  final String label;
  final String shortName;

  /// The theme stored as [id], or null for anything unknown.
  static ThemeType? fromId(Object? id) {
    for (final type in values) {
      if (type.id == id) return type;
    }
    return null;
  }
}

/// The code surface of the editor, in **every** theme and **both** syntax
/// schemes — the same near-white the console's output area paints, so the two
/// panes read as one surface.
///
/// Kept as one constant on purpose: the Standard and Colorful palettes are
/// tuned against this one surface, so no theme may paint a different one.
const Color kEditorBackgroundColor = Color(0xFFE9E9E8);

/// The music player's neon colors, the same in every theme.
abstract final class PlayerPalette {
  /// The song's name in the menu bar, 8:1 on the black screen.
  static const Color songBlue = Color(0xFF4DB8FF);

  static const Color ice = Color(0xFFDDEEFA);
  static const Color keyPressed = Color(0xFFC0C0C0);
  static const Color keyFace = Color(0xFFE6E6E6);
  static const Color trackDark = Color(0xFF404040);
  static const Color purple = Color(0xFF8E24FF);
  static const Color black = Color(0xFF000000);
  static const Color white = Color(0xFFFFFFFF);
  static const Color titleBar = Color(0xFF000080);
  static const Color blue = Color(0xFF0303FC);
  static const Color red = Color(0xFFFC0303);
  static const Color green = Color(0xFF39FF14);
  static const Color pink = Color(0xFFFC0394);
  static const Color orange = Color(0xFFFF8A00);
  static const Color amber = Color(0xFFFFB21A);
  static const Color yellow = Color(0xFFFFFF00);
  static const Color cyan = Color(0xFF00E5FF);
  static const Color time = Color(0xFFE3FC03);
  static const Color sparkYellow = Color(0xFFFFE600);
  static const Color boltBody = Color(0xFF0A4CFF);
  static const Color boltCore = Color(0xFFBFF3FF);

  /// Rows of the upper grid, from the top edge inwards.
  static const List<Color> ceiling = [pink, orange, amber, white, green, red];

  /// Rows of the lower grid, from the centre outwards.
  static const List<Color> floor = [
    pink,
    orange,
    amber,
    white,
    green,
    red,
    blue,
  ];
}

class ThemeColorsData {
  final Color background;
  final Color panel;
  final Color borderDark;
  final Color borderLight;
  final Color highlight;
  final Color shadow;
  final Color selection;
  final Color text;
  final Color error;

  /// Error text on a panel's own background; [error] when null.
  final Color? panelError;

  /// Dimmer than [text], but still at least 4.5:1 on [panel] and [highlight].
  final Color secondaryText;
  final Color menuActive;
  final Color menuActiveText;

  final Color editorBackground;
  final Color editorText;
  final Color editorSelection;

  /// What lies behind selected text. The text keeps its syntax colors, so this
  /// is pale on a light canvas and deep on a dark one, unlike
  /// [editorSelection], which fills menus and rows under its own text color.
  final Color textSelection;
  final Color editorSelectionText;
  final Color editorLineNumberBg;
  final Color editorLineNumberText;
  final Color editorCursor;

  /// Background tint painted on the line execution is currently paused on.
  final Color pausedLine;

  /// Folder glyph in the file explorer.
  final Color folderIcon;

  /// Generic (no language logo) file glyph in the file explorer.
  final Color fileIcon;

  /// How this theme draws edges; the classic 3D bevel unless it says otherwise.
  final ThemeFrame frame;

  // What only some themes set. Null means: the look of the classic themes.

  /// Face of a button; the panel color when null.
  final Color? buttonFace;

  /// One color for all four outer edges of the base converter gauge; the
  /// two bevel colors when null.
  final Color? gaugeFrame;

  /// Face of the active tab in both tab strips.
  final Color? activeTab;

  /// Lettering on the active tab; the text color when null.
  final Color? activeTabText;

  /// Tux's strip while he is idle; panel and text color when null.
  final Color? banner;
  final Color? bannerText;

  /// The caret's row in the editor; tints of [selection] when null.
  final Color? lineHighlight;
  final Color? lineHighlightBorder;

  /// Font of tabs and panel titles; each keeps its own when null.
  final String? headingFont;

  /// Font of menus, buttons and the rest of the chrome; the classic one when
  /// null.
  final String? uiFont;

  /// Font of the menu bar titles and the File Explorer; null keeps the theme's
  /// usual fonts.
  final String? chromeFont;

  /// What is printed behind the code and behind the console output.
  final CanvasPattern editorPattern;
  final CanvasPattern consolePattern;

  /// The lines, the margin lines and the header line (with the tint along its
  /// upper edge) of a [CanvasPattern.ruled] editor.
  final Color? ruleColor;
  final Color? marginColor;
  final Color? headerRuleColor;
  final Color? headerHaloColor;
  final Color gridColor;

  /// The hand-made extras of the Hand Drawn notebook: the spiral-bound File
  /// Explorer, the crooked "+", overrunning tab corners and a wider left edge.
  final bool notebookDetails;
  final Color dotColor;

  /// Whether the window is a sheet of paper with a faint grain.
  final bool paper;

  /// A dark theme: light text, and its own colors for code and console.
  final bool dark;

  /// Fill and text of the file explorer; the panel's when null.
  final Color? explorer;
  final Color? explorerText;

  /// The strip between the upper and lower panels, and between side panels.
  final Color? rowSplitter;
  final Color? columnSplitter;

  /// Splitters are one framed band colored with a pencil (see
  /// `DrawnDividerPainter`).
  final bool drawnDividers;

  /// Leather of the splitters when they are drawn as a stitched spine (see
  /// `StitchedDividerPainter`).
  final Color? stitchedLeather;

  /// The band behind the Console title and its buttons.
  final Color? consoleHeader;
  final Color? consoleHeaderText;

  /// Shadow of the buttons on that band; the frame's own when null.
  final Color? consoleHeaderShadow;

  /// Fill of each status bar cell, left to right.
  final List<Color>? statusCells;

  /// The band behind the File Explorer title.
  final Color? explorerHeader;
  final Color? explorerHeaderText;

  /// Solid drop shadows under the Tux message, its mute button and the keys of
  /// the player strip, and a taller Console title band.
  final bool solidShadows;

  /// Extra room below the editor tabs, so their shadows stand free.
  final double tabGap;

  /// Room between two editor tabs, and above them.
  final double tabSpacing;
  final double tabTop;

  /// Extra room between the strip's left edge and the first tab, and between
  /// the "+" button (its shadow included) and the strip's right border. Both
  /// add to the strip's own 2 px; 0 keeps the classic spacing.
  final double tabStripLeft;
  final double tabStripRight;

  /// Room right of the strip beside the File Explorer, where it differs from
  /// [columnMargin], and between the upper panels and the strip below them.
  final double? columnMarginAfter;
  final double rowMarginAbove;

  /// Color of the window between and around its panels; null: [panel].
  final Color? chrome;

  /// Ground inside the Console's frame and the status bar's, round their
  /// boxes; null: as elsewhere.
  final Color? innerFill;

  /// Ground behind the editor tabs; the chrome color when null.
  final Color? tabStripColor;

  /// The toolbar's own background; the chrome color when null.
  final Color? toolbarColor;

  /// A shade along the toolbar's top edge, under the menu bar's line; none when
  /// null.
  final Color? toolbarTopShade;

  /// Color of both lines of the `|` separators; null keeps the etched pair.
  final Color? separator;

  /// Size of the names on the menu bar, and the space on each side of one.
  final double menuFontSize;
  final double menuTitlePadding;

  /// Extra width of the splitter between the explorer and the editor, and of
  /// the space on each side of it.
  final double explorerSplitterGrow;

  /// Extra height of the splitter above the Console, and how much lower it
  /// sits. The bottom area gives up both, so the editor keeps its size.
  final double rowSplitterGrow;
  final double rowSplitterDrop;

  /// Added to the Console's font sizes; its buttons grow to match.
  final double consoleTextBump;

  /// Breadth of the strips that take the drag between the panels, and the
  /// room on each side of an upright one.
  final double splitterWidth;
  final double columnMargin;

  /// Line width round the pencil band of [drawnDividers]; null follows the
  /// frame's own.
  final double? dividerInkWidth;

  /// Extra room between the window's left edge and everything in it.
  final double leftInset;

  /// Extra room at both sides of the window, round all of its content.
  final double sideInset;

  /// A 3 px line right under the splitter above the Console; none when null.
  final Color? rowSplitterUnderline;

  /// Base Converter gauge in the bottom tab row: the black screen, the lit
  /// green digits and the unlit ghost segments behind them.
  final Color gaugeScreen;
  final Color gaugeDigits;
  final Color gaugeDim;

  /// Debugger sidebar: its ground (sub-tab row and lists), the DEBUGGER title
  /// band with its lettering, and the fill of its text fields. Each one falls
  /// back to the panel colors when null.
  final Color? debuggerPanel;

  /// Debugger sidebar frame and tab row only, not the panels inside it; null
  /// takes [debuggerPanel].
  final Color? debuggerFrame;

  /// Title bars of the panels inside the debugger sidebar; null takes
  /// [highlight].
  final Color? debuggerTitle;
  final Color? debuggerHeader;
  final Color? debuggerHeaderText;
  final Color? debuggerField;

  const ThemeColorsData({
    required this.background,
    required this.panel,
    required this.borderDark,
    required this.borderLight,
    required this.highlight,
    required this.shadow,
    required this.selection,
    required this.text,
    required this.error,
    required this.secondaryText,
    this.panelError,
    required this.menuActive,
    required this.menuActiveText,
    required this.editorBackground,
    required this.editorText,
    required this.editorSelection,
    required this.textSelection,
    required this.editorSelectionText,
    required this.editorLineNumberBg,
    required this.editorLineNumberText,
    required this.editorCursor,
    required this.pausedLine,
    required this.folderIcon,
    required this.fileIcon,
    this.frame = const ThemeFrame.bevel(),
    this.buttonFace,
    this.gaugeFrame,
    this.activeTab,
    this.activeTabText,
    this.banner,
    this.bannerText,
    this.lineHighlight,
    this.lineHighlightBorder,
    this.headingFont,
    this.uiFont,
    this.chromeFont,
    this.editorPattern = CanvasPattern.none,
    this.consolePattern = CanvasPattern.none,
    this.ruleColor,
    this.marginColor,
    this.headerRuleColor,
    this.headerHaloColor,
    this.gridColor = const Color(0x00000000),
    this.notebookDetails = false,
    this.dotColor = const Color(0x00000000),
    this.paper = false,
    this.dark = false,
    this.explorer,
    this.explorerText,
    this.rowSplitter,
    this.columnSplitter,
    this.drawnDividers = false,
    this.stitchedLeather,
    this.consoleHeader,
    this.consoleHeaderText,
    this.consoleHeaderShadow,
    this.statusCells,
    this.solidShadows = false,
    this.tabGap = 0,
    this.tabSpacing = 3,
    this.tabTop = 2,
    this.tabStripLeft = 0,
    this.tabStripRight = 0,
    this.columnMarginAfter,
    this.rowMarginAbove = 2,
    this.chrome,
    this.innerFill,
    this.toolbarColor,
    this.tabStripColor,
    this.toolbarTopShade,
    this.separator,
    this.menuFontSize = 17,
    this.menuTitlePadding = 6,
    this.explorerSplitterGrow = 0,
    this.rowSplitterGrow = 0,
    this.rowSplitterDrop = 0,
    this.consoleTextBump = 0,
    this.splitterWidth = 6,
    this.columnMargin = 2,
    this.dividerInkWidth,
    this.leftInset = 0,
    this.sideInset = 0,
    this.rowSplitterUnderline,
    this.explorerHeader,
    this.explorerHeaderText,
    this.gaugeScreen = const Color(0xFF000000),
    this.gaugeDigits = const Color(0xFF00FF41),
    this.gaugeDim = const Color(0xFF0B3316),
    this.debuggerPanel,
    this.debuggerFrame,
    this.debuggerTitle,
    this.debuggerHeader,
    this.debuggerHeaderText,
    this.debuggerField,
  });

  Map<String, Color> toMap() => {
    'background': background,
    'panel': panel,
    'borderDark': borderDark,
    'borderLight': borderLight,
    'highlight': highlight,
    'shadow': shadow,
    'selection': selection,
    'text': text,
    'error': error,
    'secondaryText': secondaryText,
    'panelError': panelError ?? error,
    'menuActive': menuActive,
    'menuActiveText': menuActiveText,
    'editorBackground': editorBackground,
    'editorText': editorText,
    'editorSelection': editorSelection,
    'editorSelectionText': editorSelectionText,
    'editorLineNumberBg': editorLineNumberBg,
    'editorLineNumberText': editorLineNumberText,
    'editorCursor': editorCursor,
    'pausedLine': pausedLine,
    'folderIcon': folderIcon,
    'fileIcon': fileIcon,
  };
}

class ThemeService extends ChangeNotifier {
  /// Old-terminal look of the Live Values pane, the same in every theme.
  static const Color liveValuesBackground = Color(0xFF000000);
  static const Color liveValuesText = Color(0xFF00FF41);

  /// The variable type in the Live Values pane: dimmer than [liveValuesText],
  /// 7.9:1 on [liveValuesBackground].
  static const Color liveValuesTypeText = Color(0xFF3CB371);

  /// A value that changed since the previous stop: brighter than
  /// [liveValuesText], 18.9:1 on [liveValuesBackground].
  static const Color liveValuesChangedText = Color(0xFFCCFFD9);

  /// The Live Values header text (every theme has a light header).
  static const Color liveValuesTitle = Color(0xFF000080);

  /// Terminal panel colors on its black (0xFF000000) and pencil-hatched
  /// (0xFF141414) surfaces: normal output, prompt and error.
  static const Color terminalOutput = Color(0xFF4ADE80);
  static const Color terminalPrompt = Color(0xFFFFFFFF);
  static const Color terminalError = Color(0xFFFF6B6B);

  /// Non-zero error and warning counts in the status bar, readable on every
  /// theme's panel.
  static const Color statusError = Color(0xFFCC0000);
  static const Color statusWarning = Color(0xFFA85800);

  /// The two above, or their chalk versions on a dark theme.
  static Color get errorCountColor =>
      instance.colors.dark ? const Color(0xFFFF5A3C) : statusError;
  static Color get warningCountColor =>
      instance.colors.dark ? const Color(0xFFFFAB00) : statusWarning;

  /// Source-control status letters: added (green), untracked (teal),
  /// modified (amber/brown) and renamed (purple), readable on every theme's
  /// panel.
  static const Color statusAdded = Color(0xFF004D00);
  static const Color statusUntracked = Color(0xFF004545);
  static const Color statusModified = Color(0xFF6B3200);
  static const Color statusRenamed = Color(0xFF660066);

  /// The four above, or their bright versions on a dark theme.
  static const Color statusAddedDark = Color(0xFF4ADE80);
  static const Color statusUntrackedDark = Color(0xFF2DD4BF);
  static const Color statusModifiedDark = Color(0xFFFFB300);
  static const Color statusRenamedDark = Color(0xFFD18AFF);

  static Color get statusAddedColor =>
      instance.colors.dark ? statusAddedDark : statusAdded;
  static Color get statusUntrackedColor =>
      instance.colors.dark ? statusUntrackedDark : statusUntracked;
  static Color get statusModifiedColor =>
      instance.colors.dark ? statusModifiedDark : statusModified;
  static Color get statusRenamedColor =>
      instance.colors.dark ? statusRenamedDark : statusRenamed;

  /// Backgrounds of the bracket pair at the caret: `( )`, `{ }` and `[ ]`.
  /// Behind every Find match, and behind the selected one.
  static const Color searchMatch = Color(0xFFFFE8A3);
  static const Color searchCurrent = Color(0xFFFF9D2E);

  static const Color bracketPairRound = Color(0xFFFFE14D);
  static const Color bracketPairCurly = Color(0xFF93E49A);
  static const Color bracketPairSquare = Color(0xFFFFAFD2);

  static final ThemeService instance = ThemeService._internal();

  ThemeService._internal() : _directoryProvider = null, _legacyDirectory = null;

  /// A separate service that saves in [directoryProvider]'s folder and looks
  /// for the old file in [legacyDirectory].
  @visibleForTesting
  ThemeService.forTesting({
    required this._directoryProvider,
    this._legacyDirectory,
  });

  factory ThemeService() => instance;

  ThemeType _currentTheme = ThemeType.vc6;

  ThemeType get currentTheme => _currentTheme;

  String get currentThemeName => _currentTheme.shortName;

  ThemeColorsData get colors => _colorsForTheme(_currentTheme);

  Map<String, Color> get uiColors => colors.toMap();

  SyntaxColors get syntaxColors => SyntaxColors.forTheme(_currentTheme);

  Map<String, Color> get syntaxColorsMap => syntaxColors.toMap();

  void switchTheme(ThemeType type) {
    if (_currentTheme != type) {
      _currentTheme = type;
      _save();
      notifyListeners();
    }
  }

  void setTheme(String themeName) => switchTheme(
    ThemeType.values.firstWhere(
      (type) => type.shortName == themeName,
      orElse: () => ThemeType.vc6,
    ),
  );

  static ThemeColorsData _colorsForTheme(ThemeType type) {
    switch (type) {
      case ThemeType.vc6:
        // ۱. تم VC++ 6.0 با استایل Windows XP (Luna Blue)
        return const ThemeColorsData(
          background: Color(0xFF0055EA), // آبی کلاسیک ویندوز اکس‌پی
          panel: Color(0xFFECE9D8), // رنگ بدنه و پنجره‌های Windows XP
          borderDark: Color(0xFF716F64),
          borderLight: Color(0xFFFFFFFF),
          highlight: Color(0xFFF4F2E8),
          shadow: Color(0xFFACA899),
          selection: Color(0xFF316AC5), // آبی انتخاب اکتیو در ویندوز اکس‌پی
          text: Color(0xFF000000),
          error: Color(0xFFCC0000),
          secondaryText: Color(0xFF4D4D4D),
          menuActive: Color(0xFF316AC5),
          menuActiveText: Color(0xFFFFFFFF),
          editorBackground: kEditorBackgroundColor,
          editorText: Color(0xFF000000),
          editorSelection: Color(0xFF000080),
          textSelection: Color(0xFFBFD9FF),
          editorSelectionText: Color(0xFFFFFFFF),
          editorLineNumberBg: Color(0xFFECE9D8),
          editorLineNumberText: Color(0xFF000000),
          editorCursor: Color(0xFF000000),
          pausedLine: Color(0xFFFFF0A0),
          folderIcon: Color(0xFF000080),
          fileIcon: Color(0xFF4A6FA5),
        );

      case ThemeType.delphi:
        // تم Delphi / MPLAB IDE (تن زرد-بژ/خردلی گرم کلاسیک)
        return const ThemeColorsData(
          background: Color(0xFFD2BA7E), // بژ/خردلی گرم زمینه اصلی
          panel: Color(0xFFDFCD9B), // بژ ملایم بدنه پنجره‌ها و پنل‌ها
          borderDark: Color(0xFF7A683E), // سایه‌های تیره خردلی/قهوه‌ای
          borderLight: Color(0xFFFAF0C5), // هایلایت‌های روشن بالای پنجره‌ها
          highlight: Color(0xFFEAD8AA), // پنل‌های هایلایت‌شده
          shadow: Color(0xFFA08B53), // سایه‌های متوسط
          selection: Color(0xFFA08035), // رنگ انتخاب فعال (خردلی تیره/قهوه‌ای)
          text: Color(0xFF000000),
          error: Color(0xFFCC0000),
          secondaryText: Color(0xFF4D4230),
          panelError: Color(0xFF961515),
          menuActive: Color(0xFFA08035),
          menuActiveText: Color(0xFFFFFFFF),
          editorBackground: kEditorBackgroundColor,
          editorText: Color(0xFF000000),
          editorSelection: Color(0xFF000080),
          textSelection: Color(0xFFE8D89C),
          editorSelectionText: Color(0xFFFFFFFF),
          editorLineNumberBg: Color(0xFFDFCD9B),
          editorLineNumberText: Color(0xFF000000),
          editorCursor: Color(0xFF000000),
          pausedLine: Color(0xFFE9D9A5),
          folderIcon: Color(0xFF000080),
          fileIcon: Color(0xFF5A4A28),
        );

      case ThemeType.vb6:
        // ۳. تم Borland Kylix / Retro Linux Desktop (پس‌زمینه آبی‌سرمه‌ای عمیق)
        return const ThemeColorsData(
          background: Color(0xFF2C4A8E),
          panel: Color(0xFFC0C0C0),
          borderDark: Color(0xFF303030),
          borderLight: Color(0xFFE0E0E0),
          highlight: Color(0xFFD8D8D8),
          shadow: Color(0xFF707070),
          selection: Color(0xFF1B3260),
          text: Color(0xFF000000),
          error: Color(0xFFCC0000),
          secondaryText: Color(0xFF3F3F3F),
          panelError: Color(0xFF8B0000),
          menuActive: Color(0xFF1B3260),
          menuActiveText: Color(0xFFFFFFFF),
          editorBackground: kEditorBackgroundColor,
          editorText: Color(0xFF000000),
          editorSelection: Color(0xFF000080),
          textSelection: Color(0xFFC3D2F0),
          editorSelectionText: Color(0xFFFFFFFF),
          editorLineNumberBg: Color(0xFFC0C0C0),
          editorLineNumberText: Color(0xFF000000),
          editorCursor: Color(0xFF000000),
          pausedLine: Color(0xFFDCDCA8),
          folderIcon: Color(0xFF000080),
          fileIcon: Color(0xFF3A5A9A),
        );

      case ThemeType.turboPascal:
        // ۴. تم Turbo Pascal 7.0 / Turbo Vision (DOS):
        //    دسکتاپ آبی خالص DOS و کرومی خاکستری-فیروزه‌ای (#8FB8B8) با
        //    لبه‌های سه‌بعدی هم‌خانواده - نسخهٔ ملایم ترکیب بومی Turbo Vision.
        //    ستون شماره‌خط کاملاً فیروزه‌ای می‌ماند تا از تم VB6 (گاتر خاکستری)
        //    و Delphi (گاتر بژ) در یک نگاه قابل تشخیص باشد.
        //    نوار انتخاب آبی تیره با متن سفید است تا روی فیروزه‌ای خوانا بماند،
        //    و صفحهٔ ادیتور عمداً روشن می‌ماند چون پالت سینتکس بین چهار تم
        //    مشترک است و باید خوانا بماند.
        return const ThemeColorsData(
          background: Color(0xFF0000A8),
          panel: Color(0xFF8FB8B8),
          borderDark: Color(0xFF4A6E6E),
          borderLight: Color(0xFFD8EEEE),
          highlight: Color(0xFFA8CECE),
          shadow: Color(0xFF6B9090),
          selection: Color(0xFF000080),
          text: Color(0xFF000000),
          error: Color(0xFFA80000),
          secondaryText: Color(0xFF2A3A3A),
          panelError: Color(0xFF800000),
          menuActive: Color(0xFF000080),
          menuActiveText: Color(0xFFFFFFFF),
          editorBackground: kEditorBackgroundColor,
          editorText: Color(0xFF000000),
          editorSelection: Color(0xFF000080),
          textSelection: Color(0xFFCFCBFA),
          editorSelectionText: Color(0xFFFFFFFF),
          editorLineNumberBg: Color(0xFF8FB8B8),
          editorLineNumberText: Color(0xFF000000),
          editorCursor: Color(0xFF000000),
          pausedLine: Color(0xFFDCDCA8),
          folderIcon: Color(0xFF000080),
          fileIcon: Color(0xFF1A3A7A),
        );

      case ThemeType.sketchbook:
        // Ink on a sketchbook page: cool squared paper, black pen lines with a hard
        // shadow, and one yellow highlighter for everything that is active.
        return const ThemeColorsData(
          background: Color(0xFFCCD4EB),
          panel: Color(0xFFCCD4EB),
          borderDark: Color(0xFF111111),
          borderLight: Color(0xFFCCD4EB),
          highlight: Color(0xFFFFF7B8),
          shadow: Color(0xFF6B665B),
          selection: Color(0xFFFFDE00),
          text: Color(0xFF111111),
          error: Color(0xFFD62300),
          secondaryText: Color(0xFF3B4252),
          panelError: Color(0xFFA01800),
          menuActive: Color(0xFFFFDE00),
          menuActiveText: Color(0xFF111111),
          editorBackground: Color(0xFFFFFFFF),
          editorText: Color(0xFF000000),
          editorSelection: Color(0xFFFFDE00),
          textSelection: Color(0xFFB5D8FF),
          editorSelectionText: Color(0xFF111111),
          editorLineNumberBg: Color(0xFFCCD4EB),
          editorLineNumberText: Color(0xFF111111),
          editorCursor: Color(0xFF111111),
          pausedLine: Color(0xFFFFE97A),
          folderIcon: Color(0xFF111111),
          fileIcon: Color(0xFF111111),
          menuFontSize: 18.5,
          menuTitlePadding: 6,
          frame: ThemeFrame.brutalist(
            ink: Color(0xFF111111),
            shadowColor: Color(0xFF151515),
            shadowOffset: 3,
            jitter: 0,
            hatch: true,
            crayon: true,
          ),
          tabGap: 6,
          drawnDividers: true,
          splitterWidth: 8,
          columnMargin: 4,
          dividerInkWidth: 2,
          leftInset: 2,
          buttonFace: Color(0xFFFFFFFF),
          activeTab: Color(0xFFFFDE00),
          banner: Color(0xFFFFDE00),
          bannerText: Color(0xFF111111),
          lineHighlight: Color(0x42FFDE00),
          lineHighlightBorder: Color(0x73111111),
          chromeFont: 'CMUTypewriter',
          headingFont: 'LigaComicMono',
          editorPattern: CanvasPattern.grid,
          consolePattern: CanvasPattern.dots,
          // Light blue for the explorer, tab strip, console frame and status bar.
          tabStripColor: Color(0xFFBAD5FF),
          explorer: Color(0xFFBAD5FF),
          innerFill: Color(0xFFBAD5FF),
          debuggerFrame: Color(0xFFBAD5FF),
          gridColor: Color(0x293B6EA5),
          dotColor: Color(0x2B000000),
        );

      case ThemeType.handDrawn:
        // Colored pencils on white paper: wobbly black strokes, gray hard
        // shadows and an acid yellow marker for everything that is active.
        return const ThemeColorsData(
          background: Color(0xFFE1EBE8),
          panel: Color(0xFFFFFFFF),
          borderDark: Color(0xFF000000),
          borderLight: Color(0xFFFFFFFF),
          highlight: Color(0xFFEEFF99),
          shadow: Color(0xFF6E6E73),
          selection: Color(0xFF1A7F9E),
          text: Color(0xFF000000),
          error: Color(0xFFCC0000),
          secondaryText: Color(0xFF4A4A4A),
          menuActive: Color(0xFF7FDBF5),
          menuActiveText: Color(0xFF000000),
          editorBackground: Color(0xFFF3F3F1),
          editorText: Color(0xFF000000),
          editorSelection: Color(0xFF000080),
          textSelection: Color(0xFFBFDDFF),
          editorSelectionText: Color(0xFFFFFFFF),
          editorLineNumberBg: Color(0xFFF1F1EE),
          editorLineNumberText: Color(0xFF000000),
          editorCursor: Color(0xFF000000),
          pausedLine: Color(0xFFEEFF66),
          folderIcon: Color(0xFF000000),
          fileIcon: Color(0xFF4A6FA5),
          menuTitlePadding: 8,
          frame: ThemeFrame.brutalist(
            ink: Color(0xFF000000),
            shadowColor: Color(0xFF6E6E73),
            shadowOffset: 2.5,
            jitter: 0.8,
            doubleLine: true,
            shadowsOnRequest: true,
            plainSplitters: true,
            pencilFill: true,
          ),
          buttonFace: Color(0xFFFFFFFF),
          activeTab: Color(0xFFDDFF00),
          banner: Color(0xFFDDFF00),
          bannerText: Color(0xFF000000),
          lineHighlight: Color(0x40DDFF00),
          lineHighlightBorder: Color(0x73000000),
          chrome: Color(0xFFE1EBE8),
          innerFill: Color(0xFFCAEBE3),
          // The debugger sidebar's frame takes the Console's pale blue; the
          // lists inside it take the editor's paper white.
          debuggerFrame: Color(0xFFCAEBE3),
          debuggerPanel: Color(0xFFF3F3F1),
          debuggerField: Color(0xFFFFFFFF),
          tabStripColor: Color(0xFFCAEBE3),
          consoleTextBump: 1,
          headingFont: 'LigaComicMono',
          uiFont: 'LigaComicMono',
          editorPattern: CanvasPattern.ruled,
          ruleColor: Color(0x7E2222D6),
          marginColor: Color(0xD9BE1E2D),
          headerRuleColor: Color(0xFFD92B33),
          headerHaloColor: Color(0x80FF871E),
          notebookDetails: true,
          consolePattern: CanvasPattern.slants,
          gridColor: Color(0x18000000),
          dotColor: Color(0x0F000000),
        );

      case ThemeType.neonConcrete:
        // A neo-brutalist dashboard: ruler-straight black frames and solid
        // blocks of indigo, yellow, cyan and pink.
        return const ThemeColorsData(
          background: Color(0xFFD4D4D4),
          panel: Color(0xFFD4D4D4),
          borderDark: Color(0xFF000000),
          borderLight: Color(0xFFD4D4D4),
          highlight: Color(0xFFFFFFFF),
          shadow: Color(0xFF555555),
          selection: Color(0xFFFFE500),
          text: Color(0xFF000000),
          error: Color(0xFFEF4444),
          secondaryText: Color(0xFF525252),
          panelError: Color(0xFFA01818),
          menuActive: Color(0xFFFFE500),
          menuActiveText: Color(0xFF000000),
          editorBackground: Color(0xFFD1DBEE),
          editorText: Color(0xFF000000),
          editorSelection: Color(0xFFFFE500),
          textSelection: Color(0xFF99E6FF),
          editorSelectionText: Color(0xFF000000),
          editorLineNumberBg: Color(0xFFD4D4D4),
          editorLineNumberText: Color(0xFF000000),
          editorCursor: Color(0xFF000000),
          pausedLine: Color(0xFFFFE500),
          folderIcon: Color(0xFFFFE500),
          fileIcon: Color(0xFFFFFFFF),
          frame: ThemeFrame.brutalist(
            ink: Color(0xFF000000),
            shadowColor: Color(0xFF000000),
          ),
          buttonFace: Color(0xFFFFFFFF),
          // The indigo of the file explorer: its light edges would otherwise
          // be the panel's own gray.
          gaugeFrame: Color(0xFF4338CA),
          activeTab: Color(0xFF00D4FF),
          banner: Color(0xFF00D4FF),
          bannerText: Color(0xFF000000),
          lineHighlight: Color(0x4DFFE500),
          lineHighlightBorder: Color(0x73000000),
          headingFont: 'FiraCode',
          explorer: Color(0xFF4338CA),
          explorerText: Color(0xFFFFFFFF),
          rowSplitter: Color(0xFFFFE500),
          columnSplitter: Color(0xFF00D4FF),
          explorerSplitterGrow: 2,
          rowSplitterGrow: 2,
          rowSplitterDrop: 3,
          consoleHeader: Color(0xFF4338CA),
          consoleHeaderText: Color(0xFFFFFFFF),
          consoleHeaderShadow: Color(0xFFFFE500),
          debuggerPanel: Color(0xFFD1DBEE),
          debuggerTitle: Color(0xFFFFE500),
          debuggerHeader: Color(0xFF4338CA),
          debuggerHeaderText: Color(0xFFFFFFFF),
          debuggerField: Color(0xFFFFFFFF),
          solidShadows: true,
          tabGap: 6,
          // The whole window sits 3 px clear of its left edge.
          leftInset: 3,
          statusCells: [
            Color(0xFF4ADE80),
            Color(0xFFFFFFFF),
            Color(0xFFFF6B9D),
            Color(0xFF00D4FF),
            Color(0xFFFFE500),
          ],
        );

      case ThemeType.chalkboard:
        // Chalk on a blackboard: off-white hand-drawn frames on near black,
        // with a lime marker and neon code.
        return const ThemeColorsData(
          background: Color(0xFF141414),
          panel: Color(0xFF141414),
          borderDark: Color(0xFFF4F1EA),
          borderLight: Color(0xFF141414),
          highlight: Color(0xFF232323),
          shadow: Color(0xFF8A877F),
          selection: Color(0xFFCCFF00),
          text: Color(0xFFF4F1EA),
          error: Color(0xFFFF5A3C),
          secondaryText: Color(0xFFB5B1A6),
          menuActive: Color(0xFFCCFF00),
          menuActiveText: Color(0xFF0D0D0D),
          editorBackground: Color(0xFF1B1C17),
          editorText: Color(0xFFF4F1EA),
          editorSelection: Color(0xFF5A6BB0),
          textSelection: Color(0xFF23385A),
          editorSelectionText: Color(0xFF0D0D0D),
          editorLineNumberBg: Color(0xFF141414),
          editorLineNumberText: Color(0xFFF4F1EA),
          editorCursor: Color(0xFFCCFF00),
          pausedLine: Color(0xFF4A3A00),
          folderIcon: Color(0xFFFFAB00),
          fileIcon: Color(0xFFF4F1EA),
          separator: Color(0xFFCCFF00),
          menuFontSize: 18.5,
          menuTitlePadding: 7,
          frame: ThemeFrame.brutalist(
            ink: Color(0xFFF4F1EA),
            shadowColor: Color(0xFFF4F1EA),
            borderWidth: 2,
            shadowGap: 2,
            jitter: 0.6,
            doubleLine: true,
            chalk: true,
          ),
          buttonFace: Color(0xFF1E1E1E),
          activeTab: Color(0xFFCCFF00),
          activeTabText: Color(0xFF0D0D0D),
          banner: Color(0xFF141414),
          bannerText: Color(0xFFFFAB00),
          rowSplitter: Color(0xFFCCFF00),
          columnSplitter: Color(0xFFCCFF00),
          lineHighlight: Color(0x1ACCFF00),
          lineHighlightBorder: Color(0x73F4F1EA),
          rowSplitterUnderline: Color(0xFFCCFF00),
          sideInset: 4,
          // The tabs' chalk shadows stand 4 px clear of the line below.
          tabGap: 8,
          tabTop: 4,
          tabSpacing: 10,
          chromeFont: 'CMUTypewriter',
          headingFont: 'LigaComicMono',
          dark: true,
        );

      case ThemeType.quest:
        // A role-playing character sheet: old cream paper, dark green title
        // bands with cream lettering and a gold line inside every frame.
        return const ThemeColorsData(
          background: Color(0xFFE9DBB5),
          panel: Color(0xFFF1E6C6),
          borderDark: Color(0xFF1F4D32),
          borderLight: Color(0xFFF7EFD6),
          highlight: Color(0xFFF7EFD6),
          shadow: Color(0xFF7A6A45),
          selection: Color(0xFFE0B54A),
          text: Color(0xFF2B2416),
          error: Color(0xFFA32D2D),
          secondaryText: Color(0xFF5A4E33),
          menuActive: Color(0xFF1F4D32),
          menuActiveText: Color(0xFFF3E3B0),
          editorBackground: Color(0xFFF7EFD6),
          editorText: Color(0xFF2B2416),
          editorSelection: Color(0xFFCBD9A0),
          textSelection: Color(0xFFBBDCF0),
          editorSelectionText: Color(0xFF2B2416),
          editorLineNumberBg: Color(0xFFEADDB8),
          editorLineNumberText: Color(0xFF1F4D32),
          editorCursor: Color(0xFF1F4D32),
          pausedLine: Color(0xFFF2D675),
          folderIcon: Color(0xFF8A6A22),
          fileIcon: Color(0xFF1F4D32),
          separator: Color(0xFF4C715B),
          frame: ThemeFrame.brutalist(
            ink: Color(0xFF1F4D32),
            shadowColor: Color(0xFF8A6A22),
            shadowOffset: 2.5,
            trim: Color(0xFFD98E04),
            plainSplitters: true,
          ),
          buttonFace: Color(0xFFF7EFD6),
          activeTab: Color(0xFF1F4D32),
          activeTabText: Color(0xFFF3E3B0),
          banner: Color(0xFF1F4D32),
          bannerText: Color(0xFFF3E3B0),
          lineHighlight: Color(0x331F4D32),
          lineHighlightBorder: Color(0x731F4D32),
          headingFont: 'FiraCode',
          paper: true,
          tabTop: 5,
          tabGap: 6,
          tabSpacing: 4,
          tabStripLeft: 3,
          tabStripRight: 3,
          columnMargin: 4,
          columnMarginAfter: 6,
          rowMarginAbove: 4,
          leftInset: 2,
          stitchedLeather: Color(0xFFD8C690),
          toolbarTopShade: Color(0xFF1F4D32),
          consoleHeader: Color(0xFF1F4D32),
          consoleHeaderText: Color(0xFFF3E3B0),
          consoleHeaderShadow: Color(0xFFD98E04),
          // The panel cream, 5% deeper, to set the tree apart.
          explorer: Color(0xFFE5DBBC),
          explorerHeader: Color(0xFF1F4D32),
          explorerHeaderText: Color(0xFFF3E3B0),
        );
    }
  }

  static const String _fileName = 'theme_settings.json';

  /// The file older versions wrote into the folder the app was started from.
  /// An app opened in Finder starts in `/`, where that write always failed.
  static const String _legacyFileName = '.retro_theme_config.json';

  final Future<Directory> Function()? _directoryProvider;
  final Directory? _legacyDirectory;

  /// The settings file, resolved once.
  File? _settingsFile;

  Future<void> _pendingSave = Future<void>.value();

  /// Completes when every save started so far is on disk.
  @visibleForTesting
  Future<void> get pendingSave => _pendingSave;

  /// Widget tests share [instance]; without an injected folder they must
  /// neither read nor overwrite the user's own choice.
  bool get _persists =>
      _directoryProvider != null ||
      !Platform.environment.containsKey('FLUTTER_TEST');

  Future<File> _resolveFile() async {
    final cached = _settingsFile;
    if (cached != null) return cached;
    final folder =
        await (_directoryProvider ?? getApplicationSupportDirectory)();
    return _settingsFile = File('${folder.path}/$_fileName');
  }

  /// Restores the saved theme. `main` awaits it before the first frame, so the
  /// window never opens in one theme and jumps to another.
  ///
  /// Never throws: with a missing, broken or unknown value the current theme
  /// stays.
  Future<void> load() async {
    if (!_persists) return;
    try {
      final file = await _resolveFile();
      final isNew = !await file.exists();
      final source = isNew
          ? File(
              '${(_legacyDirectory ?? Directory.current).path}/$_legacyFileName',
            )
          : file;
      if (!await source.exists()) return;
      final data = jsonDecode(await source.readAsString());
      final saved = data is Map ? ThemeType.fromId(data['theme']) : null;
      if (saved == null) return;
      if (saved != _currentTheme) {
        _currentTheme = saved;
        notifyListeners();
      }
      if (isNew) {
        _save();
        await _pendingSave;
      }
    } catch (e) {
      debugPrint('ThemeService load error: $e');
    }
  }

  /// Queues one write. Saves run one after the other, so with quick switches
  /// the last theme is also the last one written.
  void _save() {
    if (!_persists) return;
    final content = jsonEncode({'theme': _currentTheme.id});
    _pendingSave = _pendingSave.then((_) async {
      try {
        final file = await _resolveFile();
        await file.parent.create(recursive: true);
        await file.writeAsString(content);
      } catch (e) {
        debugPrint('ThemeService save error: $e');
      }
    });
  }
}
