You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Fix ONE review finding of task T2.4. Already approved: just do it. Code is English.

NEVER commit, push, stash, reset, checkout or switch branches. NEVER touch `windows/`,
`CHANGES_FOR_GIT.txt`, `TASKS.md`, `docs/`. Keep all other uncommitted changes as they are.

Finding: in `lib/ui/git/source_control_panel.dart`, `_statusColor` still returns fixed colors
(0xFF00AA88, 0xFF00AA00, 0xFFD0A000, 0xFFA000A0) for the status letters. They are far below
4.5:1 on light panels, and widgets must not hard-code theme colors.

Fix: move these status colors to `ThemeService` (like `errorCountColor`: one set for light
themes, one for `dark` themes is enough if it passes), keep the hues recognisable (added
green, untracked teal, modified amber/brown, renamed purple; deleted/conflict stay
`PanelText.errorColor`). Every color must reach 4.5:1 on `panel` of every `ThemeType`.
Add these colors to the loop of `test/ui/retro/panel_text_contrast_test.dart`.

Then run `flutter analyze` and
`flutter test test/ui/retro/panel_text_contrast_test.dart` plus the source control tests.
Report the colors and results.
