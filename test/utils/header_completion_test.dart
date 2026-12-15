import 'package:classic_code_editor/models/lsp_models.dart';
import 'package:classic_code_editor/utils/completion_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('header items are shown and inserted without the closer', () {
    const item = CompletionItem(
      label: ' stdio.h>',
      kind: 'file',
      kindInt: 17,
      filterText: 'stdio.h>',
      textEditNewText: 'stdio.h>',
    );
    final shown = CompletionFilter.headerWithoutCloser(item);
    expect(shown.label, ' stdio.h');
    expect(shown.effectiveInsert, 'stdio.h');
    expect(shown.effectiveFilter, 'stdio.h');
    expect(CompletionFilter.isHeaderCompletion(shown), isTrue);

    const quoted = CompletionItem(
      label: 'util.h"',
      kind: 'file',
      kindInt: 17,
      insertText: 'util.h"',
    );
    expect(
      CompletionFilter.headerWithoutCloser(quoted).effectiveInsert,
      'util.h',
    );
  });

  test('non-header items are untouched', () {
    const item = CompletionItem(label: 'printf', kind: 'function', kindInt: 3);
    expect(identical(CompletionFilter.headerWithoutCloser(item), item), isTrue);
  });

  test('header name start and the matching closer', () {
    const text = '#include <sys/ty';
    final start = CompletionFilter.headerNameStart(text, text.length);
    expect(text.substring(start), 'sys/ty');
    expect(CompletionFilter.headerCloserFor(text, start), '>');
    const quoted = '#include "my_ut';
    expect(
      CompletionFilter.headerCloserFor(
        quoted,
        CompletionFilter.headerNameStart(quoted, quoted.length),
      ),
      '"',
    );
  });
}
