import 'package:classic_code_editor/services/debugger_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

/// Unit tests for [DebugSnapshot.tryParse] and the optional raw fields.
void main() {
  group('DebugSnapshot.tryParse', () {
    test('parses an old payload without raw fields', () {
      final snapshot = DebugSnapshot.tryParse('''
        {"file": "main.c", "line": 7, "reason": "breakpoint",
         "vars": [{"name": "x", "value": "1", "type": "int"}],
         "stack": [{"name": "main", "file": "main.c", "line": 7}]}
      ''');
      expect(snapshot, isNotNull);
      final variable = snapshot!.variables.single;
      expect(variable.name, 'x');
      expect(variable.value, '1');
      expect(variable.raw, isNull);
      expect(variable.size, isNull);
      expect(variable.signed, isNull);
    });

    test('parses raw, size and signed including 64-bit unsigned', () {
      const payload =
          '{"file": "main.c", "line": 7, "reason": "stopped",'
          ' "vars": ['
          '{"name": "big", "value": "18446744073709551615",'
          ' "type": "unsigned long long",'
          ' "raw": "18446744073709551615", "size": 8, "signed": false},'
          '{"name": "neg", "value": "-5", "type": "char",'
          ' "raw": "-5", "size": 1, "signed": true},'
          '{"name": "p", "value": "0x1234", "type": "int *",'
          ' "raw": "4660", "size": 8, "signed": false}'
          ' ], "stack": []}';
      final snapshot = DebugSnapshot.tryParse(payload)!;
      expect(snapshot.variables, hasLength(3));
      final big = snapshot.variables[0];
      expect(big.raw, '18446744073709551615');
      expect(big.size, 8);
      expect(big.signed, isFalse);
      final neg = snapshot.variables[1];
      expect(neg.raw, '-5');
      expect(neg.size, 1);
      expect(neg.signed, isTrue);
      expect(snapshot.variables[2].raw, '4660');
    });

    test('drops only a malformed optional field', () {
      final snapshot = DebugSnapshot.tryParse(
        '{"file": "main.py", "line": 2, "reason": "step", "vars": ['
        '{"name": "allBad", "value": "3", "type": "int",'
        ' "raw": 3, "size": "4", "signed": "yes"},'
        '{"name": "partBad", "value": "3", "type": "int",'
        ' "raw": "12x", "size": 4, "signed": true}'
        '], "stack": []}',
      );
      expect(snapshot, isNotNull);
      expect(snapshot!.variables, hasLength(2));
      final allBad = snapshot.variables[0];
      expect(allBad.name, 'allBad');
      expect(allBad.value, '3');
      expect(allBad.raw, isNull);
      expect(allBad.size, isNull);
      expect(allBad.signed, isNull);
      final partBad = snapshot.variables[1];
      expect(partBad.raw, isNull);
      expect(partBad.size, 4);
      expect(partBad.signed, isTrue);
    });
  });
}
