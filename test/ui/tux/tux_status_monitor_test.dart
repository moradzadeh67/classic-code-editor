import 'dart:math';

import 'package:classic_code_editor/models/tux_state.dart';
import 'package:classic_code_editor/services/editor_settings_service.dart';
import 'package:classic_code_editor/services/theme_service.dart';
import 'package:classic_code_editor/ui/retro/retro_colors.dart';
import 'package:classic_code_editor/services/tux_status_service.dart';
import 'package:classic_code_editor/ui/tux/tux_status_monitor.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late TuxStatusService service;

  setUp(() => service = TuxStatusService(random: Random(3)));

  Future<void> pumpMonitor(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        // Pinned top-left: a centered monitor would move whenever the message
        // changes its width, which the shake tests must not confuse.
        body: Align(
          alignment: Alignment.topLeft,
          child: TuxStatusMonitor(service: service),
        ),
      ),
    ),
  );

  Text messageText(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(kTuxStatusMessageKey));

  testWidgets('a 44 px strip: 40 px content with 2 px above and below', (
    tester,
  ) async {
    await pumpMonitor(tester);
    expect(TuxStatusMonitor.stripHeight, 44);
    expect(tester.getSize(find.byType(TuxStatusMonitor)).height, 44);
    expect(tester.getSize(find.byKey(kTuxStatusMonitorKey)).height, 40);
    expect(
      tester.getTopLeft(find.byKey(kTuxStatusMonitorKey)).dy -
          tester.getTopLeft(find.byType(TuxStatusMonitor)).dy,
      2,
    );
  });

  testWidgets('message on the left, Tux on the right', (tester) async {
    await pumpMonitor(tester);
    final readout = tester.getRect(find.byKey(kTuxStatusReadoutKey));
    final sprite = tester.getRect(find.byType(Image));
    expect(readout.right, lessThan(sprite.left));
  });

  testWidgets('the readout frame is the same on all four sides', (
    tester,
  ) async {
    await pumpMonitor(tester);
    final frame = tester.widget<Container>(find.byKey(kTuxStatusReadoutKey));
    final field = tester.widget<Container>(
      find
          .descendant(
            of: find.byKey(kTuxStatusReadoutKey),
            matching: find.byType(Container),
          )
          .first,
    );
    final frameBorder = (frame.decoration! as BoxDecoration).border! as Border;
    final fieldBorder = (field.decoration! as BoxDecoration).border! as Border;
    // A dark outer line and a light inner line, identical on every side.
    expect(frameBorder.isUniform, isTrue);
    expect(frameBorder.top.width, 2);
    expect(fieldBorder.isUniform, isTrue);
    expect(fieldBorder.top.width, 3);
    expect(frameBorder.top.color, RetroColors.borderDark);
    expect(fieldBorder.top.color, const Color(0xFFFFFFFF));
    expect(
      (frame.decoration! as BoxDecoration).borderRadius,
      BorderRadius.zero,
    );
  });

  testWidgets('draws the whole sprite at 40x40 with pixelated sampling', (
    tester,
  ) async {
    await pumpMonitor(tester);
    service.setTuxState(TuxState.compileError);
    await tester.pump();
    final image = tester.widget<Image>(find.byType(Image));
    expect(
      (image.image as AssetImage).assetName,
      TuxState.compileError.assetPath,
    );
    expect(image.filterQuality, FilterQuality.none);
    expect(image.width, 40);
    expect(image.height, 40);
    expect(image.fit, BoxFit.fill, reason: 'scaled, never cropped');
  });

  testWidgets('Tux has no background box of its own', (tester) async {
    await pumpMonitor(tester);
    service.setTuxState(TuxState.syntaxError);
    await tester.pump();
    final painted = find.ancestor(
      of: find.byType(Image),
      matching: find.byWidgetPredicate(
        (w) =>
            (w is ColoredBox && w.color == const Color(0xFF8B0000)) ||
            (w is DecoratedBox &&
                (w.decoration as BoxDecoration?)?.color ==
                    const Color(0xFF8B0000)),
      ),
    );
    expect(painted, findsNothing);
    await tester.pumpAndSettle();
  });

  group('mute button', () {
    setUp(() => EditorSettingsService.instance.setTuxSoundMuted(false));
    tearDown(() => EditorSettingsService.instance.setTuxSoundMuted(false));

    testWidgets('sits right of the message, left of Tux, at the top', (
      tester,
    ) async {
      await pumpMonitor(tester);
      final button = tester.getRect(find.byKey(kTuxMuteButtonKey));
      expect(
        button.left,
        greaterThan(tester.getRect(find.byKey(kTuxStatusReadoutKey)).right),
      );
      expect(button.right, lessThan(tester.getRect(find.byType(Image)).left));
      expect(button.top, tester.getRect(find.byKey(kTuxStatusMonitorKey)).top);
    });

    testWidgets('is 25 x 25 with a 17 px speaker glyph', (tester) async {
      await pumpMonitor(tester);
      expect(tester.getSize(find.byKey(kTuxMuteButtonKey)), const Size(25, 25));
      expect(tester.widget<Icon>(find.byIcon(Icons.volume_up)).size, 17);
    });

    testWidgets('toggles mute without changing the message', (tester) async {
      await pumpMonitor(tester);
      final before = messageText(tester).data;
      expect(find.byIcon(Icons.volume_up), findsOneWidget);

      await tester.tap(find.byKey(kTuxMuteButtonKey));
      await tester.pump();
      expect(EditorSettingsService.instance.tuxSoundMuted, isTrue);
      expect(find.byIcon(Icons.volume_off), findsOneWidget);
      expect(messageText(tester).data, before);

      await tester.tap(find.byKey(kTuxMuteButtonKey));
      await tester.pump();
      expect(EditorSettingsService.instance.tuxSoundMuted, isFalse);
    });
  });

  group('idle follows the theme, other states keep their colors', () {
    setUp(() => ThemeService.instance.switchTheme(ThemeType.vc6));
    tearDown(() => ThemeService.instance.switchTheme(ThemeType.vc6));

    Color fieldColor(WidgetTester tester) {
      final field = tester.widget<Container>(
        find
            .descendant(
              of: find.byKey(kTuxStatusReadoutKey),
              matching: find.byType(Container),
            )
            .first,
      );
      return (field.decoration! as BoxDecoration).color!;
    }

    testWidgets('idle uses each theme\'s banner or panel colors', (
      tester,
    ) async {
      await pumpMonitor(tester);
      final seen = <Color>{};
      for (final theme in ThemeType.values) {
        ThemeService.instance.switchTheme(theme);
        await tester.pump();
        final colors = ThemeService.instance.colors;
        expect(
          fieldColor(tester),
          colors.banner ?? colors.panel,
          reason: theme.name,
        );
        expect(
          messageText(tester).style?.color,
          colors.bannerText ?? colors.text,
        );
        seen.add(fieldColor(tester));
      }
      expect(seen, hasLength(ThemeType.values.length));
    });

    testWidgets('a non-idle state keeps its own color in every theme', (
      tester,
    ) async {
      await pumpMonitor(tester);
      service.setTuxState(TuxState.success);
      for (final theme in ThemeType.values) {
        ThemeService.instance.switchTheme(theme);
        await tester.pump();
        expect(fieldColor(tester), const Color(0xFF006400));
        expect(messageText(tester).style?.color, const Color(0xFFFFFFFF));
      }
    });
  });

  testWidgets('message: two lines max, Liga Comic Mono 14 bold, state colors', (
    tester,
  ) async {
    await pumpMonitor(tester);
    service.setTuxState(TuxState.runtimeCrash);
    await tester.pump();
    final text = messageText(tester);
    expect(TuxState.runtimeCrash.messages, contains(text.data));
    expect(text.maxLines, 2);
    expect(text.style?.fontFamily, 'LigaComicMono');
    expect(text.style?.fontSize, 14);
    // Two lines fit the 32 px field inside the 2 x 2 px frame.
    final style = text.style!;
    expect(2 * style.fontSize! * style.height!, lessThanOrEqualTo(32));
    expect(text.style?.fontWeight, FontWeight.bold);
    expect(text.style?.color, const Color(0xFFFFD700));
    await tester.pumpAndSettle();
  });

  testWidgets('clicks change nothing: only real events drive Tux', (
    tester,
  ) async {
    await pumpMonitor(tester);
    final before = messageText(tester).data;
    await tester.tap(find.byKey(kTuxStatusReadoutKey), warnIfMissed: false);
    await tester.tap(
      find.byKey(kTuxStatusReadoutKey),
      buttons: kSecondaryButton,
      warnIfMissed: false,
    );
    await tester.pump();
    expect(service.state, TuxState.idle);
    expect(messageText(tester).data, before);
  });

  testWidgets('switching to syntax_error shakes, then settles at rest', (
    tester,
  ) async {
    await pumpMonitor(tester);
    final rest = tester.getTopLeft(find.byKey(kTuxStatusMonitorKey));

    service.setTuxState(TuxState.syntaxError);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final mid = tester.getTopLeft(find.byKey(kTuxStatusMonitorKey));
    expect(mid.dx, isNot(rest.dx), reason: 'the monitor should be shaking');
    expect(mid.dy, rest.dy, reason: 'the shake is horizontal only');

    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(kTuxStatusMonitorKey)), rest);
  });

  testWidgets('a non-error state does not shake', (tester) async {
    await pumpMonitor(tester);
    final rest = tester.getTopLeft(find.byKey(kTuxStatusMonitorKey));
    service.setTuxState(TuxState.compileError);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.getTopLeft(find.byKey(kTuxStatusMonitorKey)), rest);
  });
}
