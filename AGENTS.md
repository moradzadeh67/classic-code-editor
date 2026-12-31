# AGENTS.md — classic_code_editor

## Project Identity
- Name: classic_code_editor (Classic Code Editor)
- Platform: macOS ONLY (Flutter Desktop)
- Style: Retro 1990s (Borland C++, Visual C++ 6, Windows 95/98)
- Language: Dart
- Framework: Flutter
- Themes (9): VC++ 6.0 (gray), Borland Delphi (beige), Visual Basic 6.0,
  Turbo Pascal 7.0 (DOS navy), Sketchbook, Hand Drawn, Quest (paper themes),
  Neon Concrete, Chalkboard
- UI metrics are tuned to authentic Windows 9x / Delphi 6 (96-DPI) values.

## Critical Rules

### Rule 1: One Task at a Time
- Only implement what is described in the CURRENT task
- Do NOT jump ahead to future phases
- Do NOT add features that are not in the current task
- After completing a task, STOP and report

### Rule 2: Architecture Compliance
- UI widgets NEVER call Dart SDK or Process directly
- All SDK interaction goes through Services layer
- Follow the file structure below exactly
- Every new file must be in the correct folder

### Rule 3: Retro Design
- NO rounded corners anywhere (`BorderRadius.zero`) — this applies to every
  INTERNAL widget (buttons, panels, status bar, console, editor, menus).
  The macOS window chrome corners are system-level and stay rounded.
- Buttons must have a 3D raised/sunken effect (see `RetroBorder`)
- Fonts: Arial for UI labels; Fira Code (default) for the code editor (View > Font offers six faces)
- All borders are 2px, sharp, no BoxShadow
- Colors come from `ThemeService` (NOT hardcoded)
- Nine themes: VC++ 6.0, Borland Delphi, Visual Basic 6.0, Turbo Pascal 7.0, Sketchbook, Hand Drawn, Neon Concrete, Chalkboard, Quest
- Vertical UI metrics (px): menu bar 40 (Chalkboard 45; the player in it is magnified 1.25x), toolbar 28, button 22 (fixed), status bar 30

### Rule 4: No Fabrication
- If something does not work, say so
- Do not invent APIs or packages
- Do not guess file paths
- If unsure, ask before implementing

### Rule 5: Code Quality
- Follow Dart naming conventions
- Add doc comments to public classes and methods
- No empty catch blocks
- Handle errors explicitly

### Rule 6: Dependencies
- Do NOT add new packages without explicit approval
- Current approved packages are listed in ARCHITECTURE.md
- If you think a new package is needed, PROPOSE it first, do not add it

### Rule 7: Respect .aiexclude
- Read .aiexclude before scanning project
- NEVER read/modify files in excluded paths
- Only work with: lib/, test/, pubspec.yaml, README.md, AGENTS.md, ARCHITECTURE.md, TASKS.md, ROADMAP.md

### Rule 8: Theme-aware rebuilds (important)
- Do NOT mark a widget that renders theme-dependent content as `const`
- A canonicalized `const` widget is the *same instance*, so Flutter skips its
  `build()` and theme changes go stale
- Wrap such subtree roots in `ListenableBuilder(listenable: ThemeService.instance)`
  and keep their children NON-const

### Rule 9: Editor rows are pinned by the strut
- Every line must render exactly `EditorMetrics.lineHeight`; the gutter
  `itemExtent`, the current-line band, scrolling and click-to-line mapping all
  assume it
- The field keeps `selectionHeightStyle: BoxHeightStyle.strut`; the default
  and `tight` miss the row grid by several pixels
- Keep `forceStrutHeight: true` for **every** font. Unforced, the row height
  follows the fallback font of whichever glyph is on the line (a Persian string
  literal grows it by 1-2 px) and the code drifts away from the numbers
- Never "calibrate" the strut factor per font: `TextPainter.height` floors the
  strut halves while `RenderEditable` rounds `fontSize * height`. Assert on a
  real `EditableText` (`editor_font_fallback_drift_test.dart`) and verify in the
  running app with `flutter run -d macos -t tool/probe_font_drift.dart` —
  `flutter_tester` has no system fonts, so a green suite proves nothing here
