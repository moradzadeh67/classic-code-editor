// ignore_for_file: prefer_initializing_formals
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../models/chip_profile.dart';
import '../models/syntax_scheme.dart';
import '../utils/number_format.dart';

/// The editor fonts offered by View > Font.
///
/// [id] is what `editor_settings.json` stores, so renaming a label (or even the
/// Flutter family) can never invalidate a user's saved choice. [fontFamily] is
/// the name Flutter resolves: Menlo and Monaco are macOS system fonts used by
/// their real family names, while the bundled Recursive faces live under our
/// own alias so the lookup never depends on a family installed on the host.
///
/// Measured line heights (see `test/ui/editor/editor_font_measure_test.dart`)
/// are 12/19/47 px at sizes 8/13/32, which is exactly what
/// `EditorMetrics.lineHeight` predicts.
///
/// Monaco has no real bold/italic (macOS synthesizes both). Its row height used
/// to follow the fallback font of a Persian glyph; that is now prevented by the
/// forced strut (`forceStrutHeight: true` for every family).
///
/// Liga Comic Mono and Fira Code are bundled (Regular + Bold only) under the
/// aliases `LigaComicMono` / `FiraCode`, which differ from their installed
/// family names (`Liga Comic Mono` / `Fira Code`), so a copy on the host can
/// never shadow the bundled one. Neither has an italic face; comments get a
/// synthesized slant.
enum EditorFontFamily {
  menlo('menlo', 'Menlo', 'Menlo', ligatures: false, ruleDrop: 0.06),
  monaco('monaco', 'Monaco', 'Monaco', ligatures: false, ruleDrop: 0.085),
  recursive(
    'recursive',
    'Recursive Mono Casual',
    'RecursiveMonoCasual',
    ruleDrop: 0.12,
  ),
  ligaComicMono('ligacomicmono', 'Liga Comic Mono', 'LigaComicMono'),
  firaCode('firacode', 'Fira Code', 'FiraCode'),
  cmuTypewriter(
    'cmutypewriter',
    'CMU Typewriter Text',
    'CMUTypewriter',
    ligatures: false,
    glyphScale: 1.2,
  );

  const EditorFontFamily(
    this.id,
    this.label,
    this.fontFamily, {
    this.ligatures = true,
    this.glyphScale = 1,
    this.ruleDrop = 0,
  });

  /// Stable id persisted in `editor_settings.json`.
  final String id;

  /// Label shown in the View menu.
  final String label;

  /// Family name Flutter resolves to a real font.
  final String fontFamily;

  /// Whether the code is rendered with this face's programming ligatures
  /// (`=>`, `!=`, `->`, ...). Off for the macOS system faces Menlo and Monaco.
  final bool ligatures;

  /// How much larger than the chosen size the glyphs are drawn, so that a face
  /// with small letters (CMU Typewriter: x-height 0.43 against Fira Code's
  /// 0.54) reads as large as the others. The row height does not change.
  final double glyphScale;

  /// How far the lines of ruled paper are printed below the row edges, as a
  /// share of the font size, so that a face whose letters sit low in their row
  /// still stands midway between two lines. Only the printed lines move.
  final double ruleDrop;

  /// The default editor face: Fira Code, bundled with the app.
  static const EditorFontFamily defaultFamily = firaCode;

  /// Resolves a persisted [id].
  ///
  /// Anything unknown - a corrupt file, a font removed in a later version, an
  /// old file with no key at all - falls back to [defaultFamily], Fira Code.
  static EditorFontFamily fromId(Object? id) {
    // Special Elite was replaced by CMU Typewriter Text.
    if (id == 'specialelite') return cmuTypewriter;
    for (final family in values) {
      if (family.id == id) return family;
    }
    return defaultFamily;
  }
}

/// The editor sizes View > "Font Size..." offers as one-click buttons (whole
/// points, all inside
/// [EditorSettingsService.minFontSize]..[EditorSettingsService.maxFontSize]).
/// Any other whole size can be typed into the same prompt.
const List<int> kFontSizePresets = <int>[
  10,
  12,
  13,
  14,
  16,
  18,
  20,
  24,
  28,
  32,
];

/// Validates the text typed into View > "Font Size...".
///
/// Returns an error message, or null when [value] is a whole number inside
/// [EditorSettingsService.minFontSize]..[EditorSettingsService.maxFontSize].
/// Surrounding spaces are ignored; fractions are rejected because every editor
/// metric (line height, gutter) is derived from whole sizes.
String? validateFontSizeInput(String value) {
  final min = EditorSettingsService.minFontSize.toInt();
  final max = EditorSettingsService.maxFontSize.toInt();
  final size = int.tryParse(value.trim());
  if (size == null) return 'Enter a whole number from $min to $max.';
  if (size < min || size > max) return 'The size must be from $min to $max.';
  return null;
}

