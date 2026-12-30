You are a worker on the Flutter macOS project "classic_code_editor". Write and run ONE
temporary probe. Already approved: just do it. NEVER commit, push, stash, reset or checkout.
Do not change anything under `lib/`, `test/`, `docs/`. No new package.

Create `tool/probe_panel_shots.dart` (run with `flutter run -d macos -t tool/probe_panel_shots.dart`,
see `tool/probe_baseline.dart` for the style; the macOS sandbox is off). It renders the real
panel widgets under the app's `RetroTheme` with fake data and saves PNG files (via
`RepaintBoundary.toImage`, pixelRatio 1) to
`/Users/reza/Developer/classic_code_editor/build/panel_shots/`.

- Themes: `ThemeType.quest`, `vc6`, `turboPascal`, `chalkboard`. One PNG per theme
  (`<theme.id>.png`), about 1400 x 700, all panels on it side by side: Console (with normal,
  status, error and input lines), Diagnostics (an error and a warning), Source Control (branch,
  staged and changed files with M, A, D, R, untracked; commit box), Terminal, Debugger sidebar
  (breakpoints tab; and call stack), Live Values with a few values.
- Add a second image per theme (`<theme.id>_narrow.png`) with the same panels each 200 px wide.
- Fake data only: do not start git, a shell, a debugger or any process from the probe (copy the
  fakes used in `test/ui/git/` and elsewhere). No `flutter_test` import.
- `ThemeService.switchTheme` saves the user's choice to disk: read the current theme first and
  switch back to it before exiting. Do not change the Console font size setting.
- Print any layout overflow errors. Call `exit(0)` when done so the run ends by itself.

Run it, confirm the 8 PNGs exist, run `flutter analyze` (clean), and report. Keep the probe
file; the reviewer deletes it.
