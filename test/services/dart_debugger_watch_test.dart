import 'dart:async';
import 'dart:io';

import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/debugger_environment.dart';
import 'package:classic_code_editor/services/dart_debugger.dart';
import 'package:classic_code_editor/utils/vm_service_client.dart';
import 'package:classic_code_editor/utils/watch_expression.dart';
import 'package:flutter_test/flutter_test.dart';

/// Watch expressions of the Dart debugger: evaluation at a pause through an
/// injected `evaluateInFrame`, the refusal of assignments, error shapes,
/// timeouts and stale answers. The real-VM case at the end is opt-in:
///
///     BORLAND_REAL_VM_TEST=1 flutter test test/services/dart_debugger_watch_test.dart
void main() {
  group('DartDebugger watch expressions', () {
    late DartDebugger debugger;
    late Map<String, VmCallResult> answers;
    late List<String> evaluated;

    /// Answers each expression from [answers]; unknown ones fail.
    Future<VmCallResult> evaluate(String isolateId, String expression) {
      evaluated.add(expression);
      return Future<VmCallResult>.value(
        answers[expression] ?? VmCallResult.failure('unknown expression'),
      );
    }

    setUp(() {
      answers = <String, VmCallResult>{};
      evaluated = <String>[];
      debugger = DartDebugger(
        getObject: (isolateId, objectId, {count}) async =>
            objectId == 'objects/list' ? _listObject : null,
        evaluateInFrame: evaluate,
      );
    });

    tearDown(() {
      debugger.dispose();
    });

    test('supports watches in the Dart expression syntax', () {
      expect(debugger.supportsWatch, isTrue);
      expect(debugger.watchLanguage, WatchLanguage.dart);
    });

    test(
      'formats values like the variables and never sends refused expressions',
      () async {
        answers['count * 2'] = VmCallResult.success(_intRef('6'));
        answers['items'] = VmCallResult.success(_listRef);
        debugger.setWatchExpressions(<String>[
          'count * 2',
          'count = 1',
          'items',
        ]);

        await debugger.applyStackSnapshotFetched(_pausedStack(const []));

        expect(evaluated, <String>['count * 2', 'items']);
        final results = debugger.watchResults;
        expect(results[0].expression, 'count * 2');
        expect(results[0].value, '6');
        expect(results[0].type, 'int');
        expect(results[0].raw, '6');
        expect(results[0].signed, isTrue);
        expect(results[0].error, isNull);
        expect(results[1].error, contains('Assignment'));
        expect(results[2].value, '[1, 2]');
        expect(results[2].type, 'List');
      },
    );

    test(
      'a compile error shows its own line and the other expressions answer',
      () async {
        answers['count'] = VmCallResult.success(_intRef('3'));
        answers['bad +'] = VmCallResult.failure(
          'Expression compilation error',
          details:
              'org-dartlang-debug:synthetic.dart:1:6: Error: Expected an '
              'identifier, but got \'+\'.\n'
              '  bad +\n'
              '      ^',
        );
        debugger.setWatchExpressions(<String>['bad +', 'count']);

        await debugger.applyStackSnapshotFetched(_pausedStack(const []));

        final results = debugger.watchResults;
        expect(results[0].error, "Error: Expected an identifier, but got '+'.");
        expect(results[0].error, isNot(contains('\n')));
        expect(results[1].value, '3');
        expect(results[1].error, isNull);
      },
    );

    test('a runtime exception shows the exception line', () async {
      answers['boom()'] = VmCallResult.success(<String, dynamic>{
        'type': '@Error',
        'kind': 'UnhandledException',
        'message':
            'Unhandled exception:\nStateError: boom\n#0 main (file.dart:3)',
      });
      debugger.setWatchExpressions(<String>['boom()']);

      await debugger.applyStackSnapshotFetched(_pausedStack(const []));

      expect(debugger.watchResults.single.error, 'StateError: boom');
      expect(debugger.watchResults.single.value, isEmpty);
    });

    test('an expression that never answers does not block the pause', () async {
      debugger = DartDebugger(
        evaluateInFrame: (isolateId, expression) {
          if (expression == 'slow') {
            return Completer<VmCallResult>().future;
          }
          return Future<VmCallResult>.value(VmCallResult.success(_intRef('1')));
        },
      );
      debugger.setWatchExpressions(<String>['slow', 'one']);

      await debugger
          .applyStackSnapshotFetched(_pausedStack(const []))
          .timeout(const Duration(seconds: 5));

      expect(debugger.state, DebugState.paused);
      expect(debugger.watchResults[0].error, contains('No answer'));
      expect(debugger.watchResults[1].value, '1');
    });

    test('a stale evaluation never overwrites a newer one', () async {
      final blocked = Completer<VmCallResult>();
      debugger = DartDebugger(
        evaluateInFrame: (isolateId, expression) {
          if (expression == 'count + 0') return blocked.future;
          return Future<VmCallResult>.value(
            VmCallResult.success(_intRef(expression == 'count' ? '3' : '4')),
          );
        },
      );
      debugger.setWatchExpressions(<String>['count']);
      await debugger.applyStackSnapshotFetched(_pausedStack(const []));
      expect(debugger.watchResults.single.value, '3');

      // Two edits while paused: the first answer is held back.
      debugger.setWatchExpressions(<String>['count + 0']);
      debugger.setWatchExpressions(<String>['count + 1']);
      await _settle();

      expect(debugger.watchResults.single.expression, 'count + 1');
      expect(debugger.watchResults.single.value, '4');

      blocked.complete(VmCallResult.success(_intRef('99')));
      await _settle();

      expect(debugger.watchResults.single.expression, 'count + 1');
      expect(debugger.watchResults.single.value, '4');
    });

    test('stopping the session clears every watch result', () async {
      answers['count'] = VmCallResult.success(_intRef('3'));
      debugger.setWatchExpressions(<String>['count']);
      await debugger.applyStackSnapshotFetched(_pausedStack(const []));
      expect(debugger.watchResults.single.value, '3');

      await debugger.stopDebugging();

      expect(debugger.watchResults.single.value, isEmpty);
      expect(debugger.watchResults.single.error, isNull);
      expect(debugger.watchResults.single.expression, 'count');
    });
  });

  group('DartDebugger real VM watch', () {
    // Opt-in: spawns a real `dart` process and drives its VM Service.
    final enabled = Platform.environment['BORLAND_REAL_VM_TEST'] == '1';

    late Directory tempDir;
    late String scriptPath;
    late bool previousAllowRealProcesses;

    setUp(() async {
      previousAllowRealProcesses = DebuggerEnvironment.allowRealProcesses;
      DebuggerEnvironment.allowRealProcesses = true;
      tempDir = await Directory.systemTemp.createTemp('classic_code_editor_w_');
      scriptPath = '${tempDir.path}${Platform.pathSeparator}main.dart';
      await File(scriptPath).writeAsString(
        'void main() {\n'
        '  var count = 3;\n'
        '  print("count is \$count");\n'
        '}\n',
      );
    });

    tearDown(() async {
      DebuggerEnvironment.allowRealProcesses = previousAllowRealProcesses;
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test(
      'watches are answered by the real VM at the entry pause',
      () async {
        final debugger = DartDebugger();
        addTearDown(debugger.dispose);
        debugger.setWatchExpressions(<String>[
          '1 + 2',
          "'abc'",
          'List.filled(3, 7)',
          'nope + 1',
          'count = 1',
        ]);

        await debugger.startDebugging(scriptPath);
        for (var i = 0; i < 200; i++) {
          if (debugger.state == DebugState.paused) break;
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        expect(debugger.state, DebugState.paused);

        final results = debugger.watchResults;
        // ignore: avoid_print
        print(results.map((r) => r.toString()).join('\n'));
        expect(results[0].value, '3');
        expect(results[1].value, '"abc"');
        expect(results[2].value, '[7, 7, 7]');
        expect(results[3].error, contains("Undefined name 'nope'"));
        expect(results[3].error, isNot(contains('\n')));
        expect(results[4].error, contains('Assignment'));
      },
      timeout: const Timeout(Duration(minutes: 2)),
      skip: enabled ? null : 'set BORLAND_REAL_VM_TEST=1 to run this test',
    );
  });
}

/// Lets the scheduled evaluations finish.
Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

Map<String, dynamic> _intRef(String value) => <String, dynamic>{
  'type': '@Instance',
  'kind': 'Int',
  'class': <String, dynamic>{'type': '@Class', 'name': '_Smi'},
  'valueAsString': value,
};

final Map<String, dynamic> _listRef = <String, dynamic>{
  'type': '@Instance',
  'kind': 'List',
  'class': <String, dynamic>{'type': '@Class', 'name': '_GrowableList'},
  'length': 2,
  'id': 'objects/list',
};

final Map<String, dynamic> _listObject = <String, dynamic>{
  'type': 'Instance',
  'kind': 'List',
  'class': <String, dynamic>{'type': '@Class', 'name': '_GrowableList'},
  'length': 2,
  'elements': <Map<String, dynamic>>[_intRef('1'), _intRef('2')],
};

/// A `getStack` answer whose top frame is user code at line 3.
Map<String, dynamic> _pausedStack(List<Map<String, dynamic>> vars) =>
    <String, dynamic>{
      'frames': <Map<String, dynamic>>[
        <String, dynamic>{
          'function': <String, dynamic>{'name': 'main'},
          'location': <String, dynamic>{
            'script': <String, dynamic>{'uri': 'file:///tmp/watch_probe.dart'},
            'line': 3,
            'column': 3,
          },
          'vars': vars,
        },
      ],
    };