- The strut keeps `leadingDistribution: TextLeadingDistribution.even`. With the
  default split Monaco's ascent and descent were rounded separately under the
  app's real `RetroTheme` and a code row came out 22 px instead of 23 (size 16),
  drifting 1 px per line from the gutter. `probe_font_drift.dart` and the
  default Material theme did **not** show it: measure with
  `flutter run -d macos -t tool/probe_baseline.dart` (it uses `RetroTheme` and
  prints `PITCH <font>@<size> code=<px> gutter=<px>`; the two must be equal for
  every font at every size). Each gutter number sits in a box exactly one row
  tall, top-aligned (`_pinnedToEditorBaseline`)
- `View > Font` rows must be built when the popup opens (not in `build()`),
  or the check mark goes stale

### Rule 10: Vertical layout is derived from the renderer, never predicted
- Gutter rows come from `_rowsFromRenderer()` (caret travel for the row
  *count*, caret position for each logical line). Do **not** re-introduce a
  character-count or `TextPainter` wrap prediction as the model: Persian glyphs
  come from the fallback font and are wider than a measured monospace advance,
  so a line counted as one row renders as two and every number below it is off
- That measurement runs in a post-frame pass and must **never give up
  silently**: retry while the editable is absent or `debugNeedsLayout`, and
  reject any result with fewer rows than logical lines (a stale layout)
- The current-line band is `row * lineHeight` (a grid row) and spans every row
  of the logical line. Do not position it from `caretRect.top`: Flutter inflates
  that rect ~1px above its line box, which puts the highlight above the numbers
- Continuation rows (`rows[i] == 0`) are inert: no number, no breakpoint, never
  the paused line
- The status bar's `Ln/Col` comes from `onCaretChanged`; it is live, not a
  placeholder
- `flutter_tester` always has a clean layout after `pump`, so the first-frame
  races can only be seen in the app:
  `flutter run -d macos -t tool/probe_click_line.dart` and
  `flutter run -d macos -t tool/probe_baseline.dart`

### Rule 11: Debugger Architecture
- Debugger classes extend `BaseDebugger` and NEVER touch the UI or the runner
  directly
- All debugging activity is surfaced through the broadcast `output` stream;
  `IDEShell` forwards every line to `LanguageRunnerService.emitOutput`, the
  stream `ConsolePanel` listens to
- Language dispatch goes through `DebuggerFactory` — the shell must not switch
  on file extensions itself
- Debuggers must short-circuit real process spawns under `FLUTTER_TEST` via
  `DebuggerEnvironment`, so the unit suite never launches `dart`, `python`,
  `clang` or `lldb`
- An opt-in gate (`BORLAND_REAL_*_TEST=1`) is **not** enough for a real-process
  test: it must also set `DebuggerEnvironment.allowRealProcesses = true` in
  `setUp` and restore it in `tearDown`, or the debugger short-circuits and the
  test asserts against `state == running` forever
- **Never write to lldb's stdin directly.** Everything goes through
  `LldbCommandQueue` (`enqueueLldbUnit`), because lldb's stdin is a pipe and
  splits lines wherever it happens to be reading: a command written during the
  stop report arrived as `b` + `reakpoint set -a 0x…` and the breakpoint was
  silently lost. Each non-resuming command is verified with a
  `script print("@@ACK n")` sentinel; a lost ack retries the unit **once**, so a
  unit must be idempotent (delete your own breakpoint ids before adding them)
- `Stop` owns the kill order: `process kill` -> `quit` -> wait 2 s -> SIGKILL
  lldb -> SIGKILL the inferior pid parsed from `Process <pid> launched`. Killing
  lldb alone leaves `borland_*_exec` running; `lldb_session_lifecycle_test`
  asserts `pgrep` is empty afterwards

