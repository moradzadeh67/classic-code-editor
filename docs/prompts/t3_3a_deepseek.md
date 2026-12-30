You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Do ONLY stage 1 (the foundation) of task T3.3. The plan is already approved: do not
wait for an OK, just do it. Code and comments are English. End with a short report.

## Rules
- Read `AGENTS.md`, "Rules for the worker" and section T3.3 of
  `docs/EMBEDDED_DEBUG_PLAN.md`, and only the files below (plus what they directly need).
- NEVER commit, push, stash, reset, checkout or switch branches. NEVER touch `windows/`,
  `CHANGES_FOR_GIT.txt`, `TASKS.md`, `docs/`. No new package.
- Do NOT touch the C, Python or Dart debugger files, or any UI file (later stages).

## Files
`lib/models/debugger_models.dart`, `lib/services/base_debugger.dart`,
`lib/services/asm_debugger.dart`, `lib/services/debugger_snapshot.dart`,
new `lib/utils/watch_expression.dart`, new `lib/services/watch_service.dart`,
tests under `test/`.

## Design
1. `WatchResult` (model): `expression`, `value` (default ''), `type` (default ''), `raw`,
   `size`, `signed` (same meaning as in `Variable`), `error` (nullable).
2. `lib/utils/watch_expression.dart` (pure): `enum WatchLanguage { c, python, dart }` and
   `String? watchRefusal(String expression, WatchLanguage language)`: null if it may be
   evaluated, else a short English reason. It must refuse anything that can assign:
   - `=`, every compound assignment (`+= -= *= /= %= &= |= ^= <<= >>=`; Python also
     `**= //= @= :=`; Dart also `~/= ??= >>>=`), and `++` / `--` (C and Dart; in Python
     `--x` and `++x` are harmless unary operators).
   - `== != <= >=` stay legal (and C++ `<=>`, Dart/Python comparisons). TRAP: `<<=`, `>>=`
     and `>>>=` END in `<=` / `>=` and must still be refused.
   - Text inside quotes does not count (handle backslash escapes; a Python/Dart raw string
     `r'...'` has none). An unterminated quote is refused.
   - TRAP (Dart): `'${count = 5}'` really executes. Code inside `${ ... }` of a non-raw Dart
     string is checked like normal code (nested braces and nested strings included). The
     same for the `{ ... }` of a Python f-string (`{{` is a literal brace).
   - TRAP: a comment can hide a quote and so an assignment. Refuse `/*` and `//` outside
     quotes for C and Dart (`//` is floor division in Python), and `#` outside quotes for
     Python. Refuse C++ raw strings (`R"`). A C++ digit separator (`1'000`) is not a quote.
3. `BaseDebugger` (all concrete, so the test stubs that extend it still compile):
   - `bool get supportsWatch => false;` and `WatchLanguage get watchLanguage => WatchLanguage.c;`
   - `List<String> get watchExpressions`, `List<WatchResult> get watchResults`.
   - `void setWatchExpressions(List<String>)`: stores a copy, rebuilds `watchResults`
     (one per expression, same order; a refused one carries its `error`, the others are
     empty until the engine answers), calls `@protected void onWatchExpressionsChanged()`
     (empty by default), notifies.
   - `@protected String encodeWatches()`: lower-case hex of the UTF-8 bytes of a JSON array
     of the NOT refused expressions (refused ones are never sent).
   - `@protected void publishWatchResults(List<WatchResult> fromEngine)`: rebuilds
     `watchResults` in the order of `watchExpressions`, matching by expression text; refused
     ones keep their refusal. Does not notify.
   - `@protected void clearWatchResults()`: back to empty values (refusals stay).
4. `asm_debugger.dart`: `supportsWatch` stays false (change nothing unless needed).
5. `DebugSnapshot`: optional `watches` list
   `[{"expr","value","type","raw","size","signed","error"}]`, parsed like `vars` (a wrong
   type drops only that field; an entry without a string `expr` is skipped). `null` when the
   payload has no `watches` key, so it differs from an empty list. Also expose a static
   `List<WatchResult>? parseWatches(Object? decoded)` for a payload that carries only watches.
6. `watch_service.dart`: `WatchService extends ChangeNotifier`: the expressions, kept in
   memory only. `expressions`, `add` (trimmed, ignores empty), `replaceAt` (empty removes),
   `removeAt`, `attach(BaseDebugger?)`: gives the attached debugger the current list now and
   after every change; attach(null) detaches.

## Tests and checks
Few tests: the assignment check (table of cases incl. the traps), the hex round trip,
watch result parsing. Run `flutter analyze`, `dart format` on the files you changed, and only
the tests you touched. Report files changed, what you ran, results, anything not done.
