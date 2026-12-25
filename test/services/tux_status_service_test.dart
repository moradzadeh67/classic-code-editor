import 'dart:io';
import 'dart:math';

import 'package:classic_code_editor/models/tux_state.dart';
import 'package:classic_code_editor/services/tux_status_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TuxState', () {
    test('ids are the sprite file stems the prompt names', () {
      expect(TuxState.values.map((s) => s.id), <String>[
        'idle',
        'success',
        'syntax_error',
        'compile_error',
        'runtime_crash',
        'warning',
      ]);
    });

    test('colors match the specification', () {
      expect(TuxState.idle.backgroundArgb, 0xFFC0C0C0);
      expect(TuxState.idle.textArgb, 0xFF000000);
      expect(TuxState.success.backgroundArgb, 0xFF006400);
      expect(TuxState.success.textArgb, 0xFFFFFFFF);
      expect(TuxState.syntaxError.backgroundArgb, 0xFF8B0000);
      expect(TuxState.syntaxError.textArgb, 0xFFFFFFFF);
      expect(TuxState.compileError.backgroundArgb, 0xFF000080);
      expect(TuxState.compileError.textArgb, 0xFFFFFFFF);
      expect(TuxState.runtimeCrash.backgroundArgb, 0xFF4B0082);
      expect(TuxState.runtimeCrash.textArgb, 0xFFFFD700);
      expect(TuxState.warning.backgroundArgb, 0xFFB8860B);
      expect(TuxState.warning.textArgb, 0xFF000000);
    });

    test('every state has distinct messages', () {
      final expectedLengths = <TuxState, int>{
        TuxState.idle: 11,
        TuxState.success: 13,
        TuxState.syntaxError: 11,
        TuxState.compileError: 12,
        TuxState.runtimeCrash: 12,
        TuxState.warning: 11,
      };
      for (final state in TuxState.values) {
        final expectedCount = expectedLengths[state]!;
        expect(state.messages, hasLength(expectedCount), reason: state.id);
        expect(
          state.messages.toSet(),
          hasLength(expectedCount),
          reason: state.id,
        );
      }
      expect(TuxState.wakeUpMessages, hasLength(6));
    });

    test('only errors/crashes shake', () {
      for (final state in TuxState.values) {
        expect(
          state.shakes,
          state == TuxState.syntaxError || state == TuxState.runtimeCrash,
          reason: state.id,
        );
      }
    });

    test('fromId round-trips and rejects unknown names', () {
      for (final state in TuxState.values) {
        expect(TuxState.fromId(state.id), state);
      }
      expect(TuxState.fromId('nope'), isNull);
    });

    test('every sprite is bundled with the license next to it', () {
      for (final state in TuxState.values) {
        expect(File(state.assetPath).existsSync(), isTrue, reason: state.id);
      }
      expect(File('assets/tux_states/LICENSE_TUX.txt').existsSync(), isTrue);
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains('- assets/tux_states/'),
      );
    });
  });

  group('TuxStatusService', () {
    late TuxStatusService service;

    setUp(() => service = TuxStatusService(random: Random(7)));

    test('starts idle with an idle message', () {
      expect(service.state, TuxState.idle);
      expect(TuxState.idle.messages, contains(service.message));
      expect(service.shakeCount, 0);
    });

    test('setTuxState switches state, message and notifies', () {
      var notified = 0;
      service.addListener(() => notified++);
      service.setTuxState(TuxState.success);
      expect(service.state, TuxState.success);
      expect(TuxState.success.messages, contains(service.message));
      expect(notified, 1);
    });

    test('repeating the current state is a no-op unless refreshed', () {
      service.setTuxState(TuxState.warning);
      final message = service.message;
      var notified = 0;
      service.addListener(() => notified++);
      service.setTuxState(TuxState.warning);
      expect(notified, 0);
      expect(service.message, message);
    });

    test('showNextMessage never repeats the message on screen', () {
      for (var i = 0; i < 50; i++) {
        final before = service.message;
        service.showNextMessage();
        expect(service.message, isNot(before));
        expect(TuxState.idle.messages, contains(service.message));
      }
    });

    test('only switching into a shaking state bumps shakeCount', () {
      service.setTuxState(TuxState.syntaxError);
      expect(service.shakeCount, 1);
      service.setTuxState(TuxState.syntaxError);
      service.showNextMessage();
      expect(service.shakeCount, 1, reason: 'same state: no new shake');
      service.setTuxState(TuxState.compileError);
      expect(service.shakeCount, 1);
      service.setTuxState(TuxState.runtimeCrash);
      expect(service.shakeCount, 2);
    });

    test('syntax_error has the updated messages', () {
      const messages = TuxState.syntaxError;
      expect(
        messages.messages,
        containsAll(<String>[
          'Copy-paste failed successfully, huh?',
          'Are you coding with your monitor turned off?',
        ]),
      );
      expect(
        messages.messages,
        isNot(contains("Missing ';' again?! Really?!")),
      );
      expect(
        messages.messages,
        isNot(contains('That syntax just broke my penguin heart.')),
      );
    });

    test('covers Dart, C and C++ but not Python or ARM64', () {
      expect(TuxStatusService.coversLanguage('dart'), isTrue);
      expect(TuxStatusService.coversLanguage('c'), isTrue);
      expect(TuxStatusService.coversLanguage('cpp'), isTrue);
      expect(TuxStatusService.coversLanguage('python'), isFalse);
      expect(TuxStatusService.coversLanguage('armasm'), isFalse);
    });

    test('enabled notifies only on a change', () {
      var notified = 0;
      service.addListener(() => notified++);
      service.enabled = true;
      expect(notified, 0);
      service.enabled = false;
      service.enabled = false;
      expect(notified, 1);
      expect(service.enabled, isFalse);
    });

    test('an explicit message overrides the random pick', () {
      service.setTuxState(TuxState.idle, message: 'custom');
      expect(service.state, TuxState.idle);
      expect(service.message, 'custom');
    });

    test('setTuxStateByName accepts ids and rejects unknown names', () {
      service.setTuxStateByName('compile_error');
      expect(service.state, TuxState.compileError);
      expect(() => service.setTuxStateByName('bogus'), throwsArgumentError);
    });
  });
}
