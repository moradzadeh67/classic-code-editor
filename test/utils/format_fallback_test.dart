import 'package:classic_code_editor/utils/asm_format.dart';
import 'package:classic_code_editor/utils/brace_indent.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('C with unclosed parentheses is indented by braces', () {
    const source =
        '#include <stdio.h>\n'
        'int main() {\n'
        'int x = f((1, 2;\n'
        '      for (;;) {\n'
        'puts("}");  // }\n'
        '}\n'
        '        return 0;\n'
        '}\n';
    expect(bracketsBalanced(source, dart: false), isFalse);
    expect(
      indentByBraces(source, dart: false),
      '#include <stdio.h>\n'
      'int main() {\n'
      '  int x = f((1, 2;\n'
      '  for (;;) {\n'
      '    puts("}");  // }\n'
      '  }\n'
      '  return 0;\n'
      '}\n',
    );
  });

  test('brackets in literals, comments and macros do not count', () {
    const c =
        '#define OPEN {\n'
        "int n = 1'000; char c = '(';\n"
        'auto s = R"x(\n'
        '  ((( )x";\n'
        '/* {\n'
        '   [ */\n';
    expect(bracketsBalanced(c, dart: false), isTrue);
    expect(indentByBraces(c, dart: false), c);
    const dart =
        "var a = '\${m['{']} (';\n"
        "var b = r'\\';\n"
        "var c = '''\n"
        '   {\n'
        "''';\n";
    expect(bracketsBalanced(dart, dart: true), isTrue);
    expect(indentByBraces(dart, dart: true), dart);
  });

  test('ARM64 labels go to column 0 and instructions to column 4', () {
    expect(
      formatAsm(
        '  .global _main\n'
        '// header\n'
        '  _main:\n'
        'mov x0, #0\n'
        '        ; note\n'
        '/* a\n'
        '  b */\n'
        '  msg: .asciz "/*"\n'
        'ret\n',
      ),
      '    .global _main\n'
      '// header\n'
      '_main:\n'
      '    mov x0, #0\n'
      '    ; note\n'
      '/* a\n'
      '  b */\n'
      'msg: .asciz "/*"\n'
      '    ret\n',
    );
  });
}
