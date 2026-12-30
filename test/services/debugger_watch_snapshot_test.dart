import 'package:classic_code_editor/services/debugger_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DebugSnapshot watches', () {
    test('is null when the payload has no watches key', () {
      final snapshot = DebugSnapshot.tryParse(
        '{"file": "main.c", "line": 1, "reason": "step",'
        ' "vars": [], "stack": []}',
      )!;
      expect(snapshot.watches, isNull);
    });

    test('keeps an empty list different from a missing key', () {
      final snapshot = DebugSnapshot.tryParse(
        '{"file": "main.c", "line": 1, "reason": "step",'
        ' "vars": [], "stack": [], "watches": []}',
      )!;
      expect(snapshot.watches, isNotNull);
      expect(snapshot.watches, isEmpty);
    });

    test('parses fields, drops bad fields and skips entries without expr', () {
      final payload =
          '{"file": "main.py", "line": 4, "reason": "breakpoint",'
          ' "vars": [], "stack": [], "watches": ['
          '{"expr": "a + b", "value": "3", "type": "int",'
          ' "raw": "3", "size": 4, "signed": true},'
          '{"expr": "bad", "value": 7, "type": false,'
          ' "raw": "12x", "size": "8", "signed": "yes", "error": 5},'
          '{"expr": "division", "error": "division by zero"},'
          '{"value": "1"},'
          '{"expr": 5},'
          '42'
          ']}';
      final snapshot = DebugSnapshot.tryParse(payload)!;
      final watches = snapshot.watches!;
      expect(watches, hasLength(3));

      final first = watches[0];
      expect(first.expression, 'a + b');
      expect(first.value, '3');
      expect(first.type, 'int');
      expect(first.raw, '3');
      expect(first.size, 4);
      expect(first.signed, isTrue);
      expect(first.error, isNull);

      final bad = watches[1];
      expect(bad.expression, 'bad');
      expect(bad.value, '');
      expect(bad.type, '');
      expect(bad.raw, isNull);
      expect(bad.size, isNull);
      expect(bad.signed, isNull);
      expect(bad.error, isNull);

      final division = watches[2];
      expect(division.expression, 'division');
      expect(division.value, '');
      expect(division.error, 'division by zero');
    });

    test('parseWatches handles a watches-only payload', () {
      final watches = DebugSnapshot.parseWatches(<String, Object?>{
        'watches': <Object?>[
          <String, Object?>{
            'expr': 'p.t',
            'value': '12',
            'type': 'int',
            'raw': '12',
            'size': 2,
            'signed': false,
          },
        ],
      });
      expect(watches, isNotNull);
      expect(watches, hasLength(1));
      expect(watches!.single.expression, 'p.t');
      expect(watches.single.size, 2);
      expect(watches.single.signed, isFalse);

      expect(DebugSnapshot.parseWatches(<String, Object?>{'x': 1}), isNull);
      expect(DebugSnapshot.parseWatches(null), isNull);
      expect(
        DebugSnapshot.parseWatches(<String, Object?>{'watches': 'bad'}),
        isEmpty,
      );
    });
  });
}
