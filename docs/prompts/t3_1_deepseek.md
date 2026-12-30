You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Do ONLY task T3.1. The plan is already approved: do not wait for an OK, just do it.
Code and comments are English. End with a short report.

## Rules
- Read `AGENTS.md` (rule 11), "Rules for the worker" and section T3.1 of
  `docs/EMBEDDED_DEBUG_PLAN.md`, and only the files below (plus what they directly need).
- NEVER commit, push, stash, reset, checkout or switch branches. NEVER touch `windows/`,
  `CHANGES_FOR_GIT.txt`, `TASKS.md`, `docs/`. No new package.
- Other workers edit this tree right now: do NOT touch `lib/services/dart_debugger.dart`
  (the Dart part of T3.1 is done later) or `lib/utils/`.

## Files
`lib/models/debugger_models.dart`, `lib/services/debugger_snapshot.dart`, the helper script
sources in `lib/services/c_debugger.dart` and `lib/services/python_debugger.dart`, and one
test file under `test/services/`.

## Design
1. `Variable` gets optional `raw` (integer as a decimal string), `size` (bytes) and `signed`.
   Old payloads without them still parse; a wrong type in one field drops that field, not the
   whole snapshot.
2. C/C++: integer, char, bool, enum and pointer values give `raw` (a pointer: its address,
   unsigned), `size` and `signed`. 64-bit unsigned values must not be cut or turn negative.
   An optimized-out or unreadable value gives none. A wild pointer must not break the
   snapshot.
3. Python: `int` (and bool) gives `raw`; no `size`.
4. The `value` text stays exactly as today.

## Tests and checks
Test `DebugSnapshot.tryParse` with and without the fields. Run `flutter analyze` on the files
you changed, `dart format` on them, and only the tests you touched. Report files changed, what
you ran, results, anything not done.