### Rule 12: Language servers are chosen by spec, never by a hard-coded command
- `LspServerSpec` (in `lsp_server_spec.dart`) is the **only** place that knows
  a server's binary names, arguments and language ids. Adding a language means
  adding a spec plus a `candidatesForLanguage` branch — never another `if` in
  `LspService`
- `LspService` speaks LSP and nothing else; `LspServerManager` owns selection
  and keeps one warm service per spec id, so switching `.c` ↔ `.dart` tabs must
  not restart either server
- Apple's clangd is launched **without** `--stdio` (it rejects the flag); Pyright
  needs `--stdio`. This is asserted in `lsp_server_spec_test`
- clangd gets a generated `compile_flags.txt` (`-isysroot` and the SDK path on
  **separate lines**) **before** `initialize`; an existing file is never
  overwritten, and there is **no comment syntax** in that file — a `#` line is
  passed to the compiler and silently breaks every include
- An unsaved buffer is analyzed through `UnsavedBufferWorkspace`
  (`untitled.<ext>` in a temp dir with `compile_flags.txt`); never hand a server
  a synthetic path in the app's own working directory
- A missing server must degrade loudly, not silently: print the install hint to
  the Console once and fall back to offline completion (the `Off` spec), and
  never run `dart analyze` on non-Dart files
- `flutter_tester` short-circuits `LspService.startServer`, so real handshakes
  are only verified by the opt-in `clangd_presence_test` (`BORLAND_REAL_CLANGD_TEST=1`)

### Rule 13: Syntax colors have one class → category map, and grammars are patched carefully
- `MultiLanguageHighlighter` owns the only color logic: `_categoryByClass`
  (token class → palette category) plus one color map per `SyntaxScheme`
  (`standard` = the classic palette, never changed without an explicit
  request; its deliberate changes are `entryPoint`, numbers `#FC8403` (split
  from literals, which keep `#E65100`), operators/separators `#04C494`, every
  bracket `#7204C7` and comments `#8F8F8F`; `colorful` = the
  accent palette, `[ ]` share the `{ }` blue; `earth` = the warm/saturated one; `nordic` = the calm, cool one).
  Three categories exist only because of grammar renames in
  `patchSymbolModes`: `docComment` (Dart `///` / `/** */` renamed from
  `comment`, plus an added C/C++ `/** */` rule that leaves `/**/` alone),
  `annotation` (Dart `@x` / Python `@decorator` renamed from `meta`; `meta` is
  now the `preprocessor` category: `#include`, assembler directives) and
  `interpolation` (`subst`). The delimiters around it (`$`, `${` `}` in Dart,
  `{` `}` in a Python f-string) are `interpolationMark`
  (`_patchInterpolationModes`): operator color, never bold, in every scheme.
  `doctag` is only the `TODO:` marker inside a
  comment, never a doc comment (`new_syntax_categories_test.dart`). A new language or token class is added to the map only —
  never with its own colors, and never per theme (all themes share it)
- Backslash escapes in Dart / C / C++ / Python strings are the `escape` class
  (`_patchEscapeModes`, its own color in every scheme, never bold); raw
  strings keep the plain string color (`escape_syntax_colors_test.dart`)
- A grammar patch must **never** put a `contains` rule that can match the
  enclosing mode's `end` character: `contains` wins over `end`, so the mode
  would never close (a `)` rule inside a C++ `params` mode swallowed the rest of
  the file). Use the per-context rule sets (`operatorsNoColon`,
  `operatorsNoSemiEq`)
- A paren-owning mode (`params`, or any `begin: "\("` / `end: "\)"`) can never
  render its own parentheses in the bracket color. Remove that child mode, keep
  its literal/comment rules, and let the shared paren rule do the work
- Parentheses, curly braces and square brackets are **three** categories
  (`punctuation`, `curlyBrace`, `squareBracket`). The patched single-character
  rules emit the brace/bracket class names directly, and Standard maps all three
  onto the same `#7204C7` (`bracketColor`). Never
  collapse them back into one rule or Colorful loses its accent colors
