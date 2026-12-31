import 'dart:async';

import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/dart_debugger.dart';
import 'package:flutter_test/flutter_test.dart';

/// Regression tests for the Dart debugger's local state machine.
///
/// Under the `FLUTTER_TEST` environment [DartDebugger] never spawns a real VM;
/// these tests therefore exercise the state transitions, breakpoint bookkeeping
/// and listener notifications that the UI relies on.
void main() {
  group('DartDebugger', () {
    late DartDebugger debugger;

    setUp(() {
      debugger = DartDebugger();
    });

    tearDown(() {
      debugger.dispose();
    });

    test('starts in the inactive state with empty collections', () {
      expect(debugger.state, DebugState.inactive);
      expect(debugger.currentPausedLine, isNull);
      expect(debugger.breakpoints, isEmpty);
      expect(debugger.variables, isEmpty);
      expect(debugger.callStack, isEmpty);
    });

    test('a breakpoint condition answer maps to stop, resume or error', () {
      Map<String, dynamic> ref(String kind, {String? value}) => {
        'type': '@Instance',
        'kind': kind,
        'valueAsString': ?value,
      };

      expect(
        DartDebugger.dartConditionVerdict(
          ref('Bool', value: 'true'),
          null,
        ).outcome,
        DartConditionOutcome.stop,
      );
      expect(
        DartDebugger.dartConditionVerdict(
          ref('Bool', value: 'false'),
          null,
        ).outcome,
        DartConditionOutcome.resume,
      );
      final notBool = DartDebugger.dartConditionVerdict(
        ref('Int', value: '3'),
        null,
      );
      expect(notBool.outcome, DartConditionOutcome.error);
      expect(notBool.message, 'it is not a bool');
      final failed = DartDebugger.dartConditionVerdict(<String, dynamic>{
        'type': '@Error',
        'message': 'NoSuchMethodError: x',
      }, null);
      expect(failed.message, 'NoSuchMethodError: x');
    });

    test('startDebugging transitions to running', () async {
      await debugger.startDebugging(
        '/tmp/borland_does_not_exist.dart',
        content: 'void main() {}',
      );
      expect(debugger.state, DebugState.running);
    });

    test(
      'startDebugging is a no-op when a session is already active',
      () async {
        await debugger.startDebugging('/tmp/a.dart', content: 'void main() {}');
        await debugger.startDebugging('/tmp/b.dart', content: 'void main() {}');
        expect(debugger.state, DebugState.running);
      },
    );

    test('stopDebugging resets state and clears captured data', () async {
      await debugger.startDebugging('/tmp/a.dart', content: 'void main() {}');
      debugger.setBreakpoint('/tmp/a.dart', 3);

      await debugger.stopDebugging();

      expect(debugger.state, DebugState.inactive);
      expect(debugger.currentPausedLine, isNull);
      expect(debugger.variables, isEmpty);
      expect(debugger.callStack, isEmpty);
    });

    test('breakpoints can be added, removed and cleared per file', () {
      debugger.setBreakpoint('/tmp/a.dart', 2);
      debugger.setBreakpoint('/tmp/a.dart', 5);
      debugger.setBreakpoint('/tmp/b.dart', 1);
      expect(debugger.breakpoints.length, 3);

      debugger.removeBreakpoint('/tmp/a.dart', 2);
      expect(debugger.breakpoints.length, 2);

      debugger.clearBreakpointsForFile('/tmp/a.dart');
      expect(debugger.breakpoints.single.filePath, '/tmp/b.dart');

      debugger.clearBreakpoints();
      expect(debugger.breakpoints, isEmpty);
    });

    test('start and stop notify listeners', () async {
      var notifications = 0;
      debugger.addListener(() => notifications++);

      await debugger.startDebugging('/tmp/a.dart', content: 'void main() {}');
      await debugger.stopDebugging();

      expect(notifications, greaterThanOrEqualTo(2));
    });

    test('startDebugging publishes a session banner to the Console', () async {
      final output = <String>[];
      final subscription = debugger.output.listen(output.add);
      addTearDown(subscription.cancel);

      await debugger.startDebugging('/tmp/a.dart', content: 'void main() {}');
      await Future<void>.delayed(Duration.zero);

      expect(output, contains('[Debugging Dart: a.dart]'));
    });

    test('stopDebugging publishes the teardown notice', () async {
      await debugger.startDebugging('/tmp/a.dart', content: 'void main() {}');
      final output = <String>[];
      final subscription = debugger.output.listen(output.add);
      addTearDown(subscription.cancel);

      await debugger.stopDebugging();
      await Future<void>.delayed(Duration.zero);

      expect(output, contains('[Dart debugging stopped]'));
    });

    // The gutter paints its paused-line arrow from `currentPausedLine`, so the
    // Dart pause path must be verified too - not just the Python and C ones.
    group('paused frame mapping (drives the gutter arrow)', () {
      Map<String, dynamic> pausedFrame({
        required int line,
        String function = 'main',
      }) => <String, dynamic>{
        'function': <String, dynamic>{'name': function},
        'location': <String, dynamic>{
          'line': line,
          'column': 3,
          'script': <String, dynamic>{'uri': 'file:///tmp/main.dart'},
        },
        'vars': <dynamic>[
          <String, dynamic>{
            'name': 'greeting',
            'value': <String, dynamic>{
              'class': <String, dynamic>{'name': 'String'},
              'valueAsString': 'Hello',
            },
          },
        ],
      };

      test('a paused VM frame publishes the line the gutter paints', () {
        debugger.applyStackSnapshot(<String, dynamic>{
          'frames': <dynamic>[pausedFrame(line: 8)],
        });

        expect(debugger.state, DebugState.paused);
        expect(debugger.currentPausedLine, 8);
        expect(debugger.variables.single.name, 'greeting');
        expect(debugger.variables.single.value, '"Hello"');
        expect(debugger.variables.single.type, 'String');
        expect(debugger.callStack.single.name, 'main');
        expect(debugger.callStack.single.line, 8);
      });

      test('resuming without an attached VM leaves the paused line untouched', () async {
        debugger.applyStackSnapshot(<String, dynamic>{
          'frames': <dynamic>[pausedFrame(line: 8)],
        });
        expect(debugger.currentPausedLine, 8);

        // Under `FLUTTER_TEST` no VM is attached, so the resume command is
        // dropped rather than clearing a session that is not there. In the
        // running app this same call resets the state to running and hides the
        // gutter arrow.
        await debugger.continueExecution();

        expect(debugger.state, DebugState.paused);
        expect(debugger.currentPausedLine, 8);
      });

      test('publishes a paused notice to the Console', () async {
        final output = <String>[];
        final subscription = debugger.output.listen(output.add);
        addTearDown(subscription.cancel);

        debugger.applyStackSnapshot(<String, dynamic>{
          'frames': <dynamic>[pausedFrame(line: 8)],
        });
        await Future<void>.delayed(Duration.zero);

        expect(output, contains('[Paused at main.dart:8]'));
      });

      test('notifies listeners so the gutter repaints', () {
        var notifications = 0;
        debugger.addListener(() => notifications++);

        debugger.applyStackSnapshot(<String, dynamic>{
          'frames': <dynamic>[pausedFrame(line: 4)],
        });

        expect(notifications, greaterThanOrEqualTo(1));
        expect(debugger.currentPausedLine, 4);
      });

      test('a frame without a source location does not fake a pause', () {
        debugger.applyStackSnapshot(<String, dynamic>{
          'frames': <dynamic>[
            <String, dynamic>{
              'function': <String, dynamic>{'name': 'main'},
              'vars': <dynamic>[],
            },
          ],
        });

        // No usable user frame: the gutter must never be told about a pause.
        expect(debugger.state, isNot(DebugState.paused));
        expect(debugger.currentPausedLine, isNull);
      });

      test('an empty stack does not fake a pause', () {
        debugger.applyStackSnapshot(<String, dynamic>{'frames': <dynamic>[]});

        expect(debugger.state, isNot(DebugState.paused));
        expect(debugger.currentPausedLine, isNull);
        expect(debugger.callStack, isEmpty);
      });

      test('a stack of VM-internal dart: frames is rejected', () async {
        final output = <String>[];
        final subscription = debugger.output.listen(output.add);
        addTearDown(subscription.cancel);

        // Exactly what the isolate reports when paused on start, before the
        // Dart entrypoint runs: only framework internals, no user frame.
        debugger.applyStackSnapshot(<String, dynamic>{
          'frames': <dynamic>[
            <String, dynamic>{
              'function': <String, dynamic>{'name': '_portMap'},
              'location': <String, dynamic>{
                'line': 227,
                'column': 1,
                'script': <String, dynamic>{
                  'uri': 'dart:isolate-patch/isolate_patch.dart',
                },
              },
            },
            <String, dynamic>{
              'function': <String, dynamic>{'name': '_startMainIsolate'},
              'location': <String, dynamic>{
                'line': 270,
                'column': 1,
                'script': <String, dynamic>{
                  'uri': 'dart:isolate-patch/isolate_patch.dart',
                },
              },
            },
          ],
        });
        await Future<void>.delayed(Duration.zero);

        expect(debugger.state, isNot(DebugState.paused));
        expect(debugger.currentPausedLine, isNull);
        expect(debugger.callStack, isEmpty);
        expect(output, isEmpty);
      });

      test('a user top frame keeps only the user frames', () {
        debugger.applyStackSnapshot(<String, dynamic>{
          'frames': <dynamic>[
            pausedFrame(line: 8),
            <String, dynamic>{
              'function': <String, dynamic>{'name': '_startMainIsolate'},
              'location': <String, dynamic>{
                'line': 270,
                'column': 1,
                'script': <String, dynamic>{
                  'uri': 'dart:isolate-patch/isolate_patch.dart',
                },
              },
            },
          ],
        });

        expect(debugger.state, DebugState.paused);
        expect(debugger.currentPausedLine, 8);
        expect(debugger.callStack.single.name, 'main');
      });

      test('stopDebugging clears the paused line afterwards', () async {
        debugger.applyStackSnapshot(<String, dynamic>{
          'frames': <dynamic>[pausedFrame(line: 6)],
        });
        expect(debugger.currentPausedLine, 6);

        await debugger.stopDebugging();

        expect(debugger.currentPausedLine, isNull);
        expect(debugger.state, DebugState.inactive);
      });
    });

    // The entry breakpoint that makes Debug pause at the user's `main` must be
    // tracked separately from the gutter breakpoints, so editing or clearing
    // them mid-session cannot silently delete it.
    group('entry breakpoint bookkeeping', () {
      test('survives gutter breakpoint edits and clears', () {
        debugger.entryBreakpointId = 'bp-main';

        debugger.setBreakpoint('/tmp/a.dart', 3);
        debugger.setBreakpoint('/tmp/a.dart', 4);
        debugger.removeBreakpoint('/tmp/a.dart', 3);
        debugger.clearBreakpointsForFile('/tmp/a.dart');
        debugger.clearBreakpoints();

        expect(debugger.entryBreakpointId, 'bp-main');
      });

      test('is cleared when the session stops', () async {
        debugger.entryBreakpointId = 'bp-main';

        await debugger.stopDebugging();

        expect(debugger.entryBreakpointId, isNull);
      });
    });

    group('findMainLine (locates `main` in the entry script)', () {
      test('finds a plain void main declaration', () {
        expect(DartDebugger.findMainLine('void main() {\n  print(1);\n}'), 1);
      });

      test('finds an async main returning a Future', () {
        expect(
          DartDebugger.findMainLine(
            "import 'dart:async';\n\nFuture<void> main() async {\n  run();\n}",
          ),
          3,
        );
      });

      test('finds a main without a return type', () {
        expect(DartDebugger.findMainLine('main() {\n  print(1);\n}'), 1);
      });

      test('finds an expression-bodied main', () {
        expect(DartDebugger.findMainLine('void main() => print(1);'), 1);
      });

      test('returns null when there is no main', () {
        expect(
          DartDebugger.findMainLine('int add(int a, int b) => a + b;'),
          isNull,
        );
      });

      test('ignores indented calls that merely mention main', () {
        expect(
          DartDebugger.findMainLine(
            'void helper() {\n  runApp(main);\n  x.main();\n  main();\n}',
          ),
          isNull,
        );
      });
    });

    // Recorded VM Service JSON snippets: the debugger must format variable
    // contents deterministically and drop answers belonging to an older stop.
    group('value expansion from recorded VM Service JSON', () {
      Map<String, dynamic> intRef(int value) => <String, dynamic>{
        'type': '@Instance',
        'kind': 'Int',
        'class': <String, dynamic>{'name': 'int'},
        'valueAsString': '$value',
      };

      Map<String, dynamic> stringRef(String value, {bool truncated = false}) =>
          <String, dynamic>{
            'type': '@Instance',
            'kind': 'String',
            'class': <String, dynamic>{'name': 'String'},
            'valueAsString': value,
            if (truncated) 'valueAsStringIsTruncated': true,
          };

      Map<String, dynamic> bound(String name, Map<String, dynamic> value) =>
          <String, dynamic>{'name': name, 'value': value};

      Map<String, dynamic> stackWithVars(List<Map<String, dynamic>> vars) =>
          <String, dynamic>{
            'frames': <dynamic>[
              <String, dynamic>{
                'function': <String, dynamic>{'name': 'main'},
                'location': <String, dynamic>{
                  'line': 12,
                  'column': 3,
                  'script': <String, dynamic>{'uri': 'file:///tmp/main.dart'},
                },
                'vars': vars,
              },
            ],
          };

      test('formats lists over 16 entries and typed data with count', () async {
        final calls = <Map<String, Object?>>[];
        final local = DartDebugger(
          getObject: (isolateId, objectId, {count}) async {
            calls.add(<String, Object?>{
              'isolateId': isolateId,
              'objectId': objectId,
              'count': count,
            });
            if (objectId == 'objects/list') {
              return <String, dynamic>{
                'type': 'Instance',
                'kind': 'List',
                'class': <String, dynamic>{'name': 'List<int>'},
                'id': objectId,
                'length': 20,
                'elements': <dynamic>[for (var i = 1; i <= 16; i++) intRef(i)],
              };
            }
            return <String, dynamic>{
              'type': 'Instance',
              'kind': 'Uint8List',
              'class': <String, dynamic>{'name': 'Uint8List'},
              'id': objectId,
              'length': 3,
              // The VM sends typed data as base64 bytes, not elements.
              'bytes': 'AQID',
            };
          },
        );
        addTearDown(local.dispose);

        await local.applyStackSnapshotFetched(
          stackWithVars(<Map<String, dynamic>>[
            bound('nums', <String, dynamic>{
              'type': '@Instance',
              'kind': 'List',
              'class': <String, dynamic>{'name': 'List<int>'},
              'id': 'objects/list',
              'length': 20,
            }),
            bound('bytes', <String, dynamic>{
              'type': '@Instance',
              'kind': 'Uint8List',
              'class': <String, dynamic>{'name': 'Uint8List'},
              'id': 'objects/bytes',
              'length': 3,
            }),
          ]),
          isolateId: 'isolates/42',
        );

        expect(local.state, DebugState.paused);
        expect(
          local.variables[0].value,
          '[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, ...]',
        );
        expect(local.variables[1].value, '[1, 2, 3]');
        expect(local.variables[1].type, 'Uint8List');
        expect(calls, hasLength(2));
        expect(
          calls.every((call) => call['isolateId'] == 'isolates/42'),
          isTrue,
        );
        expect(calls.every((call) => call['count'] == 16), isTrue);
      });

      test('formats maps and own objects one level deep', () async {
        final local = DartDebugger(
          getObject: (isolateId, objectId, {count}) async {
            if (objectId == 'objects/map') {
              return <String, dynamic>{
                'type': 'Instance',
                'kind': 'Map',
                'class': <String, dynamic>{'name': '_Map<String, Object>'},
                'id': objectId,
                'length': 2,
                'associations': <dynamic>[
                  <String, dynamic>{'key': stringRef('a'), 'value': intRef(1)},
                  <String, dynamic>{
                    'key': stringRef('list'),
                    'value': <String, dynamic>{
                      'type': '@Instance',
                      'kind': 'List',
                      'class': <String, dynamic>{'name': 'List<int>'},
                      'id': 'objects/inner',
                      'length': 2,
                    },
                  },
                ],
              };
            }
            return <String, dynamic>{
              'type': 'Instance',
              'kind': 'PlainInstance',
              'class': <String, dynamic>{'name': 'Point'},
              'id': objectId,
              'fields': <dynamic>[
                <String, dynamic>{
                  'decl': <String, dynamic>{'name': 'x'},
                  'value': intRef(1),
                },
                <String, dynamic>{
                  'decl': <String, dynamic>{'name': 'y'},
                  'value': intRef(2),
                },
                <String, dynamic>{
                  'decl': <String, dynamic>{'name': 'label'},
                  'value': stringRef('p'),
                },
                <String, dynamic>{
                  'decl': <String, dynamic>{'name': 'other'},
                  'value': <String, dynamic>{
                    'type': '@Instance',
                    'kind': 'PlainInstance',
                    'class': <String, dynamic>{'name': 'Point'},
                    'id': 'objects/other',
                  },
                },
              ],
            };
          },
        );
        addTearDown(local.dispose);

        await local.applyStackSnapshotFetched(
          stackWithVars(<Map<String, dynamic>>[
            bound('m', <String, dynamic>{
              'type': '@Instance',
              'kind': 'Map',
              'class': <String, dynamic>{'name': '_Map<String, Object>'},
              'id': 'objects/map',
              'length': 2,
            }),
            bound('p', <String, dynamic>{
              'type': '@Instance',
              'kind': 'PlainInstance',
              'class': <String, dynamic>{'name': 'Point'},
              'id': 'objects/point',
            }),
          ]),
        );

        expect(local.variables[0].value, '{a: 1, list: List<int>}');
        expect(
          local.variables[1].value,
          'Point {x: 1, y: 2, label: "p", other: Point}',
        );
      });

      test('quotes and truncates strings and marks sentinels', () {
        final long = List<String>.filled(250, 'x').join();
        final expectedLong = '"${List<String>.filled(197, 'x').join()}..."';

        debugger.applyStackSnapshot(
          stackWithVars(<Map<String, dynamic>>[
            bound('greeting', stringRef('Hello')),
            bound('long', stringRef(long)),
            bound('cutByVm', stringRef('abc', truncated: true)),
            bound('notReady', <String, dynamic>{
              'type': 'Sentinel',
              'kind': 'NotInitialized',
            }),
            bound('optimized', <String, dynamic>{
              'type': '@Sentinel',
              'kind': 'OptimizedOut',
            }),
            bound('count', intRef(42)),
            bound('flag', <String, dynamic>{
              'type': '@Instance',
              'kind': 'Bool',
              'class': <String, dynamic>{'name': 'bool'},
              'valueAsString': 'true',
            }),
            bound('nothing', <String, dynamic>{
              'type': '@Instance',
              'kind': 'Null',
              'class': <String, dynamic>{'name': 'Null'},
              'id': 'objects/null',
            }),
          ]),
        );

        expect(debugger.variables[0].value, '"Hello"');
        expect(debugger.variables[1].value, expectedLong);
        expect(debugger.variables[2].value, '"abc..."');
        expect(debugger.variables[3].value, '(not set yet)');
        expect(debugger.variables[4].value, '(not set yet)');
        expect(debugger.variables[5].value, '42');
        expect(debugger.variables[6].value, 'true');
        expect(debugger.variables[7].value, 'null');
      });

      test('drops answers of an older stop after a newer pause', () async {
        final pending = Completer<Map<String, dynamic>?>();
        var fetches = 0;
        final local = DartDebugger(
          getObject: (isolateId, objectId, {count}) {
            fetches++;
            return pending.future;
          },
        );
        addTearDown(local.dispose);

        final first = local.applyStackSnapshotFetched(
          stackWithVars(<Map<String, dynamic>>[
            bound('nums', <String, dynamic>{
              'type': '@Instance',
              'kind': 'List',
              'class': <String, dynamic>{'name': 'List<int>'},
              'id': 'objects/old',
              'length': 2,
            }),
          ]),
          isolateId: 'isolates/1',
        );
        await Future<void>.delayed(Duration.zero);
        expect(fetches, 1);
        // The pause waits for the value fetch instead of publishing alone.
        expect(local.state, isNot(DebugState.paused));

        // A newer stop with no expandable values publishes immediately.
        await local.applyStackSnapshotFetched(
          stackWithVars(<Map<String, dynamic>>[bound('count', intRef(7))]),
          isolateId: 'isolates/1',
        );
        expect(local.state, DebugState.paused);
        expect(local.currentPausedLine, 12);
        expect(local.variables.single.value, '7');

        // The older answer arrives late and must not overwrite the new stop.
        pending.complete(<String, dynamic>{
          'type': 'Instance',
          'kind': 'List',
          'class': <String, dynamic>{'name': 'List<int>'},
          'id': 'objects/old',
          'length': 2,
          'elements': <dynamic>[intRef(1), intRef(2)],
        });
        await first;

        expect(local.variables.single.name, 'count');
        expect(local.variables.single.value, '7');
      });
    });
  });
}
