You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Fix TWO review findings of T2.4 (seen in screenshots). Already approved: just do it.
NEVER commit, push, stash, reset or checkout. NEVER touch `windows/`, `CHANGES_FOR_GIT.txt`,
`TASKS.md`, `docs/`. Keep all other uncommitted changes.

1. `lib/ui/console/console_panel.dart` header: the horizontal `SingleChildScrollView` cuts
   "Copy All" off when the panel is under about 300 px (it also clips the button shadows).
   Remove the scroll view. Keep the title on the left and the three buttons on the right, and
   let the buttons wrap to a second line when there is no room (like the header of
   `source_control_panel.dart`). Nothing clipped, no overflow at 200 px, and the wide layout
   looks as before (one line, same gaps).
2. `lib/ui/analyzer/diagnostics_panel.dart` header: "Diagnostics" is ellipsized while the
   counts take half the row. The title must be shown in full first; the counts get the rest
   and are ellipsized.

Then run `flutter analyze` (clean), `flutter test` (all), and
`flutter run -d macos -t tool/probe_panel_shots.dart` to refresh the screenshots; look at
`build/panel_shots/quest_narrow.png` and `chalkboard.png` to confirm. Report.