- Nested brackets are colored by depth in `BracketCodeController` (`( )`, `{ }`
  and `[ ]` share one count, `bracketDepths`): the outermost level keeps the
  scheme's bracket color, the next three come from `nestedBracketColors`, then
  it repeats. That level is `#AB3232` (`redBracketColor`) in Nordic and, in
  every scheme, on the dark editor. `main`'s own brackets keep their color
- Numbers and operators/separators are **never bold** (no `fontWeight`) in any
  scheme, theme or font; Recursive Mono Casual resolves `w600` to its Bold face.
  All three bracket categories are bold at editor sizes 11-16 only, in every
  font (`boldBracketsAt`); the `entryPoint` (`main` and its own `( )` / `{ }`)
  is bold at every size (`multi_language_highlighter_test.dart`)
- highlight 0.7 never re-lexes the character that **ends** a mode: without a
  flag the mode swallows it, and `excludeEnd` hands it to the parent as plain
  text. A mode ending on `{` (Dart/C++ `class`, C++ `function`) therefore uses
  `returnEnd: true` (never together with `excludeEnd`, which prints it twice)
  so the shared brace rule paints it (`class_brace_colors_test.dart`)
- Verify a grammar change on a **whole small file** (function bodies included),
  not on a snippet: a mode that fails to close only shows up when the next lines
  lose their colors
- `main(` ... `) {` ... `}` (Dart / C / C++) is the `entryPoint` class: `main`,
  its two parentheses and the `{` / matching `}` of its body are bold
  `#00B6BD` (`entryPointColor`) in every scheme; the parameters and the body in
  between keep their own colors, and nested blocks keep the curly-brace color.
  highlight 0.7 re-tests a rule against the bare lexeme, so a lookahead
  (`main(?=\()`) never matches: the rule begins on `main\s*\(` (the `(` is in
  the lexeme) and its closing `)` is a child with `endsParent`. Its `starts`
  mode lets `async`/`sync*` through and paints the next `{`; each brace opens a
  child whose `starts` is the block content (close rule with `endsParent` +
  the open rule again), so nesting lives on the runtime stack. The content is
  the language's top-level rules **minus the plain brace rule**, or an inner
  `}` would win over `endsParent`. C/C++ catch `int main(` (return-type words
  on the same line) at top level, **before** the function mode, so main's body
  is never nested inside the `function` span; the function-mode copy is only a
  fallback for `main( )`. One mode instance per grammar. A keyword table must
  stay a `Map<String, String>`; any other type is dropped silently and every
  keyword loses its color (`entry_point_colors_test.dart`)

### Rule 14: Completion is two clocks, and the server must be able to add imports
- The item is resolved fast (150 ms debounce) so documentation **and**
  `additionalTextEdits` (the auto-import) are cached before the user accepts;
  accepting must never wait for the network. Only the **display** of the doc
  panel waits `kCompletionDocPanelDelay` (2 s) with the selection unchanged and
  no key press — any selection change, key press or popup close hides it at once
  through `_hideCompletionDoc()`
- `workspace.applyEdit` must stay advertised even though the client never applies
  an edit: the Dart server only offers completions from libraries that are not
  imported yet when it can ask for the import. Declining is a spec-shaped
  `ApplyWorkspaceEditResult` (`{"applied": false, "failureReason": ...}`), never
  `null`
- Position-based requests (completion, `completionItem/resolve`, hover) use the
  document path the **server** has open (`LspService.activeDocumentPath`), not a
  tab's display name. An Untitled tab is `untitled.<ext>` in a temp workspace;
  asking for `Untitled` returns zero items and the panel silently disappears
- Documentation is rendered from `documentation`, then the resolved `detail`,
  then the item's own documentation — never from the offline fallback list, which
  carries no `raw` item to resolve (the synthesized keyword list is not resolved)

### Rule 15: A shortcut is bound in one place
- A menu or shell command's keys live in `AppCommand` (`shortcut_registry.dart`);
  the shell, the editor, menu rows, tooltips and Help read them through
  `ShortcutService`. Never test a key combination or write its label by hand
