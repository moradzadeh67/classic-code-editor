You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Do ONLY task T2.6. The plan is already approved: do not wait for an OK, just do it.
Code and comments are English. End with a short report.

## Rules
- Read `AGENTS.md`, "Rules for the worker" and section T2.6 of `docs/EMBEDDED_DEBUG_PLAN.md`,
  and only the files below (plus what they directly need).
- NEVER commit, push, stash, reset, checkout or switch branches. NEVER touch `windows/`,
  `CHANGES_FOR_GIT.txt`, `TASKS.md`, `docs/`. No new package. The tree already holds
  uncommitted work of an earlier task: keep it.
- Square corners, colors from `ThemeService`, theme-dependent widgets not `const`.
  Text styles from `PanelText`.

## Files
`lib/ui/debugger/live_values_controller.dart`, `lib/ui/debugger/live_values_panel.dart`,
`test/ui/debugger/live_values_panel_test.dart` (and other tests only if their text finders
break).

## Design
1. A row reads `count  2  int` (name, value, type; two spaces, no `=`). The type is dimmer
   than the value but keeps a contrast of at least 4.5:1 on `liveValuesBackground` (put the
   color in `ThemeService` next to `liveValuesText`). An empty type shows nothing.
2. Changed values: the controller marks a variable whose value differs from the value of the
   same name at the previous stop. A new stop is a transition INTO `paused` (not another
   notification while already paused, e.g. a breakpoint edit: that must neither add nor clear
   marks). A variable that enters scope is not marked. The first stop of a session marks
   nothing. The mark lasts until the next stop; after the session ends the last screen stays.
   Marked value: brighter (a color in `ThemeService`) and bold. Unmarked: normal weight.
3. The returned value stays on top, as today.
4. Each row stays on ONE line (ellipsis), with the full `name  value  type` in a tooltip. The
   pane can be 220 px wide: a long type must not push the value out of sight, and nothing may
   overflow.

## Tests and checks
Add one test for the changed mark to `live_values_panel_test.dart` and update its text
finders. Run `flutter analyze` (clean), `dart format` on the files you changed, and only the
Live Values tests (`test/ui/debugger/live_values_panel_test.dart`,
`test/ui/shell/live_values_toggle_test.dart`). Report files changed, what you ran, results,
anything not done.
