import 'package:classic_code_editor/services/theme_service.dart';
import 'package:classic_code_editor/ui/retro/canvas_pattern.dart';
import 'package:classic_code_editor/ui/retro/retro_border.dart';
import 'package:classic_code_editor/ui/retro/retro_colors.dart';
import 'package:classic_code_editor/ui/retro/retro_theme.dart';
import 'package:classic_code_editor/ui/retro/theme_frame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _frame = ThemeFrame.brutalist(
  ink: Color(0xFF111111),
  shadowColor: Color(0xFF111111),
  jitter: 0.55,
  doubleLine: true,
);

const _classic = [
  ThemeType.vc6,
  ThemeType.delphi,
  ThemeType.vb6,
  ThemeType.turboPascal,
];

BrutalistDecoration _shape(BrutalistShape shape) => BrutalistDecoration(
  frame: _frame,
  fill: const Color(0xFFFFFFFF),
  shape: shape,
);

void main() {
  tearDown(() => ThemeService.instance.switchTheme(ThemeType.vc6));

  test('the four classic themes keep their exact 3D bevel', () {
    for (final type in _classic) {
      ThemeService.instance.switchTheme(type);
      final colors = ThemeService.instance.colors;
      expect(colors.frame.style, FrameStyle.bevel, reason: type.id);

      final light = BorderSide(color: colors.borderLight, width: 2);
      final dark = BorderSide(color: colors.borderDark, width: 2);
      expect(
        RetroBorder.raised(),
        BoxDecoration(
          color: colors.panel,
          borderRadius: BorderRadius.zero,
          border: Border(top: light, left: light, right: dark, bottom: dark),
        ),
        reason: type.id,
      );
      expect(
        RetroBorder.sunken(),
        BoxDecoration(
          color: colors.panel,
          borderRadius: BorderRadius.zero,
          border: Border(top: dark, left: dark, right: light, bottom: light),
        ),
        reason: type.id,
      );
    }
  });

  testWidgets('a brutalist frame changes no size and no content position', (
    tester,
  ) async {
    Future<(Size, Offset)> measure(Decoration decoration) async {
      await tester.pumpWidget(
        Center(
          child: Container(
            key: const ValueKey('box'),
            padding: const EdgeInsets.all(4),
            decoration: decoration,
            child: const SizedBox(key: ValueKey('child'), width: 40, height: 9),
          ),
        ),
      );
      return (
        tester.getSize(find.byKey(const ValueKey('box'))),
        tester.getTopLeft(find.byKey(const ValueKey('child'))),
      );
    }

    final classic = await measure(RetroBorder.raised());
    for (final shape in BrutalistShape.values) {
      // A panel keeps its own size too, but moves its content off the shadow.
      if (shape == BrutalistShape.panel) continue;
      expect(await measure(_shape(shape)), classic, reason: shape.name);
    }
  });

  test('pressing moves the face into its shadow, inside the same box', () {
    const box = Rect.fromLTWH(10, 20, 100, 30);
    Rect face(BrutalistShape shape) => _shape(shape).faceOf(box);
    expect(face(BrutalistShape.raised), const Rect.fromLTWH(10, 20, 97, 27));
    expect(face(BrutalistShape.pressed), const Rect.fromLTWH(13, 23, 97, 27));
    expect(face(BrutalistShape.panel), const Rect.fromLTWH(10, 20, 97, 27));
    for (final shape in [
      BrutalistShape.field,
      BrutalistShape.bar,
      BrutalistShape.popup,
    ]) {
      expect(face(shape), box, reason: shape.name);
    }
  });

  test('Hand Drawn casts a shadow only where it is asked for', () {
    ThemeService.instance.switchTheme(ThemeType.handDrawn);
    final flat = RetroBorder.raised() as BrutalistDecoration;
    final asked = RetroBorder.raised(shadow: true) as BrutalistDecoration;
    const box = Rect.fromLTWH(0, 0, 100, 30);
    expect(flat.faceOf(box), box);
    expect(asked.faceOf(box), const Rect.fromLTWH(0, 0, 97.5, 27.5));
    expect(RetroBorder.contentShift(), Offset.zero);

    ThemeService.instance.switchTheme(ThemeType.sketchbook);
    expect((RetroBorder.raised() as BrutalistDecoration).shadow, isTrue);
  });

  test('the classic themes print nothing on their canvas', () {
    for (final type in _classic) {
      ThemeService.instance.switchTheme(type);
      final colors = ThemeService.instance.colors;
      expect(colors.editorPattern, CanvasPattern.none, reason: type.id);
      expect(colors.consolePattern, CanvasPattern.none, reason: type.id);
      expect(colors.paper, isFalse, reason: type.id);
      expect(RetroColors.chrome, colors.panel, reason: type.id);
      expect(RetroBorder.contentShift(), Offset.zero, reason: type.id);
      const style = TextStyle(fontFamily: 'Arial');
      expect(RetroTheme.heading(style), style, reason: type.id);
    }
  });

  testWidgets('every pattern and the paper paint without an error', (
    tester,
  ) async {
    for (final pattern in CanvasPattern.values) {
      await tester.pumpWidget(
        CustomPaint(
          painter: const PaperPainter(Color(0xFFF4F1EA)),
          child: CustomPaint(
            painter: CanvasPatternPainter(
              pattern: pattern,
              color: const Color(0xFF000000),
              cell: 19,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: pattern.name);
    }
  });

  testWidgets('tiny boxes paint without an error', (tester) async {
    for (final size in const [Size.zero, Size(1, 1), Size(3, 3), Size(6, 4)]) {
      await tester.pumpWidget(
        Center(
          child: SizedBox.fromSize(
            size: size,
            child: DecoratedBox(decoration: _shape(BrutalistShape.panel)),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });

  test('a grid square is 30% smaller than a line, in whole pixels', () {
    expect(gridCell(26), 18);
    expect(gridCell(19), 13);
    expect(gridCell(10), 7);
  });
}
