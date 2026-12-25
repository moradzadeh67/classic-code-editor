import 'dart:convert';
import 'dart:io';

import 'package:classic_code_editor/services/theme_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory support;
  late Directory launch;

  ThemeService service() => ThemeService.forTesting(
    directoryProvider: () async => support,
    legacyDirectory: launch,
  );
  File settings() => File('${support.path}/theme_settings.json');
  File legacy() => File('${launch.path}/.retro_theme_config.json');

  setUp(() async {
    support = await Directory.systemTemp.createTemp('theme_support');
    launch = await Directory.systemTemp.createTemp('theme_launch');
  });

  tearDown(() async {
    await support.delete(recursive: true);
    await launch.delete(recursive: true);
  });

  test('starts with VC++ 6.0 when nothing was saved', () async {
    final theme = service();
    await theme.load();
    expect(theme.currentTheme, ThemeType.vc6);
    expect(settings().existsSync(), isFalse);
  });

  test('every theme survives a restart', () async {
    for (final type in ThemeType.values) {
      final before = service();
      await before.load();
      before.switchTheme(type);
      await before.pendingSave;

      final after = service();
      await after.load();
      expect(after.currentTheme, type, reason: type.id);
    }
  });

  test('quick switches keep the last one', () async {
    final before = service();
    before.switchTheme(ThemeType.delphi);
    before.switchTheme(ThemeType.vb6);
    before.switchTheme(ThemeType.turboPascal);
    await before.pendingSave;

    final after = service();
    await after.load();
    expect(after.currentTheme, ThemeType.turboPascal);
  });

  test('creates the settings folder when it is missing', () async {
    await support.delete(recursive: true);
    final theme = service()..switchTheme(ThemeType.delphi);
    await theme.pendingSave;
    expect(settings().existsSync(), isTrue);
  });

  test('takes over the old file from the launch folder', () async {
    legacy().writeAsStringSync(jsonEncode({'theme': 'turbopascal'}));
    final theme = service();
    await theme.load();
    expect(theme.currentTheme, ThemeType.turboPascal);
    expect(jsonDecode(settings().readAsStringSync()), {'theme': 'turbopascal'});
    expect(legacy().existsSync(), isTrue, reason: 'the old file is not ours');
  });

  test('the new file wins over the old one', () async {
    legacy().writeAsStringSync(jsonEncode({'theme': 'vb6'}));
    settings().writeAsStringSync(jsonEncode({'theme': 'delphi'}));
    final theme = service();
    await theme.load();
    expect(theme.currentTheme, ThemeType.delphi);
  });

  test('a broken or unknown value falls back to VC++ 6.0', () async {
    for (final content in ['not json', '[]', '{}', '{"theme":"windows11"}']) {
      settings().writeAsStringSync(content);
      final theme = service();
      await theme.load();
      expect(theme.currentTheme, ThemeType.vc6, reason: content);
    }
  });

  test('ids are unique and are the ones older versions wrote', () {
    expect(ThemeType.values.map((t) => t.id).toSet(), hasLength(9));
    expect(ThemeType.values.map((t) => t.id), [
      'vc6',
      'delphi',
      'vb6',
      'turbopascal',
      'sketchbook',
      'handdrawn',
      'neonconcrete',
      'chalkboard',
      'quest',
    ]);
  });
}
