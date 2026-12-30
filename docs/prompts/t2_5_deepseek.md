You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Do ONLY task T2.5. The plan is already approved: do not wait for an OK, just do it.
Code and comments are English. End with a short report.

## Rules
- Read `AGENTS.md`, "Rules for the worker" and section T2.5 of `docs/EMBEDDED_DEBUG_PLAN.md`,
  and only the files below (plus what they directly need).
- NEVER commit, push, stash, reset, checkout or switch branches. NEVER touch `windows/`,
  `CHANGES_FOR_GIT.txt`, `TASKS.md`, `docs/`. No new package.
- Square corners, colors from `ThemeService`, theme-dependent widgets not `const`
  (AGENTS rules 3 and 8). Text styles from `PanelText`.

## Files
`lib/ui/debugger/live_values_controller.dart`, `lib/ui/debugger/live_values_panel.dart`,
new `lib/ui/debugger/live_values_dock.dart`, `lib/ui/shell/panel_layout.dart`,
`lib/ui/shell/ide_shell.dart`, `test/ui/shell/live_values_toggle_test.dart`.
Pattern to copy: `lib/ui/player/player_dock.dart` (do not put anything into `PlayerDock`).

## Design (follow it)
1. **Values live in the controller.** `LiveValuesController.attach(BaseDebugger?)` listens to
   the debugger and keeps the captured variables and return value (the logic now in
   `_LiveValuesPanelState._capture`). Another debugger empties them. `clearValues()` empties
   them; `clearGeneration` can go if unused. `PanelLayout` attaches in `initState` /
   `didUpdateWidget`; `attach` must not notify listeners synchronously (it runs during build).
   `LiveValuesPanel` must still work when built alone with just a debugger (existing
   `test/ui/debugger/live_values_panel_test.dart` must pass unchanged if possible).
2. **Auto open:** the controller opens the pane when the attached debugger goes from inactive
   to running or paused (every session, not only Animate). Remove the
   `if (_animatedSessionActive) _live.show();` in `PanelLayout`: it reopens a closed pane on
   every stop. After the user presses x it stays closed until the next session.
3. **Docked / floating:** measure the bottom body with the `LayoutBuilder` in
   `_withLiveValues`. Docked when width >= 560 (Live Values = 25 %, clamped 220..420),
   floating below 560, and back to docked only above 600. Compute the effective mode in the
   builder from the width and the stored flag and render that; store the flag in the
   controller in a post-frame callback (no state change during `build`, no flicker, no loop).
4. **Bottom area:** `showBottom` and `IDEShell._bottomOpen` count Live Values only while it is
   docked. Cmd+J while floating collapses/opens only the bottom area and keeps the floating
   window. Cmd+J while docked behaves as today.
5. **Floating window** (`LiveValuesDock`, a `Stack` around the shell content in `IDEShell`,
   inside `PlayerDock`): 300 x 240, 2 px square border, drag by the title bar, a resize grip
   at the lower right (min 220 x 140, max 80 % of the window; no invalid `clamp` when the
   window is tiny), x closes. Position and size live in the controller (not saved to disk) and
   are clamped inside the window also after the window shrinks. Default place: lower right of
   the editor area (let `PanelLayout` tell the controller where the editor is, e.g. a callback
   like `PlayerViewController.keepInside`), so it is away from the paused line.
6. It never takes keyboard focus, and clicking or dragging it must not unfocus the editor
   (a desktop `TextField` unfocuses on tap outside: use `TextFieldTapRegion`).
7. Colors stay `liveValuesBackground` / `liveValuesText` in every theme.

## Tests and checks
Extend `live_values_toggle_test.dart` with a few focused tests: docked when wide, floating when
narrow, back again with the values kept, drag clamped, closed stays closed in that session.
Also check (temporary test, then delete it) that nothing overflows at a small window such as
700 x 500. Run `flutter analyze` (must be clean), `dart format` on the files you changed, and
`flutter test` once (all tests). Fix only failures your change caused. Report files changed,
what you ran, results, anything not done.
