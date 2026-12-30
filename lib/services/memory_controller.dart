import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/chip_profile.dart';
import '../models/language_config.dart';
import '../models/tab_file.dart';
import 'chip_memory_service.dart';
import 'editor_settings_service.dart';

/// The signature of [ChipMemoryService.measure]; a seam for tests.
typedef MemoryMeasureFn = Future<ChipMeasurement> Function({
  required ChipProfile chip,
  required String source,
  required String languageExt,
  String? sourcePath,
});

/// What the last measurement was taken from: the tab object, its buffer text
/// and the chip. A later edit, another tab or another chip makes the result
/// outdated.
class MemorySnapshot {
  /// Creates the snapshot of [tab] measured for [chip].
  const MemorySnapshot({
    required this.tab,
    required this.content,
    required this.chip,
  });

  /// The tab object that was measured.
  final TabFile tab;

  /// Its buffer text at the time of the measurement.
  final String content;

  /// The chip the measurement was made for.
  final ChipProfile chip;
}

/// Holds the Memory tab's chip choice, the last measurement and whether one is
/// running. It lives outside the panel, so the result survives tab switches.
///
/// Measuring happens only in [measure], which the panel calls from its button.
/// Nothing is measured while the user types.
class MemoryController extends ChangeNotifier {
  /// Creates the controller. [service] and [settings] default to the shared
  /// app instances; [measure] replaces the compiler run in tests.
  MemoryController({
    ChipMemoryService? service,
    EditorSettingsService? settings,
    MemoryMeasureFn? measure,
  }) : _settings = settings ?? EditorSettingsService.instance,
       _measure = measure ?? (service ?? ChipMemoryService.instance).measure;

  final EditorSettingsService _settings;
  final MemoryMeasureFn _measure;

  ChipMeasurement? _result;
  MemorySnapshot? _snapshot;
  bool _measuring = false;

  /// The chip the Memory tab measures for, saved in the editor settings.
  ChipProfile get chip => ChipProfile.byId(_settings.chipId);

  /// The last measurement, successful or not; `null` before the first one.
  ChipMeasurement? get result => _result;

  /// What the last measurement was taken from; `null` before the first one.
  MemorySnapshot? get snapshot => _snapshot;

  /// Whether a measurement is running.
  bool get isMeasuring => _measuring;

  /// Selects [profile] and keeps the choice for the next launch. The old
  /// result stays, and the panel shows it as outdated.
  void setChip(ChipProfile profile) => _settings.setChipId(profile.id);

  /// Whether the last result still describes [tab] as it is now for the
  /// selected chip.
  bool isCurrent(TabFile? tab) {
    final shot = _snapshot;
    if (shot == null || tab == null) return false;
    return identical(shot.tab, tab) &&
        shot.content == tab.content &&
        shot.chip.id == chip.id;
  }

  /// Measures the buffer of [tab] for the selected chip.
  ///
  /// The source is the buffer text, not the file on disk. The file path is
  /// passed only when the tab has one and the file exists, so an Untitled tab
  /// is never looked up by its display name. A second call while one runs
  /// does nothing.
  Future<void> measure(TabFile? tab) async {
    if (_measuring) return;
    final target = chip;
    _measuring = true;
    // Taken before the compiler runs: an edit made while it works must leave
    // the result outdated.
    final content = tab?.content;
    notifyListeners();

    ChipMeasurement outcome;
    try {
      outcome = await _runMeasure(tab, content ?? '', target);
    } on Exception catch (error) {
      outcome = ChipMeasurement(
        chip: target,
        errorText: 'The measurement could not run: $error',
      );
    }

    _result = outcome;
    _snapshot = tab == null
        ? null
        : MemorySnapshot(tab: tab, content: content!, chip: target);
    _measuring = false;
    notifyListeners();
  }

  Future<ChipMeasurement> _runMeasure(
    TabFile? tab,
    String content,
    ChipProfile target,
  ) async {
    if (tab == null) {
      return ChipMeasurement(
        chip: target,
        errorText: 'Open a C or C++ file first.',
      );
    }
    final language = LanguageConfig.resolveTab(tab).language;
    // The resolver gives extensions with a dot (".c"); the service wants "c".
    final ext = language.extension.replaceFirst('.', '').toLowerCase();
    if (!_cLanguageExtensions.contains(ext)) {
      return ChipMeasurement(
        chip: target,
        errorText: 'Memory is measured for C and C++ tabs only.',
      );
    }
    final path = tab.filePath;
    final onDisk = path != null && await File(path).exists();
    return _measure(
      chip: target,
      source: content,
      languageExt: ext,
      sourcePath: onDisk ? path : null,
    );
  }

  static const Set<String> _cLanguageExtensions = <String>{
    'c',
    'cpp',
    'cc',
    'cxx',
    'c++',
  };
}
