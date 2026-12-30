import 'dart:io';

import 'package:classic_code_editor/models/chip_profile.dart';
import 'package:classic_code_editor/services/chip_memory_service.dart';
import 'package:classic_code_editor/services/debugger_environment.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opt-in end-to-end test: measures a tiny C program with the real AVR and ARM
/// toolchains installed on this Mac.
///
///     BORLAND_REAL_CHIP_TEST=1 flutter test test/integration/chip_memory_real_test.dart
void main() {
  final enabled = Platform.environment['BORLAND_REAL_CHIP_TEST'] == '1';

  const source = '''
int counter;
const char message[] = "hi";

int main(void) {
  counter = message[0];
  return counter;
}
''';

  late bool previousAllowRealProcesses;

  setUp(() {
    previousAllowRealProcesses = DebuggerEnvironment.allowRealProcesses;
    DebuggerEnvironment.allowRealProcesses = true;
  });

  tearDown(() {
    DebuggerEnvironment.allowRealProcesses = previousAllowRealProcesses;
  });

  for (final chip in ChipProfile.all) {
    test(
      'measures a tiny C program for ${chip.name}',
      () async {
        final result = await ChipMemoryService.instance.measure(
          chip: chip,
          source: source,
          languageExt: 'c',
        );

        expect(result.errorText, isNull);
        expect(result.isSuccess, isTrue);
        expect(result.sizes, isNotNull);
        expect(result.sizes!.flash, greaterThan(0));
        expect(result.sizes!.staticRam, greaterThan(0));
      },
      skip: enabled ? false : 'Set BORLAND_REAL_CHIP_TEST=1 to run',
      timeout: const Timeout(Duration(minutes: 1)),
    );
  }
}
