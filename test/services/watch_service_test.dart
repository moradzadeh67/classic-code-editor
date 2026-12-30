import 'dart:convert';

import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/base_debugger.dart';
import 'package:classic_code_editor/services/watch_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubDebugger extends BaseDebugger {
  int watchChanges = 0;

  @override
  void onWatchExpressionsChanged() => watchChanges++;

  String encodeForTest() => encodeWatches();

  void publishForTest(List<WatchResult> results) {
    publishWatchResults(results);
  }

  void clearForTest() => clearWatchResults();

  @override
  Future<void> startDebugging(String filePath, {String? content}) async {}

  @override
  Future<void> stopDebugging() async {}

  @override
  Future<void> stepOver() async {}

  @override
  Future<void> stepInto() async {}

  @override
  Future<void> stepOut() async {}

  @override
  Future<void> continueExecution() async {}
}

List<dynamic> decodeHexJson(String hex) {
  expect(hex, matches(RegExp(r'^[0-9a-f]*$')));
  expect(hex.length.isEven, isTrue);
  final bytes = <int>[
    for (var i = 0; i < hex.length; i += 2)
      int.parse(hex.substring(i, i + 2), radix: 16),
  ];
  return jsonDecode(utf8.decode(bytes)) as List<dynamic>;
}

void main() {
  group('BaseDebugger watch', () {
    test('encodes only allowed expressions as lower-case hex JSON', () {
      final debugger = _StubDebugger();
      debugger.setWatchExpressions(<String>[
        ' a + b ',
        'i = 9',
        'str[i]',
        'p.t',
      ]);

      expect(debugger.watchChanges, 1);
      expect(debugger.watchExpressions, <String>[
        ' a + b ',
        'i = 9',
        'str[i]',
        'p.t',
      ]);
      expect(debugger.watchResults, hasLength(4));
      expect(debugger.watchResults[1].error, isNotNull);
      expect(debugger.watchResults[0].error, isNull);
      expect(debugger.watchResults[0].value, '');

      expect(decodeHexJson(debugger.encodeForTest()), <dynamic>[
        ' a + b ',
        'str[i]',
        'p.t',
      ]);
    });

    test('publishes engine results in expression order and keeps refusals', () {
      final debugger = _StubDebugger();
      debugger.setWatchExpressions(<String>['a', 'i = 9', 'b']);
      debugger.publishForTest(<WatchResult>[
        const WatchResult(expression: 'b', value: '2', type: 'int'),
        const WatchResult(expression: 'ignored', value: '9'),
        const WatchResult(expression: 'a', value: '1', raw: '1', size: 4),
      ]);

      expect(debugger.watchResults.map((r) => r.expression), <String>[
        'a',
        'i = 9',
        'b',
      ]);
      expect(debugger.watchResults[0].value, '1');
      expect(debugger.watchResults[0].raw, '1');
      expect(debugger.watchResults[0].size, 4);
      expect(debugger.watchResults[1].error, isNotNull);
      expect(debugger.watchResults[2].value, '2');

      debugger.clearForTest();
      expect(debugger.watchResults[0].value, '');
      expect(debugger.watchResults[2].value, '');
      expect(debugger.watchResults[1].error, isNotNull);
    });
  });

  group('WatchService', () {
    test('pushes changes to the attached debugger and detaches cleanly', () {
      final service = WatchService();
      final debugger = _StubDebugger();
      var notifications = 0;
      service.addListener(() => notifications++);

      service.attach(debugger);
      expect(debugger.watchExpressions, isEmpty);

      service.add('  x + 1  ');
      service.add('   ');
      expect(service.expressions, <String>['x + 1']);
      expect(debugger.watchExpressions, <String>['x + 1']);
      expect(notifications, 1);

      service.replaceAt(0, 'y');
      expect(debugger.watchExpressions, <String>['y']);

      service.replaceAt(0, '');
      expect(service.expressions, isEmpty);
      expect(debugger.watchExpressions, isEmpty);

      service.add('z');
      service.attach(null);
      service.add('w');
      expect(service.expressions, <String>['z', 'w']);
      expect(debugger.watchExpressions, <String>['z']);
    });
  });
}