- The editor package's own `/` and `F` bindings stay disabled, or a key the
  user moved would still act

## File Structure (MUST follow)

```text
lib/
├── main.dart
├── app.dart
│
├── ui/
│   ├── retro/ ← Retro design system widgets
│   │   ├── retro_colors.dart        (delegates to ThemeService)
│   │   ├── retro_border.dart        (raised/sunken/flat, BorderRadius.zero)
│   │   ├── retro_button.dart        (fixed 22px, Arial 12/w500)
│   │   ├── retro_separator.dart     (the `|` of the menu bar and toolbar)
│   │   ├── notebook_paper.dart      (ruled-paper editor background)
│   │   ├── retro_theme.dart         (ThemeData + global TextTheme)
│   │   ├── syntax_colors.dart       (per-theme syntax palette)
│   │   ├── panel_text.dart          (the only text styles and row sizes for panels)
│   │   ├── base_converter_dialog.dart (showBaseConverterDialog — DEC/HEX/OCT/BIN window)
│   │   ├── canvas_pattern.dart, pattern_tiles.dart, pencil_textures.dart, spiral_notebook.dart, theme_frame.dart
│   │   ├── pin_icon.dart            (per-theme pictures of the window pin button)
│   │   ├── retro_toolbar_icons.dart
│   │   ├── retro_confirm_dialog.dart, retro_input_dialog.dart
│   │   ├── shortcuts_dialog.dart    (Tools > Customize Shortcuts...)
│   │   ├── language_logo.dart       (per-language icon + vector fallback)
│   │   └── retro_about_dialog.dart  (showRetroAboutDialog — 3 tabs)
│   │
│   ├── shell/ ← IDE shell
│   │   ├── ide_shell.dart           (layout + theme-aware rebuild root)
│   │   ├── retro_menu_bar.dart      (40px, File/Edit/View/Run/Tools/Help)
│   │   ├── retro_toolbar.dart       (28px, New/Open/Save/Run/Stop, Theme ▾)
│   │   ├── base_converter_gauge.dart (bottom tab row, pinned after the tabs: 0xA5 gauge, opens the base converter)
│   │   ├── retro_menu_item.dart     (shared dropdown rows)
│   │   ├── close_guard.dart         (unsaved-changes confirmation)
│   │   ├── sketch_corners.dart
│   │   ├── theme_menu.dart          (theme list: toolbar button and View > Theme...)
│   │   ├── retro_status_bar.dart    (30px)
│   │   ├── panel_layout.dart        (explorer + editor + bottom panel)
│   │   ├── vertical_splitter.dart
│   │   ├── drawn_dividers.dart      (Sketchbook: splitters as one pencil-colored band)
│   │   └── horizontal_splitter.dart
│   │
│   ├── editor/ ← Editor surface
│   │   ├── code_editor_panel.dart   (editor + gutter: lines, breakpoints, ▶)
│   │   ├── editor_metrics.dart      (font-size driven metrics)
│   │   ├── editor_context_menu.dart, go_to_line_dialog.dart
│   │   ├── find_replace_bar.dart    (the Find / Replace box; the editor panel searches)
│   │   ├── bracket_code_controller.dart (highlights the bracket pair at the caret)
│   │   ├── tab_bar.dart             (multi-file tab strip)
│   │   ├── autocomplete_popup.dart  (LSP + offline completion popup)
│   │   ├── completion_doc_panel.dart (doc panel + kCompletionDocPanelDelay)
│   │   └── hover_tooltip.dart       (LSP hover docs)
│   │
│   ├── player/ ← mini_player_bar.dart (right end of the menu bar), visualizer_box.dart,
│   │              visualizer_levels.dart (pure: how the columns move), player_view.dart
│   │              (where the player shows), player_dock.dart (corner/floating box + drawer),
│   │              player_panel.dart (upright controls), player_strip.dart (flat controls under the small box
│   │              in the Console area), player_widgets.dart (keys, slider, lettering),
│   │              equalizer_window.dart (13 bands + presets),
│   │              pencil_player.dart (hand-made control panels in three themes),
│   │              playlist_window.dart (ten playlists, songs, up next)
│   ├── fx/ ← panel open/close animations: panel_fx.dart (FxTarget, FxAnchor, PanelFxLayer),
│   │              crt_effect.dart (VC++/Delphi/VB/Turbo Pascal), genie_effect.dart (the player, every theme),
│   │              zoom_effect.dart (Sketchbook), fold_effect.dart (Hand Drawn),
│   │              eraser_effect.dart (Neon Concrete), flicker_effect.dart (Chalkboard),
│   │              scroll_effect.dart (Quest), fx_side.dart (the side a panel retreats to),
│   │              genie_dialog.dart (the Base Converter springs out of its gauge).
│   │              The layout changes at once and only a snapshot moves; call PanelFx.watch()
│   │              before a shell state change that shows or hides a panel. Off under flutter test
│   ├── console/ ← ConsolePanel (program + debug output)
│   ├── terminal/ ← TerminalPanel (integrated shell)
│   ├── analyzer/ ← DiagnosticsPanel
│   ├── git/ ← source_control_panel.dart (the Source Control tab)
│   ├── memory/ ← memory_panel.dart (Memory tab), memory_sections.dart (stack, heap calls, structs),
│   │              memory_style.dart (per-theme colors of the tab)
│   ├── debugger/ ← registers / call stack / breakpoints panels, live_values_panel + live_values_dock (docked or floating),
│   │                watch_panel (the Watch tab), bytes_panel.dart (the Bytes tab),
│   │                debugger_sidebar.dart, breakpoint_condition_dialog.dart, live_values_controller.dart
│   ├── tux/ ← tux_status_monitor.dart (44px strip under the bottom tabs: framed message left, 40px Tux right)
│   └── explorer/ ← File explorer panel
│
├── services/ ← Business logic, SDK interaction
│   ├── music_service.dart           (MP3 playlists and playback over a native channel)
│   ├── theme_service.dart           (9 themes + persistence)
│   ├── chip_memory_service.dart     (compiles the buffer for a chip: size, symbols, stack, structs)
│   ├── memory_controller.dart       (Memory tab state: chip, last result, outdated)
│   ├── window_pin_service.dart      (window stays on top, native channel)
│   ├── tool_path_resolver.dart      (finds compilers and tools)
│   ├── diagnostics_source.dart, tab_language_server_sync.dart
│   ├── file_explorer_service.dart, git_service.dart, git_controller.dart
│   ├── session_service.dart         (open tabs + 10-entry MRU, session.json)
│   ├── file_service.dart            (open/save, multi-tab, format-on-save)
│   ├── dart_runner_service.dart     (execute Dart code)
│   ├── language_runner_service.dart (run/compile Dart/Python/C/C++/ARM64 + output stream)
│   ├── analyzer_service.dart        (static analysis fallback)
│   ├── lsp_server_spec.dart         (which server serves which language + args)
│   ├── lsp_server_manager.dart      (one warm server per language, follows the tab)
│   ├── lsp_service.dart             (Language Server Protocol over stdio)
│   ├── compile_flags.dart           (auto compile_flags.txt for clangd)
│   ├── unsaved_buffer_workspace.dart (temp workspace for untitled buffers)
│   ├── terminal_service.dart        (shell commands)
│   ├── editor_settings_service.dart (font-size persistence + ChangeNotifier)
│   ├── shortcut_service.dart        (user's keys per command, shortcuts.json)
│   ├── base_debugger.dart           (abstract debugger contract + output stream)
│   ├── dart_debugger.dart           (Dart VM Service debugger)
│   ├── python_debugger.dart         (Python sys.settrace debugger)
│   ├── c_debugger.dart              (C/C++ clang + lldb debugger)
│   ├── arm64_asm_parser.dart        (source line ⇄ instruction offset)
│   ├── asm_debugger.dart            (ARM64 assembly debugger: registers + step-inst)
│   ├── debugger_factory.dart        (language → debugger dispatch)
│   ├── debugger_manager.dart        (active debugger follows the active tab)
│   ├── watch_service.dart           (Watch expressions, in memory)
│   ├── bytes_service.dart           (Bytes tab request: expression, page, word size; in memory)
│   ├── debug_animator.dart          (Run > Animate: timed Step Into, not for ARM64)
│   ├── debugger_snapshot.dart       (shared stop-payload decoder)
│   ├── debugger_environment.dart    (FLUTTER_TEST real-process gate)
│   ├── tux_status_service.dart      (Tux monitor state + random message, setTuxState)
│   ├── tux_activity_tracker.dart    (Run / Debug results + 60 s idle → Tux state)
│   ├── tux_sound_service.dart       (afplay the state's .wav on a switch, unless muted)
│   └── lldb_command_queue.dart      (the only writer to lldb stdin: gate + ack + retry)
│
├── models/ ← Pure Dart data classes
│   ├── tab_file.dart
│   ├── chip_profile.dart            (the supported microcontrollers)
│   ├── file_node.dart, git_models.dart, syntax_scheme.dart
│   ├── playlist.dart
│   ├── diagnostic.dart
│   ├── lsp_models.dart
│   ├── language_config.dart
│   ├── tux_state.dart               (6 Tux states: sprite, colors, messages)
│   └── debugger_models.dart
│
└── utils/ ← Helpers, constants
    ├── brace_indent.dart            (pure: `{}`-depth indent when a formatter cannot cope)
    ├── asm_format.dart              (pure: ARM64 indentation on save)
    ├── completion_filter.dart
    ├── completion_docs.dart         (completionItem documentation → plain text)
    ├── completion_insert.dart       (insert text / snippet / additionalTextEdits)
    ├── completion_edit_applier.dart (apply completion TextEdits to a buffer)
    ├── dart_snippets.dart           (built-in snippets: Dart/Flutter + `main` per language)
    ├── snippet_expander.dart        (LSP snippet syntax → text + caret)
    ├── json_rpc_client.dart
    ├── shortcut_registry.dart       (commands, default keys, KeyCombo; the only place a key is bound)
    ├── text_search.dart             (pure: plain-text matches and Replace All)
    ├── line_edit.dart               (pure: duplicate / move / delete lines, caret jumps)
    ├── bracket_match.dart           (pure: the bracket pair at the caret)
    ├── multi_language_highlighter.dart
    ├── watch_expression.dart        (pure: refuses watches that could assign)
    ├── breakpoint_condition.dart    (pure: checks and quotes a breakpoint condition)
    ├── number_format.dart           (pure: DEC / HEX / OCT / BIN and bit math)
    ├── dart_value_format.dart       (pure: VM Service values as text)
    ├── chip_output_parser.dart      (pure: `size`, `nm`, `.su` output)
    ├── chip_symbols.dart            (pure: symbol sections; is a variable never written)
    ├── struct_layout.dart           (pure: `ptype /o` output, ordered size)
    ├── c_heap_calls.dart, c_source_strip.dart (pure: heap calls; comments/strings blanked)
    ├── sanitizer_report.dart        (pure: ASan / UBSan summary)
    ├── angle_pair.dart, wrap_indent.dart, completion_kind.dart, completion_retry.dart
    ├── byte_view.dart               (pure: hex/ASCII rows, word sizes, changed bytes)
    ├── toggle_comment.dart          (pure: line comments per language)
    ├── partial_line_splitter.dart   (debugger output lines; releases a prompt without a newline)
    ├── python_indent_repair.dart    (pure: fixes slightly wrong Python indentation before black retries)
    └── vm_service_client.dart

assets/
├── icons/                           (toolbar + file-type icons)
├── branding/                        (app mark)
├── tux_states/                      (6 Tux GIFs, 60x60 + LICENSE_TUX.txt, CC BY-SA / GPL-3.0)
├── tux_sounds/                      (6 original synthesized .wav, one per Tux state)
└── fonts/                           (bundled fonts, see below)
    ├── RecursiveMonoCslSt-{Regular,Bold,Italic,BdItalic}.ttf
    ├── OFL.txt                      (SIL OFL 1.1 for Recursive, bundled as an asset)
    ├── LigaComicMono{,-Bold}.ttf    (editor font + Tux messages)
    ├── LICENSE_LIGA_COMIC_MONO.txt  (MIT + Fira Code ligature note, bundled as an asset)
    ├── FiraCode-{Regular,Bold}.ttf  (editor font)
    ├── cmunt{t,b,x}.ttf, cmunit.ttf (editor + player, + LICENSE_CMU_TYPEWRITER.txt)
    └── LICENSE_FIRA_CODE.txt        (SIL OFL 1.1, bundled as an asset)
```

