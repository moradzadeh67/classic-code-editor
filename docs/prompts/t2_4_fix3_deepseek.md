Worker on "classic_code_editor". Already approved, just do it. NEVER commit, push, stash,
reset or checkout; keep all uncommitted changes; do not touch `docs/`, `windows/`, `TASKS.md`.

Review finding in `lib/ui/console/console_panel.dart`: the header `Wrap` sits in a `Column`
with `CrossAxisAlignment.start`, so it shrink-wraps and `WrapAlignment.spaceBetween` does
nothing: in a wide panel the buttons stick to the title instead of the right edge. Give the
`Wrap` the full width (e.g. `SizedBox(width: double.infinity)`), nothing else.

Then extend the temporary `tool/probe_panel_shots.dart` to also save
`<theme.id>_console_wide.png` (Console panel alone, 700 px wide) for the four themes, run it,
look at one image to confirm the buttons are at the right edge on one line, and run
`flutter analyze`. Report.
