import 'package:classic_code_editor/utils/struct_layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseStructNames reads the recorded info types block', () {
    const infoTypes =
        'info types:\n'
        'File main.c:\n'
        '2:\tstruct In;\n'
        '5:\tstruct Named;\n'
        '5:\ttypedef struct Named NamedT;\n'
        '3:\tstruct S;\n'
        '4:\ttypedef struct {...} T;\n'
        '\tchar';
    expect(parseStructNames(infoTypes, 'main.c'), [
      'struct In',
      'struct Named',
      'struct S',
      'T',
    ]);
  });

  test('parsePtypeLayout reads the recorded struct S output', () {
    const output = '''
/* offset      |    size */  type = struct S {
/*      0      |       1 */    char c;
/* XXX  3-byte hole      */
/*      4      |       8 */    struct In {
/*      4      |       1 */        char a;
/* XXX  3-byte hole      */
/*      8      |       4 */        int b;

                                   /* total size (bytes):    8 */
                               } in;
/*     12: 0   |       1 */    uint8_t f : 3;
/* XXX  5-bit hole       */
/* XXX  3-byte hole      */
/*     16      |       8 */    double d;
/*     24      |       3 */    char arr[3];
/* XXX  1-byte hole      */
/*     28      |      16 */    struct In many[2];
/*     44      |       4 */    struct In *p;
/*     48      |       4 */    void (*cb)(int);
/*     52      |       4 */    union {
/*                     4 */        int u;
/*                     1 */        char v;

                                   /* total size (bytes):    4 */
                               } un;

                               /* total size (bytes):   56 */
                             }
''';
    final layout = parsePtypeLayout('S', output)!;
    expect(layout.name, 'S');
    expect(layout.size, 56);
    expect(layout.hasBase, isFalse);
    expect(layout.hasBitFields, isTrue);
    expect(layout.holeBytes, 10);
    expect(sortedStructSize(layout, 8), isNull);
    expect(
      layout.entries
          .map(
            (entry) =>
                '${entry.depth}:${entry.text}@${entry.offset}+${entry.size}',
          )
          .toList(),
      [
        '0:char c@0+1',
        '0:3-byte hole@1+3',
        '0:struct In in@4+8',
        '1:char a@4+1',
        '1:3-byte hole@5+3',
        '1:int b@8+4',
        '0:uint8_t f : 3@12+1',
        '0:5-bit hole@13+0',
        '0:3-byte hole@13+3',
        '0:double d@16+8',
        '0:char arr[3]@24+3',
        '0:1-byte hole@27+1',
        '0:struct In many[2]@28+16',
        '0:struct In *p@44+4',
        '0:void (*cb)(int)@48+4',
        '0:union un@52+4',
        '1:int u@52+4',
        '1:char v@52+1',
      ],
    );
  });

  test('parsePtypeLayout reads recorded anonymous T and sorted size', () {
    const output = r'''
/* offset      |    size */  type = struct {
/*      0      |       1 */    char x;
/* XXX  3-byte hole      */
/*      4      |       4 */    int y;

                               /* total size (bytes):    8 */
                             }''';
    final layout = parsePtypeLayout('T', output)!;
    expect(layout.name, 'T');
    expect(layout.size, 8);
    expect(layout.hasBase, isFalse);
    expect(layout.hasBitFields, isFalse);
    expect(layout.holeBytes, 3);
    expect(
      layout.entries
          .map(
            (entry) =>
                '${entry.kind.name}:${entry.text}@${entry.offset}+${entry.size}',
          )
          .toList(),
      ['member:char x@0+1', 'hole:3-byte hole@1+3', 'member:int y@4+4'],
    );
    expect(sortedStructSize(layout, 4), 8);
    expect(sortedStructSize(layout, 0), isNull);
  });
}