`assets/fonts/` holds the four static Recursive Mono Casual faces declared in
`pubspec.yaml` under the family alias `RecursiveMonoCasual` (OFL 1.1; never
redistribute a face without `OFL.txt`), plus Liga Comic Mono (`LigaComicMono`)
and Fira Code (`FiraCode`), Regular + Bold only to keep the bundle small (no
italic face: comments get a synthesized slant). The aliases differ from the
installed family names (`Liga Comic Mono`, `Fira Code`) on purpose, so a copy on
the host never shadows the bundled one. Fira Code is the default
(`EditorFontFamily.defaultFamily`, id `firacode`). Menlo is a macOS system font
and is **not** bundled (it stays the last-resort glyph fallback), and neither is
Monaco. `EditorFontFamily` offers exactly six faces (`menlo`, `monaco`,
`recursive`, `ligacomicmono`, `firacode`, `cmutypewriter`; CMU Typewriter Text
is a typewriter face, four static faces); its
`ligatures` flag turns `EditorMetrics.codeLigatures` on (`calt` + `liga` +
`dlig`: Fira Code and Liga Comic Mono ligate under `calt`, Recursive under
`dlig`) and is off only for Menlo and Monaco. View > Font builds one row per
enum value. Adding another means updating the enum, the `FontLoader`
registrations of the gutter/drift tests (`editor_font_{fallback_drift,gutter,
measure}_test`, `editor_{gutter_baseline,wrapped_gutter}_test` — without them
flutter_tester silently measures Menlo instead), the font tests and this file,
then running both probes in the real app. Details: `THIRD_PARTY_NOTICES.md`,
README > Fonts and licensing. Font drift is measured on the real app with
`flutter run -d macos -t tool/probe_font_drift.dart`.

