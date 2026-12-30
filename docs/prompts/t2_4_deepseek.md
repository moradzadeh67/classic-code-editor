You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Do ONLY task T2.4. The plan is already approved: do not wait for an OK, just do it.
Code and comments are English. End with a short report.

## Rules
- Read `AGENTS.md`, sections T2.3 and T2.4 of `docs/EMBEDDED_DEBUG_PLAN.md`,
  `lib/ui/retro/panel_text.dart` (T2.3, already done and reviewed) and the files below.
- NEVER commit, push, stash, reset, checkout or switch branches. NEVER touch `windows/`,
  `CHANGES_FOR_GIT.txt`, `TASKS.md`, `docs/`. No new package, no new permanent test file.
  The working tree holds the uncommitted T2.3 changes: keep them.
- Change only looks (styles, colors, decorations, row heights). No behaviour change.

## Files
Everything in `lib/ui/debugger/`, `lib/ui/analyzer/diagnostics_panel.dart`,
`lib/ui/console/console_panel.dart` (labels only, plus the red),
`lib/ui/terminal/terminal_panel.dart`, `lib/ui/git/source_control_panel.dart`, and only the
language dropdown in `lib/ui/shell/panel_layout.dart`.
Leave the editor, menus, toolbar, player and Tux strip alone.

## What to apply
- Every text style in those panels comes from `PanelText` (use `copyWith` only for weight or a
  color on a colored surface). Nothing under 12. Rows at least `PanelText.minRowHeight`, panel
  title bars `PanelText.titleBarHeight` high with `PanelText.titleBarFill` and `PanelText.title`.
- No `alpha` / `withValues` on text or lines that separate rows, no `Colors.grey`, no
  `Colors.red`: errors use `PanelText.errorColor`. In the console keep `_copyErrors` working
  (it compares line colors, so compare with the same color). Keep the console output font and
  its sizes as they are.
- Data areas (lists, value tables) are opaque `RetroBorder.sunken`, never
  `RetroBorder.panel` behind the rows.
- Terminal: `ThemeService.terminalOutput/Prompt/Error` on its black surface, `PanelText.code`
  for font and size (keep those colors).
- Live Values keeps `liveValuesBackground` / `liveValuesText`, without alpha; its name/value
  text uses Menlo at `PanelText.codeSize`; its title uses `PanelText.title` with its current
  color.
- Widgets that show `PanelText.code` must rebuild when the Console font size changes (listen to
  `EditorSettingsService.instance`, together with `ThemeService.instance`; nothing `const`
  there, AGENTS rules 3 and 8).
- Check every panel at 200 px width for overflow (use a temporary widget test with long names
  and paths, then delete it).

Finally run `flutter analyze` (must be clean) and `flutter test` once (all tests). Fix only
failures your change caused. Report files changed, what you ran, results, anything not done.
