You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Do ONLY task T3.2. The plan is already approved: do not wait for an OK, just do it.
Code and comments are English. End with a short report.

## Rules
- Read `AGENTS.md` (rules 2, 3, 8 matter), "Rules for the worker" and section T3.2 of
  `docs/EMBEDDED_DEBUG_PLAN.md`, and only the files you need.
- NEVER commit, push, stash, reset, checkout or switch branches. NEVER touch `windows/`,
  `CHANGES_FOR_GIT.txt`, `TASKS.md`, `docs/`. No new package. The tree holds uncommitted work
  of earlier tasks (T1.8, T3.1, number_format): keep it.
- Square corners, colors from `ThemeService`, theme-dependent widgets not `const`, text styles
  from `PanelText` (nothing under 12), contrast at least 4.5:1 in all nine themes.

## Task
1. `lib/utils/number_format.dart` and `test/utils/number_format_test.dart` ALREADY EXIST and
   are reviewed (formatting in four bases, parsing, set/changed bits). Read and USE that API;
   do not rewrite it. It rejects values that do not fit a size, so handle numbers beyond 64
   bits in your UI code (or add one small helper).
2. A `DEC | HEX | BIN` switch in the Live Values title bar (the chosen one sunken); default DEC;
   the choice is saved in `EditorSettingsService`. The panel must not overflow at 220 px width,
   docked and floating (the title may ellipsize), and dragging the floating title must still work.
3. A click on an integer row toggles a bit view below the row: bit numbers above, set bits
   highlighted, bits that changed since the previous stop marked (not by color alone), 8 bits
   per row when narrow, more whole bytes per row when wide. Which rows are open lives in
   `LiveValuesController` so it survives docked <-> floating; previous raw values live there too.

## Decisions (approved by the user)
- A variable is an "integer" here when `Variable.raw != null` (C/C++ integers and pointers,
  Python and Dart ints). Others look exactly as today in every mode, and are not clickable.
  Values inside structs/arrays are not converted.
- DEC shows today's value text, EXCEPT a 1-byte integer whose type is not plain `char`
  (`uint8_t`, `int8_t`, `signed char`, `unsigned char`, ...), which shows the number instead of
  lldb's `'\xa5'`. Plain `char` keeps its character text.
- Pointers (type ends with `*`): `NULL` stays `NULL` in all modes; DEC and HEX keep today's text
  (it already has the hex address and, for `char *`, the string); BIN shows the binary address.
  The bit view works for them.
- Without `size` (Python, Dart) use the smallest of 8, 16, 32, 64 bits that holds the number
  (signed range for negatives, unsigned range otherwise). A number that does not fit 64 bits is
  shown in HEX/BIN as sign and magnitude (`-0x...`), never cut, and has no bit view.
- The return-value row stays as it is. The row tooltip shows the text of the current mode. The
  existing "changed" highlight keeps working.

## Test and checks
The pure functions are already tested. No
new tests unless a behaviour cannot be checked otherwise; fix tests that break. Run
`flutter analyze` (clean), `dart format` on changed files, and the tests under `test/ui/debugger`,
`test/ui/shell/live_values_toggle_test.dart`, your new test and the editor settings tests.
Report files, commands, results, anything not done.