/// Service that manages editor font size and family with persistence.
class EditorSettingsService extends ChangeNotifier {
  static const double minFontSize = 8;
  static const double maxFontSize = 32;
  static const double defaultFontSize = 13;
  static const double fontSizeStep = 1;

  static final EditorSettingsService instance =
      EditorSettingsService._internal();

  EditorSettingsService._internal({
    Future<Directory> Function()? directoryProvider,
  }) : _directoryProvider = directoryProvider {
    _load();
  }

  @visibleForTesting
  EditorSettingsService.forTesting({
    Future<Directory> Function()? directoryProvider,
  }) : _directoryProvider = directoryProvider,
       _fontSize = defaultFontSize {
    // Testing constructor: does not call load() automatically
    // so tests can inject state before loading if needed.
    // To match production behavior, tests may call load() explicitly.
  }

  final Future<Directory> Function()? _directoryProvider;
  double _fontSize = defaultFontSize;
  double _consoleFontSize = defaultFontSize;
  EditorFontFamily _fontFamily = EditorFontFamily.defaultFamily;
  SyntaxScheme _syntaxScheme = SyntaxScheme.standard;
  bool _showTuxMonitor = true;
  bool _tuxSoundMuted = false;
  NumberBase _liveValuesBase = NumberBase.dec;
  String _chipId = ChipProfile.atmega328p.id;

  double get fontSize => _fontSize;

  /// Size of the Console output text, independent of the editor's [fontSize].
  double get consoleFontSize => _consoleFontSize;

  bool get canIncreaseConsole => _consoleFontSize < maxFontSize;

  bool get canDecreaseConsole => _consoleFontSize > minFontSize;

  void increaseConsole() => setConsoleFontSize(_consoleFontSize + fontSizeStep);

  void decreaseConsole() => setConsoleFontSize(_consoleFontSize - fontSizeStep);

  void resetConsole() => setConsoleFontSize(defaultFontSize);

  /// Sets the Console font size (clamped to the editor's min/max range).
  void setConsoleFontSize(double v) {
    final clamped = v.clamp(minFontSize, maxFontSize);
    if (_consoleFontSize == clamped) return; // notify ONLY on change
    _consoleFontSize = clamped;
    notifyListeners();
    _save();
  }

  /// The editor font selected in View > Font.
  EditorFontFamily get fontFamily => _fontFamily;

  /// The palette selected in View > Syntax Colors (shared by all four themes).
  SyntaxScheme get syntaxScheme => _syntaxScheme;

  bool get canIncrease => _fontSize < maxFontSize;

  bool get canDecrease => _fontSize > minFontSize;

  void increase() => setFontSize(_fontSize + fontSizeStep);

  void decrease() => setFontSize(_fontSize - fontSizeStep);

  void reset() => setFontSize(defaultFontSize);

  void setFontSize(double v) {
    final clamped = v.clamp(minFontSize, maxFontSize);
    if (_fontSize == clamped) return; // notify ONLY on change
    _fontSize = clamped;
    notifyListeners();
    _save();
  }

  void setFontFamily(EditorFontFamily v) {
    if (_fontFamily == v) return; // notify ONLY on change
    _fontFamily = v;
    notifyListeners();
    _save();
  }

  /// Whether the Tux status monitor is shown (View > Tux Status Monitor).
  /// On by default.
  bool get showTuxMonitor => _showTuxMonitor;

  /// Shows or hides the Tux status monitor.
  void setShowTuxMonitor(bool v) {
    if (_showTuxMonitor == v) return; // notify ONLY on change
    _showTuxMonitor = v;
    notifyListeners();
    _save();
  }

  /// Whether the Tux status sounds are muted (the speaker button on the
  /// monitor). Sounds are on by default.
  bool get tuxSoundMuted => _tuxSoundMuted;

  /// Mutes or unmutes the Tux status sounds.
  void setTuxSoundMuted(bool v) {
    if (_tuxSoundMuted == v) return; // notify ONLY on change
    _tuxSoundMuted = v;
    notifyListeners();
    _save();
  }

  /// The number base shown for integers in the Live Values pane.
  NumberBase get liveValuesBase => _liveValuesBase;

  /// Sets the Live Values number base (DEC by default).
  void setLiveValuesBase(NumberBase v) {
    if (_liveValuesBase == v) return; // notify ONLY on change
    _liveValuesBase = v;
    notifyListeners();
    _save();
  }

  /// Switches the syntax palette; listeners (the editor) repaint immediately.
  void setSyntaxScheme(SyntaxScheme v) {
    if (_syntaxScheme == v) return; // notify ONLY on change
    _syntaxScheme = v;
    notifyListeners();
    _save();
  }

  /// The microcontroller the Memory tab measures for (`ChipProfile.id`).
  String get chipId => _chipId;

  /// Saves the Memory tab's chip. An unknown id is stored as the default chip.
  void setChipId(String v) {
    final id = ChipProfile.byId(v).id;
    if (_chipId == id) return; // notify ONLY on change
    _chipId = id;
    notifyListeners();
    _save();
  }

