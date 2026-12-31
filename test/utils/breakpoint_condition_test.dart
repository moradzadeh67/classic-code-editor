import 'package:classic_code_editor/utils/breakpoint_condition.dart';
import 'package:classic_code_editor/utils/watch_expression.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('conditionRefusal accepts valid conditions and trims them', () {
    expect(conditionRefusal('  x > 0  ', WatchLanguage.c), isNull);
    expect(conditionRefusal('len(items) == 2', WatchLanguage.python), isNull);
  });

  test('conditionRefusal refuses unsafe conditions', () {
    expect(conditionRefusal('   ', WatchLanguage.c), isNotNull);
    expect(conditionRefusal('x' * 201, WatchLanguage.c), isNotNull);
    expect(conditionRefusal('x == 1\ny == 2', WatchLanguage.c), isNotNull);
    expect(conditionRefusal('x\t== 1', WatchLanguage.c), isNotNull);
    expect(conditionRefusal('`id` == 1', WatchLanguage.c), isNotNull);
    expect(conditionRefusal('x = 1', WatchLanguage.c), isNotNull);
  });

  test('quoteLldbCondition escapes backslash then quote and wraps', () {
    expect(quoteLldbCondition(r'a\b"c'), r'"a\\b\"c"');
  });

  test('encodePythonCondition returns lowercase UTF-8 hex', () {
    expect(encodePythonCondition('a < 2'), '61203c2032');
    expect(encodePythonCondition('é'), 'c3a9');
  });
}
