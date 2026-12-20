import '../models/lsp_models.dart';

/// A built-in snippet shown in the completion popup (Dart/Flutter, plus a
/// `main` template for C, C++, Python and ARM64; see [snippetsForLanguage]).
///
/// [body] uses LSP snippet syntax (`$0`, `$1`, `${1:default}`) and is expanded
/// by `SnippetExpander` when the user accepts the item. Bodies are written at
/// column 0; the expander adds the current line's indentation to every line
/// after the first.
class DartSnippet {
  final String prefix;
  final String label;
  final String description;
  final String body;

  const DartSnippet({
    required this.prefix,
    required this.label,
    required this.description,
    required this.body,
  });
}

/// Built-in snippets for Dart/Flutter files.
const List<DartSnippet> dartSnippets = [
  DartSnippet(
    prefix: 'stless',
    label: 'stless',
    description: 'StatelessWidget class',
    body: r'''class ${1:MyWidget} extends StatelessWidget {
  const ${1:MyWidget}({super.key});

  @override
  Widget build(BuildContext context) {
    return ${2:Container()};
  }
}''',
  ),
  DartSnippet(
    prefix: 'stful',
    label: 'stful',
    description: 'StatefulWidget + State class',
    body: r'''class ${1:MyWidget} extends StatefulWidget {
  const ${1:MyWidget}({super.key});

  @override
  State<${1:MyWidget}> createState() => _${1:MyWidget}State();
}

class _${1:MyWidget}State extends State<${1:MyWidget}> {
  @override
  Widget build(BuildContext context) {
    return ${2:Container()};
  }
}''',
  ),
  DartSnippet(
    prefix: 'main',
    label: 'main',
    description: 'void main(List<String> args) entry point',
    body: r'''void main(List<String> args) {
  $0
}''',
  ),
  DartSnippet(
    prefix: 'fori',
    label: 'fori',
    description: 'Indexed for loop',
    body: r'''for (var i = 0; i < ${1:length}; i++) {
  $0
}''',
  ),
  DartSnippet(
    prefix: 'forin',
    label: 'forin',
    description: 'for-in loop',
    body: r'''for (final ${1:item} in ${2:items}) {
  $0
}''',
  ),
  DartSnippet(
    prefix: 'try',
    label: 'try',
    description: 'try / catch block',
    body: r'''try {
  $1
} catch (e) {
  $0
}''',
  ),
  DartSnippet(
    prefix: 'init',
    label: 'init',
    description: 'initState override',
    body: r'''@override
void initState() {
  super.initState();
  $0
}''',
  ),
  DartSnippet(
    prefix: 'dispose',
    label: 'dispose',
    description: 'dispose override',
    body: r'''@override
void dispose() {
  $0
  super.dispose();
}''',
  ),
];

/// Built-in C snippets: a `main` that is ready to run.
const List<DartSnippet> cSnippets = [
  DartSnippet(
    prefix: 'main',
    label: 'main',
    description: 'int main(int argc, char *argv[]) entry point',
    body: r'''#include <stdio.h>

int main(int argc, char *argv[]) {
  $0
  return 0;
}''',
  ),
];

/// Built-in C++ snippets: a `main` that is ready to run.
const List<DartSnippet> cppSnippets = [
  DartSnippet(
    prefix: 'main',
    label: 'main',
    description: 'int main(int argc, char *argv[]) entry point',
    body: r'''#include <iostream>

int main(int argc, char *argv[]) {
  $0
  return 0;
}''',
  ),
];

/// Built-in Python snippets: `def main()` plus the `__main__` guard.
const List<DartSnippet> pythonSnippets = [
  DartSnippet(
    prefix: 'main',
    label: 'main',
    description: 'def main() + if __name__ == "__main__" guard',
    body: r'''def main():
    $0


if __name__ == "__main__":
    main()''',
  ),
];

/// Built-in ARM64 (Apple Silicon, clang) snippets: an exported `_main` with a
/// frame record, so `bl` calls inside it return correctly.
const List<DartSnippet> arm64Snippets = [
  DartSnippet(
    prefix: 'main',
    label: 'main',
    description: '.globl _main entry point (returns 0)',
    body: r'''    .text
    .globl _main
    .p2align 2
_main:
    stp     x29, x30, [sp, #-16]!
    mov     x29, sp
    $0
    mov     w0, #0
    ldp     x29, x30, [sp], #16
    ret''',
  ),
];

/// The built-in snippets for a `LanguageConfig.highlightLanguage` id, or an
/// empty list for a language without any.
List<DartSnippet> snippetsForLanguage(String language) =>
    switch (language.toLowerCase()) {
      'dart' => dartSnippets,
      'c' => cSnippets,
      'cpp' => cppSnippets,
      'python' => pythonSnippets,
      'armasm' => arm64Snippets,
      _ => const [],
    };

/// Completion items for the built-in snippets of [language] matching [prefix].
///
/// Never offered after member access ([previousChar] == `.`).
List<CompletionItem> snippetCompletions({
  required String prefix,
  required String language,
  String? previousChar,
}) {
  if (previousChar == '.') return const [];

  final query = prefix.toLowerCase();
  return [
    for (final snippet in snippetsForLanguage(language))
      if (snippet.prefix.toLowerCase().startsWith(query))
        CompletionItem(
          label: snippet.label,
          kind: 'snippet',
          kindInt: 15,
          detail: snippet.description,
          insertText: snippet.body,
          insertTextFormat: 2,
          filterText: snippet.prefix,
        ),
  ];
}

/// Returns [items] with any [snippets] that are not already present appended.
///
/// A snippet is skipped when an item with the same match text already exists,
/// so a server that also offers snippets never produces duplicate rows.
List<CompletionItem> mergeSnippets(
  List<CompletionItem> items,
  List<CompletionItem> snippets,
) {
  if (snippets.isEmpty) return items;
  final existing = {
    for (final item in items) item.effectiveFilter.toLowerCase(),
  };
  return [
    ...items,
    for (final snippet in snippets)
      if (!existing.contains(snippet.effectiveFilter.toLowerCase())) snippet,
  ];
}