  Future<void> load() => _load();

  static const String _fileName = 'editor_settings.json';

  /// Settings file resolved once, so a save no longer has to await the
  /// directory provider on every write.
  File? _cachedFile;

  Future<File> get _settingsFile async {
    final cached = _cachedFile;
    if (cached != null) return cached;

    final File file;
    if (_directoryProvider != null) {
      final dir = await _directoryProvider();
      file = File('${dir.path}/$_fileName');
    } else {
      final dir = await getApplicationSupportDirectory();
      file = File('${dir.path}/$_fileName');
    }
    _cachedFile = file;
    return file;
  }

  Future<void> _load() async {
    // When FLUTTER_TEST is set and no directoryProvider is injected,
    // load is a no-op (same idea as DebuggerEnvironment).
    final isTest = Platform.environment.containsKey('FLUTTER_TEST');
    if (isTest && _directoryProvider == null) return;

    try {
      final file = await _settingsFile;
      if (!await file.exists()) {
        // Missing file -> use default (already set), never throws.
        return;
      }
      final content = await file.readAsString();
      final data = jsonDecode(content) as Map<String, dynamic>;
      final value = data['fontSize'];
      if (value is num) {
        final newValue = value.toDouble();
        // Set without notifying to avoid build cycles during init,
        // then save will occur separately if needed.
        final clamped = newValue.clamp(minFontSize, maxFontSize);
        if (_fontSize != clamped) {
          _fontSize = clamped;
          notifyListeners();
        }
      }

      final consoleValue = data['consoleFontSize'];
      if (consoleValue is num) {
        final clamped = consoleValue.toDouble().clamp(minFontSize, maxFontSize);
        if (_consoleFontSize != clamped) {
          _consoleFontSize = clamped;
          notifyListeners();
        }
      }

      // An old file has no `fontFamily` key at all, and a corrupt or unknown
      // value must never leave the editor without a font: both land on Fira
      // Code, the default.
      final family = EditorFontFamily.fromId(data['fontFamily']);
      if (_fontFamily != family) {
        _fontFamily = family;
        notifyListeners();
      }

      // Same rules for the palette: a missing key (older settings file) or a
      // corrupt/unknown id resolves to Standard rather than leaving the editor
      // in an undefined state.
      final scheme = SyntaxScheme.fromId(data['syntaxScheme']);
      if (_syntaxScheme != scheme) {
        _syntaxScheme = scheme;
        notifyListeners();
      }

      // Only an explicit `false` hides Tux: an older file without the key (or
      // a corrupt value) keeps the default, which is on.
      final showTux = data['showTuxMonitor'] != false;
      if (_showTuxMonitor != showTux) {
        _showTuxMonitor = showTux;
        notifyListeners();
      }

      // Only an explicit `true` mutes: sounds stay on for older files.
      final muted = data['tuxSoundMuted'] == true;
      if (_tuxSoundMuted != muted) {
        _tuxSoundMuted = muted;
        notifyListeners();
      }

      // A missing or unknown chip falls back to the default (ATmega328P).
      final chipValue = data['chipId'];
      final chip = ChipProfile.byId(chipValue is String ? chipValue : null).id;
      if (_chipId != chip) {
        _chipId = chip;
        notifyListeners();
      }

      // A missing or unknown base falls back to DEC.
      final base = _liveValuesBaseFromId(data['liveValuesBase']);
      if (_liveValuesBase != base) {
        _liveValuesBase = base;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('EditorSettingsService load error: $e');
      // Never throws; corrupt/missing JSON falls back to default.
    }
  }

  NumberBase _liveValuesBaseFromId(Object? id) => switch (id) {
    'hex' => NumberBase.hex,
    'bin' => NumberBase.bin,
    _ => NumberBase.dec,
  };

  Future<void> _save() async {
    final isTest = Platform.environment.containsKey('FLUTTER_TEST');
    if (isTest && _directoryProvider == null) return;

    try {
      final content = jsonEncode({
        'fontSize': _fontSize,
        'consoleFontSize': _consoleFontSize,
        'fontFamily': _fontFamily.id,
        'syntaxScheme': _syntaxScheme.id,
        'showTuxMonitor': _showTuxMonitor,
        'tuxSoundMuted': _tuxSoundMuted,
        'liveValuesBase': _liveValuesBase.name,
        'chipId': _chipId,
      });
      final cached = _cachedFile;
      if (cached != null) {
        // The path is already known (load() or an earlier save resolved it), so
        // write synchronously: an async write could otherwise land *after* the
        // next caller has replaced the file, which made save/load round-trips
        // order-dependent.
        cached.writeAsStringSync(content);
        return;
      }
      final file = await _settingsFile;
      await file.writeAsString(content);
    } catch (e) {
      debugPrint('EditorSettingsService save error: $e');
    }
  }
}
