You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Do ONLY task T2.8. The plan is already approved: do not wait for an OK, just do it.
Code and comments are English. End with a short report.

## Rules
- Read `AGENTS.md`, "Rules for the worker" and section T2.8 of `docs/EMBEDDED_DEBUG_PLAN.md`,
  and only the files below (plus what they directly need).
- NEVER commit, push, stash, reset, checkout or switch branches. NEVER touch `windows/`,
  `CHANGES_FOR_GIT.txt`, `TASKS.md`, `docs/`. No new package. The tree already holds
  uncommitted work of earlier tasks: keep it.
- Square corners, colors from `ThemeService`, theme-dependent widgets not `const`.
  Text styles from `PanelText`.

## Files
`lib/ui/debugger/debugger_sidebar.dart`, delete `lib/ui/debugger/variables_panel.dart`, new
`lib/ui/debugger/registers_panel.dart`, `lib/services/base_debugger.dart`,
`lib/services/asm_debugger.dart`, `lib/ui/debugger/live_values_controller.dart`, and the file
tree list in `AGENTS.md`/`README.md` if they name `variables_panel` (no other doc edits).

## Design
1. Sidebar tabs are `Stack` and `Breakpoints`; `Stack` is the default.
2. `BaseDebugger` gets `bool get showsRegisters => false;`, true in `AsmDebugger`. With it the
   sidebar also has a `Registers` tab, which is then the default. No language checks in the UI.
   The sidebar state can survive a change of debugger (switching tabs between a `.s` and a
   `.c` file): the selected tab must stay valid and fall back to that debugger's default.
   Store the selection as an enum, not an index. Tab labels must fit at the 200 px minimum
   width (the label may be shortened, e.g. `Regs`, with a tooltip).
3. `RegistersPanel`: one row per register: name, hex, decimal. The values come from
   `debugger.variables`; read `asm_debugger.dart` to see the format of the value strings and
   parse them with BigInt (64-bit registers must not be cut; show the unsigned decimal). A
   value that does not parse is shown as it is. Rows are monospace, column-aligned and do not
   overflow at 200 px. Same "no session / no registers" messages style as the other panels.
4. For a debugger with `showsRegisters`, Live Values does NOT open by itself at session start
   (the toolbar button and menu still open it).

## Tests and checks
No new tests unless a behaviour cannot be checked otherwise; fix tests that break. Run
`flutter analyze` (clean), `dart format` on the files you changed, and `flutter test` once.
Report files changed, what you ran, results, anything not done.
