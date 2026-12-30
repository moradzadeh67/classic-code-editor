You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Do the two tasks below (T2.1, then T2.2), one at a time. Talk to me in Persian; code
and comments stay in English.

## Rules
- Read `AGENTS.md` and only the files named below. The background is in
  `docs/EMBEDDED_DEBUG_PLAN.md`, sections T2.1 and T2.2.
- First show your plan for both tasks and WAIT for my OK.
- NEVER commit, push, stash, reset, checkout, switch branches, or use `git rm`.
- Never delete for good (`rm`, `git clean`). Removed files go to the Trash:
  `mkdir -p ~/.Trash/classic_code_editor_cleanup` and `mv` them there. If two items have the
  same name, keep both (use sub folders). If the Trash cannot be written, stop and tell me.
- NEVER touch `windows/`, `CHANGES_FOR_GIT.txt`, `build/` (except `build/check.txt` through
  the script), `assets/demo`, `assets/screenshots`, `samples/`.
- The working tree may already hold uncommitted changes of an earlier task. Leave them as they
  are.
- Do not edit `TASKS.md` or anything in `docs/` other than the move of `docs/previews/`.
- No new package, no new test files. Run `flutter analyze` after each task (it must be clean).
  Run `flutter test` once, after both tasks, then `flutter build macos`.
- If the code differs from what is written here, stop and tell me. Do not invent a workaround.

## T2.1: remove unused files (approved by me)
Before moving, run `git grep` for every name again. Stop if code, config or a script still uses
one. Mentions in `TASKS.md` and in the plan are history and do not count.

Move to the Trash:
- `assets/diagrams/project-structure.png`, `architecture-layers.png`, `data-flow.png`
  (keep the `.svg` files)
- `docs/previews/`, `design_mockups/`, `.theme_backup/`, `android/`, `web/`

Measure their size with `du -sh` before the move and report the total.

Then:
- `tool/run_checks.command`: write to `build/check.txt` (also `mkdir -p build`, and fix the
  comment at the top).
- `analysis_options.yaml`: remove the `web/**` and `android/**` excludes. Keep `windows/**`.
- `.metadata`: remove only the `- platform: android` block (three lines).
- Leave `.gitignore` as it is.

## T2.2: remove dead code and the fake Watch (approved by me)
Do it in this order.

1. Replace the bare bottom tab numbers by a public enum `BottomTab { console, diagnostics,
   terminal, watch, sourceControl }`, declared in `lib/ui/shell/panel_layout.dart`. Use it for
   `_activeBottomTab`, `selectBottomTab`, `isDiagnosticsTabSelected`, the tab buttons, the body
   switch, the calls in `ide_shell.dart` (`selectBottomTab(4)` is Source Control,
   `selectBottomTab(1)` is Diagnostics) and `test/ui/shell/source_control_tab_test.dart`.
   Search for any other place that relies on the numbers.
2. Then remove the Watch: the `watch` enum value, its tab button and body in
   `panel_layout.dart`, `lib/ui/retro/retro_watch_window.dart`,
   `lib/services/debug_service.dart`, `test/services/debug_service_test.dart`, and every
   `DebugService` use and import, in BOTH `lib/ui/shell/retro_toolbar.dart` and
   `_handleRun` in `lib/ui/shell/ide_shell.dart` (with its comment).
3. Delete `lib/ui/retro/retro_panel.dart`, `lib/utils/dart_highlighter.dart` and the class
   `DebugEvent` in `lib/models/debugger_models.dart` (also anything used only by it). The class
   `DartHighlighter` inside `multi_language_highlighter.dart` is a different one: do not touch.
4. Keep the `DartRunnerService` alias.
5. Remove the lines that name the deleted files from the file trees in `AGENTS.md` and
   `README.md`, and any other sentence there that promises the Watch tab. Change nothing else.

The deleted source files go to the Trash in the same way as T2.1.

## Report
Files moved, files changed, space freed, the `flutter analyze`, `flutter test` (passed,
skipped, failed) and `flutter build macos` results, anything you did not do, and how I check by
hand that Source Control and Diagnostics still open from their shortcuts and menus.
