You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Do only task T1.4 below. Talk to me in Persian; code and comments stay in English.

## Rules
- Read `AGENTS.md` (rules 3, 5, 8) and only the files named below.
- NEVER commit, push, stash, reset or switch branches. A commit happens only when I say so.
- No new package, no new test files, do not run `flutter test` or `flutter run`.
  Run `flutter analyze` at the end; it must be clean.
- Do NOT touch `lib/ui/editor/`, `lib/utils/wrap_indent.dart`, `docs/`, `TASKS.md`.
- The working tree already has uncommitted changes from earlier tasks. Keep them.
- If the code differs from what is written here, stop and tell me.

## T1.4: the splitter beside the debugger does nothing
Files: `lib/ui/shell/panel_layout.dart` and `lib/ui/debugger/debugger_sidebar.dart`.

Today `DebuggerSidebar` has a fixed `width: 240` and its `VerticalSplitter` in
`PanelLayoutState` has `onDragUpdate: (delta) {}`.

Wanted:
- `PanelLayoutState` owns `double _debuggerWidth = 240;` next to `_explorerWidth`.
- A method like `_onExplorerResize`: add the drag delta (the sidebar is left of its splitter,
  so dragging right makes it wider) and clamp to 200..480.
- `DebuggerSidebar` takes the width as a `width` parameter (default 240) and uses it instead of
  the fixed number. Do not make the sidebar `const`.
- The width is kept while the app runs; it is not saved to disk.
- With the File Explorer open and a small window, a wide debugger must not cause a layout
  overflow. Look at how the row handles the remaining width; if an overflow is possible, limit
  the sidebar by the available width and tell me how.

## Report
Files changed, the `flutter analyze` result, anything you did not do, and how to check by hand.