`assets/tux_states/` holds the six Tux status sprites, adapted from SuperTux
(GPL-3.0 / CC BY-SA). Never ship or move them without `LICENSE_TUX.txt` in the
same folder, and keep the `THIRD_PARTY_NOTICES.md` section and the Help > About
credit line (`kTuxSpritesCredit`).

The Tux messages use `LigaComicMono`, the same bundled family as
`EditorFontFamily.ligaComicMono` (Comic Mono was removed). Never ship it without
`LICENSE_LIGA_COMIC_MONO.txt`, nor Fira Code without `LICENSE_FIRA_CODE.txt`
(Liga Comic Mono's ligature glyphs come from Fira Code), and keep their
`THIRD_PARTY_NOTICES.md` sections and the Help > About credit line
(`kFontsCredit`). `assets/tux_sounds/` are original synthesized files
played by `TuxSoundService` through macOS `afplay` (no audio package); the sound
follows a state *switch* only, idle only on a wake-up, and never plays while
muted (`tuxSoundMuted`) or while the monitor is hidden.

Tux reports **Run and Debug results only**: Diagnostics never change its state
while the user types (an unfinished line is not an error yet). The kind of error
comes from the compiler's or interpreter's own output, matched in
`TuxActivityTracker`; Diagnostics supply only the Dart warning count. The idle
timer is off while a program runs or is debugged (`reportBusy`). Tux is hidden
and silent for ARM64 tabs (`TuxStatusService.coversLanguage` / `enabled`, set by
the shell from the same resolver as Run), and their runs are ignored.
