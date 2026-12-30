You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Do ONLY task T3.5. The plan is already approved: do not wait for an OK, just do it.
Code and comments are English. End with a short report.

## Rules
- Read `AGENTS.md` (rules 2, 3, 8 matter), "Rules for the worker" and section T3.5 of
  `docs/EMBEDDED_DEBUG_PLAN.md`, and only the files you need.
- NEVER commit, push, stash, reset, checkout or switch branches. NEVER touch `windows/`,
  `CHANGES_FOR_GIT.txt`, `TASKS.md`, `docs/`. No new package. The tree holds uncommitted work
  of earlier tasks: keep it.
- Square corners, colors from `ThemeService`, theme-dependent widgets not `const`, text styles
  from `PanelText` (nothing under 12), readable in all nine themes.

## Task
A base converter window, opened from `Tools > Base Converter...` and from a real `RetroButton`
on the toolbar. It works without a debug session and for every language.
- `lib/utils/number_format.dart` ALREADY has formatting in DEC/HEX/OCT/BIN, `parseInteger` and
  `NumberResult` (tested). Use it; do not rewrite it.
- One input field (`165`, `-91`, `0xA5`, `0b1010_0101`, `0o245`). DEC, HEX, OCT and BIN are
  shown at once, updating while typing, each selectable for copy.
- Size 8/16/32/64 and signed/unsigned are push buttons, the chosen one drawn sunken. Changing
  them re-evaluates the same text. Default 32, signed.
- A value that does not fit or does not parse shows the error message and no result, never a
  cut value. An empty field shows neither.
- A retro dialog in the style of the existing ones (title bar with close, Esc closes, the field
  focused on open). Typing in it must not reach the editor. A 64-bit binary value must be
  readable in full (wrap, do not clip). No overflow at the smallest app window.
- The toolbar must not overflow at the smallest window size with the new button; check how the
  toolbar handles narrow widths before adding it.
- New UI file under `lib/ui/` in a fitting folder; add it to the file tree in `AGENTS.md`
  (that one line only).

## Test and checks
No new tests unless a behaviour cannot be checked otherwise; fix tests that break. Run
`flutter analyze` (clean), `dart format` on the files you changed, and the tests under
`test/ui/shell`. Report files, commands, results, anything not done.
