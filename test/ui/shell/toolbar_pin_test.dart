import 'package:classic_code_editor/services/theme_service.dart';
import 'package:classic_code_editor/services/window_pin_service.dart';
import 'package:classic_code_editor/ui/shell/retro_toolbar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const channel = MethodChannel('classic_code_editor/window');
  final calls = <Object?>[];

  setUp(() {
    calls.clear();
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'setPinned') calls.add(call.arguments);
          return null;
        });
  });

  tearDown(() {
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('the pin button sends setPinned and stays sunken while pinned', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SizedBox(width: 900, child: RetroToolbar())),
      ),
    );
    final colors = ThemeService.instance.colors;
    final button = find.byKey(const ValueKey<String>('toolbar-pin'));

    Border border() {
      final container = tester.widget<Container>(
        find.descendant(of: button, matching: find.byType(Container)),
      );
      return (container.decoration! as BoxDecoration).border! as Border;
    }

    expect(WindowPinService.instance.isPinned, isFalse);
    expect(border().top.color, colors.borderLight);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(calls, <Object?>[true]);
    expect(WindowPinService.instance.isPinned, isTrue);
    expect(tester.widget<RetroToolbarButton>(button).isPressed, isTrue);
    expect(border().top.color, colors.borderDark);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(calls, <Object?>[true, false]);
    expect(WindowPinService.instance.isPinned, isFalse);
    expect(tester.widget<RetroToolbarButton>(button).isPressed, isFalse);
    expect(border().top.color, colors.borderLight);
  });
}
