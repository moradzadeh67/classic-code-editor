import 'dart:math' as math;

import 'package:classic_code_editor/services/theme_service.dart';
import 'package:classic_code_editor/ui/retro/panel_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double _contrast(Color a, Color b) {
  final x = _luminance(a), y = _luminance(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  test('all panel text colors reach 4.5:1 on their backgrounds', () {
    for (final theme in ThemeType.values) {
      ThemeService.instance.switchTheme(theme);
      final colors = ThemeService.instance.colors;

      void check(String role, Color fg, Color bg) {
        final ratio = _contrast(fg, bg);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason: '${theme.id} $role: ${ratio.toStringAsFixed(2)}',
        );
      }

      check('title', PanelText.title.color!, PanelText.titleBarFill);
      check('status added', ThemeService.statusAddedColor, colors.panel);
      check('status untracked', ThemeService.statusUntrackedColor, colors.panel);
      check('status modified', ThemeService.statusModifiedColor, colors.panel);
      check('status renamed', ThemeService.statusRenamedColor, colors.panel);
      for (final bg in [colors.panel, colors.highlight]) {
        check('body', PanelText.body.color!, bg);
        check('column header', PanelText.columnHeader.color!, bg);
        check('secondary', PanelText.secondary.color!, bg);
        check('error', PanelText.error.color!, bg);
        check('value', PanelText.code.color!, bg);
      }
      for (final bg in [const Color(0xFF000000), const Color(0xFF141414)]) {
        check('terminal output', ThemeService.terminalOutput, bg);
        check('terminal prompt', ThemeService.terminalPrompt, bg);
        check('terminal error', ThemeService.terminalError, bg);
      }
    }
    ThemeService.instance.switchTheme(ThemeType.vc6);
  });
}
