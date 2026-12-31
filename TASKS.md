# TASKS.md

## Completed Tasks

### TASK-001: Project Skeleton
**Phase:** 01
**Status:** ✅ DONE
**Completed:** Phase 01 skeleton created successfully.

### TASK-002: Retro UI Design System
**Phase:** 02
**Status:** ✅ DONE
**Completed:** Phase 02 retro design system components and demo screen created successfully.

### TASK-002.5: Theme System
**Phase:** 02.5
**Status:** ✅ DONE
**Completed:** Phase 02.5 theme system with VC++ 6.0 and Borland Delphi themes created successfully.

### TASK-003: IDE Shell
**Phase:** 03
**Status:** ✅ DONE
**Completed:** Phase 03 IDE shell layout, menu bar, toolbar, panel layout, and status bar created successfully.

### TASK-003.1: Theme Selector & Third Theme (VB6)
**Phase:** 03.1
**Status:** ✅ DONE
**Completed:**
- Added `ThemeType.vb6` and the full Visual Basic 6.0 color set to `ThemeService`.
- Toolbar theme selector (`VC++ 6.0` / `Delphi` / `VB6`) with sunken "active" state,
  wrapped in `ListenableBuilder(listenable: ThemeService.instance)` so the pressed
  state refreshes on every theme switch.
- View-menu theme entries (VC++ 6.0 / Borland Delphi / Visual Basic 6.0).
- VB6 syntax colors added in `syntax_colors.dart`.
- Active theme persisted to `.retro_theme_config.json`.

### TASK-003.2: Shell Visual Polish
**Phase:** 03.2
**Status:** ✅ DONE
**Completed:**
- Fixed button-label clipping (descenders in "Open"/"Stop") by giving the button a
  fixed **22px** height with 1px breathing room above/below.
- Typography unified: **Arial** for UI (was thin system default), UI labels 12px
  (w500), status bar 11px (w400).
- Verified **square corners** everywhere: no `BorderRadius.circular`/`RoundedRectangleBorder`
  exists in `lib/`; `RetroBorder` uses `BorderRadius.zero` and the menu popup uses a
  square `Border` shape.
- Removed the toolbar **overflow** (yellow/black hazard stripes) by shortening the
  theme labels and placing the selector in an `Expanded` + horizontal scroll guard.
- Reduced bar heights to authentic Windows 9x / Delphi 6 metrics:
  toolbar **28px**, menu bar **24px**, status bar **24px**, button **22px**.
- Added `code_editor_panel.dart` placeholder (editor surface) plus explorer/console
  panels in `panel_layout.dart`.

### TASK-004: Code Editor
**Phase:** 04
**Status:** ✅ DONE
**Completed:** Integrated placeholder code editor panel into editor area (`code_editor_panel.dart`).

### TASK-005: Dart Runner
**Phase:** 05
**Status:** ✅ DONE
**Completed:** Created `DartRunnerService` in `lib/services/dart_runner_service.dart` supporting temporary file execution, stdout/stderr streams, process cancellation, and dynamic SDK path resolution without hardcoding or adding packages.

### TASK-006: Console
**Phase:** 06
**Status:** ✅ DONE
**Completed:** Created `ConsolePanel` (`lib/ui/console/console_panel.dart`) connected to `DartRunnerService`, supporting stdout/stderr output, auto-scrolling, clear action, and execution status indicators styled with retro 3D sunken borders and theme colors.

### TASK-007: File Management
**Phase:** 07
**Status:** ✅ DONE
**Completed:** Created `FileService` (`lib/services/file_service.dart`) using `file_picker` and `path_provider`, integrated with the code editor (showing modified indicator `*` and file name), toolbar ("Open", "Save"), and menu bar ("Save As").

### TASK-008: Tabs & Projects
**Phase:** 08
**Status:** ✅ DONE
**Completed:** Created `TabFile` model (`lib/models/tab_file.dart`) and `TabBarWidget` (`lib/ui/editor/tab_bar.dart`), refactored `FileService` for multi-tab management (open, close, switch, save, modified tracking), and integrated tab-aware `CodeEditorPanel` and layout in `PanelLayout`.

### TASK-009: Dart Analyzer
**Phase:** 09
**Status:** ✅ DONE
**Completed:** Integrated `AnalyzerService` with automatic file analysis on open/save/switch, created `DiagnosticsPanel` with retro styling, wired error/warning counts into `RetroStatusBar`, added Analyze toolbar button and View/Tools menu items, verified with zero static analysis issues.

### TASK-010: Dart LSP
**Phase:** 10
**Status:** ✅ DONE
**Completed:**
- Created `JsonRpcClient` (`lib/utils/json_rpc_client.dart`) implementing
  `Content-Length` framing plus JSON encode/decode, resilient to arbitrarily
  split byte chunks.
- Created `LspService` (`lib/services/lsp_service.dart`): spawns
  `dart language-server`, performs the `initialize`/`initialized` handshake,
  sends `textDocument/didOpen` and `textDocument/didChange` (full-document
  sync), parses `textDocument/publishDiagnostics` into `Diagnostic` models,
  and answers server-initiated requests. Lifecycle is fully managed
  (`shutdown` -> `exit` -> kill, subscriptions cancelled, state reset).
- Registered the opened file's directory dynamically via
  `workspace/didChangeWorkspaceFolders` so files outside the app's cwd are
  analysed too.
- Wired into `IDEShell`: server starts eagerly on launch, documents are pushed
  on open/switch/type (via the `FileService` listener), and the service is
  disposed on exit.
- `DiagnosticsPanel` refactored to accept a plain `List<Diagnostic>` so
  `PanelLayout` can prefer real-time LSP results and fall back to
  `AnalyzerService` while the server is starting.
- `RetroStatusBar` gained an `LSP: Starting... / Connected / Stopped` indicator
  with a square status light.
- Fixed a blocking platform issue: the macOS app was sandboxed, so
  `Process.start` failed with "Operation not permitted" (this also silently
  broke `DartRunnerService`). Set `com.apple.security.app-sandbox` to `false` in
  `macos/Runner/DebugProfile.entitlements` and `Release.entitlements`.
- Verified: `flutter analyze` clean (0 issues), macOS debug build succeeds, the
  `dart language-server` child process spawns on launch and is reaped on quit,
  and a protocol probe confirmed `initialize` -> `didOpen` -> diagnostics ->
  `didChange` -> updated diagnostics.

### TASK-011: IDE Intelligence
**Phase:** 11
**Status:** ✅ DONE
**Completed:**
- Implemented client-side completion filtering and ranking in `CompletionFilter`.
- Added LSP `filterText` and `displayLabel` support so signature labels (`print(...)`) display cleanly as `print`.
- Fixed popup visibility gating: minimum 3-character prefix required before triggering autocomplete, debounced, with stale response discarding and out-of-focus dismissal.
- Fixed hover tooltip interference (suppressed during typing and when autocomplete is visible).
- Added auto-indentation on Enter, between-braces expansion, and closing bracket dedent.
- Added automatic format on save (`dart format` via process stdin/stdout).
- Verified clean `flutter analyze` (0 issues) and 26/26 unit checks passing.

### TASK-012: Terminal
**Phase:** 12
**Status:** ✅ DONE
**Completed:**
- Created `TerminalService` (`lib/services/terminal_service.dart`) managing subprocess execution (`bash`/`cmd`), working directory tracking (`cd`), command output streaming, and command history (Up/Down arrow navigation).
- Created `TerminalPanel` (`lib/ui/terminal/terminal_panel.dart`) featuring a retro 3D sunken terminal output area (black background with green monospace text), interactive command input, and clear action.
- Added "Terminal" tab to bottom panel in `PanelLayout` alongside Console and Diagnostics.
- Wired `TerminalService` in `IDEShell` with proper lifecycle management (`dispose`).
- Verified clean `flutter analyze` (0 issues) and macOS debug build.

---

## Current Active Task

### TASK-013: Debugger
**Phase:** 13
**Status:** ✅ DONE
**Completed:** Implemented debugging sidebar, variable panels, call stack panels, breakpoints panels, and Dart debugger service.

---

## Current Active Task

### TASK-014: Multi-Language Support
**Phase:** 14
**Status:** ✅ DONE
**Completed:**
- Created `LanguageConfig` model (`lib/models/language_config.dart`) defining language rules per file extension for Dart, C, C++, and Python.
- Created `LanguageRunnerService` (`lib/services/language_runner_service.dart`) supporting execution and compilation for Dart (`dart run`), Python (`python3`), C (`clang`), and C++ (`clang++`) with live console streaming.
- Updated `FileService` (`lib/services/file_service.dart`) to support formatting on save for Dart (`dart format`), C/C++ (`clang-format`), and Python (`black`).
- Created `MultiLanguageHighlighter` (`lib/utils/multi_language_highlighter.dart`) using the `highlight` package with registered languages for Dart, C, C++, and Python.
- Wired multi-language configuration, syntax highlighting, formatting, and running into `CodeEditorPanel`, `RetroToolbar`, `RetroMenuBar`, and `IDEShell`.
- Verified clean `flutter analyze` with 0 issues.

---

## Current Active Task

### TASK-015: Multi-Language Debugging
**Phase:** 15
**Status:** ✅ DONE
**Completed:**
- Extended `BaseDebugger` with `currentPausedLine`, a broadcast `output`
  stream, the `@protected emitOutput` helper, and `clearBreakpointsForFile`.
- Created `DartDebugger` on the real **Dart VM Service**: spawns
  `dart --enable-vm-service=0 --disable-service-auth-codes
  --pause-isolates-on-start --enable-asserts <script>`, awaits the isolate
  `rootLib`, installs an entry breakpoint in the user's `main`
  (`getIsolate` → `scripts` → `getObject` → `source` → `findMainLine`), mirrors
  gutter breakpoints with `addBreakpointWithScriptUri`, and fills
  `variables`/`callStack` from `getStack`.
- Created `VmServiceClient` (`lib/utils/vm_service_client.dart`): hand-rolled
  JSON-RPC 2.0 over a `dart:io` `WebSocket` (no new package).
- Created `PythonDebugger` (generated `sys.settrace` tracer driver) and
  `CDebugger` (`clang -g -O0` + `lldb` with an injected `borland_lldb.py`
  stop-hook).
- Created `DebuggerFactory` (language → debugger), `DebuggerManager` (active
  debugger follows the active tab), `DebugSnapshot` (shared stop decoder) and
  `DebuggerEnvironment` (test seam).
- Bridged debug output: `IDEShell` pipes every debugger's `output` stream into
  `LanguageRunnerService.emitOutput`, the stream `ConsolePanel` listens to.
- `RetroToolbar`'s Debug now passes the live buffer content, so unsaved and
  untitled files can be debugged.
- Added the `pausedLine` design token to all three themes that existed then (four now).
- Verified clean `flutter analyze` (0 issues) and `flutter test` (suite green).

---

## Current Active Task

### TASK-016: Debugger Hardening & Test Coverage
**Phase:** 16
**Status:** ✅ DONE
**Completed:**
- Fixed silent debug sessions (public `emitOutput` bridge).
- Fixed Debug being dead for unsaved buffers (live content + temp file).
- Fixed C/C++ never pausing (reject lldb's `LLDB_INVALID_LINE_NUMBER`
  `0xFFFFFFFF` and empty files, filter unusable frames, add
  `breakpoint set --name main`).
- Fixed the Dart arrow pointing into `dart:isolate-patch` internals (publish a
  pause only when the top frame is real user code).
- Fixed the Dart startup race (`_awaitIsolateReady` polls until `rootLib`
  exists).
- Fixed untitled C files compiling as C++ (reordered content sniffing).
- Fixed gutter rows drifting from the editor (shared `editorLineHeight`
  `18.85` instead of a hardcoded `19.0`) and the paused arrow hiding the
  breakpoint bullet.
- Added tests: `dart_debugger_test`, `python_debugger_test`, `c_debugger_test`,
  `debugger_factory_test`, `vm_service_client_test`, `console_panel_test`,
  `debugger_gutter_test`, `debugger_language_switch_test`,
  `debugger_arrow_all_languages_test`.
- Added an opt-in end-to-end test (`test/integration/dart_vm_pause_test.dart`)
  that really spawns a Dart VM and attaches over a real WebSocket; skipped by
  default so the suite stays offline.
- Verified `flutter analyze` clean (0 issues) and `flutter test` green
  (106 tests, 1 opt-in integration test skipped).

---

## Current Active Task

### TASK-017: Release Smoke Gate
**Phase:** 17
**Status:** ✅ DONE
**Completed:**
- Added `scripts/release_gate/` with four self-contained gate scripts that any
  agent can run unattended before cutting a release:
  - `01_analyze.sh` — `flutter analyze` must report 0 issues.
  - `02_test.sh` — `flutter test` must report "All tests passed".
  - `03_build_macos.sh` — `flutter build macos --release` must succeed and
    produce `build/macos/Build/Products/Release/Classic Code Editor.app`.
  - `04_launch_smoke.sh` — launches the built release app, verifies it stays
    alive for 8 seconds (no startup crash), then kills it; log kept at
    `/tmp/borland_launch_smoke.log`.
- Each script prints a clear `PASS: <name>` / `FAIL: <name>` line and exits
  0/1, so an agent can chain them and gate the release on the exit codes.
- Release rule for agents: run the four scripts in order (01 → 02 → 03 → 04);
  a release (v1) may only be cut when all four report PASS.
- Verified locally: all four gates pass (analyze clean, 106 tests green,
  release build succeeds, app launches and survives the 8s smoke window).

---

## Current Active Task

### TASK-018: Colored Operators & Brackets
**Phase:** post-17 polish
**Status:** ✅ DONE
**Completed:**
- Operators/symbols (`! @ # $ % ^ & * + = - ~ < > / | ? : ; , .` and `=>`)
  now render dark green `#0B6E00`; brackets `() { } [ ]` render blue
  `#031CFC` — in all themes (the palette is shared, four themes now).
- highlight 0.7's Dart/C/C++/Python grammars emit no `operator` /
  `punctuation` classes, so `MultiLanguageHighlighter.patchSymbolModes()`
  appends single-character rules to each grammar before first compile
  (no new packages; strings/comments/numbers/`#include` keep their colors).
- Verified: `flutter analyze` clean and `flutter test` green (109 tests,
  including a real-parse test that asserts the colored token classes).

---

### TASK-019: Gutter Line Number Alignment Fix
**Phase:** post-17 polish
**Status:** ✅ DONE
**Completed:**
- Resolved line number drift in code editor gutter on long files, wrapped lines, and narrow window widths:
  - Accounted for `letterSpacing: 0.5` in character advance calculations.
  - Replaced rough `fontSize * 0.62` estimate in `_gutterRows` with exact measured `_charAdvance`.
  - Applied `editorStrutStyle` to line numbers so digits share the code's exact baseline and row height (19.0px).
- Expanded test suite in `gutter_alignment_test.dart` to verify line number alignment across window widths (420px to 1600px) and target platforms (macOS/Android).
- Verified: `flutter analyze` reports 0 issues, all 151 tests passing.

---

### TASK-020 & TASK-021 & TASK-022: Syntax Color Palette Refinement
**Phase:** post-17 polish
**Status:** ✅ DONE
**Completed:**
- Inspected and updated the multi-language editor syntax palette in `MultiLanguageHighlighter`:
  - Keywords: `#C842F5` (purple/magenta, bold)
  - Operators: `#00BF69` (emerald green, bold), matching `! @ # $ % ^ & * + = - ~ < > / | ? : ; , . \ ` and `=>`
  - Comments: `#596E48` (muted green, italic)
- Added `\` and `` ` `` to `patchSymbolModes()` while keeping identifier underscores (`_controller`, `my_var`), strings, comments, numbers, and `#include` preprocessor directives cleanly tokenized in their respective classes.
- Added real-parse assertions for Dart, Python, C, and C++ verifying operator, comment, meta, and string tokenization.
- Updated `ARCHITECTURE.md`, `CHANGELOG.md`, and `TASKS.md`.
- Verified: `flutter analyze` clean (0 issues) and full test suite passing (151 tests).


### TASK-023: EditorSettingsService
**Phase:** 18
**Status:** ✅ DONE
**Completed:** ChangeNotifier singleton with clamp/load/save JSON.

### TASK-024: EditorMetrics
**Phase:** 18
**Status:** ✅ DONE
**Completed:** Pure value class with formulas for line height, gutter, markers.

### TASK-025: Editor Panel Dynamic
**Phase:** 18
**Status:** ✅ DONE
**Completed:** Dynamic metrics + cache invalidation + listener in panel.

### TASK-026: Gutter Alignment Tests Across Sizes
**Phase:** 18
**Status:** ✅ DONE
**Completed:** Parametrized tests over {8, 13, 20, 32} with zoom change test.

### TASK-027: Editor Zoom Interaction Tests
**Phase:** 18
**Status:** ✅ DONE
**Completed:** Breakpoint and arrow tests at sizes 8/13/32; zoom-while-paused.

### TASK-028: Zoom Shortcuts
**Phase:** 18
**Status:** ✅ DONE
**Completed:** App shortcuts + keyboard listener branch + helper tests.

### TASK-029: View Menu Items
**Phase:** 18
**Status:** ✅ DONE
**Completed:** Three font-size PopupMenuItems in View menu.

### TASK-030: About Dialog Shortcuts Tab
**Phase:** 18
**Status:** ✅ DONE
**Completed:** Added zoom shortcuts rows; test updated.

### TASK-031: Docs, Version, Release Gate
**Phase:** 18
**Status:** ✅ DONE
**Completed:** README/CHANGELOG/ARCHITECTURE.md/AGENTS.md/TASKS.md updated; version 1.2.0+4; gate 01-04 PASS.

### TASK-032: ARM64 Assembly Language Support
**Phase:** 19
**Status:** ✅ DONE
**Completed:** `LanguageConfig` `.s` entry; `arm64Asm` grammar (64-bit registers, `//` comments,
labels, directives, immediates) wired as `armasm`; `LanguageRunnerService` assembles and runs `.s`
with `clang -g -arch arm64` behind an Apple-Silicon check; `.s` added to open/save filters and to
content sniffing; ARM64 option in the manual language dropdown; `samples/hello_arm64.s`.

### TASK-033: AsmDebugger (registers + instruction stepping)
**Phase:** 19
**Status:** ✅ DONE
**Completed:** `AsmDebugger extends CDebugger` with its own LLDB stop-hook that publishes
`x0`..`x28`/`fp`/`lr`/`sp`/`pc`/`cpsr` as Variables plus a one-instruction disassembly; Step
Into/Over/Out → `thread step-inst` / `thread step-inst-over` / `thread step-out`; factory dispatch
(four debuggers); protected accessors added to `CDebugger` without changing C/C++ behaviour.

### TASK-034: ASM Logo & Language Icons
**Phase:** 19
**Status:** ✅ DONE
**Completed:** `assets/icons/asm.png` (blue heptagon `ASM`) + vector fallback painter; `LanguageLogo`
map for `s` / `asm` / `arm64` / `ARM64 Assembly`; icon test.

### TASK-035: Gutter Layout, Bullet Size & Current-Line Highlight
**Phase:** 19
**Status:** ✅ DONE
**Completed:** line numbers on the left, 10px reserved for the gutter scrollbar; breakpoint bullet
painted at `0.7 × lineHeight` (~2× the old glyph); full-width current-line band with hairline border,
emphasised gutter number, and click-past-end-of-line selecting that row.

### TASK-036: Debugger Sidebar Visibility
**Phase:** 19
**Status:** ✅ DONE
**Completed:** `PanelLayout` shows `DebuggerSidebar` only for a `running`/`paused` session and listens
to the active debugger, so a lone breakpoint no longer opens the panel.

### TASK-037: Fourth Theme — Turbo Pascal 7.0
**Phase:** 19
**Status:** ✅ DONE
**Completed:** `ThemeType.turboPascal` + DOS palette + `SyntaxColors` entry (palette shared with the
other themes); View-menu item and toolbar dropdown; persistence key `turbopascal`.

### TASK-038: Deterministic Settings Save
**Phase:** 19
**Status:** ✅ DONE
**Completed:** `EditorSettingsService` caches its file and writes synchronously after the first
resolve, removing the save/load ordering race that made `editor_settings_service_test` flaky.

### TASK-040: Unsaved-Changes Guard
**Phase:** 20
**Status:** ✅ DONE
**Completed:** `retro_confirm_dialog.dart`, `close_guard.dart` (`confirmClose` / `confirmExit`), tab ✕, Cmd+W,
File > Close Tab, `AppLifecycleListener.onExitRequested` for Cmd+Q and the window close button;
`FileService.saveTab` + bool results from `saveFile`/`saveFileAs`.

### TASK-041: Edit Menu & Shortcuts
**Phase:** 20
**Status:** ✅ DONE
**Completed:** Select All (Cmd+A), Go to Line (Cmd+L, retro prompt + `CodeEditorPanelState.goToLine`),
Toggle Comment (Cmd+/), Duplicate Line (Cmd+Shift+D), Cmd+O; `LanguageConfig.commentPrefix`;
About > Shortcuts updated.

### TASK-042: Session Restore & Recent Files
**Phase:** 20
**Status:** ✅ DONE
**Completed:** `SessionService` (`session.json`, active tab by path, 10-entry MRU), restore on launch,
persist on open/close/switch, File > numbered MRU + Clear Recent Files.

### TASK-043: Docs & Verification (Phase 20)
**Phase:** 20
**Status:** ✅ DONE
**Completed:** CHANGELOG [Unreleased], TASKS/ARCHITECTURE/AGENTS/PRIVACY/README; analyze clean; 230 tests.

## Phase 22 — Editor fonts (unreleased)

### TASK-046: Editor font choice, two faces
**Phase:** 22
**Status:** ✅ DONE
**Completed:** `View > Font` offers **Menlo** (default, pixel-identical to before) and **Recursive Mono
Casual**, persisted as a stable id in `editor_settings.json` next to `fontSize`; unknown/corrupt/retired ids
resolve to Menlo. The bundled Recursive faces live under the alias `RecursiveMonoCasual` in `pubspec.yaml`
with `OFL.txt` and `THIRD_PARTY_NOTICES.md`. Glyph advance and wrapped-row caches are keyed by **both** size
and family, and the line-number style follows the code font.

### TASK-046a: Real-app font defects (row drift, stale check mark)
**Phase:** 22
**Status:** ✅ DONE
**Fixed:** two defects that the green `flutter_tester` suite could not see:
- **E1** Monaco's code rows drifted away from the gutter (~4 rows by line 400; gutter numbers between code
  rows; click on 304 selected 302). **Cause:** the row was left to the *fallback* font, so a Persian line grew
  it (13/20/49 px instead of 12/19/47 at sizes 8/13/32). **Fix:** the strut is now forced for every family at
  the plain `lineHeight / fontSize` factor. Measured in the running app over 1000 lines: `d=0.0` for
  ASCII/Persian/mixed at 8/13/32.
- **E2** `View > Font` applied the new font but kept the check mark on the previous one. **Cause:** the rows
  were built in `RetroMenuBar.build()` and captured by `itemBuilder`, and the bar listens only to
  `SessionService`. **Fix:** build the rows when the popup opens (also fixes the theme rows).
- **Trap recorded:** `TextPainter.height` floors the strut halves (a forced Monaco *looks* 1-3 px short) while
  `RenderEditable` rounds `fontSize * height` and renders exactly; tuning the factor for the painter produced
  20 px rows at size 13. The invariant is asserted on a real `EditableText`
  (`editor_font_fallback_drift_test.dart`) and measured in the app with `tool/probe_font_drift.dart`.
**Verified:** analyze clean; **306 tests pass, 2 opt-in skipped**.

### TASK-046b: Monaco removed
**Phase:** 22
**Status:** ✅ DONE
**Why:** no real bold/italic (both synthesized) and metrics that depend on the fallback font.
**Done:** `EditorFontFamily.monaco` and its menu row are gone; a saved `"monaco"` id migrates to `menlo`;
tests, probe and docs narrowed to the two remaining faces.

### TASK-047: lldb stdin queue, readiness gate and kill order
**Phase:** 22
**Status:** ✅ DONE
**Why:** `BORLAND_REAL_ASM_TEST=1`. The entry-stop test failed (`paused` vs `running`) and, once it could run,
`a breakpoint after _main stops on its exact line` failed 1 in ~4 runs: lldb echoed
`error: 'reakpoint' is not a valid command` - one of our writes, split on the wire.
**Measured:** byte-level trace of every stdin write (caller, µs, exact bytes) and every **raw** stdout chunk:
our side wrote exactly one line (`breakpoint set -a 0x…`, `len=29`), lldb received `b` + `reakpoint …`, i.e.
cause (b): a single write read in pieces while lldb was still printing the stop report/prompt. The pipe prompt
is printed when lldb *reads*, so "wait for the prompt" can never be the gate.
**Done:** `LldbCommandQueue` (one command in flight, 40 ms quiet gate, `@@ACK n` sentinel as its own gated
write, one idempotent retry for non-resume units, Continue/Step to the front, Stop closes the queue);
`_finalize` = `process kill` + `quit` + 2 s wait + SIGKILL lldb + SIGKILL the parsed inferior pid.
**Tests:** `lldb_command_queue_test` (6 fake-lldb transcripts; the gate test fails if the gate is removed),
opt-in `lldb_session_lifecycle_test` (C, C++, stop-while-paused, `pgrep` must be empty).
**Verified:** opt-in suite **20/20 idle** and **23 consecutive under 4×`yes` load** (one unexplained failure in
the very first load batch of 10, not reproduced in 23 later runs); default suite 329 pass / 6 skipped;
analyze clean.

## Phase 21 — v1.4.0

### TASK-044: Assembly source-line mapping / line breakpoints
**Phase:** 21
**Status:** ✅ DONE
**Completed:** `Arm64AsmParser` / `Arm64AsmMap` maps source lines (1-indexed) to 4-byte instruction offsets relative to `_main`/`main`. `AsmDebugger` maps paused `pc` load addresses back to exact source lines. Unit tests and release gates pass cleanly.

### TASK-044b: Phase 21 WIP fixes (ARM64 asm breakpoints, registers, entry arrow)
**Phase:** 21
**Status:** ✅ DONE
**Fixed:** six defects found in a real run on `samples/array_sum_arm64.s`:
- **E1** parser counted offsets from the top of the file, so a helper assembled before `_main` shifted every
  breakpoint. Offsets are now relative to the entry symbol (negative before it).
- **E2** the duplicate `breakpoint set --name _main` is gone (lldb knows the symbol as `main`).
- **E3** the stop snapshot never reached `AsmDebugger`: `_watchStreams` subscribed to `CDebugger`'s private
  `_onStdoutLine`, so the override was bypassed and the C-shaped parser dropped the asm payload. The stream
  now goes through the virtual `handleStdoutLine`, so registers, `pc=…` and `▶` come back.
- **E4** `_finalize` kept the dead breakpoint ids, so a second session deleted them and lldb answered
  `error: No breakpoints exist to be deleted.` nine times. Ids are cleared on teardown and at session start.
- **E5** the Console said `[C debugging stopped]`; `CDebugger` now exposes an overridable `debuggerLabel`.
- **E6** `.section __TEXT,__cstring,…` was treated as code because the *segment* name contains `__TEXT`;
  the second comma-separated token decides now.
**Also:** `-R` (address slide) rejects a negative slide (`-R -20` becomes `0x2000004bc`), so gutter
breakpoints are installed as `breakpoint set -a <main + offset>` once the entry stop reveals the base.
**Verified:** `BORLAND_REAL_ASM_TEST=1` runs clang+lldb on `samples/array_sum_arm64.s`; a breakpoint on
`add x2, x2, x3` stops 5× with `x2=0,10,30,60,100`, `x3=10,20,30,40,50`, `▶` on line 33 each time.

### TASK-045: ARM64-only release build
**Phase:** 21
**Status:** 🛑 DROPPED
**Why:** Owner decision: DMG stays Universal (Intel and Apple Silicon) so it runs on Intel Macs. ARM64 assembly run/debug remains Apple-Silicon-only.

### TASK-048: Docs, Version & Release Gate (v1.4.0+6)
**Phase:** 22
**Status:** ✅ DONE
**Completed:** Version 1.4.0+6, tag v1.4.0, release notes, docs updated, analyze clean, 329 tests pass (6 opt-in skipped). Universal DMG verified.

### TASK-039: Docs, Version, Release Gate
**Phase:** 19
**Status:** ✅ DONE
**Completed:** README/CHANGELOG/ARCHITECTURE/TASKS/PHASE_DETAILS/DEBUGGING/RELEASE/RETRO_DESIGN
updated; version 1.3.0+5; analyze + 204 tests PASS (1 opt-in skipped). Later raised to 230 by Phase 20.

### TASK-049: Multi-language LSP — clangd, pyright/pylsp
**Phase:** 23
**Status:** ✅ DONE
**Completed:**
- `LspServerSpec` (NEW) is now the single source of truth for a server's binary names, arguments, language
  ids and install hint: Dart, clangd (no `--stdio` — Apple's build rejects it), pyright (`--stdio`) and pylsp
  (fallback). `candidatesForLanguage` maps `c`/`cpp` → clangd, `python` → pyright then pylsp, `armasm` → none.
- `LspServerManager` (NEW) caches one `LspService` per spec id, so alternating `.c`/`.dart`/`.py` tabs never
  restart a server; `active` is always non-null (`Off` spec when nothing applies). A missing server prints its
  install hint to the Console once and the UI falls back to offline completion.
- `CompileFlagsEnsurer` (NEW) writes `compile_flags.txt` (comment header + `-isysroot $(xcrun --show-sdk-path)`)
  before clangd's `initialize`; an existing file is never overwritten.
- `LspService` is parameterised by `LspServerSpec`, resolves binaries from launchd's minimal PATH, shares one
  startup future (so `openFile` can wait for `initialize`), and retries an empty first completion once (200 ms).
- Status bar LSP segment has a tooltip naming the active server and the failure reason.
- `dart analyze` fallback is limited to Dart files.
- Docs: README (install table + known limitation), ARCHITECTURE (services + selection flow), AGENTS.md (Rule 12
  + file structure), CHANGELOG, PHASE_DETAILS.
- Tests: `lsp_server_spec_test`, `lsp_server_manager_test`, `compile_flags_test`, completion warm-up retries in
  `lsp_service_test`, opt-in `clangd_presence_test` (real handshake). Suite: **354 pass / 8 opt-in skipped**
  (was 329/6; the two new skips are the opt-in clangd tests). Analyze clean.

### TASK-050: View > Syntax Colors — Standard / Colorful palettes
**Phase:** 24
**Status:** ✅ DONE
**Completed:**
- `SyntaxScheme` (NEW, `models/syntax_scheme.dart`) with the stable ids `standard` / `colorful`; `fromId` falls
  back to `standard` for a missing key, a corrupt value or an id from a scheme removed later.
- `EditorSettingsService` stores it next to `fontSize` / `fontFamily` (`syntaxScheme` in
  `editor_settings.json`), resolves it through the same `fromId` pattern as the font id, and
  `setSyntaxScheme` notifies listeners so the editor repaints with no restart.
- `MultiLanguageHighlighter` now owns **one** token-class → category map (`_categoryByClass`) plus one color map
  per scheme, and `getThemeStyles([scheme])` builds the class map from them (default argument = Standard, so
  every existing caller and test is unchanged). Standard reproduces the classic palette exactly (verified
  key-by-key in the app); Colorful is the 11-color palette from the owner spec.
- `CodeEditorPanel` passes `EditorSettingsService.instance.syntaxScheme` into `CodeThemeData`; the panel already
  rebuilds on that service's notifications, so only the theme data changes — the `CodeController`, its
  highlighted nodes, analysis, cursor and undo history are reused (verified live in all four themes).
- `View > Syntax Colors`: a disabled group row plus `Standard` / `Colorful` with the check mark on the active
  one (same style as the View > Font rows, built when the popup opens).
- Assembly needed **no** palette work: registers are `built_in`, directives `meta`, labels `title` (functions),
  so they follow their categories in both schemes.

**Token classes that had no category before (mapped by judgement, closest category):**
- `doctag` (emitted by the Dart grammar for `///` doc comments) → **comment**. Standard deliberately keeps it
  unstyled (it was plain text before, so nothing changes); only Colorful paints it.
- `params` and `variable` → **plain text**. Standard keeps its own two colors (`#283593`, `#1A237E`); Colorful
  has no identifier color in the spec, so both are written as the default text color `#000000` — explicit, not
  inherited, because a parameter list nests inside the (colored) function node.
- `selector-tag` → keyword, `symbol` → operator, `meta-keyword` → annotation, `meta-string`/`quote`/`subst` →
  string, `title`/`title.function` → function, `type` → types (all pre-existing classes, no guesswork).
**No new tests** (owner verifies manually); existing suite + `flutter analyze` clean. No commit, no version bump.

### TASK-051: Color fixes (Python black, Assembly labels, C/C++/Python parens) + v1.4.1 release
**Phase:** 24
**Status:** ✅ DONE
**Fixed (all verified through the real `SpanBuilder` + `CodeThemeData` path):**
- **Python rendered black.** Three gaps at once: the shell hands `CodeEditorPanel` a bare `CodeController()`
  (no language) and `initState` never applied one, so a file open when the panel mounted painted every token
  in the default color; `LanguageConfig` had no content sniffing, so an `Untitled` buffer fell back to the Dart
  grammar; and the Python grammar left `print`/`exec` (bare rule, no `className`) plus f-string `{...}`
  (`subst`, missing from the style map) unstyled. Languages now resolve through one shared
  `LanguageConfig.fromPathOrContent` (also used by Run/Debug), the grammar is applied on mount and re-sniffed
  while typing, `subst` maps to the string color and Python builtins get a rule before the bare one.
- **C++/Python parentheses were not the bracket color.** The bundled grammars wrap a parameter list in a
  `params` mode that owns its `(`/`)`. Those modes are now removed (their literal/comment rules kept) so the
  shared bracket rule colors every bracket. Patching such a mode instead made it worse: a `contains` rule wins
  over the mode's `end`, so the mode never closed and C++ call parentheses changed color mid-line.
- **Assembly labels/separators.** Labels were tagged `symbol` (operator green) instead of `title`, and
  `,` `[` `]` `!` stayed in the default color; they now use the operator/bracket categories.
- **`View > Syntax Colors`** (`TASK-050`) shipped in the same release.
**Docs:** CHANGELOG `[1.4.1]`, README (feature + version refs), ARCHITECTURE (palette table, scheme flow,
grammar-patch rules), AGENTS Rule 13, PHASE_DETAILS, RELEASE.md, `docs/RELEASE_NOTES_1.4.1.md`.
**Release:** version `1.4.1+7`, tag `v1.4.1`, GitHub release titled **Classic Code Editor v1.4.1** with the
universal DMG. `flutter analyze` clean, **368 tests pass / 8 opt-in skipped**.

### TASK-052: Console polish, content-aware LSP selection, v1.4.2 release
**Phase:** 24
**Status:** ✅ DONE
**Fixed:**
- **Console started each run with the previous program's output.** `LanguageRunnerService` gained a dedicated
  `clearStream` / `clearConsole()` (kept apart from `outputStream` so no listener mistakes it for output);
  `runCode` calls it before printing anything and the Debug button does the same, and `ConsolePanel` clears its
  lines and resets the scroll on that event.
- **An untitled C++/Python buffer said "Dart language server: connected".** Server selection and the
  `languageId` in `textDocument/didOpen` now use `LanguageConfig.fromPathOrContent`, and an extensionless
  buffer is opened with the resolved extension (`Untitled` → `Untitled.cpp`) so clangd picks the right grammar.
  Verified with the real clangd (publishes diagnostics for the in-memory document).
- **`dart analyze` fallback** is no longer triggered for an untitled C++ buffer (same resolver).
**Changed:** the bracketed Console guide lines (`[Running Python 3...]`, `[Compiling ...]`) now use w600 like
the output they introduce, instead of the washed-out normal weight.
**Tooling:** `pyright` 1.1.414 installed (`npm install -g pyright`) and verified end to end (handshake +
`publishDiagnostics` on an unsaved Python buffer).
**Docs:** CHANGELOG `[1.4.2]`, README (Console feature + version refs), RELEASE.md, `docs/RELEASE_NOTES_1.4.2.md`.
**Release:** version `1.4.2+8`, tag `v1.4.2`, GitHub release titled **Classic Code Editor v1.4.2** with the
universal DMG. `flutter analyze` clean, **367 tests pass / 8 opt-in skipped**.

### TASK-053: Unsaved-buffer analysis, compile_flags format fix, v1.4.3 release
**Phase:** 24
**Status:** ✅ DONE
**Added:**
- `UnsavedBufferWorkspace` (NEW): every `Untitled` tab is exposed to the language server as
  `untitled.<ext>` (extension resolved from the content) inside one per-session temp directory that also holds
  `compile_flags.txt`, so clangd / pyright / the Dart server analyze it exactly like a saved file — real
  diagnostics, hover and completion before Save. Nothing is written for the buffer itself (`didOpen` carries
  the text), the directory is removed on dispose, and a failed temp directory falls back to `LSP: Off` with a
  tooltip.
**Fixed:**
- `compile_flags.txt` was written with a `#` comment header and a one-line `-isysroot <path>`. clangd has **no
  comment syntax** there: the comment lines became compiler arguments, the command broke, the SDK headers were
  lost and a correct C++ file reported 21 errors (C: 3). The file is now one argument per line, is skipped when
  the SDK path is unknown, and a file this app generated in the old format is repaired (`upgraded`). Verified
  against the real clangd: 21 → 0 (C++) and 3 → 0 (C).
- Invented diagnostics for unsaved buffers (clangd missing headers, Dart's "file name isn't
  lower_case_with_underscores") are gone with the virtual workspace above.
**Changed:** the blue Console guide lines dropped from w600 to w500 (w600 was too heavy).
**Docs:** CHANGELOG `[1.4.3]`, README (LSP + compile_flags notes, version refs), ARCHITECTURE (service table +
compile_flags format rule), AGENTS (Rule 12 notes + file structure), RELEASE.md, `docs/RELEASE_NOTES_1.4.3.md`.
**Release:** version `1.4.3+9`, tag `v1.4.3`, GitHub release **Classic Code Editor v1.4.3** with the universal
DMG. `flutter analyze` clean, **368 tests pass / 8 opt-in skipped**.

### TASK-054: Replacing a saved `.s` buffer with another language no longer runs it as Assembly
**Phase:** 24
**Status:** ✅ DONE (no version bump — bugfix, not a release)
**Reported:** an ARM64 assembly tab's content was replaced with a Dart program; the language logo stayed
`ASM`, and Run compiled the Dart text as assembly (`main.s`, `error: invalid operand`,
`unrecognized instruction mnemonic`, `[Compilation failed with code 1]`).

**Root cause (verified, not a guess):** for a buffer that has a real path, `LanguageConfig.fromPathOrContent`
returns the **extension match and never sniffs the content** — by design, so a `.h` file is not re-guessed on
every keystroke. Three consumers therefore all follow the stale `.s` name:
- `LanguageRunnerService.resolveLanguage` → runs `clang … main.s` (the console above),
- `MultiLanguageHighlighter.createController` → assembly grammar (wrong colors),
- `PanelLayout._detectLanguageExt()` → the `ASM` logo (path only, never content).
Measured: `fromPathOrContent(null, dartSource)` → Dart, `fromPathOrContent('Untitled', …)` → Dart,
`fromPathOrContent('/tmp/main.s', dartSource)` → **ARM64 Assembly**.
**Not** a sniffing bug: the content sniffer handles this exact program correctly once the path is null.

**Workaround today:** set the toolbar language dropdown from `Auto` to `Dart` (or `Save As` a `.dart` file) —
`resolveLanguage` honours an explicit selection before any extension.

**Resolved (safe variant):** `LanguageConfig.resolve(filePath, content, preferredLanguage:)` is now the one
resolver and returns a `LanguageResolution` carrying **both** the language and a `mismatch` (`null` when none).
The extension stays authoritative and an explicit toolbar selection still wins; a mismatch is reported only for a
recognised extension and an unambiguous signal (Dart: `import 'dart:` / `import 'package:` / a `void main(` line;
Python: a `def ` line or `import sys` / `import os` / `from … import` with no `{`/`;` line ending in the first 20
lines; C/C++: `#include <` together with `int main(`), and never when the content is plausible for the extension
(`#include` in `.s`, C++ markers in `.c`, or the extension's own language). Two different signals at once means
"no mismatch". `LanguageRunnerService.runCode()` refuses such a buffer before spawning anything — it clears the
Console, prints one line (`main.s looks like Dart, not ARM64 Assembly. Use Save As with a .dart extension, or
choose Dart in the language dropdown.`) and stays idle (`isRunning == false`); the Debug button answers the same
way through the same resolver, as do `MultiLanguageHighlighter.createController` and
`PanelLayout._detectLanguageExt` (so colors and logo can never disagree with Run/Debug). Untitled buffers and
paths with no recognised extension keep today's sniffing.

### TASK-055: ✅ DONE — a fresh install opens with the ARM64 sample instead of an empty editor
**Phase:** 24
**Status:** ✅ DONE (no version bump — bugfix, not a release cut)
**Reported:** after installing the app and opening it, the editor already contains
`samples/array_sum_arm64.s`; it should start empty.

**Root cause (verified):** no sample is bundled and no code opens one — `find` over the release
`Classic Code Editor.app` finds no `.s` file, and `pubspec.yaml` ships no sample asset. The text comes from
**session restore**: `IDEShell._restoreSession()` replays `session.json` from
`~/Library/Application Support/com.moradzadeh67.classicCodeEditor/`, and the app-support folder is shared by
every build (dev `flutter run` and the DMG app use the same bundle id). Measured on this Mac:
```json
{"openPaths":["/Users/reza/Developer/classic_code_editor/samples/array_sum_arm64.s"],
 "activePath":"/Users/reza/Developer/classic_code_editor/samples/array_sum_arm64.s", …}
```
So a re-install on a machine that ever ran the app restores the last tab; only a machine that never ran it
starts empty. The same mechanism is why the sample's tab appears with the `ASM` logo immediately.

**Options (owner pick):**
1. First-launch flag (`hasLaunched` in `editor_settings.json`) → the first launch of a build opens an empty
   editor and only later launches restore tabs;
2. Scope/clear `session.json` when the build number changes (`CFBundleShortVersionString`), so an update starts
   clean while a plain restart still restores;
3. Ignore restored paths that are outside the current project root (the sample lives in the developer's repo,
   not in a user folder);
4. A `View`/`File` preference "Restore tabs on launch" (default off) — most explicit, most UI work.
**Recommendation:** (1) + (3): a genuinely fresh install is empty, and a stale path from another machine/build
can never reopen. Keep the recent-files list (it is a separate, useful feature).

**Resolution:** resolved by always starting empty; tab restore was removed.
- A first attempt added an opt-in `View > Restore Tabs on Launch` preference, but the toggle did not work in
  manual testing and the owner only wants a clean empty start. The setting (`restoreTabsOnLaunch` in
  `editor_settings.json`), its View-menu row and `SessionService.pathsToRestore()` are gone again.
- `IDEShell._restoreSession()` now never replays tabs: it reopens only the File Explorer's folder (when it still
  exists) and then calls `FileService.createNewFile()`, so every launch shows exactly one empty **Untitled** tab.
- `session.json` is still written (open paths + MRU list) and still read, so an older file that contains
  `openPaths`/`activePath` loads without error and simply has no effect; the recent-files list is untouched.
- Test: `test/ui/shell/launch_empty_editor_test.dart` seeds a session with `openPaths` and asserts the shell opens
  no tab from it and shows one empty Untitled buffer; the explorer-folder and recent-files tests are unchanged.

### TASK-056: Fix stale / false diagnostics — active-document source of truth
**Phase:** 24
**Status:** ✅ DONE (no version bump — bugfix, not a release)
**Symptoms:** (a) healthy code sometimes shows a phantom error + warnings; (b) after deleting ALL code in a file the error/warning counts do not return to zero.

**Step A — Root causes confirmed (verified from code; not guessed):**
1. `PanelLayout._mergedDiagnostics` / `RetroStatusBar`: fallback triggered by `lspService.isConnected` (not by whether an active document exists) — so an empty LSP result was treated the same as "no server" and replaced with `AnalyzerService.diagnostics`, which is stale because `analyzeFile` is one-shot and never cleared on content change.
2. `LspService.updateFile`: skipped when `_documentContents[uri] == content` (even if the document changed back), had no document version tracking, and never debounced `didChange`; an empty document (`''`) was sent only when different, so deleting all text often never reached the server.
3. `LspService._handlePublishDiagnostics`: stored all diagnostics in `_diagnosticsByUri` keyed by URI with no version check and no active-document filter — a late `publishDiagnostics` for any file replaced the visible list.
4. `AnalyzerService`: no `clearDiagnostics()` called when file content changed or tab closed; `ide_shell.dart` only cleared on `path != _lastAnalyzedPath` (path change), not on text change.

**Step B — Fix (smallest matching change):**
- New `diagostics_source.dart`: single `resolveDiagnostics({lsp, analyzer})` that picks LSP when `isConnected && activeDocumentPath != null` (even when the LSP list is empty — authoritative), else Analyzer. Both `PanelLayout` and `RetroStatusBar` use it.
- `LspService`: per-document `Map<String, List<Diagnostic>>` retained; added `_activeUri`; `openFile`/`updateFile` send incrementing `version`; `_handlePublishDiagnostics` drops URIs not in `_documentVersions` and drops `version < current`; `closeDocument` clears the document's list and resets `_activeUri`; `updateFile` sends immediately for `content.isEmpty`; debounced by 250 ms (`Timer`); flushed by save/run via `_flushPendingDocumentChange()` in `ide_shell.dart`; `openFile` announces `_safeNotify()` so empty result is visible immediately.
- `ide_shell.dart`: `_onFileServiceChanged()` clears `AnalyzerService` when path/content differs from snapshot; `_syncLanguageServer()` debounces `updateFile`; `_flushPendingDocumentChange()` before save/run; `clearConsole()` preserved (not mixed with output).
- `LspService`: kept original `diagnostics` / `errorCount` / `warningCount` (global aggregate for backward compatibility); added `activeDiagnostics` / `activeErrorCount` / `activeWarningCount` / `activeDocumentPath` for the active document only.
- Tests added to `test/services/lsp_service_test.dart`: "a valid empty LSP list does not fall back to AnalyzerService" + "a stale-version publishDiagnostics is dropped" (11 pass / 0 fail).

**Verified:** `flutter analyze` clean; `flutter test` all green; real server probe (`clangd` / `dart language-server`) confirmed empty-document `version=2` answer clears counts and stale version-1 publish is dropped.

**Not reproduced / not needed:** debugger, gutter, font metrics, syntax colors, compile_flags/untitled-buffer work untouched (explicitly excluded by rules).

### TASK-057: Open autocomplete on trigger characters and from first typed character
**Phase:** 24
**Status:** ✅ DONE

**Requirements (from user prompt):**
1. `LspService` reads `capabilities.completionProvider.triggerCharacters` from `initialize` response; stored with default `['.']`; `parseTriggerCharacters` test seam added.
2. Editor trigger logic (`CompletionFilter.decide`) fires immediately (`triggerKind=2`, `triggerCharacter` set) on server trigger chars (`.` / server-advertised); debounced (`triggerKind=1`) when an identifier prefix reaches `minimumPrefixLength`. 
3. LSP connected → `minimumPrefixLength = 1`; LSP not connected → `offlineMinimumPrefixLength = 3`. Existing debounce / stale-response / out-of-focus preserved.
4. Offline fallback list keeps existing 3-char minimum unchanged.
5. Skip whitespace / closing bracket contexts (`_endsWithNonTrigger` logic replaced by `CompletionFilter.decide`; whitespace words have length < min, closing brackets don't match word); if editor already knows comment/string, skip (editor's existing token-class check not altered; no new logic needed because `isTriggering` already relies on word/prefix only and the editor does not expose comment/state to filter).

**Tests added:** `test/utils/completion_filter_test.dart` — `decide()` cases (`.` trigger, `a` prefix, whitespace skip, closing-bracket skip, offline single/two/three-letter, server-advertised trigger chars) + `parseTriggerCharacters` (default, list read, non-string ignored, empty falls back).

**Verified:** `flutter analyze` clean (0 errors); `flutter test test/utils/completion_filter_test.dart` 19 pass.

### TASK-058: Manual "Trigger Completion" command (Ctrl+Space / Edit menu / About shortcuts)
**Phase:** 24
**Status:** ✅ DONE

**Requirements:**
1. `CodeEditorPanel.triggerCompletion()` — public method calling same code path as automatic triggering but with `triggerKind=1` (Invoked), ignoring minimum-prefix/debounce rules. If caret is on empty prefix it still requests.
2. `RetroMenuBar`: `Edit > "Trigger Completion"` item (`value: 'trigger_completion'`, label: 'Trigger Completion', shortcut: 'Ctrl + Space'), wired through `onTriggerCompletion` callback.
3. `IDEShell`: keyboard listener handles `LogicalKeyboardKey.space` + `isControlOrMeta` (`isControlOrMeta` covers both platforms) and calls `_editorKey.currentState?.triggerCompletion()`.
4. If popup already open, `triggerCompletion()` refreshes it (same `requestId` increment / `setState` flow as automatic path); if closed, opens it.
5. `retro_about_dialog.dart`: 'Ctrl + Space / Cmd + Space' added to `_buildShortcutsTab` shortcuts list.
6. `README.md`: added to keyboard shortcuts section.

**Tests added:** `test/ui/editor/code_editor_panel_test.dart` — `triggerCompletion() opens popup with empty prefix (manual trigger)` (10 existing + 1 new = 11 pass for that file). `flutter test` full suite passes.

**Verified:** `flutter analyze` clean (2 info-only null-aware lint comments, 0 errors); full `flutter test` 383 pass (including new widget test).

### TASK-059: Accept selected completion with Tab (same as Enter)
**Phase:** 24
**Status:** ✅ DONE

**Requirements:** When popup visible, `Tab` calls `_acceptSelected()` same as `Enter`; when hidden, `Tab` lets Flutter's default indentation work (ignored event).

**Changes:** `_handleKeyEvent()` added `LogicalKeyboardKey.tab` branch; `README.md` updated (`Enter` / `Tab`); `About` already has `Enter / Tab`.

**Tests:** `test/ui/editor/code_editor_panel_test.dart` — 'Tab accepts selected completion when popup is visible' + 'Tab keeps current behavior (indent) when popup is hidden' (both pass).

**Verified:** `flutter analyze` clean; full `flutter test` 385 pass.

### TASK-060: Correct caret placement after accepting a completion (function calls and server snippets)
**Phase:** 24
**Status:** ✅ DONE

**Requirements:**
1. `snippet_expander.dart`: pure helper that expands LSP snippet syntax (`$0`, `$1`, `${1:default}`, `$$`). Multi-line: prefix new lines with current indentation.
2. When item `insertTextFormat == 2`, expand `insertText` through expander; caret at first tab stop (`$1` before `$2`, before `$0`); if none, at `$0`; if none, at end.
3. When item is callable (`kind` = method/function/constructor = 2/3/4/5/6/22) and text doesn't already contain `(`, insert `()` with caret between parens; skip if next char is `(`.
4. Keep `textEdit` behavior (replace range) unchanged.

**Changes:** `lib/utils/snippet_expander.dart` (new); `lib/models/lsp_models.dart` (+`insertTextFormat`); `lib/services/lsp_service.dart` (parse `insertTextFormat`); `lib/ui/editor/code_editor_panel.dart` (`_acceptSelected()` now uses expander + callable logic + `_currentLineIndent()`); `README.md` updated (`Enter` / `Tab` for autocomplete).

**Tests:** `test/utils/snippet_expander_test.dart` (7 tests — plain, $0, $1, ${1:default}, same-index, escaped $, multi-line+indent); `test/ui/editor/code_editor_panel_test.dart` — callable method test (`accepting a callable method inserts paren pair with caret inside`).

**Verified:** `flutter analyze` clean (0 errors); full `flutter test` 386 pass.

### TASK-061: Improve completion ranking (CompletionFilter) — match tiers, MRU, sortText
**Phase:** 24
**Status:** ✅ DONE

**Requirements:**
1. Keep current filtering (`startsWith` case-insensitive). Change only ranking order:
   a. tier: exact case-sensitive prefix (1) < case-insensitive prefix (2) < word-start/camelCase (3) < subsequence (4)
   b. recently accepted first (in-memory MRU)
   c. server `sortText` (fall back to label)
   d. label alphabetical
2. MRU: `Map<String,int>` label → counter, capped at 200 (drop oldest, lowest counter), session-only.
3. Pure helper/class in `lib/utils/completion_filter.dart`. No UI changes.

**Changes:** `lib/utils/completion_filter.dart` (+`_CompletionMru`, `recordCompletion()`, `_matchTier()`, `_isSubsequence()`, updated `filter()` ranking); `lib/models/lsp_models.dart` (+`sortText`); `lib/services/lsp_service.dart` (parse `sortText`); `lib/ui/editor/code_editor_panel.dart` (`_acceptSelected()` calls `recordCompletion()`); `CHANGELOG.md` updated.

**Tests:** `test/utils/completion_filter_test.dart` — ranking tier test + MRU move-up test + MRU cap-200 test (all pass). Full suite: 397 pass, 0 fail.

**Verified:** `flutter analyze` clean; full `flutter test` 397 pass.

### TASK-062: Built-in Dart/Flutter snippets in the completion list
**Phase:** 24
**Status:** ✅ DONE

**Requirements:**
1. New `lib/utils/dart_snippets.dart` with a const list of snippets (prefix, label, description, LSP-syntax body) — exactly 8: `stless`, `stful`, `main`, `fori`, `forin`, `try`, `init`, `dispose`.
2. Append matching snippets in the completion pipeline for Dart files only, both with an LSP server and offline, kind = Snippet (15).
3. Accepting a snippet expands it through `SnippetExpander` with the current line's indentation.
4. No snippets for other languages, and none after member access (`.`).

**Changes:** `lib/utils/dart_snippets.dart` (new: `DartSnippet`, `dartSnippets`, `snippetCompletions()`, `mergeSnippets()`); `lib/ui/editor/code_editor_panel.dart` (both completion paths — `_requestCompletion()` and `_requestCompletionWithTrigger()` — now fall back to the offline list when the item pool is empty, then merge snippets, then filter); `CHANGELOG.md` updated.

**Tests:** `test/utils/dart_snippets_test.dart` (8 tests — prefix match case-insensitive, empty prefix, snippet kind/format, non-Dart excluded, `.` excluded, `stless` expansion + caret on class name, `fori` expansion + first tab stop, `mergeSnippets` dedupe); `test/ui/editor/code_editor_panel_test.dart` — `typing stless and pressing Enter inserts a StatelessWidget snippet`.

**Verified:** `flutter analyze` clean; full `flutter test` passing.

### TASK-063: Completion documentation panel (completionItem/resolve)
**Phase:** 24
**Status:** ✅ DONE

**Requirements:**
1. `LspService` stores `completionProvider.resolveProvider` and sends `completionItem/resolve` only when true; each item keeps its original JSON (including `data`) so it can be sent back unchanged.
2. Selected row change → 150 ms debounce → resolve; a stale answer is ignored; results cached per item for the popup's lifetime.
3. Documentation may be a String or `MarkupContent {kind, value}`; rendered as plain text (backticks, `**`, link targets, heading markers stripped; line breaks kept; 12 lines then `…`).
4. Retro sunken panel, theme colours, `maxWidth` 320, right of the list (below when there is no horizontal room), hidden without documentation, no focus or keyboard changes.
5. Resolve unsupported/failed → fall back to the item's own `documentation`, else nothing.

**Changes:** `lib/models/lsp_models.dart` (`CompletionTextEdit`, `ResolvedCompletionItem`, `CompletionItem.documentation`/`additionalTextEdits`/`raw`/`needsResolve`); `lib/services/lsp_service.dart` (`parseCompletionResolveProvider`, `parseDocumentation`, `parseTextEdits`, `resolveCompletionItem()`, `supportsCompletionResolve`, `debugSetCompletionResolveProvider()`); `lib/utils/completion_docs.dart` (new); `lib/ui/editor/completion_doc_panel.dart` (new); `lib/ui/editor/autocomplete_popup.dart` (`documentation` parameter, right/below placement); `lib/ui/editor/code_editor_panel.dart` (150 ms doc debounce, stale-response guard, per-popup resolve cache, fallback docs); `CHANGELOG.md` updated.

**Tests:** `test/utils/completion_docs_test.dart` (6 — inline code/bold/links, headings + line breaks, fenced code, 12-line truncation, plain text, empty); `test/services/lsp_service_test.dart` — resolve group (5 — capability parse, String/MarkupContent docs, no call without capability, raw item echoed back + docs/import parsed, null answer); `test/ui/editor/code_editor_panel_test.dart` — 5 widget tests (docs after pause + follows selection, stale answer ignored, auto-import insertion, no panel without docs, fallback to item documentation).

**Verified:** `flutter analyze` clean; full `flutter test` passing.

### TASK-064: Useful Dart LSP completion options (verified, then enabled)
**Phase:** 24
**Status:** ✅ DONE

**Step A — probe findings** (`tool/probe_dart_completion_options.dart`, installed Dart SDK 3.13.2 at
`/Users/reza/dev/flutter_sdk/bin/cache/dart-sdk/bin/dart`, scratch package in a temp dir so the file is
outside this repo's `tool/**` analysis exclusion):
- Server advertises `completionProvider = {completionItem: {labelDetailsSupport: true}, resolveProvider: true, triggerCharacters: [".", "=", "(", "$", "\"", "'", "{", "/", ":"]}`.
- `workspace.applyEdit` is the gate for unimported symbols: with `applyEdit: false`, typing `Timer` (no `dart:async` import) returned 2 unrelated items; with `applyEdit: true` + `initializationOptions.suggestFromUnimportedLibraries: true`, `Timer`, `Uint8List`, `Random` and `StreamController` all appeared.
- `suggestFromUnimportedLibraries: false` (with `applyEdit: true`) removed them again → the option is honoured.
- The completion list carries **no** `additionalTextEdits`; `completionItem/resolve` on `Timer` returned
  `additionalTextEdits: [{newText: "import 'dart:async';\n\n", range: 0:0–0:0}]`, `detail: "Auto import from 'dart:async'"` and the full dartdoc → resolve is required for the auto-import.
- `dart.enableSnippets: false` via `workspace/configuration` removed all kind-15 items (`for`, `for in`); with `true`/unset they are present → the setting is honoured and defaults to on.
- `dart.completeFunctionCalls: true` produced no observable change (`print` label stayed `print(…)`); the server default is already on. It is therefore **not** sent — the caret task's `()` logic stays the only paren source.

**Step B — changes:**
1. `LspServerSpec.dart.initializationOptions = {'suggestFromUnimportedLibraries': true}` (other specs untouched).
2. `LspService` now advertises `workspace.applyEdit` and `workspace.configuration`; answers `workspace/configuration` with `{'enableSnippets': true}` for the Dart spec only (other servers keep the previous empty answer) and leaves `completeFunctionCalls` alone.
3. Accepting an item applies `additionalTextEdits` (from the resolved item, else the list item) together with the main insertion: LSP ranges → offsets, edits applied bottom-up, caret shifted by every edit above it (`lib/utils/completion_edit_applier.dart`).
4. LSP `CompletionItemKind` 15 now maps to `snippet` (was `module`), so server snippets reach the existing `SnippetExpander`; server snippets themselves are unchanged/default-on.

**Tests:** `test/utils/completion_edit_applier_test.dart` (6 — line/character mapping, clamping, import-above-the-caret caret shift with fixed LSP-shaped input, multi-edit bottom-up, no edits, invalid edit ignored); `test/services/lsp_server_spec_test.dart` (+1 — only Dart asks for unimported libraries); `test/services/lsp_service_test.dart` (+resolve group above); `test/ui/editor/code_editor_panel_test.dart` — `accepting an auto-import item inserts the import above` (document gains `import 'dart:async';` and the caret stays after `Timer`).

**Verified:** `flutter analyze` clean; full `flutter test` passing.

### TASK-065: Answer `workspace/applyEdit` with a spec-shaped result
**Phase:** 24
**Status:** ✅ DONE

**Requirement:** The client advertises `workspace.applyEdit` (the Dart server needs it before it offers completions from unimported libraries), but every server-initiated request other than `workspace/configuration` was answered with `result: null`. The LSP spec requires an `ApplyWorkspaceEditResult` object for `workspace/applyEdit`.

**Changes:** `lib/services/lsp_service.dart` — new `applyEditResult()` (static, unit-testable) returning `{'applied': false, 'failureReason': 'not supported by this client'}`; `_handleMessage` now sends that object for `workspace/applyEdit` and keeps the existing `null` answer for any other server request. The edit itself is deliberately **not** applied: accepting a completion already applies the item's `additionalTextEdits` in the editor, and the advertised capability is kept unchanged so unimported-library completions keep working.

**Tests:** `test/services/lsp_service_test.dart` — one unit test asserting the exact response shape (`applied` false, `failureReason` text).

**Verified:** `flutter analyze` clean; full `flutter test` passing.

### TASK-066: Sync the document before position-based requests (-32004 / auto-import in Untitled buffers)
**Phase:** 24
**Status:** ✅ DONE

**Problem:** the debounced `didChange` lived in `ide_shell` (250 ms), so a completion / `completionItem/resolve` / hover request for the newest text could reach the server while it still had the previous version → `[LSP] request failed: code -32004, invalid line number`, and `Timer` in an Untitled Dart buffer never offered its `dart:async` import.

**Changes:**
1. The debounce moved into `LspService.updateFile` (same 250 ms), which also makes it the service's own pending state. `_ensureSynced(uri)` is the one helper that flushes that pending change and completes after the notification is written; it is called first by `requestCompletion`, `resolveCompletionItem(item, filePath:)` and `requestHover`. (Signature help does not exist in this client yet, so there is nothing to call it from.)
2. `resolveCompletionItem` records the document version it resolved against (`ResolvedCompletionItem.documentVersion`); the editor applies `additionalTextEdits` only while `LspService.documentVersion(path)` still equals it, otherwise the auto-import is skipped instead of corrupting text.
3. A `-32004` answer now prints one line per method + document: method, line, character, document version and the server message (`_reportRequestError`, `_requestErrors` context map).
4. `ide_shell` no longer keeps its own timer/pending fields: `updateFile` is called on every change (debounced inside the service), empty buffers are flushed at once, and Run/Save flush through `flushPendingChange`.

**Probe (real Dart server 3.13.2, `tool/probe_untitled_import.dart`), virtual `untitled.dart` in a temp workspace:**

| scenario | `Timer` in list | resolve `additionalTextEdits` |
|---|---|---|
| A. bare temp dir (`compile_flags.txt` only), `rootUri` = temp dir | **yes** (9 items) | `import 'dart:async';\n\n` (0:0) |
| B. A + `pubspec.yaml` + `dart pub get` | yes (9 items) | `import 'dart:async';\n\n` (0:0) |
| C. bare temp dir, `rootUri` = repository (app's workspaceRoot) | no (2 unrelated items) | — |
| D. C + temp dir added via `workspace/didChangeWorkspaceFolders` | **yes** (9 items) | `import 'dart:async';\n\n` (0:0) |
| E. D + pubspec | yes (9 items) | same |

**Conclusion:** the temp workspace does **not** need a `pubspec.yaml` — `compile_flags.txt` plus registering the temp directory as a workspace folder (which `_ensureWorkspaceFolder` already does in `openFile`, before `didOpen`) is enough. Scenario C is what the request looked like before the folder registration/debounce fixes could take effect.

**Tests:** `test/services/lsp_service_test.dart` — new group (3): pending `didChange` is sent before `completion`; before `completionItem/resolve` (plus the version recorded on the resolved item); an unchanged document sends no extra `didChange`. `test/ui/editor/code_editor_panel_test.dart` keeps the auto-import insertion test green.

**Verified:** `flutter analyze` clean; full `flutter test` passing.

### TASK-067: Tab/Shift+Tab belong to the editor
**Phase:** 24
**Status:** ✅ DONE

**Problem:** with the popup hidden the Tab key returned `KeyEventResult.ignored`, so Flutter's default focus traversal moved focus out of the `TextField` and the caret disappeared.

**Changes:** `_handleKeyEvent` now always returns `handled` for Tab. With the popup open it accepts the selected item (same path as Enter); otherwise `_handleTabPressed` inserts two spaces at the caret, indents every line of a multi-line selection, and Shift+Tab outdents those lines by up to two spaces (one `\t` or up to two spaces per line, selection offsets adjusted). Enter, Esc, arrows and the closing-bracket logic are untouched.

**Tests:** four widget tests in `test/ui/editor/code_editor_panel_test.dart` — Tab inserts two spaces and the editor keeps `hasPrimaryFocus`; Shift+Tab outdents `    four` to `  four`; Tab indents both lines of a selection; the pre-existing "Tab accepts selected completion" test still passes.

**Verified:** `flutter analyze` clean; full `flutter test` passing.

### TASK-068: Parentheses for function/method completions
**Phase:** 24
**Status:** ✅ DONE

**Changes:** `CompletionItem.kindInt` now keeps the raw LSP `CompletionItemKind` (plus `detail`/`insertText`/`insertTextFormat` as before); the accept logic moved into a pure helper, `lib/utils/completion_insert.dart` (`buildCompletionInsertion`): a plain item whose raw kind is 2/3/4 gets `()` with the caret between unless the text already has `(`, the document already has `(` after the caret, or the item is a snippet (the server's snippet is authoritative — `setState` arrives as a snippet with its own parentheses). Built-in snippets now carry `kindInt: 15`. `print`/`setState` log their raw payload once per session.

**What the server actually sends (probe `tool/probe_print_setstate_items.dart`, Flutter scratch package):**

| label | kind | insertText | insertTextFormat | textEdit.newText | detail |
|---|---|---|---|---|---|
| `print(…)` (`filterText: print`) | 3 | — | — | `print` | `(Object? object) → void` |
| `setState(() {});` (`filterText: setState`) | 2 | — | 2 | `setState(() {\n      $0\n    });` | `(void Function() fn) → void` |

So `print` needs the pair added by the client (kind 3, no parentheses anywhere) while `setState` is a snippet that already contains them and must not get another pair.

**Tests:** `test/utils/completion_insert_test.dart` (11): table for `print`, `setState`, a field, a class, an existing `(` after the caret, text that already has `(`, snippet with parentheses, snippet without, plus kind-name fallback, kinds 3/4, snippet indentation. Existing widget accept tests stay green.

**Verified:** `flutter analyze` clean; full `flutter test` passing.

### TASK-069: Completion popup and doc panel anchored inside the editor
**Phase:** 24
**Status:** ✅ DONE

**Problem:** `AutocompletePopup` was a `Positioned` child of the editor Stack but received a **global** caret offset, and the doc panel decided "right or below" from the window width. The list appeared shifted by the panel's global origin and its lower rows could be hidden under the Console.

**Changes:** `CodeEditorPanelState` now has `_editorStackKey`; `_caretAnchorRect()` converts the renderer's caret rect into Stack-local coordinates and `_editorBounds()` supplies the Stack's size. `AutocompletePopup` takes `anchor` + `bounds` instead of `position` and computes everything with `_CompletionPlacement` (pure geometry): left clamped inside the editor, below the caret, flipped above when below does not fit, otherwise the larger side with a scrolling list; the doc panel goes right, else left, else below/above, always inside the bounds. The popup is a `Positioned.fill` Stack with `Clip.hardEdge`, so nothing can paint outside the editor. Gutter, line height and `EditorMetrics` untouched.

**Tests:** two widget tests in `test/ui/editor/code_editor_panel_test.dart` — a 160 px-tall editor with the caret on the last line puts the list above the caret and inside the panel; a 700 px editor with the caret near the right edge puts the doc panel left of the list and inside the panel.

**Verified:** `flutter analyze` clean; full `flutter test` passing.

### TASK-070: "Trigger Completion" that actually works
**Phase:** 24
**Status:** ✅ DONE

**Problems:** macOS consumes `Cmd+Space` (input-source switch), the shell's key handler tested `isControlOrMeta` *before* the completion branch (so Ctrl+Space fell into the zoom branch and did nothing), and the menu callback could not reopen the popup because the menu had taken the focus.

**Changes:**
1. New main shortcut **Ctrl+Shift+Space**; Ctrl+Space stays bound. The completion branch now runs before the zoom branch and checks `HardwareKeyboard.instance.isControlPressed`, so Cmd+Space is no longer bound. Menu label and About shortcuts tab show `Ctrl + Shift + Space`; README updated.
2. Edit > Trigger Completion calls `CodeEditorPanelState.triggerCompletionFromCommand()`, which restores the editor's focus and, after the next frame (scheduled explicitly, since an idle editor has no frame pending), opens completion at the last known caret.
3. With a connected LSP, an empty server answer now means an empty list: no offline fallback and no error. The offline keyword list is still used when no server is attached.

**Tests:** two widget tests — the command refocuses an unfocused editor (primary focus restored, `triggerKind = 1`, popup visible) and an empty server answer shows no popup and no exception.

**Verified:** `flutter analyze` clean; full `flutter test` passing.

### TASK-071: Documentation panel after 2 s idle — and why it never appeared for an Untitled buffer
**Phase:** 24
**Status:** ✅ DONE

**Cause found (probe `tool/probe_untitled_resolve_docs.dart`):** the panel was not a timing problem at all — for an Untitled tab the editor asked the server about the document path `Untitled` (the tab's display name), while the server has that buffer open under its virtual temp path (`.../untitled.dart`), so completion returned 0 items and the list shown was the offline keyword/token fallback with no `raw` JSON to resolve; the same probe resolves `print`, `List` and `DateTime` on the open document and gets `documentation` (538 / 3974 / 4304 chars) with `detail` only as the signature (`(Object? object) → void`), i.e. the server sends the text in `documentation`, never in `detail` alone.

**Changes:** `CodeEditorPanelState._lspDocumentPath` (the service's `activeDocumentPath`, falling back to the tab path) is now used for completion and `completionItem/resolve`, so Untitled buffers talk to the document the server really has open. (Hover was left untouched: it does not feed the panel.) The doc pipeline was split into two clocks: resolve after the existing 150 ms debounce (so docs and `additionalTextEdits` are cached before an accept — accept unchanged), display after `kCompletionDocPanelDelay` = 2 s. `_hideCompletionDoc()` cancels both timers, invalidates pending answers and hides the panel immediately on any selection change, key press or popup close. Documentation resolves from `documentation`, then the resolved `detail`, then the item's own `documentation`. A `[completion-doc] "<label>" resolved=… documentation=… detail=…` line is printed once per resolved item.

**Tests:** `test/ui/editor/code_editor_panel_test.dart` — panel absent at 1.9 s and present at 2.0 s idle (plus selection change hides it and restarts the clock); a key press hides it and restarts the clock; `detail` fallback; and an Untitled buffer requests completion/resolve with the virtual `.../untitled.dart` path instead of `Untitled`. Previous doc-panel tests updated for the new delay.

**Verified:** `flutter analyze` clean; full `flutter test` passing (454 pass, 8 skipped).

### TASK-072: Colorful scheme: own colors for operators, curly braces and square brackets
**Phase:** 24
**Status:** ✅ DONE

**Changes:** in the Colorful scheme only, split the shared bracket/punctuation category into three — parentheses keep `punctuation` (`#031CFC`, unchanged), while `{` `}` and `[` `]` now resolve to new `curlyBrace` / `squareBracket` categories via the patched single-character rules in `MultiLanguageHighlighter.patchSymbolModes()` (applied to Dart, C, C++, Python and the ARM64 grammar, so the split is consistent for all five languages and survives inside Python/C f-string/interpolation substitution). Named constants `colorfulOperatorColor = #687d01`, `colorfulCurlyBraceColor = #1e64d8` and `colorfulSquareBracketColor = #00796f` hold the Colorful accents in one place; Standard maps the new categories onto the old bracket color so it stays byte-for-byte identical.

**Tests:** new `test/utils/colorful_syntax_colors_test.dart` paints the three sample lines through the real `SpanBuilder` path and asserts operators `#687d01`, braces `#1e64d8`, square brackets `#00796f`, parentheses still `#031CFC` (Dart, Python, C), that Standard stays on `#031CFC`/`#00BF69`, and that text inside plain strings and comments is never recolored. One existing assertion in `asm_syntax_colors_test.dart` was updated to the new category (still `bracketColor` there) — no test was weakened.

**Note:** the task brief listed `#408fff` / `#06baab` in the "verify manually" sentence but `#1e64d8` / `#00796f` in the NEW COLORS block; the NEW COLORS block was followed.

**Verified:** `flutter analyze` clean; full `flutter test` passing (454 pass, 8 skipped).

### TASK-073: Editor surface `#fbfbf9` for every theme, grey Colorful comments
**Phase:** 24
**Status:** ✅ DONE

**Changes:** the code surface moved from `#E8F1FF` to `#fbfbf9` in all four themes and both syntax schemes, and now lives in one named constant — `kEditorBackgroundColor` in `lib/services/theme_service.dart` — which every `ThemeColorsData` and therefore every `editorBackground` reader (editor container, empty-editor message, tab bar, hover tooltip, completion popup, doc panel, About/Go-to-Line fields) picks up. In the Colorful scheme only, comments moved from `#596E48` to `#666666` (new `colorfulCommentColor`, still italic); Standard is byte-for-byte identical.

**Untouched on purpose:** everything tuned against the old surface — current-line band (`colors.selection` at alpha 0.14 fill + 0.45 hairline: `#316AC5` / `#A08035` / `#1B3260` / `#000080`), editor selection `#000080` + `#FFFFFF`, paused line `#FFF0A0` / `#E9D9A5` / `#DCDCA8` / `#DCDCA8`, popup/doc-panel/hover borders and backgrounds (they inherit `kEditorBackgroundColor`), and every other token color.

**Docs:** ARCHITECTURE (four theme blocks, the shared-surface note, palette comment row), README (theme table, syntax bullet), `docs/RETRO_DESIGN.md`, and one CHANGELOG `[Unreleased]` line.

**Tests:** no new tests; no assertion pinned the old values (the Standard comment assertion `#596E48` still holds). `flutter analyze` clean; full `flutter test` passing (460 pass, 8 skipped).


### TASK-074: The editor surface is the console surface — and why it is one constant
**Phase:** 24
**Status:** ✅ DONE

**What was tried and reverted:** binding `editorBackground` to each theme's `panel` color (`#ECE9D8` / `#DFCD9B` / `#C0C0C0` / `#8FB8B8`) looked wrong and made the gutter disappear, because the gutter already paints `editorLineNumberBg` with those same three values (`#ECE9D8` / `#DFCD9B` / `#C0C0C0`) and has no separator line of its own — editor and gutter became one flat block. Reverted to the single shared `kEditorBackgroundColor`; the gutter colors are untouched and visible again.

**What stayed:** the editor surface is one constant for all four themes and both schemes — `kEditorBackgroundColor` = `#fbfbf9` — and the console's output area paints that same constant instead of a hard-coded pure `#FFFFFF`. The two panes are therefore exactly the same near-white surface; there is no second constant to drift.

**Untouched:** gutter (`editorLineNumberBg`: `#ECE9D8` / `#DFCD9B` / `#C0C0C0` / `#00A8A8`), current-line band, selection, paused line, popup/hover/doc-panel borders, the console chrome (`panel`) and the stdin bar (`#FFFFFF` while running, `#F0F0F0` when idle). Colorful strings stayed `#409175`, Colorful comments `#666666`, Standard byte-for-byte identical.

**Tests:** no new tests, no assertion pinned these values. `flutter analyze` clean; full `flutter test` passing (460 pass, 8 skipped).

### TASK-075: 2.5 px caret that blinks 300 ms on / 300 ms off — superseded by TASK-084
**Phase:** 24
**Status:** ⚠️ SUPERSEDED — the 300 ms custom overlay was removed in TASK-084 (it did not
paint in the release build); the built-in caret with `cursorWidth: 2.5` and Flutter's own
blink is used instead. Blink speed is not configurable in Flutter.

**Step A — findings:**
1. The editor is a plain Material `TextField` (`code_editor_panel.dart`, inside the editor `Stack`), not a `CodeField`, so the public `cursorWidth` and `showCursor` parameters are available; the controller is a `CodeController` and the theme/strut come from `EditorMetrics`.
2. In the installed Flutter 3.47.2 SDK the blink period is **not** configurable: `packages/flutter/lib/src/widgets/editable_text.dart` declares `const Duration _kCursorBlinkHalfPeriod = Duration(milliseconds: 500)` and only exposes it through a `@visibleForTesting` getter (`cursorBlinkInterval`). There is no `TextField`/`EditableText` parameter for it.

**Step B — implementation (historical; the overlay was removed in TASK-084):** `cursorWidth: kEditorCaretWidth` (2.5) on the field, and `showCursor: false` because the period cannot be retimed. A new `EditorCaret` stateful widget paints the caret into the editor's inner `Stack` with `Positioned` + `IgnorePointer`:
- a `Timer.periodic(kEditorCaretBlinkInterval)` (300 ms) toggles it on/off;
- `resetToken` (a counter bumped by every text change in `_onTextChanged` and every caret move in `_onCaretMoved`) makes it solid again and restarts the clock, so typing never shows a blinking-off caret;
- `active` is false without focus or with a non-collapsed selection, so no caret is painted then (and the timer stops);
- the rect is `_caretAnchorRect()` — the same live `RenderEditable` measurement used for the popup anchor — refreshed in the existing `_queueBandUpdate()` post-frame pass, which is already wired to text, caret, scroll, zoom and font-change notifications, so it follows scrolling, zoom, fonts and RTL;
- the color is `RenderEditable.cursorColor`, i.e. exactly what the built-in caret painted; the timer is cancelled in `dispose()`.

**Tests:** new `test/ui/editor/editor_caret_blink_test.dart` — visible at 0 ms, hidden at 300 ms, visible again at 600 ms, and visible immediately after a key press. `flutter analyze` clean; full `flutter test` passing (462 pass, 8 skipped). *(That test was deleted with the overlay in TASK-084: it asserted the widget's size/visibility, never the painted colour, which is why it passed while the release app showed no caret.)*

### TASK-076: Gutter separator, current-line emphasis, diagnostic markers and marker tooltip
**Phase:** 24
**Status:** ✅ DONE

**Scope guard:** the gutter's width (`EditorMetrics.gutterWidth`), row height, line-number advance and the `_rowsFromRenderer()` row model are untouched; every existing gutter alignment/baseline test passes unchanged. No change to the debugger, completion, syntax colors or `EditorMetrics`.

**Changes:**
- **Separator** — the gutter `Container` now holds a `Stack`: the existing `ListView` plus a `Positioned` 1 px pair (`borderDark`, then `borderLight`) on its right edge. It is drawn *inside* the gutter's width, so nothing moves, and it derives from the theme borders already in `ThemeColorsData`, so all four themes get it with no new palette entry.
- **Current line** — its number is bold in `colors.text`; its row tint changed from `selection @ 0.10` to `selection @ 0.14`, the exact band fill. Other numbers paint `editorLineNumberText.withValues(alpha: 0.7)`, but lines carrying a diagnostic marker (or the paused line) keep full strength.
- **Diagnostic markers** — `_diagnosticsByLine()` groups `LspService.activeDiagnostics` (the existing per-URI map; no new analysis) by 1-based line, errors sorting before warnings. The worst severity paints an 8x8 square at the inner edge — `kGutterErrorMarkerColor` `#D32F2F`, `kGutterWarningMarkerColor` `#F9A825` — appended last in the row's right-hand group so the breakpoint bullet stays to its left. Continuation rows (`gutterRows[index] == 0`) still return early, so a wrapped line has exactly one marker. `CodeEditorPanel` now listens to the `LspService` (added/replaced/removed in `initState`/`didUpdateWidget`/`dispose`), so a `publishDiagnostics` — including an empty list — and a tab switch both repaint.
- **Tooltip** — the marker is wrapped in a `MouseRegion` (hover only, no gesture handler, so the row's opaque `GestureDetector` still toggles the breakpoint). `GutterDiagnosticTooltip` paints up to three messages, errors first, each collapsed to one line and ellipsized at 60 characters, with `RetroBorder.raised` on the editor surface (the `HoverTooltip` look) and an `IgnorePointer`, so it takes neither focus nor taps.

**Tests:** new `test/ui/editor/gutter_diagnostics_test.dart` — a fake `LspService` publishes an error line, a warning line, a clean line and a 600-character line that really wraps (asserted via the gutter's own geometry); the markers are red/amber/absent/single, and all disappear when the list is cleared. Two old assertions that pinned the previous look were updated (`editor_current_line_test.dart`): gutter tint `0.10` -> `0.14` and the caret-line number colour `selection` -> `colors.text`. `flutter analyze` clean; full `flutter test` passing (463 pass, 8 skipped).

### TASK-077: Real File Explorer — lazy tree, open folder, markers of the active tab
**Phase:** 24
**Status:** ✅ DONE

**Built:**
- `lib/models/file_node.dart` — `path`, `name`, `isDirectory`, `children`, `childrenLoaded`, `expanded`, `isTruncationNotice`; pure Dart.
- `lib/services/file_explorer_service.dart` — one directory per call (children read only when a folder is expanded), folders first then case-insensitive names, dot names + `build` / `.dart_tool` / `node_modules` / `__pycache__` / `.DS_Store` hidden, `maxEntries = 2000` plus a "… N more not shown" row, `FileSystemException` → empty folder and never a crash. Also `refresh()`, `revealFile()`, `contains()` and `readFileForOpen()` (2 MB / NUL-in-first-4-KB guard). Reads are **synchronous internally** with async signatures: a `Directory.list()` future created inside a widget callback never completes under the widget test's fake clock, which made the tree untestable and could stall the UI pass.
- `lib/ui/explorer/file_explorer_panel.dart` — sunken retro panel: folder name header, ⟳ refresh, `Open Folder...` empty state, rows with disclosure triangle, language logo (`LanguageLogo`) or folder/file glyph and depth indentation, single click selects + toggles a folder, double-click opens a file through `onOpenFile`, active tab bold + tinted, parents expanded.
- Shell: `FileExplorerService` instance, `File > Open Folder...` (`Cmd+Shift+O`, bound before the plain `Cmd+O` branch) and `Close Folder`, explorer double-click → guards → `FileService.restoreFile` (the one existing open path, so an already-open file just switches tab), Console line `Not opened: binary or too large` on refusal, refresh after a save, session restore of the folder.
- `SessionService.openFolderPath` — persisted in `session.json`, restored only when the directory still exists.

**Scope:** no create / rename / delete / drag-and-drop.

**Tests:** `test/services/file_explorer_service_test.dart` (sorting, hidden names, lazy children, 2000 cap, unreadable folder, binary/oversized refusal) and `test/ui/explorer/file_explorer_panel_test.dart` (folder click expands, double-click calls the open callback, active file bold). `flutter analyze` clean; full `flutter test` passing (470 pass, 8 skipped).

### TASK-078: A `.s` file holding C/C++ is reported as C/C++, not compiled as assembly
**Phase:** 24
**Status:** ✅ DONE

**Cause:** TASK-054's blanket guard ("`#include` in an assembly file is never a mismatch") also swallowed a
real C/C++ program: `#include <iostream>` + `std::` was handed to `clang -arch arm64` as assembly and failed
with `'iostream' file not found`.

**Fix (resolver only):** `_assemblyMismatch()` replaces that guard for `armasm` buffers. A bare `#include` —
quoted (`#include "macros.h"`) or angle-bracket alone — is still preprocessed assembly and reports nothing.
`#include <` **together with** `int main(` / `void main(`, `std::`, `using namespace`, `<iostream>`, `<vector>`
or `<string>` is a C/C++ mismatch: **C++** when one of those C++ markers is present, otherwise **C**. Dart
(`import 'dart:` / `import 'package:` / `void main(`) and Python signals remain mismatches exactly as before.
All other extensions go through the unchanged TASK-054 path. The Console message is still the one
`LanguageResolution.mismatchMessage()` line and now names the detected language.

**Tests:** `test/models/language_resolution_test.dart` — `#include "macros.h"` alone → none; `#include <iostream>`
+ `int main()` → C++; `#include <cstdio>` + `using namespace std` → C++; `#include <stdio.h>` + `int main()` → C;
the real `samples/array_sum_arm64.s` → none; Dart in `main.s` → Dart (unchanged). `flutter analyze` clean; full
`flutter test` passing (487 pass, 8 skipped).

### TASK-079: Per-tab language selection drives Run, Debug, colors and the logo
**Phase:** 24
**Status:** ✅ DONE

**Symptoms:** the toolbar dropdown was app-wide, so choosing Python on one tab left "Python" selected on a `.c`
tab and Run executed the C file as Python; an explicit choice on `main.s` steered Run but not the colors or the
language logo, which still came from the extension.

**Changes:**
- `TabFile.languageOverride` (default `'Auto'`, **in memory only**, never in the session). `FileService`
  exposes `activeLanguageOverride` / `setActiveLanguage()` and preserves the value across `saveFile`,
  `saveTab` and `saveFileAs`; a new tab starts at Auto and a closed tab drops it.
- One function — `LanguageConfig.resolveTab(tab)` — returns `LanguageResolution` with the tab's explicit
  selection first, otherwise the existing extension/content resolver (and its mismatch rules, unchanged).
- Consumers: `LanguageRunnerService.runActiveFile()`, the toolbar's Run callback (`runCode(...,
  preferredLanguage:)`), the Debug button, `MultiLanguageHighlighter.createController(preferredLanguage:)`,
  `CodeEditorPanel` (`languageOverride`) and `PanelLayout._detectLanguageExt` (logo).
- The dropdown reads/writes the active tab. Changing it swaps only the grammar through `_applyGrammar()` —
  text, caret and scroll position are untouched — and the logo repaints in the same frame. `PanelLayout`
  rebuilds only when the active tab index or its override changes, not on every keystroke.
- **Follow-up (owner feedback):** Material's `DropdownButton` enforces a 48 px item height, taller than the
  44 px panel header. It is now a compact `PopupMenuButton`: a sunken 28 px field (12 px label + 18 px caret,
  `popupMenuPosition.under`) and 30 px retro menu rows with the current value in bold. Keys:
  `kLanguageDropdownKey` / `kLanguageDropdownLabelKey`.
- **Follow-up (TASK-086):** the code editor now has its own retro right-click menu (Cut / Copy / Paste /
  Select All) built on the field's `contextMenuBuilder`, so a secondary click — including on an empty,
  unfocused buffer — always opens it. See TASK-086.

**Known limitation (fixed in TASK-087):** at the time, the language server for a tab was still chosen from its
extension/content (`LspServerManager.activateFor`), not from the per-tab selection: choosing Dart on `main.s`
changed Run, colors and the logo, but diagnostics kept coming from the server the `.s` extension picked. Since
TASK-087 the server, the language id sent in `textDocument/didOpen` and the diagnostics all follow the effective
language, through a virtual document for the mismatching cases.

**Tests:** new `test/ui/shell/per_tab_language_test.dart` — tab A (Python) + tab B (Auto, `.c`): B shows Auto and
its Run path resolves to C; switching back to A shows Python and passes it to Run; selecting Dart on a `.s` tab
changes `controller.language` and the logo to Dart while keeping text and caret, and Auto returns to assembly.
`flutter analyze` clean; full `flutter test` passing (487 pass, 8 skipped).

### TASK-080: Explorer "Open Folder..." matches the Console header buttons
**Phase:** 24
**Status:** ✅ DONE

`RetroButton` now owns `kRetroHeaderButtonHeight = 22` (its own default), and the Console header's
Copy All / Copy Errors / Clear pass that constant instead of a literal `22`. The explorer label dropped its
local `fontSize: 11` override so it uses the same `RetroButton` text style. **Follow-up (owner feedback):** the
empty-state **Open Folder...** button must read as the panel's main action, so it now fills the panel width and
is a little taller — `kOpenFolderButtonHeight = 28` — with the label centered horizontally and vertically by
`RetroButton`. Verified in all four themes. No new tests.

### TASK-081: "+" tab button, distinct Untitled names and distinct virtual documents
**Phase:** 24
**Status:** ✅ DONE

- `TabBarWidget` draws a `RetroButton` "+" (`kNewTabButtonKey`, tooltip **New File**) in a `Row` outside the
  horizontal tab `SingleChildScrollView`, so it stays pinned at the strip's right edge when tabs overflow. Its
  height is `kEditorTabHeight` (28), the same constant the tab container now uses; the glyph itself was made
  bigger on owner feedback (bold, 18 px, `height: 1.0`).
- The click calls `fileService.createNewFile()` — the same path as **File > New** and the toolbar's New button.
- `createNewFile()` names tabs `Untitled`, `Untitled 2`, `Untitled 3`, … (first free name among open tabs).
- `UnsavedBufferWorkspace.pathFor(config, bufferName:)` slugifies the tab name, so two Untitled tabs are
  `untitled.dart` and `untitled-2.dart` (and `untitled.py` / `untitled-2.py`): separate LSP documents, so
  neither overwrites the other's diagnostics. The shell passes `_fileService.activeTab?.fileName`.

**Tests:** new `test/ui/editor/tab_bar_new_file_test.dart` — tapping "+" adds and activates an Untitled tab,
tapping twice gives `Untitled` + `Untitled 2`; the two get `untitled` / `untitled-2` virtual documents; closing
a tab drops its language selection; with 12 tabs the "+" stays inside the strip at `kEditorTabHeight`.
`flutter analyze` clean; full `flutter test` passing (487 pass, 8 skipped).

### TASK-082: Completion rows show a kind badge and the item's detail
**Phase:** 24
**Status:** ✅ DONE

- The model already kept what the badge needs: `CompletionItem.kindInt` (the raw LSP `CompletionItemKind`) and
  `CompletionItem.detail`. No model change was required.
- New pure helper `lib/utils/completion_kind.dart`: `completionKindBadge(int? kind)` maps
  Method/Function/Constructor (2/3/4) → **M**, Field/Property (5/10) → **F**, Variable (6) → **V**,
  Class/Interface/Struct (7/8/22) → **C**, Enum/EnumMember (13/20) → **E**, Keyword (14) → **K**,
  Snippet (15) → **S**, Constant (21) → **#**, Module (9) → **P**, anything else (including `null`) → **·**,
  and groups them into `callable` / `value` / `type` / `keyword` / `plain`.
- `completionBadgeColor(category, scheme)` resolves its colour through
  `MultiLanguageHighlighter.completionColor()` — the same per-category styles the editor paints with — so a
  badge is never hardcoded: callable = function colour, value = number colour, type = type colour,
  keyword = keyword colour, plain = identifier colour. The popup listens to both `ThemeService` and
  `EditorSettingsService`, so switching `View > Syntax Colors` repaints the badges live.
- Each row is a single `Row`: `CompletionBadgeChip` (16x16, 2 px `RetroBorder.flat` square, near-white
  `editorBackground` fill so it stays legible on a selected dark row, 10 px bold letter) + label + the detail
  right-aligned, dimmed (70 %) and ellipsized (`maxLines: 1`, `softWrap: false`). The row keeps a single line, so
  its height does not change and nothing wraps; `_CompletionPlacement` now estimates every row at 24 px.
- **Tests:** `test/utils/completion_kind_test.dart` (full kind → letter table, unknown/null, colour categories,
  palette-derived colours per scheme) and `test/ui/editor/completion_badge_test.dart` (badge letters and detail
  text in one row, ellipsis/right alignment, colours follow the scheme, no overflow in all four themes).

### TASK-083: No caret and no autocomplete in the built .app after "always start empty"
**Phase:** 24
**Status:** ✅ DONE

**Step A — investigation (two independent causes, both confirmed):**

1. **Focus.** Nothing requested focus on launch or on a tab change. `CodeEditorPanel`
   only called `_focusNode.requestFocus()` from a click (`onTapUp`), `goToLine` and
   `triggerCompletion`; `_showEditorCaret` is `_focusNode.hasFocus && …`, so the custom
   caret overlay painted a 0×0 box (and ran no blink timer) until the first click, and
   keys went nowhere. This is not release-specific — it was simply invisible while a
   restored file made the app look "already working". Verified with a widget test: with
   the tree pumped and no tap, the editor's `focusNode.hasFocus` is now true and
   `FocusManager.instance.primaryFocus` is that node.
2. **PATH.** A .app opened from Finder/`open` inherits launchd's minimal
   `PATH=/usr/bin:/bin:/usr/sbin:/sbin`, not the login shell's. Reproduced exactly as
   asked:
   ```
   env -i HOME=… build/macos/Build/Products/Release/"Classic Code Editor.app"/Contents/MacOS/"Classic Code Editor"
   flutter: LspService (dart) failed to start: ProcessException: No such file or directory
   flutter:   Command: dart language-server --client-id=ClassicCodeEditor …
   ```
   `dart` lives in the Flutter SDK (`…/dev/flutter_sdk/bin`), so the Dart server never
   started; the empty Untitled buffer then had no server and completion fell back to
   `CompletionFilter.generateFallbackCompletions`, which offers only keywords and words
   already in the document — no `print`, no members. That is why "autocomplete does not
   work" rather than "no Dart suggestions". `Run`/`Debug` of Dart would have failed the
   same way (`_findExecutable('dart')` → bare `dart` → `Process.start` error), and
   `clang`/`python3` were only reachable because of `/usr/bin` / absolute candidates.
   With `flutter run -d macos` the app inherits the terminal's PATH, so the server
   connects and completion works: the difference is the environment, not the build mode.
3. **Something else (contributing).** On this machine `zsh -lc 'command -v dart'` *also*
   returns nothing, because `~/.zshrc` (interactive only) is where the Flutter SDK is
   added to `PATH`. So a login-shell lookup limited to `-lc` would still miss `dart`;
   the resolver therefore tries `zsh -lic` (the shell Terminal gives the user) first and
   falls back to `-lc`, both bounded by the 2 s timeout.

**Step B — fix:**
- **Focus:** `CodeEditorPanel._requestFocusAfterFrame()` runs in `initState` and on every
  active-tab change (`_onFileServiceChanged`), posts a frame, gives the caret a valid
  position if it had none (a focused field otherwise jumps to the end of the buffer;
  marking the text programmatic keeps this from being mistaken for an edit) and calls
  `_focusNode.requestFocus()`. Clicking the editor behaves exactly as before.
- **PATH:** new `lib/services/tool_path_resolver.dart`. Order: the caller's absolute
  candidates → `zsh -lic`/`-lc` `command -v` (cached per tool, 2 s timeout, always off
  the UI thread) → common locations (`/opt/homebrew/bin`, `/usr/local/bin`, `/usr/bin`,
  `~/.pub-cache/bin`, `~/flutter/bin/cache/dart-sdk/bin`, every login-PATH directory).
  For `dart` the SDK that sits next to the `flutter` on the login PATH wins, so the
  server matches the SDK the user builds with. `LspService` reports every tried location
  in the thrown `ProcessException`, so the status-bar tooltip and the one-line Console
  hint name them; when nothing is found the old fallback (offline completion) is intact.
  `ToolPathResolver.processEnvironment()` builds the child `PATH` (login first, then the
  app's own, then the common dirs) and is passed to the language-server process, the Run
  runner (`dart run`, `python3`, `clang`, `clang++`, assembly) and the Dart/Python/C/ASM
  debugger spawns. `LanguageRunnerService._findExecutable` uses the same resolver instead
  of a bare `which`.

**Tests:** `test/services/tool_path_resolver_test.dart` (login-shell hit, common-location
fallback, Dart-next-to-Flutter preference, nothing found with every tried location, alias
answers ignored, child `PATH` order + de-duplication — shells and file existence faked);
`test/ui/editor/editor_focus_test.dart` (after the first frame the editor has primary
focus; a tab change takes focus back after something else stole it). Verified against the
real environment under `env -i PATH=/usr/bin:/bin`: the resolver returns
`…/dev/flutter_sdk/bin/dart`, `/usr/bin/clangd`, `/opt/homebrew/bin/pyright-langserver`,
`/usr/bin/clang`, `/opt/homebrew/bin/python3`.

### TASK-084: Release-build caret investigation, completion warm-up and server provenance
**Phase:** 24
**Status:** ✅ DONE

**Step A — caret, measured in the real release binary** (`flutter build macos --release`,
then `open build/macos/Build/Products/Release/Classic Code Editor.app` and
`screencapture -x /tmp/ccedit.png` + region captures at ~100 ms intervals; temporary
`debugPrint`s in the caret overlay and in the band's post-frame pass recorded focus,
rect, visible flag, timer ticks and painted size, and were removed afterwards):
1. **Focus was never granted at launch.** `IDEShell` wrapped the app in
   `KeyboardListener(focusNode: _shellFocusNode, autofocus: true)`, so the shell node won
   the initial focus and the editor's `FocusNode.hasFocus` stayed false — the overlay's
   `active` gate (`hasFocus && …`) meant nothing was painted and no timer ran. Widget
   tests never saw it because they pump the panel alone, without the shell's autofocus.
2. **After a click the bar was painted fully transparent.** With focus the log showed
   `active=true visible=true on=true rect=…,2.5,22`, yet the screen never changed between
   blink phases. The colour came from `_renderEditable()?.cursorColor`, and
   `RenderEditable` reports its cursor colour with **alpha 0 whenever `showCursor` is
   false** — which was exactly the case, since the overlay replaced the built-in caret.
   A temporary `Positioned.fill` + `CustomPaint` probe proved the subtree did paint, so
   the invisible result was the transparent colour, not clipping or geometry.
3. **Conclusion:** the custom overlay cannot be relied on in a release build, and Flutter
   offers no public blink-period knob. The overlay (widget, painter, timer, rect/colour
   bookkeeping, `showCursor: false`) was **removed**; the built-in `EditableText` caret is
   back with `cursorWidth: kEditorCaretWidth` (2.5) and Flutter's default blink.
   `editor_caret_blink_test.dart` was deleted; `editor_focus_test.dart` keeps the
   "primary focus after the first frame" guarantee.
4. **Focus kept fixed:** the shell's `autofocus: true` is gone (key events still bubble to
   its `KeyboardListener`), and `CodeEditorPanel._requestFocusAfterFrame()` focuses the
   editor after the first frame and after every tab change.

**Step B — completion warm-up (same round):**
- Tool paths resolve in parallel (`flutter`/`dart` lookups start together) and the Dart
  server is started from `IDEShell.initState` instead of waiting for the first tab, so
  `initialize` overlaps the first frame; status shows **LSP: Starting…** until it answers.
- If the popup is showing the local list, it **re-queries automatically** on a bounded
  backoff (300 ms → 1 s → 2 s → every 2 s, 20 s window; `lib/utils/completion_retry.dart`)
  while the prefix is unchanged, and replaces the list when a non-empty answer arrives —
  without touching focus.
- `kindInt`/`detail`/`documentation` survive the whole pipeline (they are never copied);
  offline keywords now carry LSP kind 14 so local words alone use the neutral "·" badge,
  and a server item shows its real `M/F/C/…` badge and signature detail.
- The exact word being typed is never offered as a candidate (`CompletionFilter.filter`),
  case-insensitively; snippets are exempt so `stless` still expands.
- One `debugPrint` per completion request: elapsed ms since launch, round-trip ms,
  document path, source (`lsp`/`local`), item count and the first three kind/label/detail.

**Verification in the real app:** with the overlay removed, the release build paints the
built-in caret at the caret offset (checked in screenshots of the running app while
typing), and `[completion]` lines show the first server answer arriving once, with
`source=lsp` and `kind 3` for `print`; before the fix the same buffer produced only
`source=local` items (`pri`/`print`, both "·") for the first ~10 s.

### TASK-085: Editor caret thickness 2.5 → 5.0 px
**Phase:** 24
**Status:** ✅ DONE

The caret is the built-in `EditableText` one (TASK-084), so this is a one-line change:
`kEditorCaretWidth` in `code_editor_panel.dart` goes from `2.5` to `5.0` and stays the only
place the width is set (`cursorWidth: kEditorCaretWidth` on the field). Blink logic, the
gutter, completion and everything else are untouched; no test asserts the width, so the
suite is unchanged.

### TASK-086: Right-click Cut / Copy / Paste / Select All in the code editor
**Phase:** 24
**Status:** ✅ DONE

**Step A — how the editor's field is built:** `CodeEditorPanel` uses a plain Material
`TextField` (`code_editor_panel.dart`, keyed `_editorKey`) inside the editor `Stack`; no
`contextMenuBuilder` was supplied, so a secondary click fell through to Flutter's
`AdaptiveTextSelectionToolbar`. Two things kept the app's own menu from ever appearing:
the toolbar was the generic Material one (not the retro look) and the surrounding
`GestureDetector` registered `onSecondaryTapDown` (for diagnostics hover), which competed
for the same gesture. A probe test confirmed the framework *does* build a toolbar for a
secondary tap on an empty, not-yet-focused buffer — the tap handling was fine, the menu
was simply not ours.

**Step B — implementation:**
- New `lib/ui/editor/editor_context_menu.dart`: `EditorContextMenu`, supplied through
  `TextField.contextMenuBuilder`, so Flutter shows it at the pointer for every secondary
  click (right click and Control+click on macOS) — empty document, no selection, existing
  selection, unfocused editor, after a tab switch. Rows: **Cut** (`Cmd X`), **Copy**
  (`Cmd C`), **Paste** (`Cmd V`), a separator, then **Select All** (`Cmd A`).
- Enabled states: Cut/Copy only with a non-collapsed selection; Paste whenever
  `Clipboard.hasStrings()` is true (checked in `initState`, so a slow platform answer
  simply enables the row a frame later); Select All only when the buffer has text.
- Every action calls the field's own `EditableTextState` (`cutSelection`,
  `copySelection`, `pasteText`, `selectAll`, then `hideToolbar`), so the app never keeps a
  second copy of clipboard/selection logic.
- Chrome is the menu bar's: `RetroBorder.raised` on the panel colour,
  `RetroMenuMetrics` row height/typography/shortcut column, `menuActive` hover row and the
  two etched lines of `RetroMenuSeparator`. Theme colours are read per build, so all four
  themes follow.
- The `GestureDetector`'s `onSecondaryTapDown` is gone (hover already comes from
  `MouseRegion.onHover`). A `Listener` (invisible to the gesture arena) now dismisses the
  completion popup and the hover tooltip and focuses the editor on a secondary press — so
  the popup closes first and the tap still reaches the field, which keeps an existing
  selection where it is.

**Follow-up (owner report — the menu surface filled the whole window, items stuck in the
top-left):** Flutter hands the `contextMenuBuilder` slot **window-sized, tight
constraints**, so the panel's `Container(width: …)` was stretched to the window and the
column sat at its origin. The widget is now a full-area `Stack` whose only full-size child
is a **transparent tap barrier** (click outside closes it; `Esc` closes it through a
`HardwareKeyboard` handler that leaves the editor's focus alone); the panel is a
`Positioned` child sized by its content (`IntrinsicWidth` clamped to 180…280 px wide, four
26 px rows + one 7 px separator + the 2 px bevel/padding = 119 px high) and anchored at the
pointer. The separator above Select All is a **single** hairline in `borderDark`: the old
two-etched-line version (`borderDark` + `borderLight`) drew a pale-yellow `borderLight` rule
that read as a stray yellow line. Each row's text also sets `decoration: TextDecoration.none`
explicitly — without it the row inherited the toolbar's ambient text style and every label and
shortcut was painted with a yellow underline in all four themes.
Its top-left is the secondary click's global position (the toolbar slot starts at the window
origin, measured), shifted left/up when the panel would leave the window so it always stays
fully inside with a 4 px margin. Chrome, rows, shortcuts and enabled rules are unchanged.

**Tests:** `test/ui/editor/editor_context_menu_test.dart` with a mocked clipboard channel and
one case that opens the menu in each of the four themes and asserts every row text has
`TextDecoration.none`:
an empty, unfocused buffer opens the menu with Paste enabled and Select All/Cut/Copy
disabled; a selection enables Cut/Copy and survives the right click untouched; tapping
Paste inserts the clipboard text through the field and closes the menu; in an 800x600
window a click at (100,100) puts the panel's top-left exactly there at less than 300x200;
a click in the bottom-right corner keeps the panel fully inside the window; a click outside
the panel closes it.

**Verified in the release build:** right click in the editor shows the compact retro panel
at the pointer (Cut/Copy greyed on an empty buffer, Paste and Select All enabled, shortcuts
right-aligned) — screenshot of `flutter build macos --release` while running.

### TASK-087: The language server follows the tab's effective language
**Phase:** 24
**Status:** ✅ DONE

Fixes the TASK-079 limitation: `Untitled 23.c` holding Dart, with the dropdown set to Dart,
kept 8 errors/3 warnings from clangd while Run, colours and the logo were Dart.

- New `lib/services/tab_language_server_sync.dart` (`TabLanguageServerSync`) owns the
  whole open/close/switch lifecycle that used to be inline in `IDEShell`. `IDEShell`
  passes `LanguageConfig.resolveTab(tab).language` — the same resolver Run, the highlighter
  and the logo use.
- `needsVirtualDocument()` compares the effective language with
  `LanguageConfig.fromExtensionOrNull(realPath)`: the real path is used only when they
  agree. Untitled buffers, an explicit selection for another language, a resolved
  mismatch and unknown extensions are documented as
  `<basename>.<effective ext>` inside `UnsavedBufferWorkspace` (the per-session temp
  workspace, including clangd's `compile_flags.txt`). Nothing is written next to the user's
  file, and Save still writes the real path with its real name.
- Because the virtual document carries the effective extension, `LspServerManager.activateFor`
  picks the matching server and `didOpen` sends the matching language id.
- On a switch (dropdown change, or back to Auto) the old document is closed on the **old**
  service before the new one opens, which sends `didClose` and drops that URI's
  diagnostics, so a stale count can never stay on screen; the panel, status bar and gutter
  repaint from the manager's notifications. The Diagnostics panel shows the virtual name,
  as it already did for untitled buffers.

**Tests:** `test/services/tab_language_server_sync_test.dart` with a fake manager and a
fake workspace: a `.c` tab set to Dart is opened as `untitled-23-c.dart` on the Dart
service only; switching to C closes the old document (its diagnostics list is empty and
the service has no active document) and opens the real path on clangd; an untitled buffer
still gets `untitled.c`; an explicit language that matches the extension keeps the real
path; the decision table for `needsVirtualDocument`.

### TASK-088: README media (completion GIF + two screenshots) and the 1.5.0 DMG
**Phase:** 25
**Status:** ✅ DONE

**Media.** Three assets live in `docs/media/` and are referenced by `README.md` with relative
paths: `autocomplete.gif` under the Demo heading (width 860) and both stills in a new
"Modern languages (Dart / LSP)" section of the screenshot gallery; the existing four theme
galleries are untouched.
- `autocomplete.gif` — 760×745, 10 fps, **451 KB**, 12.0 s. Cut from a 45.4 s screen recording
  with two kept spans (`5.5–12.2 s`, `30.4–36.6 s`): `print(` completed with its documentation
  panel, then `import 'dart:async';` and `Timer`. Everything else was dropped — the first 5 s of
  dead air, the language dropdown opening, the repeated `[Running Dart…] hello` output and the
  trailing 9 s freeze. Built with one `ffmpeg` filter graph (trim → concat → fps/scale →
  `palettegen` + `paletteuse`, 128 colours, Bayer dither) so no intermediate frames are written.
- Four stills, all owner-supplied and well under the 10 MB GitHub limit: `explorer-tabs.png`
  (Explorer tree, 0.19 MB), `explorer-tabbar.png` (tab bar with three files and the `+`,
  11 KB), `colorful-dart.png` (Dart buffer, 0.15 MB) and `console-output.png` (the run's
  output and exit code, 31 KB). They fill the two 2-column galleries; no cell is left empty.
- `.gitignore` ignores the raw capture leftovers (`.frames/`, `*.mov`, `autocomplete-*.gif`) so
  only the three deliverables can be committed.
- The README wording says "Colorful **syntax scheme**" everywhere a scheme is meant: Colorful is
  a `View > Syntax Colors` palette, not one of the four retro themes.

**Release.** The release gate script names are `01_analyze.sh`, `02_test.sh`,
`03_build_macos.sh`, `04_launch_smoke.sh`, `05_make_dmg.sh` (there is no `03_build.sh`); they run
in that order and the DMG lands in `build/distributions/`. No application code changed for this
task.

### TASK-089: De-flake the LLDB command-queue test
**Phase:** 25
**Status:** ✅ DONE

CI failed once on commit `9611c70` (a docs-only commit) with **519 passed / 1 failed**:
`test/services/lldb_command_queue_test.dart` → `Bad state: No element` at `written.single`. The suite
was green locally and green again on the next commit, so it was a flake, not a regression.

**Cause.** Case `(a) a command is held while the stop output is still arriving` asserted the "held"
state immediately (correct), then slept a **fixed 30 ms** before reading `written.single`. The queue
releases the command from its own timer (`quietWindow`, 20 ms in this test), so the assertion depended
on the test's sleep outlasting the queue's tick — true on a laptop, not guaranteed on a loaded CI
runner, where the tick can land after the sleep.

**Fix.** A `waitUntil(condition, timeout: 2 s)` helper polls every 5 ms and reports `describe()` plus
the reason on timeout; case `(a)` now waits for `written.isNotEmpty` instead of sleeping. The two
assertions that matter are unchanged: nothing is written before the quiet window (still a plain
`expect(written, isEmpty)`), and exactly one line — `breakpoint set -a 0x1000\n` — is written after
it. No production code touched.

**Verified.** The file passes 5 runs in a row; `flutter analyze` clean; full `flutter test`
**520 pass / 8 skipped**.

### TASK-090: Read-only GitService (Git G1)
**Phase:** 26
**Status:** ✅ DONE

Adds the service foundation for Git integration with no UI: `lib/models/git_models.dart`
(`GitResult`, `GitAvailability`, `GitRemote`, `GitChange`, `GitRepoInfo`) and
`lib/services/git_service.dart` (`GitService`, `GitProcessRunner`, `GitCancelToken`,
`SystemGitProcessRunner`). Every command takes a directory path, so nothing here knows about
the File Explorer or a widget.

- **Availability.** `gitAvailability()` resolves `git` through `ToolPathResolver`. When the
  only candidate is Apple's `/usr/bin/git` and `xcode-select -p` fails, it never executes the
  stub (which would open an installer dialog); it reports the CLT/Brew hint instead and uses a
  Homebrew/`/usr/local` git when one exists.
- **Queries.** `findRepoRoot()` (`rev-parse --show-toplevel`), `repoInfo()` (branch or short
  SHA when detached, `hasCommits`, upstream, ahead/behind, credential-stripped fetch URLs) and
  `status()` (`--porcelain=v1 -z`, including rename/copy original paths and all conflict pairs
  `UU`/`AA`/`DD`/`AU`/`UA`/`DU`/`UD`; Persian names and names with spaces are taken verbatim).
- **Process hygiene.** `Process.start` with an argument list only (never a shell), working
  directory = the repo root, resolved login-shell `PATH`, `GIT_TERMINAL_PROMPT=0`,
  `GIT_OPTIONAL_LOCKS=0`, `LC_ALL=C`, `-c core.quotepath=false`, optional
  `GIT_SSH_COMMAND=ssh -o BatchMode=yes` only when the user has not set one, 15 s timeout,
  a `GitCancelToken` that kills the child, and 5 MB caps per captured stream. A
  `ProcessException` becomes a `GitResult` with exit code `-1`, never an exception in the UI.

**Tests:** `test/services/git_service_test.dart`, **23 tests, none skipped** on a machine with
git installed — real temporary repositories only (local `user.name`/`user.email`, a local
bare remote; the project repo is never touched) for root discovery, every status class,
unborn/detached HEAD, ahead/behind and credential stripping; plus fake-runner tests for the
argument-list/environment contract, timeout/cancel, the Apple-stub special case and the 5 MB
cap. `flutter analyze` clean; full `flutter test` **543 pass / 8 skipped** (the 8 are the
existing opt-in real-process tests).

### TASK-091: Git status-bar segment (Git G2)
**Phase:** 26
**Status:** ✅ DONE

Puts the read-only Git state on screen. The new `lib/services/git_controller.dart` is a
`ChangeNotifier` that owns the snapshot and `RetroStatusBar` gains an optional
`gitController`; the shell only pushes the two directory inputs in and never reads the
status itself.

- **Segment.** A `⎇ <branch>` segment between the analysis and the LSP segments (`HEAD`
  when the branch name is empty, the short SHA on a detached HEAD), then `● <n>` when the
  index or worktree has changes, then `↑<ahead>` / `↓<behind>` — each arrow only when it is
  not zero. Fixed 150 px, ellipsized, drawn with the existing `_segment` /
  `RetroBorder.sunken()` styling inside the bar's `ListenableBuilder`. A `Tooltip` carries
  the repository root, `detached HEAD`, the upstream (or `no upstream`) and the
  credential-stripped remotes. Nothing is laid out at all when there is no repository or no
  `git`, so the other segments keep their positions.
- **Where the directory comes from.** The File Explorer's open folder wins; otherwise the
  active file-backed tab's own directory. With neither, the state is "no repository" and
  **no** git command runs (also true on an unavailable `git`: the root lookup is skipped).
- **Refresh discipline.** No polling. Triggers are: opening/closing a folder, switching
  tabs, saving a file and regaining window focus (`AppLifecycleListener.onResume`). A
  trigger arms a 400 ms debounce; a request that arrives while a refresh is running is not
  dropped but runs exactly once more afterwards (single flight); a newer directory bumps a
  generation counter so a late result from the previous directory is discarded rather than
  painted over the new one; `dispose()` cancels the timer, the cancel token and any
  notification.
- **One-shot, non-blocking.** The controller reads only through `GitService`, so the
  argument-list/`GIT_OPTIONAL_LOCKS=0` hygiene of G1 (no `git status` index lock, no
  terminal prompt) applies unchanged.

**Tests:** `test/services/git_controller_test.dart` (14 fake-service tests) covers the debounce
(nothing before 400 ms, one refresh for a burst), the single-flight collapse (a refresh
requested mid-refresh runs exactly once more), the no-repository and unavailable-`git` paths
(no command runs), the folder-over-file directory order plus the fallback and the drop back
to nothing, and the label/tooltip shapes (branch + count + arrows, detached SHA, clean tree,
a later refresh updating the count). `test/services/git_controller_real_repo_test.dart`
(5 tests) repeats the path against real temporary repositories so the field names the
controller reads are proven to be the ones `GitService` fills in — branch/`● 2`,
`↑2` against a local bare remote, sub-folder root discovery, a plain folder hiding the
segment without creating anything, and a detached SHA. `test/ui/shell/git_status_segment_test.dart`
drives the real `RetroStatusBar`: the segment text, that the segment is absent with no
repository, and that it renders without overflow in all four themes. `flutter analyze` clean;
full `flutter test` **566 pass / 8 skipped**.

**Manual check.** Launched the macOS build with a scratch repository (one modified file and
two untracked) remembered as the explorer folder: the bar reads `⎇ main ● 2` between the
diagnostics and LSP segments; adding a third change outside the app and then focusing the
window updated it to `● 3` without a restart (the `onResume` trigger).

### TASK-092: Source Control panel & staging (Git G3)
**Phase:** 26
**Status:** ✅ DONE

G2 could only *report* the repository; this task makes it editable. A new bottom-panel tab
lists the changes and stage/unstage moves them, and the status-bar segment becomes the
shortcut into it.

- **Staging plumbing.** `GitService.stage(root, paths)` runs `git add -- <paths>`;
  `GitService.unstage(root, paths, hasCommits:)` runs `git restore --staged -- <paths>` when
the branch has commits and `git rm --cached -- <paths>` on an unborn branch, where
  `restore --staged` has no `HEAD` to restore from. Both keep the G1 hygiene: argument list,
  `--` separator (so a file called `--amend.txt` is a path, not an option), resolved `PATH`,
  `GIT_TERMINAL_PROMPT=0`, `GIT_OPTIONAL_LOCKS=0`, timeout and cancellation. An empty path
  list is a no-op success and a missing `git` returns the install hint instead of throwing.
  `GitController.stage`/`unstage` guard on "no repository", delegate, then `refreshNow()` so
  the panel and the status bar update together.
- **`SourceControlPanel`** (`lib/ui/git/source_control_panel.dart`), reached by a new
  "Source Control" tab (index 4) in the bottom strip. In order: the four empty states
  (`Git is not installed` with the resolver's hint, `No folder open`, `Not a Git repository`,
  `No changes`), a branch header with `Refresh` / `Stage All` / `Unstage All`, an optional
  one-line error banner, then `Staged Changes (n)` and `Changes (n)`. Rows show a status
  letter — staged `A`/`M`/`D`/`R`, worktree `U` (untracked), `M`, `D`, `A`, `R`, `!` for a
  conflicted pair — coloured per state, with the path ellipsized in LTR order so a Persian or
  spaced name stays readable in the LTR chrome. Every row carries one button: `Unstage` on a
  staged row, `Stage` on a worktree row, and a **disabled** `Stage` inside a
  "Resolve conflicts in a terminal" tooltip on a conflicted row. `Stage All` skips conflicted
  rows; `Unstage All` is disabled with nothing staged. Every operation is single-flight
  (`_busy` disables all buttons) and a failure goes to the Console with the real multi-line
  `git` message while the panel shows only its first line.
- **Double-click opens a file.** The row's *path region* (not the whole row) has the
  double-tap recogniser, so the button's tap wins the gesture arena immediately instead of
  waiting for a double-tap that never comes — the first version wrapped the entire row and
  the stage/unstage taps were swallowed and left pending timers. The file is opened through
  the shell's existing `onOpenFile` only when it exists on disk, so a deleted or renamed path
  cannot open an empty editor.
- **The status-bar segment is the shortcut.** `RetroStatusBar`'s Git segment takes an
  optional `onGitSegmentTap`; with a callback it gets a click cursor and a tap handler, and
  `IDEShell` answers it by showing the bottom panel and selecting tab 4 through the new
  public `PanelLayoutState.selectBottomTab`. Tabs beyond the strip's width now scroll
  horizontally, because the strip grew to five buttons and used to overflow at narrow widths.

**Tests:** `test/ui/git/source_control_panel_test.dart` (12 widget tests, canned
`GitService`) covers the four empty states, the section headings and status letters, the
per-row `Stage`/`Unstage` taps, `Stage All`/`Unstage All` (conflicted excluded), the disabled
conflicted button and its tooltip, a failing operation reporting the full message to the
Console and one line to the panel without wedging `_busy`, that `unstage` is told the branch
is unborn, the double-click open (real temp file, created in `setUp` — genuine `dart:io`
work inside a `testWidgets` body never completes in the fake-async zone), and that a 220 px
panel lays out without an overflow (which is how the header's `Row` was caught: the three
button labels cannot shrink, so the strip is a `Wrap` that spills onto a second line).
`test/services/git_service_stage_test.dart` (5 tests) repeats staging against real temporary
repositories: stage then unstage with commits, `git rm --cached` on an unborn branch, a
Persian file name (`پیش‌نویس‌ها.txt`) surviving both directions, a path that looks like an
option (`--amend.txt`) being staged after the `--` separator, and the controller refreshing
itself after both calls. `test/ui/shell/source_control_tab_test.dart` (3 widget tests) drives
the real `PanelLayout`: the tab exists, tapping it shows the panel, and `selectBottomTab(4)`
from outside (what the segment tap does) selects it.
`test/ui/shell/git_status_segment_test.dart` gained a case proving the segment fires its tap
callback. `flutter analyze` clean; full `flutter test` **587 pass / 8 skipped** (was 566).

**Manual check: not yet run.** Everything above is covered by automated tests only. The
things worth a look in a real macOS build are the parts a widget test cannot see — the tab
strip scrolling when the console is dragged very narrow, whether double-clicking the path
region feels right next to the buttons, and the error banner's one-line height against a
genuinely long `git` message.

### TASK-093: Commit from the Source Control panel (Git G4)
**Phase:** 26
**Status:** ✅ DONE

G3 could stage changes but the only way to record them was a terminal. This task adds a
commit area under the two lists: a multi-line message box (2–4 lines), a `Commit` button and
— only while a commit is in flight — a `Cancel` button.

- **Enablement and the message.** `Commit` is enabled only when at least one file is staged,
  the message is non-blank and the panel is not busy or mid-identity-form. The message's
  first line is treated as the subject; a soft (non-blocking) hint appears under the box when
  the subject exceeds 72 characters. `Cmd+Enter` (and `Ctrl+Enter`) inside the box commits
  when the button is enabled.
- **`GitService.commit(root, message)`.** Runs `git commit -F -` — the message is written to
  the process's **stdin** (UTF-8, pipe closed afterwards), never an argument or a shell
  string, so any text survives byte-for-byte. No `--no-verify`, `--amend` or `--all` exists
  anywhere in the call. `GitProcessRunner.run` grew an optional `stdinInput`; a write error is
  recorded and surfaced as stderr only when real stderr is empty, so it is never lost but
  never masks a real git message. The call carries the usual G1 hygiene plus a 60 s timeout
  (a hook may be slow); the status area disables its buttons and `Cancel` kills the process
  through the shared `GitCancelToken`. Real git output (stdout and stderr) is forwarded to the
  Console behind a `[Git commit]` prefix.
- **Identity check before committing.** `git config user.name` / `user.email` are read first;
  if either is unset the panel swaps the commit area for an inline form (name, email) that
  explains the values are **stored only in this repository**. `Save and commit` writes them
  with `git config <key> <value>` — never `--global` — and `setLocalConfig` refuses any key
  outside the two identity keys and any blank value, so the method cannot be talked into
  writing global or unrelated config. After the writes the commit proceeds in the same press.
- **After success** the message box clears, the status refreshes immediately and a one-line
  `Committed <short sha>` (`rev-parse --short HEAD`) replaces the form. Failures map to one
  line: `Nothing staged to commit.` when the index was empty, `Git identity unknown — set
  user.name and user.email.` when git could not decide the author, `Another git process is
  running; if none is, delete .git/index.lock yourself.` when the lock file exists (git
  **never** deletes it on the repository's behalf), `Commit timed out after 60 s (a hook may
  be slow).` on timeout, `Commit cancelled.` on cancel, and otherwise the hook's own first
  output line — probes on this machine confirmed a failing pre-commit hook's message arrives
  as pure stderr with git adding nothing. The status refreshes even on failure, so the lists
  never go stale after a partial operation.
- **Git safety unchanged.** Every git invocation is a `Process.start`/`Process.run` argument
  list; tests run only against throwaway `git init` repositories created with a local
  identity and skip when `git` is not installed.

**Tests:** `test/services/git_commit_service_test.dart` (14 tests) asserts the runner
contract against a recording fake — the exact `commit -F -` arguments, the message never
appearing in an argument list, the stdin payload, the 60 s default timeout, cancellation
passthrough — plus the failure mapping as a table, and repeats the real flow against
temporary repositories: a Persian message round-tripping through `git log -1 --format=%B`,
a failing pre-commit hook (local `core.hooksPath`, because this machine has a global hooksPath)
leaving the files staged, `nothing to commit` mapping, a missing identity (HOME overridden to
a clean temp dir) reported as unset with `setLocalConfig` staying repository-local, and
`setLocalConfig` refusing non-identity keys. `source_control_panel_test.dart` gained 7 widget
tests in `group('commit area (Git G4)')`: the enablement table (no staged files / blank
message / busy), the happy path (`Committed <sha>`, message box cleared, status refreshed),
the identity form appearing for an unknown author and saving locally before committing, a
hook failure reported as one line, Cancel during a held commit, `Cmd+Enter` committing only
when enabled, and the 72-character subject hint. `flutter analyze` clean; full `flutter test`
**608 pass / 8 skipped** (was 587).

**Manual check: not yet run.** The automated suite cannot see how the commit area feels at
real widths — the message box resizing between 2 and 4 lines, the success line and the hint
sharing the narrow panel, and the identity form's two fields with a long repository path in
the header above them.

### TASK-094: Push from the Source Control panel (Git G5)
**Phase:** 26
**Status:** ✅ DONE

G4 could record commits but the only way to send them anywhere was a terminal. This task adds
a `Push` button to the Source Control panel header, with the same confirmation-first,
argument-list-only hygiene the rest of the panel uses.

- **Enablement.** `Push` is enabled only when the repository can actually be pushed: not
  busy, not already pushing, not detached, on a born branch, with at least one remote and —
  when an upstream exists — at least one commit ahead of it. The label carries the ahead
  count (`Push ↑2`); with no remote the disabled button carries the tooltip
  `No remote is configured. In a terminal run: git remote add origin <url>` and pressing the
  code path anyway shows that line in the error banner while running nothing.
- **`GitService.push(root, remote:, branch:, setUpstream:)`.** With an upstream the command
  is a plain `git push`; without one it is `git push -u <remote> <branch>`. No `--force`,
  `--force-with-lease`, `--delete`, `--mirror`, `--all` or `--tags` exists anywhere, and an
  option-looking remote or branch name (a refspec must never double as an option) is refused
  before any process starts. The call carries the G1 hygiene (`GIT_TERMINAL_PROMPT=0`,
  BatchMode ssh, argument list) plus a 120 s timeout for the slow network case; `Cancel`
  kills the process through the shared `GitCancelToken`. Real git output is forwarded to the
  Console behind a `[Git push]` prefix.
- **Confirmation dialog first, always.** The dialog shows the remote name (a dropdown
  defaulting to `origin` when several remotes exist and no upstream is set), its
  credential-stripped URL, the `local → remote` branch line and either the number of commits
  to push or — for a branch without an upstream — the exact line
  `will run: git push -u <remote> <branch>`. Cancelling the dialog runs nothing.
- **Failure mapping.** One line in the panel, full output in the Console:
  `Could not reach the remote. Check the network and the remote URL.` (ssh *and* https
  resolve-host forms), `Add your key to ssh-agent (ssh-add --apple-use-keychain).`,
  `Authentication failed. Push once from a terminal or run \`gh auth login\`, or check your
  SSH key`, `The remote has new commits. Pull first`, `Push cancelled.`,
  `Push timed out after 120 s (the network may be slow).`, or git's own first output line.
  After success the status refreshes immediately (`refreshNow()`) and the panel shows
  `Pushed` in the shared success line (renamed `git-success-line`; the commit message of G4
  is unchanged).

**Tests:** `test/services/git_push_service_test.dart` (15 tests) asserts the runner contract
against a recording fake — the exact plain and `-u` argument lists, the 120 s default
timeout, cancellation passthrough, and that none of the six forbidden flags ever appears for
a table of inputs (option-looking remote/branch names start no process at all) — plus the
failure mapping, and repeats the flow against real temporary repositories with a local bare
remote: the first `-u` push setting `origin/main` as upstream, a second plain push sending
new commits, and a divergent second clone making the push rejected — which maps to the Pull
hint and leaves the local HEAD untouched. `source_control_panel_test.dart` gained 9 widget
tests in `group('push (Git G5)')`: the label's ahead count, disabled with nothing to push and
an upstream, enabled for an upstream-less branch, the no-remote disabled button with its
tooltip and no process, the dialog's stripped URL / branch line / commit count with nothing
run while it is up, the no-upstream dialog announcing the exact `-u` command, a dialog
cancel running nothing, a rejected push showing the Pull hint and restoring the buttons, and
Cancel killing a held push. `flutter analyze` clean; full `flutter test` **632 pass / 8
skipped** (was 608).

**Manual check: not yet run.** A real push over SSH has never been driven through the UI;
worth a look are the dialog's reading order at panel width, the dropdown when a repository
has remotes with long URLs, and that a real slow push shows the Cancel button for its whole
duration.

### TASK-095: Pull from the Source Control panel (Git G6)
**Phase:** 26
**Status:** ✅ DONE

G5 could send commits but the only way to receive them was a terminal. This task adds a
`Pull` button beside `Push`, with the same confirmation-first, argument-list-only hygiene —
and fixes the reason a Pull button is easy to ship broken: `behind` is only as fresh as the
remote-tracking refs, so **nothing in the app ever made it non-zero** without a manual
`git fetch`.

- **`GitService.fetch(root)` — the missing half.** `repoInfo()` counts `HEAD...@{u}` against
  the *local* remote-tracking refs, so before this task a repository that had genuinely moved
  on still reported `behind: 0` and the Pull button stayed disabled forever. The new call runs
  exactly `git fetch` (no `--prune`, `--tags`, `--all`, `--force`, `--mirror` or `--depth`),
  writes refs only — branch, index and worktree are untouched — with the G1 hygiene plus a
  60 s timeout, because it runs when the panel opens rather than when the user asked for a
  transfer.
- **Where the fetch belongs.** `GitController.fetchNow()` fetches and then refreshes; it
  starts nothing when there is no repository or no remote, and returns `null` in that case.
  `SourceControlPanel` calls it once when it mounts (post-frame) and again whenever `Refresh`
  is pressed. Both are needed: without the mount call a freshly opened panel cannot know it
  /// is behind, and without the button `behind` would never change again while the panel
  /// stays open — leaving Pull permanently disabled after one use.
  ///
  /// A refresh trigger (opening a folder, switching tabs, saving, regaining focus)
  /// stays instant and offline — it never fetches.
  ///
  /// A failed fetch is reported to the Console as `[Git fetch] <one line>` and never as a
  /// panel banner, because the user pressed nothing.
- **Enablement and honesty.** `Pull` shows the upstream distance (`Pull ↓3`) and is enabled
  only when there is something to pull: not busy, not detached, on a branch with an upstream,
  with `behind > 0`. A disabled button now explains itself in a tooltip —
  `HEAD is detached. Check out a branch to pull.`,
  `No remote is configured. In a terminal run: git remote add origin <url>`,
  `This branch has no upstream. Set one with: git push -u <remote> <branch>`, or
  `Already up to date with origin/main.` The transient "an operation is running" case stays
  silent, as in G5.
- **`GitService.pull(root)`.** Runs exactly `git pull --ff-only` — no `--no-ff`, `--rebase`,
  `--squash` or `--autostash`, so a diverged branch fails instead of silently merging — under
  the G1 environment with a 120 s timeout and a `Cancel` that kills the process. Real output
  streams to the Console behind `[Git pull]`.
- **Confirmation dialog first.** The dialog shows the credential-stripped remote URL, the
  `remote → local` branch line, `N commits will be pulled.` and the exact command that will
  run. Cancelling runs nothing; a tracked file with uncommitted changes refuses up front with
  `Commit or stash your changes first.`
- **Failure mapping.** One line in the panel, full output in the Console: `Pull cancelled.`,
  `Pull timed out after 120 s (the network may be slow).`,
  `Branches have diverged. Resolve this in a terminal (merge or rebase).`,
  `Commit or stash your changes first.`,
  `Could not reach the remote. Check the network and the remote URL.`, the ssh-agent and
  authentication hints, or git's own first output line. Success shows `Pulled` and refreshes
  immediately, so the `↓behind` count drops to zero without a restart.
- **Post-pull reload, without the UI touching the disk.** `FileService.reloadTabsFromDisk()`
  re-reads every open file-backed tab through an injectable `TabDiskReader` and returns a
  `TabReloadResult`. A tab with unsaved edits is **not** reloaded — it is reported as skipped
  and the panel prints `<path> changed on disk but has unsaved edits; not reloaded` — while an
  unmodified tab takes the new content and stays clean (`isModified == false`, because
  `reloadTabFromDisk` builds a fresh `TabFile` so `originalContent` moves with it). A tab
  whose file vanished from disk is skipped silently rather than emptied.

**Tests:** `git_pull_service_test.dart` (was 10, now 18) asserts the pull contract and adds
`group('GitService.fetch argument & timeout hygiene')` — the exact single-argument command,
the 60 s default, cancellation passthrough and the absence of all six forbidden flags — plus
`group('GitService.fetchFailureMessage')` and an integration test that is the actual
regression for this task: after the remote moves on, `repoInfo` still reports `behind: 0`,
`fetch` runs, `behind` becomes `1`, and the worktree file still holds the old content.
`git_controller_test.dart` gained 5 tests covering `fetchNow` (one fetch and a refresh
afterwards, a failed fetch still refreshing so a partial transfer shows, no process without a
repository, no process without a remote, no process after `dispose`) and a status-label case
proving `⎇ main` becomes `⎇ main ↓2` only after the fetch. `source_control_panel_pull_test.dart`
grew from 8 to 14 widget tests: the `↓3` label and enablement, all disabled states, the
dialog's URL / branch line / commit count and a cancel that runs nothing, the diverged
banner, the post-pull reload with its skipped-tab warning, fetch-once-per-mount (and never on
rebuild), no fetch without a remote, the failed-fetch Console line, and the three tooltip
cases (no upstream, already up to date, and none at all when enabled). The reload test uses an
in-memory disk map because **real file I/O inside `testWidgets` leaves its future pending on
the fake clock and hangs the test** — the reason this task's first version hung for minutes.
`flutter analyze` clean; full `flutter test` **669 pass / 8 skipped** (was 632).

**Manual check: not yet run.** Worth a look with a real SSH remote: that opening Source
Control shows `Pull ↓N` without a terminal `git fetch`, that a slow fetch never blocks the
panel, and that the post-pull reload keeps the caret in a long file.

### TASK-096: Git media in the README and the 1.6.0 release gate (Git G7b)
**Phase:** 26
**Status:** ✅ DONE

The Git feature shipped with no picture in the docs. This task adds
`docs/media/git-panel.png` to the README media gallery: a real capture of the running Release
build, not a mock — the Explorer with `lib/services` expanded, `git_service.dart` in the editor,
and the **Source Control** tab showing `⌥ main`, `Refresh`, `Stage All`, `Unstage All`, `Pull`,
`Push`, `Changes (29)` with ten rows that each carry their status letter and a `Stage` button,
plus the commit box and a disabled `Commit`. The image sits under "Modern languages" with alt
text and a one-sentence caption; the four existing images are untouched and every path is
relative. `docs/media/git-demo.gif` was **not** produced — there is no recorded workflow yet — so
the panel is documented with the still alone.

- **No application code changed.** The picture was taken from
  `flutter build macos --release` output with the project folder open; nothing in `lib/` was
  edited, and no widget was added to make a screenshot nicer.
- **The release gate runs in order** — `01_analyze` (clean), `02_test` (671 pass / 8 skipped),
  `03_build_macos`, `04_launch_smoke` (alive after 8 s) and `05_make_dmg` — and stops at the
  first failure. The DMG is `build/distributions/Classic Code Editor-1.6.0+11.dmg`
  (22,568,204 bytes, SHA-256 `2f59a4c62433ebdb65ab1f860bd30c18e31f75488106132e8b5aef3b27638448`,
  `hdiutil verify` valid), because `pubspec.yaml` was bumped to `1.6.0+11` for this run (G7 is
  the version-bump task; the media task itself shipped against `1.5.0+10`).
- **Nothing was published.** No commit, tag, push or release. The version lives in
  `pubspec.yaml` and `LspServerSpec.clientVersion` only; the README's version references and the
  DMG name were updated to match.

**Tests:** no test changes — documentation and packaging only. `flutter analyze` clean; full
`flutter test` **671 pass / 8 skipped**.

### TASK-097: Publish v1.6.0 (release notes, tag and GitHub Release)
**Phase:** 27
**Status:** ✅ DONE

The Git work was merged but a user could not install it: there was no release note for
1.6.0, `docs/RELEASE.md` still advertised 1.5.0 as the latest download, and the DMG that the
release gate had just built sat only in `build/distributions/` on this machine.

- **Release notes.** `docs/RELEASE_NOTES_1.6.0.md` describes what the panel does, the fetch
  bug it fixes (`↓behind` was always 0 because nothing moved the remote-tracking refs), the
  post-pull tab reload that refuses to clobber unsaved edits, and the safety rules (argument
  lists only, no forcing flag, timeouts, repository-local identity), plus the real known
  limitations: no conflict editor, no history or discard, no disk watching.
- **Docs corrected.** `docs/RELEASE.md` now says v1.6.0, lists v1.5.0+10 under Previous, and its gate
  description carries the current **671** tests instead of 520. It also spells out the naming split:
  the built artifact is `Classic Code Editor-1.6.0+11.dmg`, while GitHub serves the asset as
  `Classic.Code.Editor-1.6.0+11.dmg` (spaces become dots), and README plus the notes say so too.
  `CHANGELOG.md` moved `[Unreleased]` to `[1.6.0] - 2026-11-12` with a new bullet for the Git feature
  and one for the diagram corrections.
- **Published.** `v1.6.0` tag on `main` and a GitHub Release whose body is the notes file, with
  the DMG (22,568,204 bytes, `hdiutil verify` valid) and its `.sha256` attached. The build is
  still unsigned and not notarized, so the first launch keeps the "Open Anyway" step.

**Tests:** no code changed in this task — the numbers come from the gate that produced the
DMG: `flutter analyze` clean, `flutter test` **671 pass / 8 skipped**, release build,
launch smoke alive after 8 s.

### TASK-098: Autocomplete dead in the installed `.app` (language server rooted at `/`)
**Phase:** 27
**Status:** ✅ DONE

**Step A — investigation (owner report: completion works in the Android emulator, not in
the built/installed macOS app):**

1. **The server's workspace root was `"/"`.** `IDEShell` built `LspServerManager()` with no
   root, so it fell back to `Directory.current` — which launchd sets to `"/"` for an app
   opened from Finder, Launchpad, `/Applications` or `open`. Reproduced with a
   launchd-shaped environment:
   ```
   cd / && env -i HOME=… PATH=/usr/bin:/bin:/usr/sbin:/sbin \
     build/macos/Build/Products/Release/"Classic Code Editor.app"/Contents/MacOS/"Classic Code Editor"
   # lsof -a -p <dart language-server pid> -d cwd  ->  /
   # ps -o %cpu -p <pid>                          ->  94.3 % for 5+ minutes
   ```
   A `dart language-server` rooted at `/` walks the whole filesystem: it never finishes,
   every `textDocument/completion` misses the 20 s JSON-RPC deadline
   (`LspService._sendRequest`), and each keystroke bumps `_completionRequestId` so the answer
   that finally arrives is discarded. `flutter run -d macos` inherits the project directory
   as `Directory.current`, which is why the same build mode worked from the IDE.
2. **Why the emulator looked fine:** an Android Flutter app cannot spawn `dart`, so
   `isConnected` is false there and completion always comes from the built-in
   keyword/word list (`CompletionFilter.generateFallbackCompletions`) — a different, local
   code path that never touches the language server.
3. **The home-directory "fix" was not a fix.** The uncommitted `sanitizeWorkspaceRoot`
   mapped `"/"` to `$HOME`; that tree is just as unusable (hundreds of thousands of
   unrelated files) and additionally made clangd write `$HOME/compile_flags.txt`.
4. **Secondary reason it felt like "no autocomplete at all":** the popup shows nothing until
   the server answers, and a connected-but-stuck server suppressed the local list for up to
   20 s (plus a 200 ms warm-up retry) — then the next keystroke threw that answer away.

**Step B — fix:**

- **The root is the project, not the process.** `LspServerManager.sanitizeWorkspaceRoot`
  rejects `"/"` and any path that does not exist and falls back to
  `Directory.systemTemp.path` (the folder an unsaved buffer's virtual workspace already
  lives in) — never `$HOME`. New `LspServerManager.containsPath` is a plain prefix test for
  "does this file still belong to the root".
- **New `LspServerManager.rebase(root)`** moves every cached server to a new root: servers
  cannot be re-rooted over the protocol (analysis contexts are built at `initialize`), so
  the cached services are shut down, `active` goes to `Off` *before* the disposal so no
  listener holds a dead service, and the next `activateFor` starts a fresh server. An
  unchanged root is a no-op, which is what keeps a tab switch from killing a warm server.
- **`IDEShell` no longer starts a server in `initState`.** `_restoreSession` re-opens the
  project folder first and then calls `rebase(_languageServerRoot())`, so the first
  `didOpen` already lands on a correctly rooted server. `File > Open Folder` and
  `File > Close Folder` rebase and re-sync the active buffer; with no project folder open
  the root follows the edited file's folder (`_rebaseToFileDirectory`), so "Open Recent"
  on a file in another project re-roots instead of analyzing with no package context.
- **A slow or stuck server can no longer look like a missing feature.**
  `kCompletionServerGrace` (700 ms) caps how long the popup waits for the *first* answer:
  the local keyword/word list is shown at the deadline and `CompletionRetry` upgrades it
  when the real answer arrives. The pending request is left to finish (a late answer is
  dropped by the existing `_completionRequestId` guard). The manual `Ctrl+Space` path is
  untouched, so "a connected server that deliberately has nothing" still dismisses.
- **No orphaned servers on a rebase.** `LspService._startServer` kills the child if
  `dispose()` ran while `Process.start` was still in flight — otherwise `stopServer` had
  already run with `_process == null` and nothing would ever have killed that process.

**Verified in the real Release build** (launchd-shaped environment, `cwd=/`):
`openFolderPath` restored to the project → the server's cwd is the project folder, **0.0 %
CPU** after the initial index (was 94.3 % on `/`); with no folder open → the server's cwd is
the temp workspace, never `/` and never `$HOME`. A separate probe against a throwaway Dart
package proved the "file's folder" fallback still yields real answers (`prin` → `print(…)`)
for both the package root and a nested `lib/utils` root.

**Tests:** `test/services/lsp_server_manager_test.dart` gained a `workspace root` group:
`sanitizeWorkspaceRoot` keeps an existing directory and maps `/` and a missing path to the
temp directory, `containsPath` (including the `/a/b` vs `/a/bc` edge and null/empty),
`rebase` disposes the old services and re-starts on the new root, an unchanged root keeps
the warm server, and `"/"` resolves to the temp workspace.
`test/ui/editor/completion_retry_widget_test.dart` gained "a server that never answers still
shows the local list": the request is sent, nothing is shown before the grace period, and
the keyword list appears afterwards. `flutter analyze` clean, full `flutter test`
**677 pass / 8 skipped**.

### TASK-099: An ARM64 Assembly buffer offered Dart keywords
**Phase:** 27
**Status:** ✅ DONE

**Step A — report and cause.** After TASK-098 the owner confirmed completion for Dart, C/C++
and Python in the installed build, with one exception: `LSP: Off` for `.s` files, and no
useful suggestions while typing assembly.

- `LSP: Off` is **correct**: `LspServerSpec.candidatesForLanguage` has no server for
  `armasm`, which is the documented design (an opt-in `asm-lsp` was never added, and that
  tool needs a `.git` root plus a config to target an instruction set).
- The real defect was one level below it: with no server, completion falls back to
  `CompletionFilter.generateFallbackCompletions(… , language)`, and
  `_getKeywordsForLanguage` had no `armasm` branch — so an `.s` buffer was offered the
  **Dart** keyword list (`abstract`, `class`, `factory`, `print`, …) plus its own document
  tokens. Typing `cl` in assembly suggested `class`.

**Step B — fix.** `_getKeywordsForLanguage` gained `armasm`/`asm`/`assembly`: an AArch64
instruction list (`mov`/`movz`/`movk`, `ldr`/`ldp`/`ldrb`, `stp`, `add`/`subs`, `adrp`,
`cbz`/`tbz`, `csel`, SIMD `ld1`/`zip1`/`tbl`, `paciasp`/`autiasp`, …), the special registers
worth completing (`sp`, `wsp`, `xzr`, `wzr`, `lr`, `fp`, `pc`) and nothing else. Conditional
branches (`b.eq`) and GAS directives (`.global`) are deliberately left out: the query word
`CompletionFilter.currentWord` extracts can never contain a `.`, so those entries could
never match a typed prefix — they would only be dead weight. Labels and symbols still come
from the document itself, and the offline 3-character minimum
(`offlineMinimumPrefixLength`) is unchanged.

**Tests:** `test/utils/completion_filter_test.dart` —
"generateFallbackCompletions speaks AArch64 for .s buffers": `mo` → `mov`/`movz`/`movk`,
`ld` → `ldr`/`ldp`/`ldrb`, `cl` → `cls` and **not** `class`, `ba` → not `await`, and a
document label (`_main`) is still offered. `flutter analyze` clean, full `flutter test`
**678 pass / 8 skipped**, rebuilt and reinstalled (1.6.0+11) — the installed app launches
from a launchd-shaped environment with the server rooted at the per-user temp folder when
no project is open.

### TASK-100: Open File / Open Folder do nothing in the installed `.app` (file_picker entitlements)
**Phase:** 27
**Status:** ✅ DONE

**Step A — investigation (owner report: after the TASK-098/099 build, *File > Open Folder* and
*File > Open* do nothing at all on the installed app):**

1. Reproduced on the **installed** Release bundle, launched with a launchd-shaped environment
   (`cd / && env -i HOME=… PATH=/usr/bin:/bin:/usr/sbin:/sbin`), pressing `Cmd+Shift+O` through
   System Events. The Console showed:
   ```
   flutter: [FilePickerDarwin] Could not resolve directory path: Either the Read-Only or
            Read-Write entitlement is required for this action.
   ```
2. **Cause:** `file_picker` 13.3.3 delegates macOS to `file_picker_darwin` 2.5.1 (the dependency
   split landed in `faf9495`), whose `MacOSFilePickerHandler.checkEntitlement` asks
   `SecTaskCopyValueForEntitlement` for `com.apple.security.files.user-selected.read-only` or
   `.read-write` **before every panel**, with no regard for the App Sandbox. Our
   `Release.entitlements` / `DebugProfile.entitlements` declare only `app-sandbox = false`, so the
   check answered `ENTITLEMENT_NOT_FOUND` and no panel was ever built. `Save As` needs the same
   key in its stricter `requireWrite` mode, so it was dead as well.
3. **Why it looked like "nothing happens":** `FilePickerDarwin.getDirectoryPath` catches the
   `PlatformException`, prints it and returns `null`; the two call sites
   (`FileService.openFile`, `FileExplorerService.pickFolder`) report only through `debugPrint`,
   which a Finder-launched `.app` never shows. A cancelled dialog and a refused one look identical.

**Step B — fix (both halves, as approved):**

- **Entitlements.** `com.apple.security.files.user-selected.read-write = true` added to
  `macos/Runner/Release.entitlements` and `macos/Runner/DebugProfile.entitlements`. The sandbox stays
  off (the IDE must spawn `dart`, `clang`, `lldb`), and the key is what the plugin's gate — and a
  future sandboxed build — actually reads.
- **Dart.** `FilePicker.skipEntitlementsChecks()` is called immediately before each panel
  (`FileService.openFile`, `FileService.saveFileAs`, `FileExplorerService.pickFolder`), the API the
  plugin documents for exactly this case ("only relevant for non-sandboxed macOS apps"). It is a
  one-shot flag on the native handler, so it costs one channel call per dialog and makes the
  dialogs independent of the entitlements files being picked up by a given Xcode configuration.

**Verified in the real Release build** (launchd-shaped environment): the binary carries
`com.apple.security.files.user-selected.read-write`, `Cmd+Shift+O` on the installed app now opens
its sheet (System Events reports one sheet on the window, screenshot captured), the Console prints
no `[FilePickerDarwin]` line, and `Open File` / `Save As` use the same path.

**Tests:** no unit test can cover a native `NSOpenPanel` or a code-signature entitlement;
`flutter analyze` clean, full `flutter test` **678 pass / 8 skipped**.

### TASK-101: v1.6.1 — maintenance release (fixes only, no new features)
**Phase:** 28
**Status:** ✅ DONE

**Step A — decision.** The three changes since v1.6.0 (TASK-098, TASK-099, TASK-100) fix behaviour that
was broken in the *installed* build; none adds a feature, a dependency, a menu or an API. So the release
is a **patch release: `1.6.1+12`** (tag `v1.6.1`), not a minor bump, and the DMG is a replacement for
the 1.6.0 one rather than a "what's new" announcement.

**Step B — documentation.** `CHANGELOG.md` gained a `[1.6.1] - 2026-11-20` section (three *Fixed*
entries plus the test list), `docs/RELEASE_NOTES_1.6.1.md` is written as the GitHub release body
(highlight-free: fixes, requirements, known limitations, verification, install/upgrade),
`docs/RELEASE.md` moves *Latest* to `v1.6.1+12`, lists `v1.6.0+11` under *Previous*, refreshes the
naming example and the test count (671 → 678), `README.md` updates the version strings, the DMG name and
the sandbox note (the bundle now also carries `files.user-selected.read-write` for the dialogs), and
`ROADMAP.md` gained phases 25–27 (it stopped at 24 while `TASKS.md` was at 27).

**Step C — the gate** (in order, `scripts/release_gate/`): `01_analyze` clean, `02_test` **678 pass /
8 skipped**, `03_build_macos` release build, `04_launch_smoke` alive after 8 s, `05_make_dmg` →
`build/distributions/Classic Code Editor-1.6.1+12.dmg`, 21,714,487 bytes, `hdiutil verify` VALID,
SHA-256 `9611588caa80002bef05e6e680a8c6dda4951e128043f0cc16db26314824ea8f`. The finished bundle replaces
the installed copy in `/Applications`, and its entitlements (`app-sandbox = false`,
`files.user-selected.read-write = true`) and version (`1.6.1` / build `12`) were read back from the
installed app.

**Not done on purpose:** `gh release create v1.6.1 …` is publishing — it runs only with an explicit
go-ahead from the owner, per the repository rules.

### TASK-102: String Interpolation Syntax Highlighting
**Phase:** 28
**Status:** ✅ DONE
**Completed:**
- Updated `MultiLanguageHighlighter._categoryByClass` in `lib/utils/multi_language_highlighter.dart` to map the `subst` token class (emitted by `highlight` for string interpolations like `$variable` and `${expression}` in Dart and Python) to `_SyntaxCategory.variable` instead of `_SyntaxCategory.string`.
- String interpolation variables inside string literals (e.g. `$name` and `$age` in `print('I am $name, $age years old');`) are now highlighted in variable color instead of matching the string text color.
- Verified with full test suite: 678 passed / 8 skipped.

### TASK-103: Autocomplete opens with no row pre-selected, and stays quiet inside empty `{}`
**Phase:** 29
**Status:** ✅ DONE
**Completed:**

**Step A — no pre-selection.**  `_selectedCompletionIndex` in
`lib/ui/editor/code_editor_panel.dart` now starts at **`-1`** (“nothing highlighted”) and
`_requestCompletion` resets it to `-1` every time a fresh list is built, so the popup never
opens with the first suggestion already armed. `_moveSelection` treats `-1` as “off the list”:
`ArrowDown` lands on the first row and `ArrowUp` on the last, then the index clamps within the
list. `Enter` with `-1` closes the popup and simply types a newline (it no longer accepts a
suggestion the user never chose); `Tab` with `-1` only moves the highlight onto the first row and
accepts on the *next* `Tab`; `Escape` still dismisses. `_acceptSelected`, `_scheduleCompletionDoc`
and `_dismissCompletion` all guard against `-1`, so no invalid index is ever dereferenced, and the
documentation panel (which can only describe a highlighted row) stays hidden until one is picked.
`@visibleForTesting debugSelectedCompletionIndex` exposes the index to the widget tests.

**Step B — no suggestions inside an empty `{}` or `()`.**  New
`CompletionFilter.isInsideEmptyPair(text, offset)` in `lib/utils/completion_filter.dart` returns true
when the caret sits with **no identifier typed yet** and the previous non-whitespace character is one
of `silentOpeners = {'{', '('}` — so `{}`, `{ }`, `{\n    `, an auto-indented `void f() {\n    `,
`()`, `( )`, `foo(` and `print(` all stay quiet, while `{pri`, `${pri`, `foo(ba` and `print(pri`
still complete normally. The closing bracket does not have to be present, so the rule also covers the
instant right after `{` or `(` is typed, before any auto-paired `}` / `)` is inserted. `[` is
deliberately excluded: empty indexing brackets are rare and the reasoning does not carry over.
`decide()` consults it first and returns `CompletionDecision.none`, which covers every language: the
same function decides completion for Dart, Python, C/C++, AArch64 assembly and the offline keyword
lists, so this is not a Dart-only rule.

**Step C — accepting a call no longer types its parameter list.**  The Dart server sends `print` as the
snippet `print(${1:Object? object})`. `SnippetExpander` follows the snippet spec and writes every
`${n:default}` default into the buffer, so accepting `print` produced `print(Object? object)` — a
signature the user never wrote, which had to be deleted by hand. New
`CompletionInsert.collapseToEmptyCall` in `lib/utils/completion_insert.dart` recognises a snippet that is
exactly one call (`^name(…)$`, an optional trailing `$0` ignored) whose argument list is nothing but
placeholders — only separators (`,`, `[`, `]`, `{`, `}`, whitespace) may remain once the placeholders are
stripped — and inserts an empty `name()` with the caret between the parentheses instead. Everything else
keeps the old behaviour: `setState(() { $0 })` still expands its closure body because `()` is not a
separator, and declaration snippets keep their defaults, so `stless` still inserts
`class MyWidget extends StatelessWidget {` and `fori` still inserts its loop header.

**Step D — tests.**  Test suite **693 pass / 8 skipped** (was 678/8; +15 net).
`completion_filter_test.dart` gained four cases: `decide()` stays silent after an opening brace (four
shapes, incl. newline + indentation), `decide()` stays silent inside empty parentheses (`()`, `( )`,
`foo(`, `print(`, multi-line), a typed prefix still completes in both (`{pri`, `${pri`,
`void f() { prin`, `foo(ba`, `print(pri`), and an `isInsideEmptyPair` unit test covering a typed
word, a non-opener predecessor (incl. `[`), the empty string and out-of-range offsets.
`code_editor_panel_test.dart` gained `the popup opens with no row highlighted`, `Enter dismisses the
popup instead of accepting when nothing is highlighted`, `ArrowDown selects the first row, then Tab
accepts it` and `Tab highlights the first row when nothing is selected yet`, and the eleven existing
acceptance / documentation-panel cases now press `ArrowDown` first, which is exactly what a user does
now. `completion_insert_test.dart` gained six snippet cases: a parameter placeholder default is dropped
(`print(${1:Object? object})` → `print()` with the caret inside), several parameters collapse to a single
empty pair (`f(${1:int a}, ${2:String b})` → `f()`), a trailing `$0` after the call still collapses, a
call snippet carrying real code keeps its body (`setState(() { $0 })`), a declaration snippet keeps its
placeholder defaults (`class ${1:MyWidget} extends StatelessWidget {`), and a Python case
(`print(${1:value})`) plus a C case (`printf(${1:const char *format})`) collapse exactly like Dart's.

**Step E — language coverage.**  Both rules live in language-free code and are checked here rather than
assumed: `CompletionFilter.decide` / `isInsideEmptyPair` take no language argument and are the single
decision point for every buffer, and `buildCompletionInsertion` has exactly one call site
(`CodeEditorPanelState._acceptSelected`) with no language branch — so Dart (via the Dart server's snippets),
Python (pyright), C/C++ (clangd) and the offline keyword lists all take the same path. The only Dart-gated
piece is `dart_snippets.snippetCompletions`, which decides *which built-in snippets exist*, not how an
accepted snippet is inserted.

### TASK-104: Animate — slow-motion Step Into (Dart, Python, C, C++)
**Status:** ✅ DONE
**Completed:**

New `DebugAnimator` (`lib/services/debug_animator.dart`): on every pause of the active debugger it
waits `AnimationSpeed.delay` (Slow 1200 / Normal 700 / Fast 300 ms) and calls `stepInto()`, so the
existing `▶` marker and paused-line band move through the program in execution order. It only uses the
`BaseDebugger` API (Rule 11), never queues two steps, cancels a waiting step when the debugger resumes
for another reason, and stops itself when the session ends. `BaseDebugger.supportsAnimation` (false in
`AsmDebugger`) keeps ARM64 out. UI: a toolbar button (new pixel icons `animate` / `pauseAnimation`),
*Run > Animate* / *Pause Animation* and *Run > Speed* rows with a live check mark; a manual Step,
Continue or Stop pauses the animation first. The Debug button's start logic moved into
`RetroToolbar.startDebugSession` so the toolbar and the Run menu share it.

Checked on the real debuggers before building: Dart's Step Into never enters `dart:` code (order
`1, 2, 3, 6, 7, 7, 8, 4, 5`), so `DartDebugger` needed no change. C/C++ did: a step past `main`'s
last line stopped in `dyld`start` (no source line), that stop was dropped and the session hung;
`CDebugger` now sends `continue` for a sourceless stop that follows a user step.

Tests: `debug_animator_test.dart` (9), toolbar Animate group (3), `run_menu_animate_test.dart` (3),
opt-in `debug_animator_real_test.dart` (`BORLAND_REAL_ANIMATE_TEST=1`: Dart, Python, C, C++ all pass)
and a Step Into case in `dart_vm_pause_test.dart` (`BORLAND_REAL_VM_TEST=1`).



### TASK-105: C/C++ prompts are visible before stdin input (unbuffered stdout in Run)
**Phase:** 29
**Status:** ✅ DONE
**Completed:**

**Cause.** `_runC` / `_runCpp` in `lib/services/language_runner_service.dart` start the binary with
`Process.start`, so the program's stdout is a **pipe** and C stdio fully buffers a pipe. A prompt without
a newline (`printf("Enter two numbers: "); scanf(...)`) therefore stayed in the buffer while the program
blocked in `scanf`: the Console showed only `[Running C executable...]`, and nothing told the user that
the program was waiting for the Input bar.

**Fix.** One shared constant, `kStdoutUnbufferSource`, holds a constructor-only translation unit:

```c
#include <stdio.h>
__attribute__((constructor)) static void ide_unbuffer(void) {
  setvbuf(stdout, NULL, _IONBF, 0);
}
```

`_runC` writes it to `ide_unbuffer.c` and `_runCpp` to `ide_unbuffer.cpp` inside the run's temp directory
and appends it to the clang arguments (`['-o', execFile, sourceFile.path, unbufferFile.path]`, C++
`-std=c++17` unchanged). The helper is a **second** compilation unit: the user's file is never modified or
prepended to, so line numbers stay theirs, and nothing outside Run's C/C++ path changed (`c_debugger.dart`,
the ASM runner and the UI are untouched; no new dependencies).

**Tests.** New `test/services/language_runner_stdin_prompt_test.dart` uses the real toolchain (group
skipped when `clang` / `clang++` is not installed) and, for both C and C++, waits for the prompt on
`outputStream` **before** calling `sendInput('4 5')` (20 s timeout), then asserts `20`, the echoed `> 4 5`
and exit code 0. A second case per language compiles a source whose line 3 is broken and asserts the
compiler still reports `main.c:3:` / `main.cpp:3:` — proof the helper never shifts the user's lines.
`tearDown` kills the run before awaiting it, so a failing test cannot leave a blocked `scanf` behind.
Verified the tests fail without the fix: with the helper removed from the clang arguments both prompt
cases time out with "stdout is still block-buffered", while the line-number cases keep passing.

**Verification.** `flutter analyze` clean; full `flutter test` 779 pass / 14 skipped (the opt-in
`BORLAND_REAL_*` gates and this file's compiler gates). `outputStream` is a broadcast stream, so the
tests `pumpEventQueue()` after a run before asserting on the tail of the output.

### TASK-106: File Explorer Refresh button matches the Open Folder button
**Status:** ✅ DONE

The Refresh button held a narrow `⟳` text glyph. It now holds `Icons.refresh_sharp` at size 16, the same
size as the folder icon, so both header buttons are equally wide.

**Verification.** `flutter analyze` clean; `file_explorer_panel_test.dart` 7 pass. No new test.

### TASK-107: Save As suggests a file name with the language's extension
**Status:** ✅ DONE (native save panel not yet checked by hand)

`LanguageConfig.suggestedSaveName` names the Save As suggestion for an unsaved tab: the extension comes from
the tab's explicit language selection, else from the content, else `.c`. An empty buffer is suggested as
`Untitled` + extension (`Untitled.c` by default) and can be saved empty, with no warning. A tab that already
has a file keeps its name. The content check is a heuristic: Dart code with no `void main` or `dart:` import
is suggested as `.c`.

**Verification.** `flutter analyze` clean; full `flutter test` 1035 pass / 17 skipped. No new test.

**Open.** Check the suggested name in the real macOS save panel.

### TASK-108: Separator before the mini player in the menu bar
**Status:** ✅ DONE (look not yet checked in the running app)

A 2 px etched vertical line (the toolbar separator's style, colors from `ThemeService`) sits left of the
playlist button in `mini_player_bar.dart`. Part of the uncommitted player work: keep it out of git.

**Verification.** `flutter analyze` clean; full `flutter test` 1035 pass / 17 skipped. No new test.

### TASK-109: Status bar text sits 1 px lower (all themes but Hand Drawn)
**Status:** ✅ DONE (look not yet checked in the running app)

`_lowered` in `retro_status_bar.dart` shifts each segment's text 1 px down with `Transform.translate`
(status, errors/warnings, Git, LSP label, Ln/Col). The LSP square does not move. Hand Drawn is unchanged.

**Verification.** `flutter analyze` clean; full `flutter test` 1035 pass / 17 skipped. No new test.

---

### TASK-110: Player and themes merged into `main`
**Status:** ✅ DONE (merged and pushed)

`themes-and-player` (`7fb434d`: music player, new themes, TASK-106 to TASK-109) merged into `main`.
17 files conflicted. The branch copy of every code file already held all of `main`'s changes, so the
merged code equals the branch. Docs were merged by hand, keeping both sides; the editor background is
documented as `#e9e9e8`, the value in the code.

**Verification:** `flutter analyze` clean; `flutter test` 1025 pass / 17 skipped;
`flutter build macos --debug` succeeded. The app was not checked by hand.

**Open.** Check the app by hand. The `kids-edition` folder still has its changes uncommitted.

---

### TASK-111: Version 1.7.0+14 (documentation, local install)
**Status:** ✅ DONE

Version raised to `1.7.0+14`; CHANGELOG, RELEASE.md and theme counts updated. Release build installed
in `/Applications` on the development Mac. No tag and no GitHub release.

---

### TASK-112: Version 2.0.0+15 instead of 1.7.0
**Status:** ✅ DONE

The music player and new themes call for a major version. `1.7.0+14` was never tagged or released.
Release build `2.0.0+15` installed on the development Mac.

**Open.** Hand check of the app, then tag `v2.0.0` and a GitHub release with the DMG.

---

### TASK-113: Editor fonts and colors
**Status:** ✅ DONE

CMU Typewriter Text replaces Special Elite (editor and music player); a saved
`specialelite` setting maps to it. A deleted quote no longer removes the colors
of the whole file. Liga Comic Mono `= - + < > * ~` moved onto the ligatures'
axis, `=` and `-` wider. `flutter analyze` clean, `flutter test` 1024 pass /
17 skipped. Release build installed in `/Applications`.

**Open.** Hand check of the three changes.

---

### Editor fonts and colors group (2026-12-26)

- **Done:** Special Elite replaced by CMU Typewriter Text (four faces, OFL 1.1) in
  `View > Font` and the music player lettering. A saved `specialelite` setting
  maps to the new face. The bracket-thickening shadow made for Special Elite was
  removed. `flutter analyze` clean, `flutter test` passed; player and equalizer
  checked from a test render, not in the running app.
- **Done:** deleting a quote no longer removes the colors of the whole file
  (`_keepErrorsOnTheirLine`: no `illegal` rules; one-line strings and Python
  `def` / `class` headers end at the line end). An unclosed block comment or
  triple-quoted / raw multi-line string still colors what follows, as it should.
- **Done:** Liga Comic Mono `= - + < > * ~` moved onto the ligatures' axis, `=`
  and `-` wider (edited with `fontTools` in a temporary venv; noted in the
  license file and `THIRD_PARTY_NOTICES.md`).

### CMU Typewriter size + notebook paper (2026-12-26)
- **Done:** CMU Typewriter glyphs are drawn 1.2x the chosen size
  (`EditorFontFamily.glyphScale`); the row height is unchanged. Editor and
  service tests pass (637). Committed to `main`.
- **Done (2026-12-26):** notebook paper for the Hand Drawn editor
  (`CanvasPattern.ruled`, `lib/ui/retro/notebook_paper.dart`): theme white with
  grain and faint mottling, one hand-drawn blue line per row (scrolls with the
  text), red ballpoint margin line; the gutter fill and edge are dropped.
- **Done (2026-12-26):** readable selection in all 9 themes through a new
  `ThemeColorsData.textSelection`.
- **Verified:** analyze clean, `flutter test` 1034 passed, 17 skipped. Editor
  screenshots came from the test renderer, not the installed app. Committed to `main`.

### Sketchbook Paper: decorated dividers (done 2026-12-26)
- **Done:** in Sketchbook Paper only, the splitters are one band colored with
  the theme's pencil yellow, unbroken at the junction and centered both ways in
  the visible gap. Its outline matches the other frames (theme line width and
  0.25 jitter), after the user found the first, shakier line too crooked
  (`lib/ui/shell/drawn_dividers.dart`, `ThemeColorsData.drawnDividers`). The
  drag code is unchanged.
- **Verified:** analyze clean, `test/ui` passed; full `flutter test` passed
  (1034, 17 skipped) before the last outline change. Gaps measured in a test
  render (equal on both sides), not in the running app. Committed to `main`.
- **Next:** hand check of the installed app.

### Hand Drawn paper: header and new lines (done 2026-12-27)
- **Done:** design chosen by the user from previews. A fixed 38 px header closed
  by a red line with an orange upper edge; blue rules and header line from edge
  to edge (the user rejected inset lines); a double red margin line; even gray-white paper with fine grain only
  (no mottling); lines are unbroken strokes worn by paper-colored specks.
  Gutter unchanged. Other themes unchanged. Row height and strut untouched: one
  top padding shifts gutter and code together.
- **Verified:** analyze clean, `flutter test` passed (1024, 17 skipped). A
  temporary test render (`docs/previews/handdrawn_header.png`) showed aligned
  rows before and after scrolling, and a click on row 4 put the caret there.
- **Open:** not committed; not checked in the running or installed app.
- **Next:** hand check in the app (click, scroll, font sizes).
- **Done (2026-12-27):** text selection in Neon Concrete and Sketchbook Paper is
  now pale cyan / pale blue instead of yellow, so a selected word stands out on
  the yellow current line. Analyze clean, `flutter test` 1024 passed, 17
  skipped; checked in test renders, not in the running app.
- **Installed (2026-12-27):** release build of the above is in `/Applications`.
  Not committed on purpose: one commit after all open issues are fixed.
- **Changed (2026-12-27):** header height 38 -> 7 px at the user's request, so
  the header line sits right under the tabs.

### Spacing and shadows round (done 2026-12-27)
- **Done:** all themes: line numbers 6 px from the gutter edge, code 9 px
  (`gutterGap`); gutter width unchanged (depends on font size only). Chalkboard:
  `tabGap` 6, so tab shadows stand clear. Hand Drawn: header line 1.3 -> 2.34;
  every button and editor tab casts a shadow (not the Tux picture or its mute
  button); toolbar 38 px.
- **Verified:** analyze clean, `flutter test` 1024 passed, 17 skipped; window
  test renders of Hand Drawn and Chalkboard. Installed in `/Applications`, not
  committed.
- **Open:** wrapped lines should hang-indent like formatted code. Flutter's text
  field has no hanging indent; needs its own session (it touches Rules 9 and 10).

### Hanging indent for wrapped lines (done 2026-12-27)
- **Done:** a wrapped code line continues at its own indentation plus four
  columns (at most half the editor width). Flutter has no hanging indent, so it
  is painted (`lib/utils/wrap_indent.dart`, used by `BracketCodeController`):
  the space where a row ends is drawn as a line break and the next character
  inside a padded `WidgetSpan`. Offsets, the file, copy and save are unchanged.
  Gutter rows still come from the renderer (Rule 10); the strut is untouched.
- **Decision:** chosen over turning wrap off (horizontal scroll) and over a
  custom editor. Double click and Option+←/→/⌫ are repaired so the first word of
  a continuation row still counts as one word.
- **Limits:** no indent where the next word is too long for an indented row or
  starts with a Persian letter. With the caret just before the first word of a
  continuation row it shows in column 1. A ligature starting that row (`&&`,
  `!=`) is drawn as two plain glyphs.
- **Verified:** analyze clean, `flutter test` 1032 passed, 17 skipped, macOS
  debug build. A temporary probe in the real app checked every break for six
  fonts at sizes 10, 13, 16 and 24, with screenshots at 13 and 24.
- **Open:** hand check (typing with an input method, ↑/↓, Home/End, resizing);
  not installed in `/Applications`, not committed.

### Quest paper a little rougher (done 2026-12-27)
- **Decision:** painting the window with a picture of recycled paper was tried
  and rejected by the user. The generated grain stays, slightly stronger, with a
  few larger dark and green flecks (`PaperPainter`).
- **Verified:** analyze clean, `flutter test` 1032 passed, 17 skipped; a test
  render of the paper. Release build (with the hanging indent) installed in
  `/Applications`.
- **Open:** hand check; not committed. A new divider design between explorer,
  editor and console is waiting for the user's choice.

### Quest stitched dividers (done 2026-12-27)
- **Decision:** the user chose "leather notebook stitching" over a double gold
  rule and a green ribbon.
- **Done:** in Quest the splitters are drawn as a narrow leather strip with a
  dashed green thread and brass rivets (`StitchedDividerPainter`,
  `ThemeColorsData.stitchedLeather`). Dragging is unchanged; other themes are
  unchanged.
- **Verified:** analyze and `flutter test` clean; a test render of the window.
  Release build installed in `/Applications`.
- **Open:** hand check (dragging the splitters); not committed.

### Hand Drawn File Explorer paper: previews (2026-12-28)
- **Done:** three designs drawn in the theme's colors, beside the current look:
  `docs/previews/explorer_backgrounds.png` (scroll, side spiral, top spiral).
  Mock-up only, no code under `lib/` changed. The user's reference pictures
  (some watermarked stock) are not used in the app.
- **Verified:** analyze clean, `flutter test` 1032 passed, 17 skipped.
- **Open:** the user's choice of design; the user's hand-check findings, then
  one commit of all open changes.

### Hand-check fixes and spiral File Explorer (done 2026-12-28)
- **Done:** Neon Concrete: editor and console background `#EDF3FA`, dot pattern
  removed. Hand Drawn: the File Explorer is a side-bound notebook (yellow wire
  rings, red margin, short dashed rules that scroll with the tree,
  `spiral_notebook.dart`; it replaces the pencil shading); hand-written "+" on
  the new-tab button; six corners of the bottom tabs overrun a little
  (`sketch_corners.dart`); the window's left edge moved 3 px in. All Hand Drawn
  extras hang on `ThemeColorsData.notebookDetails`. Header buttons unchanged.
- **Verified:** analyze clean, `flutter test` 1032 passed, 17 skipped; window
  test renders of Hand Drawn and Neon Concrete.
- **Open:** the user has not seen these in the running app; not installed in
  `/Applications`. `windows/` and `CHANGES_FOR_GIT.txt` left out of the commit.
- **Installed (2026-12-28):** release build of commit `5058f84` is in
  `/Applications`; the previous app is in the Trash. **Next:** hand check.

### CMU Typewriter in Sketchbook and Chalkboard chrome (done 2026-12-28)
- **Done:** in Sketchbook Paper and Chalkboard the menu bar titles and the File
  Explorer (header, path bar, tree) use CMU Typewriter Text
  (`ThemeColorsData.chromeFont`). Other themes unchanged.
- **Verified:** analyze clean, `flutter test` 1032 passed, 17 skipped; window
  test renders of both themes.
- **Committed and installed** in `/Applications`. **Open:** hand check in the
  running app.

### Theme spacing and straight Sketchbook lines (done 2026-12-28)
- **Done:** Sketchbook: ruled frames, divider and player (shadows and crayon
  fill unchanged), 8 px dividers with a 2 px line, 16 px between explorer and
  editor, chrome color `#CCD4EB`. Sketchbook and Quest: 2 px more at the left
  edge. Chalkboard: 2 px more at both sides, chalk shadows 2 px further out,
  toolbar 2 px taller, 3 px white line under the row divider, editor, console
  and terminal `#1B1C17`. Quest: 14 px between explorer and
  editor. All set through `ThemeColorsData`; other themes unchanged.
- **Verified:** analyze clean, `flutter test` 1032 passed, 17 skipped; window
  test renders of the three themes (made before the Chalkboard side padding).
- **Installed** in `/Applications` (previous app in the Trash). **Open:** the user's hand check; not committed.

### Nested bracket colors (2026-12-28)
- **Done:** brackets are colored by nesting depth in all four schemes, light and
  chalk; the first level is `#AB3232` in Nordic and in the Chalkboard theme.
  Sample: `docs/previews/nested_brackets.png`.
- **Verified:** analyze clean, `flutter test` 1033 passed, 17 skipped.
- **Then:** the user approved the sample. The Quest toolbar color tried earlier
  (`#D1B7A1`) was dropped, and Quest got 2 px more under and between the editor tabs, and a gold line inside the
  Tux message box. Release build installed in `/Applications`.
- **Open:** hand check; not committed.

### Theme spacing, second round (2026-12-28)
- **Done:** Quest: 6 px under the editor tabs, 4 px above the lower strip, 6 px
  right of the explorer strip. All themes: first editor tab 2 px in; 1 px more
  between tabs (not Quest). Chalkboard: side padding 4 px, divider yellow in
  one piece, editor tab strip 2 px more above and below. Hand Drawn: window
  background `#E1EBE8` (panel bodies unchanged), shorter Terminal tab overrun.
- **Then:** Hand Drawn: `#CAEBE3` inside the Console frame and the status bar,
  round their boxes.
- **Installed** in `/Applications` and committed. **Open:** hand check.

### Ruled paper: text midway for Menlo, Monaco, Recursive (2026-12-29)
- **Done:** these three faces sit low in their row, so in Hand Drawn the printed
  lines (header line included) are drawn a little lower for them
  (`EditorFontFamily.ruleDrop`, 1 px at size 13). Text, gutter, caret and the
  current-line band do not move, so the band may sit 1–2 px above the lines.
- **Verified:** analyze clean, `flutter test` 1033 passed, 17 skipped. Temporary
  probe (removed) in the real app, 600 lines, six fonts, sizes 13/16/24, lines
  near 1, 300 and 600: the number-to-text offset does not grow down the file.
- **Installed (2026-12-29):** release build in `/Applications` (previous app in the
  Trash). **Open:** hand check; not committed.
- **Then (2026-12-29):** the user asked for a bit more in Recursive: `ruleDrop`
  0.07 → 0.12 (2 px at sizes 13–19). Checked with screenshots of the real app at
  13 and 19. Not yet installed.

### Hand Drawn File Explorer: holes without wires (2026-12-29)
- **Done:** the yellow wire rings are gone; each punched hole shows the desk
  under the sheet, with a shadow at its upper edge and light at the lower one.
- **Verified:** analyze clean, `flutter test` passed; a test render of the
  painter. Not installed, not committed.
- **Installed (2026-12-29):** release build with both changes above (Recursive
  offset, holes) in `/Applications`; previous app in the Trash. **Open:** hand
  check; not committed.

### Hand Drawn: wider explorer paper, blue toolbar (2026-12-29)
- **Done:** the explorer's desk strip is gone, the paper reaches its left edge
  and the holes are larger (radius 7.5). The toolbar alone is `#CAEBE3`, like
  the Console frame (`ThemeColorsData.toolbarColor`; other themes unchanged).
- **Verified:** analyze clean, `flutter test` passed, a test render of the
  window. Not installed, not committed.
- **Installed (2026-12-29):** release build with the wider explorer paper and
  blue toolbar in `/Applications`; previous app in the Trash. **Open:** hand
  check; not committed.

### Quest: toolbar shade and console title band (2026-12-29)
**Status:** ✅ DONE (hand check in the app still open)
**Completed:**
- The Console title band has 4 px below its content instead of 2 on Quest
  (Neon Concrete already had 4).
- New `ThemeColorsData.toolbarTopShade`: Quest paints a 3 px dark green
  (`#1F4D32`) shade under the menu bar's line. The toolbar is 3 px taller
  (38) so the buttons move down and keep their room below the shade.
- `flutter analyze` clean, `flutter test` all passed.

**Next step:** check both in the running app and adjust the shade height if wanted.

### Sketchbook: light blue backgrounds (2026-12-29)
**Status:** ✅ DONE (hand check in the app still open)
**Completed:** the file explorer, the console panel frame and the status bar are
`#BAD5FF` (`explorer` and `innerFill`); the console output box stays white.

### Larger menu and explorer text, blue tab strip (2026-12-29)
**Status:** ✅ DONE (hand check in the app still open)
**Completed:**
- All themes: menu bar titles 14 -> 15; File Explorer title 14 -> 15, path bar
  13 -> 14, file names 14 -> 15, folder arrows 13 -> 14. Row and bar heights
  unchanged. Dropdown items and the explorer's context menu unchanged.
- CMU Typewriter and LigaComicMono leave more room below their letters than
  above, so these texts are moved down (`RetroTheme.centring`, 0.09 / 0.1 of the
  font size). Arial, Tahoma and Fira Code are within half a pixel.
- Sketchbook: the editor tab strip is `#BAD5FF`
  (`ThemeColorsData.tabStripColor`; other themes unchanged).
- `flutter analyze` clean, `flutter test` 1033 passed, 17 skipped; test renders
  of Sketchbook, Hand Drawn and Chalkboard.

**Next step:** hand check, then install a release build in `/Applications` if
wanted. Not installed, not committed.
- **Installed (2026-12-29):** release build with the larger menu and explorer text and the
  blue tab strip in `/Applications`; previous app in the Trash. **Open:** hand
  check; not committed.

### Hand Drawn: toolbar/tab colors swapped, larger Console text (2026-12-29)
- **Done:** the toolbar is `#E1EBE8` (window color) and the editor tab strip
  `#CAEBE3`. In Hand Drawn only, the Console's title, buttons, output, input and
  hint are 1 px larger (`ThemeColorsData.consoleTextBump`; the saved console size
  is unchanged) and Copy All, Copy Errors, Clear and Send are 26 px tall, not 22.
- **Verified:** analyze clean, `flutter test` 1033 passed, 17 skipped; a test
  render of toolbar, tab strip and Console (temporary probe, removed).
- **Open:** hand check; not installed, not committed. **Next:** install a release
  build in `/Applications` if wanted.

### Chalkboard: more room between tabs and Console buttons (2026-12-29)
- **Done:** 3 px more between editor tabs (`tabSpacing` 3 -> 6) and between the
  Console header buttons (4/8 -> 7/11). Other themes unchanged.
- **Verified:** analyze clean, `flutter test` 1033 passed, 17 skipped; a test
  render (temporary probe, removed).
- **Installed (2026-12-29):** release build, with the Hand Drawn changes above,
  in `/Applications`; previous app in the Trash. **Open:** hand check; not
  committed.

### Chalkboard: bottom tabs, editor tabs, menu bar height (2026-12-29)
- **Done:** "Console tab" spacing means the bottom panel's tabs (Console,
  Diagnostics, ...), missed in the previous round: gaps 4 -> 7. Editor
  `tabSpacing` 6 -> 8. Menu bar 32 -> 37 (2 px above, 3 below the titles).
  Chalkboard only; the wider Console button gaps stay.
- **Verified:** analyze clean, `flutter test` 1033 passed, 17 skipped; no render.
- **Installed (2026-12-29):** release build in `/Applications`; previous app in
  the Trash. **Open:** hand check; not committed.

### Chalkboard spacing again; Neon Concrete light blue (2026-12-29)
- **Done:** Chalkboard editor `tabSpacing` 8 -> 10, bottom panel tab gaps
  7 -> 10. Neon Concrete `editorBackground` `#EDF3FA` -> `#DCE7FA` (editor,
  Console output, stdin bar, and other surfaces using that color; the line-number
  gutter is unchanged).
- **Verified:** analyze clean, `flutter test` 1033 passed, 17 skipped; no render.
- **Installed (2026-12-29):** release build in `/Applications`; previous app in
  the Trash. **Open:** hand check; not committed.

### Commit of the theme rounds (2026-12-29)
- **Done:** all theme changes above are committed (not pushed); `CHANGELOG.md`,
  `README.md` and `ARCHITECTURE.md` updated. The "not committed" notes above are
  from before this commit. `windows/` and `CHANGES_FOR_GIT.txt` stay untracked.
- **Open:** hand check of the last round; push when wanted.

### Collapsible File Explorer and Console (2026-12-29)
- **Done:** collapse buttons in the explorer header and the bottom tab row, a
  strip with an expand button when collapsed, Cmd+B / Cmd+J, Help > Keyboard
  Shortcuts and View menu labels updated. The bottom area is only hidden
  (`Offstage`), so Console and Terminal keep their output; Run / Debug re-opens
  it. Fixed: View > Toggle Console did nothing because the unused
  `showDiagnostics` flag kept the area open (flag removed; Toggle Diagnostics
  now opens that tab). No collapse button while the visualizer sits in the
  Console area. The open/closed state is not persisted.
- **Verified:** analyze clean, full `flutter test` passed (17 skipped), new
  `panel_collapse_test.dart`.
- **Open:** hand check in the running app; README shortcut list; not committed.
- **Installed (2026-12-29):** release build with the collapsible panels in
  `/Applications`; previous app in the Trash.
- **Second buttons:** each panel now has two: the explorer at the top and the
  foot, the bottom area at the left and right ends (open and collapsed).
- **Installed:** the two-button version, in `/Applications`; previous app in the Trash.
- **Left Console button** moved right, to where the editor starts (it sat under the explorer button). Not installed yet.
- **Installed:** the moved button, in `/Applications`; previous app in the Trash.
- **Open panels back to one button** (explorer full height again; only the right Console button). Two expand buttons remain on collapsed panels. Not installed yet.
- **Installed:** one button per open panel, in `/Applications`; previous app in the Trash.
- **Committed** on `main`, not pushed. The "not committed" and "Open: hand check" notes above are from before; the user accepted the result.

### J+F: move the closing bracket past the expression (2026-12-29)
- **Status:** ✅ DONE
- **Done:** auto-pairing is unchanged; J+F pressed together moves the `) ] }` at
  the caret past the next expression (name, members, calls, indexes, strings,
  groups), and pressed again past a binary operator and its right side. It stays
  on the line, stops at `,` `;` `=` and comments, and restores a selection the
  first letter replaced. Listed in Help > Keyboard Shortcuts.
  `moveCloserForward` in `lib/utils/line_edit.dart`.
- **Verified:** analyze clean, full `flutter test` passed (17 skipped).
- **Open:** hand check in the running app; not installed, not committed.
- **Follow-up (2026-12-29):** a blank after the closer is now passed one per
  press, caret included (`{|} a` -> `{ |}a` -> `{ |a}`). Installed in `/Applications`
  (previous app in the Trash).
- **Commit:** held at the user's request; include these changes in the very next
  commit (file list in `CHANGES_FOR_GIT.txt`).

### Editor fixes: bracket pair, plain `int`, no completion in quotes (2026-12-29)
**Status:** ✅ DONE (not committed; not yet checked by hand in the app)
- An unclosed `(` / `[` no longer costs the enclosing `{ }` its pair (`bracket_match.dart`).
- `for (` counts as a statement start; a fully typed plain type (`int`) stays first
  above `int8_t`, and the popup closes when it is the only match (`completion_filter.dart`).
- No automatic completion inside quotes, except Dart `${}`, Python f-string `{}` and
  `#include "…"`. Ctrl+Space still works.
- `flutter analyze` clean, `flutter test` all passed (1043, 17 skipped).

**Open (agreed with the user, next session):**
1. ✅ DONE (2026-12-29) Indent on save. C/C++ with unmatched brackets (`clang-format`
   exits 0 on them, so they are checked first) and Dart rejected by `dart format` are
   indented by `{}` depth, 2 spaces (`lib/utils/brace_indent.dart`); braceless bodies
   and `case` bodies get no extra level there. Python unchanged (`black`). ARM64:
   labels / preprocessor column 0, the rest 4 (`lib/utils/asm_format.dart`).
2. ✅ DONE (2026-12-29) Selection highlight: the editor is a plain `TextField`, so
   `selectionHeightStyle: BoxHeightStyle.strut` is enough (no own painter). Measured in the
   real app: 0.00 px off the row grid for all 6 fonts at sizes 8-32 (the default was up to
   5.7 px off). Empty lines inside a selection still show no highlight, as before.

**Next:** hand check of both in the installed app (release installed in `/Applications`
2026-12-29, previous app in the Trash); not committed (include in the next
commit with the files in `CHANGES_FOR_GIT.txt`).

### Bold brackets at sizes 11-16 (2026-12-29)
**Status:** ✅ DONE. `( ) [ ] { }` are bold in every font at editor sizes 11-16
(`boldBracketsAt`); other sizes unchanged. At the user's request this and all the
pending work above was committed, pushed to `origin/main` and installed in
`/Applications`. **Open:** hand check in the installed app.

### Embedded debugging, Live Values and readable panels (planned 2026-12-30)
**Status:** 📋 PLANNED, no code changed yet. Tasks, order and traps:
`docs/EMBEDDED_DEBUG_PLAN.md`. Phase 6 (chip simulator) is a design only; it will come from
joining with `embedded_lab`.
**Next:** session A, task T1.1 (gutter numbers one row off after a wrapped line).

### Session B of the embedded debug plan (2026-12-30, done by DeepSeek, reviewed by Claude)
**Done:** T1.2 `char *` shows its text (checked by hand), T1.3 Run menu keeps the tab's
language, T1.4 the debugger splitter resizes the sidebar. `flutter analyze` clean,
`flutter test` 1047 passed / 18 skipped, real animate test 5 passed. Committed and pushed.
**Checked by hand:** T1.4 (the gutter stayed in step while lines wrapped).
**Open:** hand check of T1.3 (menu); T1.1 (not reproduced yet, no code changed);
T1.5 (breakpoint dot and diagnostic square do not fit the gutter strip);
T1.6 (the stop snapshot is lost after output without a newline).
**Next:** hand check, then session C (T2.1, T2.2).

### T1.6: stop snapshot lost after output without a newline (2026-12-30)
- **Done:** the C, ARM64 and Python debuggers find the stop marker anywhere in a line; the text
  before it is handled as ordinary output. `flutter analyze` clean; a temporary protocol probe
  (deleted) passed for C and Python.
- **Open:** hand check in the app; full `flutter test` and the real animate test at the end of
  the session. T1.7: a prompt without a newline stays hidden until the next newline.
- **Next:** session C (`docs/prompts/session_c_deepseek.md`).

### T2.1 and T2.2: cleanup and removal of the fake Watch (2026-12-30)
- **Done:** unused files (24 MB) and dead code moved to `~/.Trash/classic_code_editor_cleanup`;
  the Watch tab and `DebugService` removed; bottom tabs are the `BottomTab` enum. T1.6 was also
  checked with real lldb. `flutter analyze` clean, `flutter test` 1043 passed / 18 skipped, real
  animate test 5 passed, `flutter build macos` passed.
- **Open:** T1.1, T1.5, T1.7, hand check of T1.3.
- **Next:** session D (T2.3, T2.4).

### T2.3 and T2.4: one text standard for the panels (2026-12-30, DeepSeek, reviewed by Claude)
- **Done:** `lib/ui/retro/panel_text.dart` holds every panel text style; `secondaryText`,
  `panelError`, Terminal and source-control status colors are in `ThemeService`; Console,
  Diagnostics, Source Control, Terminal, the debugger panels and the language dropdown use
  them. `flutter analyze` clean, `flutter test` 1044 passed / 18 skipped, real animate test 5
  passed. Screenshots of four themes (made with a temporary probe, since removed) are in
  `build/panel_shots/`.
- **Open:** the user's look at the screenshots and the app. T1.1, T1.5, T1.7, hand check of T1.3.
- **Next:** session E (T2.5).

### Chat: put aside for now (decided 2026-12-30)
- **Decision:** no chat code in the editor until the current work is finished. The chat bot is
  added later, inside this one editor codebase (no second editor copy in the commits).
- **Keep possible (nothing to build now):** the chat goes through its own class in `lib/services`;
  its context comes from what exists (`LanguageRunnerService` output, diagnostics, the active tab
  in `FileService`); its panel can be one more `BottomTab`; nothing is sent without a user action.
- **Reference, outside this repo:** `~/Developer/offline_chat` (the Swift chat app, without the
  editor connection).

## 2026-12-30 — Session E: Live Values docked or floating

- **Done:** T2.5. Live Values opens on every debug session and stays closed after × until the
  next one. It is docked when the bottom body is wide enough (floating below 560 px, docked
  again above 600 px), otherwise a draggable, resizable window (`live_values_dock.dart`).
  Captured values and the window's place live in `LiveValuesController`. `analyze` clean, 1047
  tests passed (18 skipped), real Animate 5 passed; checked with temporary shell screenshots.
- **Note:** with the 800 x 600 minimum window it floats only while the music visualizer sits in
  the bottom area.
- **Open:** the user's hand check in the app. T1.1, T1.5, T1.7, hand check of T1.3.
- **Next:** session F (T2.6, T2.7, T2.8).

## 2026-12-30 — Session F: types and changes, Dart values, Registers tab

- **Done:** T2.6, T2.7, T2.8 (DeepSeek V4.1 Flash 1214 via OpenRouter, reviewed by Claude).
  Live Values rows are `name  value  type` and mark values that changed since the last stop.
  Dart lists, sets, maps, typed data and objects show their content, with public type names.
  The `Vars` tab is gone; ARM64 has a `Registers` tab and Live Values does not open by itself
  there. `flutter analyze` clean, `flutter test` 1052 passed / 18 skipped, real animate test 5
  passed. The Dart values were also checked once against a real VM (temporary probe, removed).
- **Open:** the user's hand check in the app (Live Values, a Dart list growing under Animate,
  Registers on a `.s` file). T1.1, T1.5, T1.7, hand check of T1.3.
- **New bug, T1.8 (older than this session):** a Dart breakpoint set before Debug starts is
  rejected by the VM (`Isolate must be runnable`) in `dart_debugger.dart`, because breakpoints
  are mirrored before the isolate is ready. Seen in the real-VM probe.
- **Next:** session G (T3.1, T3.2, T3.5). Commit only on the user's order.

## Session G (2026-12-30)

### T1.8: Dart breakpoints set before Debug
- **Done:** `dart_debugger.dart` waits until the isolate is runnable before mirroring the
  breakpoints; a rejected one is reported in the Console (DeepSeek V4.1 Flash 1214, reviewed by
  Claude). `flutter analyze` clean, Dart debugger tests 29 passed, and a real-VM probe stopped
  on a pre-set breakpoint (temporary test, removed).
- **Open:** full test run at the end of the session.
- **Next:** T3.1.

### T3.1: raw integers in the stop payload
- **Done:** `Variable` and `DebugSnapshot` carry optional `raw`, `size`, `signed`; filled by the
  C/C++ and Python helpers and for Dart `int` (DeepSeek, reviewed by Claude, who removed `raw`
  for `bool` and enums). `flutter analyze` clean; checked with real lldb (`uint64` max, `int64`
  min, `uint8_t`, pointers) and real Python (temporary probe, removed).
- **Open:** full test run at the end of the session.
- **Next:** T3.2.

### T3.2: decimal, hex and binary
- **Done:** pure `lib/utils/number_format.dart`; a saved `DEC | HEX | BIN` switch in the Live
  Values title bar; a click on an integer row opens a bit view with changed bits marked `*`
  (DeepSeek, reviewed by Claude). `flutter analyze` clean, related tests passed, screenshots at
  220 and 420 px checked.
- **Open:** the user's hand check in the app; full test run at the end of the session.
- **Next:** T3.5.

### T3.5: base converter
- **Done:** `Tools > Base Converter...` and a `0x` toolbar button open
  `ui/retro/base_converter_dialog.dart`; the toolbar strip now scrolls sideways in a narrow
  window (DeepSeek, reviewed by Claude; screenshots at 800 px checked).
- **Session G closed:** `flutter analyze` clean, `flutter test` 1092 passed / 18 skipped, real
  animate test 5 passed. Committed, not pushed.
- **Open:** the user's hand check (pre-set Dart breakpoint, DEC/HEX/BIN and bit view, base
  converter). T1.1, T1.5, T1.7, hand check of T1.3. Two older test files are not
  `dart format` clean (`panel_text_contrast_test.dart`, `source_control_tab_test.dart`).
- **Next:** session H (T3.3, the real Watch).

### T3.3: a real Watch (session H)
- **Done:** a Watch tab in the bottom area; expressions are evaluated at every stop for C/C++
  (lldb, JIT off), Python (`eval` in the frame) and Dart (`evaluateInFrame`); ARM64 says it is
  not available. Assignments, `++`/`--` and comments are refused before anything is sent
  (`utils/watch_expression.dart`). The list lives in memory only.
- **Known limits:** Python and Dart expressions can call functions; `print()` in a Python watch
  shows in the Console; all Dart watches share a 1 s budget per stop.

### T1.5: gutter markers
- **Done:** the strip holds the markers unscaled; the paused arrow is drawn over the breakpoint
  dot. The gutter is 61 px at size 13 (was 58).
- **Session H closed:** `flutter analyze` clean, `flutter test` 1132 passed / 21 skipped, real
  C, Python, Dart watch tests and the real animate test passed. Not committed.
- **Open:** the user's hand check (Watch tab, arrow over the dot, session G items). T1.1, T1.7,
  hand check of T1.3.
- **Next:** session I (T3.4, bytes view).

### Theme spacing tweaks (after session H, asked by the user)
- **Done:** Neon Concrete: the whole window sits 3 px from the left edge (`leftInset: 3`).
  Quest: editor tabs and "+" sit lower (`tabTop: 5`), and the debugger/editor splitter uses the
  same right margin as the explorer splitter. Chalkboard: toolbar gaps are 3 px wider.
- **Checked:** `flutter analyze` clean, `flutter test` 1132 passed / 21 skipped. Not committed.
- **Open:** the user's look in the restarted app.

### Base converter gauge and test trim (asked by the user)
- **Done:** the toolbar's `0x` button is gone; `ui/shell/base_converter_gauge.dart` (a dashboard
  gauge, colors `gaugeScreen`/`gaugeDigits`/`gaugeDim`) is pinned at the end of the bottom tab
  row. Tools menu unchanged. Screenshots at 800 px for nine themes: `build/panel_shots/gauge_*`
  (taken before the `0x` ligature fix). Removed the screenshot-only Watch test and shortened
  `number_format_test.dart` (36 tests to 13).
- **Open:** the user's look in the app.

### Session I: T3.4 Bytes view
- **Done:** a Bytes tab in the debugger sidebar for C/C++ (not ARM64, Python or Dart): variable,
  expression or `0x` address; 64 bytes as offset, hex, ASCII; previous/next; word size 1/2/4
  little endian; bytes changed since the last stop marked; labelled Mac memory; assignments
  refused; read with `process.ReadMemory` in the lldb helper.
- **Checked:** `flutter analyze` clean, `flutter test` 1108 passed / 22 skipped, real bytes test
  `test/integration/c_bytes_real_test.dart` (`BORLAND_REAL_BYTES_TEST=1`), real C watch test and
  real animate test passed. Not committed.
- **Open:** hand check of the Bytes tab in the app.
- **Next:** session J (T4.1, T4.2).

### Next small task (asked by the user, 2026-12-30)
- **Pin the window:** a button with only a pin icon that keeps the app window on top of other
  apps (pressed = pinned). Place it next to the Theme button on the toolbar. No new package
  expected (a small native macOS channel).

### Window pin button (done 2026-12-30; Haiku, reviewed by Claude)
- **Done:** a pin button left of Theme; sunken while pinned; `WindowPinService` over the native
  channel `classic_code_editor/window` sets `window.level`. Not saved: the app starts unpinned.
- **Checked:** `flutter analyze` clean, pin and toolbar tests passed, `flutter build macos
  --debug` passed. Not committed.
- **Open:** hand check in the running app (does the window stay above other apps).
- **Next:** session J, T4.1.

### T4.1: chip profiles and build (done 2026-12-31; DeepSeek parsers, Haiku service, Claude review)
- **Done:** `chip_profile.dart`, `chip_output_parser.dart`, `chip_memory_service.dart`
  (ATmega328P links the whole program; STM32F103RB measures the user's object file only).
  Review fixed: a hang after a timeout, a file without a C extension, `/private` left in paths,
  a 4 GB linker marker in the symbols.
- **Checked:** `flutter analyze` clean, parser tests, real test with both compilers
  (`BORLAND_REAL_CHIP_TEST=1`), a temporary probe for C++, stack files and compile errors.
  Not committed.
- **Open for T4.3:** AVR symbols still include runtime names (`__vectors`, `L0`, ...).
- **Next:** T4.2, the Memory tab.

### T4.2: the Memory tab, and ATmega32 (done 2026-12-31; two Haiku workers, Claude review)
- **Done:** a `Memory` bottom tab for C and C++ tabs: saved chip choice, `Measure` button, Flash
  and static RAM bars (warning above 75 %, error above 90 %), old result marked outdated.
  `memory_controller.dart`, `ui/memory/memory_panel.dart`. ATmega32 added (asked by the user).
  Review fixed: an edit during a measurement looked current; rounded chip menu; chip name
  unreadable on dark themes.
- **Checked:** `flutter analyze` clean, full `flutter test`, real test with both compilers for
  all three chips, `flutter build macos --debug`, screenshots `build/panel_shots/t42_*`.
  Not committed.
- **Open:** hand check in the running app (pin button, Memory tab).
- **Next:** session K (T4.3, T4.4, T4.5).

### More chips (asked by the user, 2026-12-31)
- **Done:** ATmega2560 (Arduino Mega), STM32F103C8T6 (Blue Pill) and ESP32 (WROOM-32). The ESP32
  compiler is taken from the Arduino IDE's `esp32` package; only the user's own code is measured.
  ESP32 limits are the Arduino defaults (1.25 MB app partition, 320 KB static DRAM).
- **Checked:** `flutter analyze`, full `flutter test`, real test for all six chips, debug build.
- **Limit:** plain C/C++ only; a file that includes `Arduino.h` or ESP-IDF headers does not build.

### Pin button pictures (asked by the user, 2026-12-31; done, not committed)
- **Done:** 6 px between the pin and Theme; `ui/retro/pin_icon.dart` with the user's pictures
  (backgrounds removed, `assets/icons/pin_*.png`): pixel pin for the four Windows themes, pencil
  for Sketchbook and Hand Drawn, chalk for Chalkboard, black for Neon Concrete, green for Quest.
- **Checked:** analyze and full tests in a temporary copy without session K's unfinished files.
- **Open:** hand check; where the pictures come from (before a public release); Neon Concrete
  button colors (the faces are already pure white).

### Pin button: locked pictures (asked by the user, 2026-12-31; done, committed)
- **Done:** the pin picture now changes with a click. Unpinned keeps the tilted pictures; pinned
  shows an upright pushed-in pin with its own picture in each of the nine themes
  (`assets/icons/pin_locked_<theme id>.png`, drawn by code, original art).
- **Checked:** `flutter analyze` clean, shell and retro tests (the pin test covers all nine
  themes), screenshot `build/panel_shots/pin_locked_all.png`.
- **Open:** hand check in the running app.

### Neon Concrete base converter gauge frame (asked by the user, 2026-12-31; done, committed)
- **Done:** all four outer edges of the gauge take the file explorer's indigo (`gaugeFrame` in
  `theme_service.dart`); its top and left edges were the panel's own gray. Other themes unchanged.
- **Checked:** `flutter analyze`, shell and retro tests, a render of the gauge.
- **Open:** hand check in the running app.

### Memory tab look and Live Values spacing (asked by the user, 2026-12-31; done, not committed)
- **Done:** taller Measure button (27 px) with bigger bold text and its own color; a frame around
  the chip picker; per-theme box, track and bar colors (`ui/memory/memory_style.dart`);
  `RetroButton.faceColor`; 3 px between DEC, HEX and BIN in Live Values.
- **Checked:** full `flutter test` passed; screenshots of nine themes
  (`build/panel_shots/memory_all.png`). One analyze warning is in session K's `chip_symbols.dart`.
- **Note:** `memory_panel.dart` also holds session K's work: commit it together with session K.

### Later ideas (asked by the user, 2026-12-30; only after phase 6, not approved for work)
- **Typing sparkles:** tiny stars scatter around the caret while typing, like a magic wand.
- **Typing shake:** the screen shakes while writing code; faster typing shakes more.
- Both are **off by default**, each with its own on/off switch. No new package expected.
- **Shake sounds:** with the shake, matching sounds (thunder, gunshot, and the like), scaled to
  how strong the shake is. Sounds must be original or freely licensed; playback like
  `TuxSoundService` (`afplay`, no audio package).
- **"Hooti!" cheer:** after a good result (a clean build, or a run that passes after a failure),
  a man in a black shirt slides in from the right toward the middle, shouts "Hooti!" and leaves.
  In the spirit of old fighting games, but an original character and original sound (no Mortal
  Kombat art, audio or real person's likeness). Optional, off by default.

### Theme tweaks after session I (asked by the user)
- **Done:** Neon Concrete: editor, Console and input line 5% darker (`#D1DBEE`); the debugger
  sidebar has the Console's indigo header and light blue fill. Hand Drawn: the debugger fill is
  the Console's pale blue (`#CAEBE3`). Quest: 3 px more before the first editor tab and after "+".
- **Checked:** `flutter analyze` clean, `flutter test` 1108 passed / 22 skipped.
- **Bytes hand check:** the dump works in the app; the changed-byte mark is still to be seen.
  It only shows for bytes that were already on screen at the previous stop.
- Sketchbook: the debugger's outer frame and tab row use the Console and explorer blue
  (`#BAD5FF`); the panel inside keeps its own color.
- Hand Drawn: inside the debugger's panels the ground is the editor's white (`#F3F3F1`); the
  yellow title bars and the blue outer frame stay.
- Neon Concrete: the title bar of the debugger's panels (Call Stack and the like) is yellow.

### Small fixes after the theme tweaks (asked by the user)
- **Done:** buttons sink softly (130 ms down, 240 ms back) in every theme; explorer rows light up
  on the first click (double click still opens); the editor's "Type code here" hint is smaller.
- **Checked:** `flutter analyze` clean, `flutter test` 1108 passed / 22 skipped.
- **Open:** the user's look at the press animation in the app.

### Explorer scroll error and Neon Concrete ground (2026-12-31; done)
- **Done:** "ScrollController attached to multiple scroll views" in the File Explorer: both
  notebook `CustomPaint`s stay in the tree and `DashedRulesPainter` reads the newest position.
  Neon Concrete: ground `#F5F5F5` -> `#D4D4D4` (option C, chosen by the user from
  `build/panel_shots/neon_options.png`, a recolored test shot); the Auto field is white there.
- **Checked:** `flutter analyze` clean, `flutter test` 1117 passed / 28 skipped (session K's work
  was still in progress). The error was reproduced by switching to Hand Drawn, not by starting
  a debug session.
- **Committed:** this fix, the Neon Concrete ground and Auto field, the pin pictures and the
  Live Values spacing. **Not committed:** the Memory tab look (shares `memory_panel.dart` with
  session K) and session K's own work.
- **Open:** hand check in the running app (Neon Concrete buttons; debug start in Hand Drawn).

### T4.3: what takes the room (session K, 2026-12-31; DeepSeek pure functions, Haiku UI, Claude review)
- **Done:** under the bars the Memory tab lists the largest symbols of the user's file (section and
  bytes, click jumps to the line) and, apart, runtime, libraries and headers. A `const` / `PROGMEM`
  hint shows only when `utils/chip_symbols.dart` is sure the variable is never written. Review
  limited the hint to `.c` files (C++ references could write unseen). New look of the tab:
  `ui/memory/memory_style.dart`, one set of colors per theme.
- **Checked:** `flutter analyze` clean, `flutter test` 1117 passed / 28 skipped, real chip test,
  a temporary probe (six chips with C and C++, panel at 220 px, click, hint, outdated), debug
  build. No screenshot taken.
- **Open:** hand check in the app. T4.4 and T4.5 are not started.
- **Next:** T4.4, then T4.5.

### T4.4 and T4.5: stack, heap calls, struct layout (session K, 2026-12-31; DeepSeek, Haiku, Claude review)
- **Done:** the Memory tab lists the stack frame per function (dynamic and over 10 % of RAM
  marked), the `malloc` / `free` / `new` / `delete` calls with their lines, and on ARM each struct
  with offsets, holes and the size when ordered by size. AVR says there is no padding; ESP32 says
  not available. No ordered size for bit fields, base classes, virtual classes or own alignment.
  Review fixed four bugs: members with parentheses were dropped, a declared-only struct broke the
  alignment probe, a virtual class got a wrong ordered size, GCC's `cpp)` stack name.
- **Checked:** `flutter analyze` clean, `flutter test` 1120 passed / 28 skipped, real chip test,
  a temporary probe (six chips with C and C++, panel at 220 px, clicks), debug build.
  Committed, not pushed.
- **Limit:** on AVR, C++ with `new` / `delete` does not link (avr-libc has no `operator new`), so
  the measurement shows the linker error.
- **Open:** hand check in the app (no screenshot taken).
- **Next:** session L (T5.1, T5.2).

### T5.1: Run with Memory Check (session L, 2026-12-31; DeepSeek parser, Haiku run and UI, Claude review)
- **Done:** `Run > Run with Memory Check` for C and C++ (ASan + UBSan); normal Run unchanged.
  `utils/sanitizer_report.dart`; a clickable summary bar above the Console output. Review made an
  AddressSanitizer report win over an earlier UBSan line (except `SEGV`).
- **Checked:** `flutter analyze` clean, parser and `test/ui/shell` tests, temporary probes with the
  real clang (overflow, use after free, signed overflow, null pointer, clean run; bar at 200 px and
  its click). Not committed.
- **Limit:** no leak check (Apple's ASan).
- **Open:** hand check in the app.
- **Next:** T5.2.

### T5.2: jump from the call stack (session L, 2026-12-31; Haiku, Claude review)
- **Done:** a click on a Call Stack row opens its line (`file:line`, full path as tooltip); runtime
  frames and other files are inert. C/C++ also shows the frame's variables, watches and Bytes
  (`borland_frame` in the lldb helper); the paused arrow stays on the top frame and stepping
  reselects it. Review hid the changed marks in other frames and made unsaved tabs work (frame
  click and the memory-check bar).
- **Checked:** `flutter analyze` clean, `flutter test` 1131 passed / 29 skipped, real tests for
  frames (new), Animate, Bytes, Watch and the lldb lifecycle / stdin / ARM64 set, debug build.
- **Limit:** frames in headers or other project files do not open.
- **Open:** hand check in the app (also the unsaved-tab jump).
- **Next:** session M (T5.3).

### T5.3: conditional breakpoints (session M, 2026-12-31; DeepSeek helpers, Haiku engines and UI, Claude review)
- **Done:** right click on a gutter breakpoint > `Condition...` (C, C++, Python, Dart; not ARM64).
  A `?` marks the dot, Breakpoints shows `if <condition>` on a second line. Assignments, backticks
  and control characters are refused (`utils/breakpoint_condition.dart`). A condition that cannot be
  evaluated stops the program and says why in the Console. Dart checks it at the pause and resumes
  silently when false; a stop reached by stepping is always shown.
- **Checked:** `flutter analyze` clean, `flutter test` 1138 passed / 33 skipped, real tests for C
  conditions, Dart conditions and pause, Animate, debug build, screenshots
  `build/panel_shots/t53_*`. The panel's second line came after that run: `analyze` and `test/ui`.
- **Limit:** a Dart condition in a hot loop slows the program (one pause per hit).
- **Open:** hand check in the app. Not committed.
- **Next:** session N (T5.4, independent review).
- **Hand check (user, 2026-12-31):** C condition `i == 5` and broken condition pass in the app.
  Fixed: the breakpoint dot stuck out around the paused arrow; the paused line now shows the
  arrow only (`analyze`, `test/ui`, debug build). Refused `i = 5` passes too.
  Python passes (arrow only on the paused line).
  Open: Dart.

### UI: larger top bar, thicker separators, "+" button (2026-12-31)
- **Done:** menu bar 32 > 40 px (Chalkboard 45), the mini player magnified 1.25x. Menu names 17
  (Sketchbook and Chalkboard 18.5), space per side of a name 6 (Chalkboard 7, Hand Drawn 8).
  `|` separators twice as thick (`RetroSeparator`), the player's as tall as the toolbar's: Chalkboard
  lime, Quest lighter green, Hand Drawn a piece of the editor's red header rule (`paintHeaderRule`).
  The "+" is 3 px taller, 3 px clear of the last tab (Chalkboard and Quest more). Neon Concrete:
  explorer splitter and each side of it +2 px; Console splitter +2 px and 3 px lower, the bottom
  area gives up those 5 px.
- **Checked:** `flutter analyze lib test` clean, `flutter test` 1138 passed / 33 skipped, hand check
  in the app by the user. Committed, not pushed.
- **Limit:** at the 800 px minimum window the player shrinks back to about its old size.
- **Next:** session N (T5.4, independent review). Open hand check: Dart breakpoint condition.
- **Hand check (user, 2026-12-31):** the Dart breakpoint condition passes (stops only at `i == 5`,
  `total = 10`). T5.3 is fully checked by hand.

### T5.4: final review (session N, 2026-12-31; Claude, no subagents)
- **Done:** reviewed the debugger, chip memory, memory check and `utils/` changes of phases 1-5
  against `AGENTS.md` (not every widget line by line). `flutter analyze` clean, `flutter test`
  1138 passed / 33 skipped, all 16 real-tool test files passed one at a time. File lists and
  features updated in `AGENTS.md`, `ARCHITECTURE.md`, `README.md`, `docs/DEBUGGING.md`.
- **Test note:** real tests run together with the whole suite hang and give 8 false failures;
  run them one file at a time.
- **Bug found and fixed:** the C/C++ Call Stack sent the row index as the lldb frame number,
  though frames without source are dropped (in a `qsort` comparator a click on `main` showed no
  variables). Each row now keeps its lldb number (`StackFrame.nativeIndex`); a stop inside code
  without source selects no row. New real test in `c_frames_real_test.dart`; `analyze` clean,
  `flutter test` 1138 passed / 34 skipped, real frames, Animate, ARM64, lifecycle, Bytes, Watch
  and condition tests passed one at a time. Not checked: a stop inside code without source.
- **Notes (open):** `ui/memory/memory_style.dart` keeps its colors outside `ThemeService` (rule 3);
  `utils/chip_symbols.dart` is 1804 lines for one `const` / `PROGMEM` hint.
- **Tests removed (approved by the user):** one duplicate and two trivial watch tests; the C one
  stays because it also checks ARM64. `analyze` clean, `flutter test` 1135 passed / 34 skipped.
- **Committed, not pushed.**
- **Waiting for the user:** hand checks. T1.1 and T1.7 are still open.
- **Next:** the hand check list of this session, then T1.7 or T1.1 in a new session.

### T1.7: a prompt without a newline in the debug Console (2026-12-31; Claude, no subagents)
- **Cause:** lldb delivered `Enter x: ` at once, but `LineSplitter` in `c_debugger.dart` held it
  until the next newline.
- **Done:** `utils/partial_line_splitter.dart` releases an unfinished line after 100 ms (never a
  `@@` protocol line or an `(lldb)` prompt). Used for lldb stdout, so ARM64 gets it too.
  `flutter analyze` clean, `flutter test` 1135 passed / 34 skipped, real stdin, frames, Animate,
  ARM64 breakpoint, lifecycle, Watch, Bytes and condition tests passed one at a time. A temporary
  real-lldb test (deleted) showed the prompt before the input was sent.
- **Not changed:** the Python and Dart debuggers (their debug sessions take no program input).
- **Hand check (user, 2026-12-31):** passed. Committed, not pushed.
- **Open:** hand checks of T5.4; T1.1.
- **Next:** T1.1 in a new session.

### T1.1: empty row before a wrapped `{` (2026-12-31; Claude, no subagents)
- **Cause:** the C++ highlighter leaves an empty span where `function` ends, on its `{`. When the
  break fell there, `applyWrapBreaks` took the empty span for the one ending on the break's space
  and painted a second newline: an extra row, and painted offsets one past the buffer's.
- **Done:** `utils/wrap_indent.dart` skips empty spans. A width sweep in
  `editor_wrap_indent_test.dart` fails without the fix and passes with it.
- **Checked:** `flutter analyze lib test tool` clean, `flutter test` 1138 passed / 34 skipped,
  `probe_baseline` (band on the number row), click probe (line 400 correct). Other sessions were
  editing the same checkout at the time (pin, panel animation).
- **Found:** `tool/probe_click_line.dart` no longer builds or runs (old `requestCompletion`
  signature, `flutter/material.dart` import). Run from a temporary fixed copy; not changed.
- **Open:** hand check in the app. Committed, not pushed.

### Panel animations, stage 1: shared fx, CRT and Genie (2026-12-31; Claude, no subagents)
- **Done:** `ui/fx/`: the layout changes at once and a snapshot of the panel animates on a layer
  above (no clicks, no focus). Turbo Pascal: CRT off/on for the explorer, Console and Live Values
  (docked, floating). Every theme: the player drawer and visualizer box pour into their button and
  spring out (replaces the drawer's slide). A new click replaces a running animation.
- **Checked:** `flutter analyze lib test` clean, `flutter test` 1138 passed / 34 skipped (includes
  `test/ui/fx`), debug build, frames captured from the running app (`build/fx_shots/`).
- **Not checked:** Live Values animation on screen (needs a debug session); Reduce Motion on macOS.
- **Open:** hand check in the app. Committed, not pushed.
- **Next (after approval):** stage 2: VC++/Delphi/VB zoom frame and pixel fade; Sketchbook/Hand
  Drawn fold and pencil frame; Chalkboard eraser; Neon flicker; Quest scroll.
- **After the user's hand check (2026-12-31):** player animation 1125 / 950 ms, CRT 950 / 800 ms
  (open / close). Fixed: docking or hiding Live Values built the Console and Terminal anew and lost
  their output. `flutter test` 1138 passed / 34 skipped; the user confirmed the fix. Not committed.
  With the Console closed, the Live Values button still opens and closes the whole bottom area.

### Panel animations: Live Values with a closed Console, slower timing (2026-12-31; Claude, no subagents)
- **Cause:** `PanelLayout` showed the whole bottom area while a docked Live Values pane was open.
- **Done:** with the Console closed Live Values floats; it docks again when the Console opens
  (`LiveValuesController.bottomHidden`, set by the shell). CRT 1140 / 960 ms, Genie 1350 / 1140 ms
  (open / close, 20% longer). New test `live_values_closed_console_test.dart` failed before the fix.
- **Checked:** `flutter analyze` clean, `flutter test` 1139 passed / 34 skipped.
- **Open:** hand check in the app. Not committed (with the previous stage 1 follow-up changes).
- **Next:** stage 2 for the other themes, all in one go (requested by the user), after plan approval.


### Panel animations, stage 2: the other themes (2026-12-31; Claude, no subagents)
- **Done:** explorer, Console and Live Values animate in every theme: VC++/Delphi/VB zoom outline
  and pixel dissolve, Sketchbook/Hand Drawn fold with a pencil line, Neon Concrete board eraser,
  Chalkboard neon flicker (the last two swapped on the user's request), Quest scroll. Timing as CRT,
  1140 / 960 ms. The player keeps Genie.
- **Checked:** `flutter analyze` clean, `flutter test` 1139 passed / 34 skipped (`panel_fx_test`
  runs every theme), mid-animation frames from the running app (`build/fx_shots/`).
- **Not checked:** floating Live Values animation on screen; Reduce Motion on macOS.
- **Found, not fixed (older):** collapsing the explorer or Console throws "renderObject of inactive
  element" in `drawn_dividers.dart` (seen in Sketchbook and Quest, debug build); `panel_fx_test`
  tolerates exactly that error.
- **Open:** hand check in the app. Not committed. **Next:** the divider fault, if approved.

### Divider painters after a collapse (2026-12-31; Claude, no subagents)
- **Cause:** the drawn and stitched divider painters asked a splitter that had just left the tree
  for its render object.
- **Done:** `PanelLayout` hands them only the splitters on screen; `panel_fx_test` no longer
  tolerates the error (it failed before the fix). `flutter analyze` clean, `flutter test` passed.
- **Open:** hand check of all panel animations; not committed.

### Neon Concrete eraser tuning (2026-12-31; user's hand check)
- The other animations passed the hand check. Eraser: lower sweeps (about 55 px, was 90) and slower:
  1500 / 1270 ms, explorer 1900 / 1600 ms (open / close).
- **Open:** hand check of the eraser; not committed.

### Base Converter gauge frame (2026-12-31; user's request)
- The black screen has the same 2 px frame on all four sides in every theme (was 2 px top / left,
  1 px bottom / right, plus an inner shadow line). **Open:** hand check; not committed.

### Base Converter genie and slower Neon eraser (2026-12-31; user's request)
- **Done:** the Base Converter springs out of its gauge and pours back with the player's genie
  animation and speed (1350 / 1140 ms) in every theme (`ui/fx/genie_dialog.dart`; bottom middle of
  the window when the gauge is hidden). Neon eraser 30% slower: 1950 / 1650 ms, explorer
  2470 / 2080 ms.
- **Checked:** `flutter analyze` clean, `flutter test` passed (`panel_fx_test` opens and closes the
  converter), frames from the running app (`build/fx_shots/base_converter.png`).
- **After the hand check:** Neon eraser another 20% slower (2340 / 1980 ms, explorer 2960 / 2500);
  the other theme animations 10% slower (1250 / 1060 ms). Genie unchanged.
- **Committed, not pushed.** **Open:** `README.md` does not say that Live Values floats while the
  Console is closed; Reduce Motion on macOS not checked.

### Run > Animate three times slower (2026-12-31; user's request)
- Slow / Normal / Fast are 3.6 / 2.1 / 0.9 s per line (were 1.2 / 0.7 / 0.3). `README.md` updated.
- **Open:** hand check. Committed, not pushed.

### State at the end of 2026-12-31
- The user's hand check: all good; Animate at three times the delay is what was wanted.
- **Committed, not pushed.**
- **Next (tomorrow):** the user's small touches and final test, then decide on squashing the
  unpushed commits, push, and release the final version.

### Tux monitor rules (2026-12-31; user's request, Claude, no subagents)
- **Done:** Python covered; error kind read from compiler output (not Diagnostics); C / C++ build
  warnings and Dart warnings give `warning`; Debug reports like Run; UBSan errors are not a
  success; idle timer off while running or debugging and restarted by a result; idle messages are
  separate from warning messages. Fixed on the way: Stop in a C / Dart debug could report a crash,
  a finished Dart debug session printed no exit code, stderr could arrive after the exit line.
- **Checked:** `flutter analyze` clean, `flutter test` passed; temporary tests (deleted) ran real
  clang, dart, python3 and lldb, all states as expected.
- **Limits:** plain clang warns about few things (no `-Wall`); an `abort()` inside a library during
  C debug has no source line and is not reported.
- **Open:** hand check in the app. Not committed.

### Panel animations by theme changed (2026-12-31; user's request)
- VC++, Delphi, Visual Basic and Turbo Pascal use the CRT; Sketchbook uses the zoom outline and
  pixel dissolve; Hand Drawn keeps the fold. Player and Base Converter keep Genie.
- **Checked:** `flutter analyze` clean, `flutter test` passed. **Open:** hand check; not committed.

### Music player review and Tux checklist (2026-12-31; Claude, no subagents)
- **Tux:** `docs/TUX_CHECKLIST.md`; Run cases all passed with real tools. One Debug case fails: C
  `abort()` / `assert` stops inside libc, the stop is dropped and the session stays "running".
- **Player, found and not yet fixed:** (1) seeking to the very end while playing can leave it
  "playing" with no next song (`MainFlutterWindow.swift`, `play` with nothing left; from the
  code); (2) after an error such as an unreadable folder, pause then play is heard but shows
  stopped (`MusicService.togglePlay`; reproduced with a fake backend).
- **Player, by design to confirm:** with repeat off the playlist starts over after the last song.
- **Next:** fix the three faults if approved, the app part of the checklist, then the final test.

### Player and abort fixes, Memory tab headings (2026-12-31; user's request, Claude)
- **Done:** a seek to the very end now ends the song; Play after Pause clears an older error; a
  crash inside a library (`abort`, `assert`) is shown on the user's calling line; the Memory tab
  headings have their own color in every theme (`MemoryStyle.heading`).
- **Checked:** `flutter analyze` clean, `flutter test` 1141 passed / 35 skipped, the three real
  frames tests passed, the Swift file type-checks. **Open:** hand check of the seek to the end and
  of the colors (needs a new `flutter run`); not committed.
- **Seen, not changed:** the Memory tab lists assembler local labels (`L0` with a box).

### End of this session (2026-12-31): committed, not pushed
- **Waiting for the user's answer on two mockups** (`build/mockups/`, made with a temporary test,
  code not changed; the white bar background is an artifact of the test, the app paints paper):
  1. Quest: bold menu titles (`_buildMenuHeader` in `retro_menu_bar.dart`, Quest only).
  2. Menu bar player: the song name between the list name and the time, about 150 px wide,
     `CMUTypewriter` 12, green (`mini_player_bar.dart`); check a narrow window.
- **Open:** hand checks (seek to the end, Memory colors, theme animations, the app part of
  `docs/TUX_CHECKLIST.md`); the `L0` label rows in the Memory tab (not approved yet).
- **Then:** final test (`flutter analyze`, `flutter test`, every real-tool test file one at a time),
  show the unpushed commits and propose a squash, wait for approval, push and release.
- Keep `CHANGES_FOR_GIT.txt` and `windows/` out of commits.
- Third mockup approved and applied: Neon Concrete sliders are square (`VolumeSlider`). Hand check open.

### Quest bold menus and the song name in the menu bar (2026-12-31; user's decision)
- **Done:** menu titles are bold in Quest only; the menu bar player shows the song's name between
  the list name and the time, light blue (`PlayerPalette.songBlue`), at most 110 px, cut with
  ` ....` (`fitSongName`).
- **Checked:** `flutter analyze` clean, `flutter test` passed. **Open:** hand check; not committed.
- **Memory tab `L0` rows:** they are assembler local labels (`L0` + U+0001 in `nm` output). Pictures
  of both states: `build/mockups/6_l0_keep.png`, `7_l0_remove.png`. Waiting for the user's choice.
- **Shortcuts reviewed, nothing changed:** missing are Find / Replace (no such feature yet), Stop
  (Shift + F5) and tab switching.

### L0 rows removed, Stop and tab shortcuts (2026-12-31; user's request)
- **Done:** the Memory tab drops the assembler's local labels (`parseNmOutput`); Shift+F5 stops the
  run and the debugger; Ctrl+Tab / Ctrl+Shift+Tab switch tabs; both are in Help > Keyboard
  Shortcuts. Run > Stop now stops the debugger too, like the toolbar's Stop.
- **Checked:** `flutter analyze` clean, `flutter test` passed; a temporary test (deleted) switched
  tabs from the editor and checked the label filter. **Open:** hand check; not committed.
- **Next (new session):** Find / Replace; user-defined shortcuts if not hard; `README.md` shortcut
  list (Shift+F5, Ctrl+Tab); the user's small touches; hand checks; final test; squash, push,
  release.

### Find / Replace (2026-12-31; user's approval, Claude)
- **Done:** a retro bar at the top right of the editor replaces the package's search box: Cmd+F,
  Cmd+Option+F (Replace), Enter / Shift+Enter, Cmd+G / Cmd+Shift+G, Esc, match case, Replace and
  Replace All (one Undo). Also in the Edit menu and Help > Keyboard Shortcuts. No regex or whole
  word. New: `utils/text_search.dart`, `ui/editor/find_replace_bar.dart`.
- **Checked:** `flutter analyze` clean, `flutter test` 1144 passed / 35 skipped (3 new in
  `find_replace_test.dart`); a temporary test (deleted) opened it from the menu and by key in the
  whole app. **Open:** hand check in the app; not committed.
- **Next (this session):** user-defined shortcuts (assess first), then the `README.md` shortcut list.
  **Later session:** small touches, hand checks, final test, squash, push, release.

### User-defined shortcuts (2026-12-31; user's approval, Claude)
- **Done:** Tools > Customize Shortcuts...: a key per menu / shell command, saved in
  `shortcuts.json`, conflict warning with Move / Cancel, Reset and Reset All. Undo, Redo,
  clipboard keys, macOS keys and letter chords are fixed. Menus, tooltips and Help show the live
  keys. Keys work with a Persian layout and Option. The menu shortcut column is wider (it cut
  long keys). New: `utils/shortcut_registry.dart`, `services/shortcut_service.dart`,
  `ui/retro/shortcuts_dialog.dart`; the shell's key listener is now one command switch.
- **Checked:** `flutter analyze` clean, `flutter test` passed (new tests for the service and the
  window). **Open:** hand check in the app; not committed.
- **README:** the shortcut list matches the app and says Live Values floats while the Console is
  closed. Test counts in `README.md` > Testing are old (not changed).
- **Next (new session):** the user's small touches, hand checks, final test, squash, push, release.

### Final checks before release (2026-12-31; user's approval, Claude)
- **Done:** removed the unused `lib/utils/app_shortcuts.dart`, its test and their tree rows in
  `AGENTS.md` and `README.md`. No commit, no push, no release.
- **Checked:** `flutter analyze` clean; `flutter test` 1145 passed / 35 skipped; all 17 real-tool
  test files passed one at a time; no leftover processes.
- **Smoke test in the app (clicks only):** C run and debug (breakpoint, step, continue, stop),
  Python run, Edit menu, Find bar opens, Customize Shortcuts window, Base Converter, Terminal and
  Source Control tabs, all nine themes. User settings were backed up and restored.
- **Not checked (needs a person):** typing in Find, recording a key, player sound / seek / song
  name, Memory tab colors, Shift+F5, Ctrl+Tab, animations by eye, app part of
  `docs/TUX_CHECKLIST.md`.
- **Found, not fixed:** after a C debug session ends normally the Console shows
  `error: Process must be launched.` (Animate already hides this line).
- **Open (user's choice):** delete looks-only tests; a ladybug instead of the debug bug icon.
  `README.md` test counts wait for the test decision.
- **Next:** those choices, the hand checks, then squash, push and release.

### Test cleanup and two fixes (2026-12-31; user's approval, Claude)
- **Done:** deleted ten looks-only test files (toolbar icons, About dialog, theme frame, language
  logo, visualizer levels, console line kind, completion badge, Tux monitor layout, Earth and
  Colorful colors); C debug no longer prints `Process must be launched` after a normal exit;
  README test count updated. No commit.
- **Checked:** `flutter analyze` clean, `flutter test` 1093 passed / 35 skipped; a temporary real
  lldb test (deleted) showed the error line without the fix and not with it.
- **Open:** ladybug Debug icon (mockup shown, waiting for approval); a mute button in the player
  and shortcuts for play / pause, stop, previous, next, mute (plan proposed, waiting).

### Ladybug Debug icon (2026-12-31; user's approval, Claude)
- **Done:** the Debug button shows a 22 px ladybug instead of the cockroach (`_BugPainter`, chalk
  outlines on the dark theme); README updated. No commit.
- **Checked:** `flutter analyze` clean, `flutter test` 1093 passed / 35 skipped; seen in the app
  (Neon Concrete). **Open:** look at Chalkboard by eye; the music mute button and shortcuts wait
  for approval.

### Toolbar icon sizes (2026-12-31; user's request, Claude)
- **Done:** the ladybug is 18 px in its own box (button 2 px wider), so the 4 px padding stays clear
  inside the frame; the Live Values drawing is 22 px instead of 18. No commit.
- **Checked:** `flutter analyze` clean, `flutter test` 1093 passed / 35 skipped; both buttons seen
  in all nine themes; theme setting restored. **Open:** music mute button and shortcuts.

### Mute button and music shortcuts (2026-12-31; user's request, Claude)
- **Done:** a mute button beside the menu bar's volume slider (not in the side panel, user's
  choice); shortcuts Cmd/Ctrl+Option + P (play / pause), S (stop), B (previous), N (next),
  U (mute), re-bindable, listed in Help, Customize Shortcuts and `README.md`. No commit.
- **Checked:** `flutter analyze` clean, `flutter test` 1093 passed / 35 skipped (no new tests); the
  button is seen in the running app. **Open:** hand check of the button and the five keys.
- **Next:** hand checks, then squash, push and release.

### One play / stop key in the menu bar (2026-12-31; user's request, Claude)
- **Done:** the menu bar player has one key for play and stop (the picture follows the state).
  Pause stays on Cmd+Option+P and in the player panels. No commit.
- **Checked:** `flutter analyze` clean, `flutter test` 1093 passed / 35 skipped. **Open:** hand
  check with a song playing.

### Uneven toolbar icons on a 1x screen (2026-12-31; user's report, Claude)
- **Done:** in Sketchbook and Neon Concrete the shadow frame moved toolbar icons by 1.5 px, so the
  Paste icon's thin lines came out uneven; the shift is now whole pixels, and the Hand Drawn
  toolbar is 1 px taller for the same reason. No commit.
- **Checked:** `flutter analyze` clean, `flutter test` 1093 passed / 35 skipped; temporary tests
  (deleted) measured whole-pixel icon positions in all nine themes. **Open:** hand check.

### Session end: committed, not pushed (2026-12-31; user's request)
- **Left, for a new session:** hand checks (Find / Replace, Customize Shortcuts, the mute button
  and the five music keys, the one play / stop key, seek to the end of a song, Quest bold menus,
  the song name, Memory tab headings, theme animations, Shift+F5 and Ctrl+Tab, the Paste icon in
  Sketchbook and Neon Concrete, the ladybug in Chalkboard, the app part of
  `docs/TUX_CHECKLIST.md`); confirm that repeat off should start the playlist over.
- **Then:** final test, propose one squash of the unpushed commits, wait for approval, push and
  release (version to be agreed; `pubspec.yaml` says 2.0.0+15). Keep `CHANGES_FOR_GIT.txt` and
  `windows/` out.

### Neon Concrete splitter outline (2026-12-31; user's request, Claude)
- **Done:** the black outline of the blue and yellow splitters is 2 px (was 1); the splitters keep
  their size, so the colored band is 2 px narrower. No commit.
- **Checked:** `flutter analyze` clean, `flutter test` 1093 passed / 35 skipped. **Open:** hand check.

### Song name, hour times and ARM64 registers (2026-12-31; user's approval, Claude)
- **Done:** a cut song name ends in `...` (Arial dots); times from one hour are `h:mm:ss` and the
  extra width comes out of the name. ARM64 Registers tab: changed registers marked, `N Z C V` row,
  signed values (`-1`, `w: -1`), eight stack words from `sp`. No commit.
- **Checked:** `flutter analyze` clean, `flutter test` 1093 passed / 35 skipped, the two real asm
  test files passed; a temporary real lldb test (deleted) stepped `array_sum_arm64.s`.
  **Open:** hand check of both.
- **Bytes tab for ARM64 (user's approval):** takes `sp`, a register, a label or `0x...`, with
  `+N` / `-N`; no expression is evaluated. A temporary real lldb test (deleted) read them all.
- **Next:** hand checks, final test, squash, push, release.

### Final test before release (2026-12-31; Claude)
- **Checked:** `flutter analyze` clean, `flutter test` 1093 passed / 35 skipped, all 16 real-tool
  test files passed one at a time, no leftover processes, release build made.
- **Waiting for approval:** squash the 16 unpushed commits and today's changes into one commit,
  push, release `v2.0.0` (latest on GitHub is `v1.6.2`) with a DMG and `.sha256`; before that,
  update `CHANGELOG.md` and the README's ARM64 lines.

### Later ideas (2026-12-31; user's notes, not scheduled, nothing approved)
- Split `lib/ui/editor/code_editor_panel.dart` (about 4000 lines) into smaller files without
  changing behaviour, in its own session.
- Separate the music player into its own part.
- Possibly two or three editions: an electronics / embedded one focused on C, C++ and ARM
  assembly; a general one with more Python features plus one more language (Rust, or Kotlin
  and Java). To decide later: one code base with build variants or separate apps.

### Session end: committed, not pushed (2026-12-31; user's request)
- Today's changes are committed on `main`. Nothing pushed or released.
- **Next (new session):** update `CHANGELOG.md` (move Unreleased into 2.0.0) and the README's
  ARM64 lines; back up with `git bundle`; squash the unpushed commits into one; push without
  force; build the DMG and `.sha256`; release `v2.0.0`. Ask before pushing and publishing.
- Keep `CHANGES_FOR_GIT.txt` and `windows/` out of commits.

### ARM64 Step Over fault found (2026-12-31; Claude) — fix before release
- The user said: do not publish until told.
- **Fault:** `thread step-inst-over` on the instruction before a local label (`loop:`) takes the
  label as another function and runs the whole program (seen with `samples/hello_arm64.s`; Step
  Into is right). The fault is older than today's changes.
- **Proposed, waiting:** use `step-inst-over` only on a call (`bl` / `blr`), else `step-inst`.
  Step Out after a label is not checked yet.

### Step Over / Step Out fixed; playlist window (2026-12-31; user's approval, Claude)
- **Done:** ARM64 Step Over uses `step-inst-over` only on `bl` / `blr` (a local label made lldb run
  the whole program); Step Out in `_main` continues (lldb refused it and the session hung);
  returning from `_main` lets the program end. Playlist window: title, list keys and the two word
  keys are vertically centered, `+ SONGS` / `+ FOLDER` are 13 px, a click outside closes it.
- **Checked:** `flutter analyze` clean, `flutter test` passed, real asm test files passed;
  temporary tests (deleted) stepped all three samples to the end with Step Over, Step Into and
  Step Out, and covered the outside click. No commit; the user said not to publish until told.
- **Next:** the user's hand check, commit when asked, then the release steps above.

### Hand check passed; committed, not pushed (2026-12-31; user's request)
- The user checked the ARM64 test (stepping and Bytes) in the app: all correct. Committed.
  Nothing pushed; publish only when the user says so.

### Next: larger drop-down menu text (2026-12-31; user's idea, new session)
- Menu rows (seen in Sketchbook and Turbo Pascal) read small: raise their font one size in every
  theme. Check that the long View menu still fits a small window.
- The release steps above stay on hold until the user asks.

### Larger drop-down menu text (2026-12-31; user's approval, Claude)
- **Done:** `RetroMenuMetrics.uiFontSize` 12 → 13 (menu bar drop-downs, theme list, right-click
  menus; all themes), `maxMenuWidth` 320 → 360. Row heights unchanged (22; editor menu 26).
- **Checked:** `flutter analyze` clean, `flutter test` 1093 passed / 35 skipped; a temporary
  probe (deleted) measured long labels in the real app (Arial and Liga Comic Mono): they fit.
  By calculation the View menu (about 562 px) scrolls a few px at 800x600, as before.
- **Open:** user's hand check. No Release build, commit or push until the user asks.

### Mini player: pause instead of stop (2026-12-31; user's approval, Claude)
- **Done:** the menu bar player's play key now pauses (two bars) and resumes from the same place,
  in every theme. The larger players keep their separate pause and stop keys.
- **Checked:** `flutter analyze` clean, `flutter test` 1093 passed / 35 skipped. The user checked
  the larger menu text and an over-one-hour song: both good.
- **Open:** user's hand check of the pause key. No Release build, push or publish until asked.

### Unpushed commits squashed into one (2026-12-31; user's request, Claude)
- **Done:** the 20 unpushed commits are now one local commit on `main`; the old history is kept in
  `../classic_code_editor-pre-squash-2026-12-31.bundle`. Nothing pushed or released.
- **Next, only when the user asks:** move `CHANGELOG.md` Unreleased into 2.0.0 and update the
  README's ARM64 lines, `flutter analyze` / `flutter test`, push without force, build the DMG and
  `.sha256`, release `v2.0.0`. Ask before pushing and before publishing.

### Release page to-do list approved (2026-12-31; user's approval); work not started
- **Images:** screenshots for all nine themes and the new features; new GIFs; the three diagrams.
- **Text:** README badges, version, ARM64, fonts, structure, roadmap; website `docs/index.html`;
  CHANGELOG 2.0.0 and release notes; test counts in `docs/RELEASE.md`.
- **CI:** no failure e-mails. The two failed runs checked had no GitHub macOS runner
  ("job was not acquired"), so no step ran.
- **Order (one session each):** images; text; test, push, CI check, DMG, release.
- **Next:** the user sends the diagram prompt and an OpenCode sample first.

### Diagram prompt for v2.0.0 written (2026-12-31; user's request, Claude)
- `docs/prompts/diagrams_v2.0.0.md` (for OpenCode; diagrams not redrawn yet). Version `v2.0.0+15`,
  no phase count on the diagrams.
- **Next:** run it in OpenCode, then Claude checks overlaps and numbers in the SVGs.

### About dialog texts updated (2026-12-31; user's approval, Claude)
- **Done:** version 2.0.0 (build 15), ARM64 in the description, the three language servers, the theme
  list read from `ThemeType.values`. Shortcuts tab already comes from the registry. No new test.
- **Checked:** `flutter analyze` clean, `flutter test` 1093 passed / 35 skipped; rebuilt and installed
  in `/Applications`. Not committed. The version string is still typed by hand in the dialog.
- **Note:** "Dart 3.13.2+" is the `pubspec.yaml` minimum, so it is not outdated.
- **Follow-up (same day):** About > System Info now shows the build versions, Flutter 3.50.0 and
  Dart 3.14.0 (typed by hand; update after any Flutter upgrade). Flutter 3.50.4 is available, not
  installed. `flutter analyze` / `flutter test` passed again.

### README star line chosen (2026-12-31; user's choice)
- Add near the download links in the text stage:
  `⭐ **Used it and didn't star? May all your wires be the same color.** 🔌`

### Diagrams redrawn for v2.0.0 (2026-12-31; user's request, Claude)
- **Done:** OpenCode (DeepSeek) wrote `tool/diagrams/generate.py` but stopped before the last run; Claude
  finished it. Heights under 1300, fonts 20 px or more, tree with drawn branches, data flow redrawn as a
  level-1 DFD after the user's Country Info Sync sample. Copies in the Obsidian vault
  (`classic-code-editor/`, old ones in `old-v1.6.2/`). Not committed.
- **Checked:** the script's overlap rules pass; previews looked at. Test numbers are typed in the script.
- **Open:** user's look at the three pictures. **Next:** GIFs, screenshots, texts.

### Session handover (2026-12-31)
- **Diagram style changes applied, not looked at yet:** 3D page frame, Rockwell subtitle, direction marks
  on the data-flow lines, more colour in the tree, coloured footer. The script's checks pass. The
  Obsidian copies are older than these changes.
- **Uncommitted:** `TASKS.md`, three SVGs, `tool/diagrams/generate.py`, `docs/prompts/diagrams_v2.0.0.md`,
  `retro_about_dialog.dart` (analyze and test passed; installed in `/Applications`). Local commit
  `0181314` is not pushed. Keep `CHANGES_FOR_GIT.txt` and `windows/` out.
- **Next:** look at the three diagrams and copy them to Obsidian; four short GIF recordings; screenshots
  of nine themes; texts (README with the star line, website, CHANGELOG 2.0.0); test, commit and squash,
  push, CI, DMG, release (ask first).
- **Later:** Tux message edits; Flutter 3.50.4 after the release; tidy the other GitHub repositories.

### Diagrams approved (2026-12-31; user's approval, Claude)
- **Done:** footer of the three diagrams is now a square navy title bar (`tool/diagrams/generate.py`;
  the script's checks pass). User approved; the SVGs are copied to the Obsidian vault. Not committed.
- **Screenshots, started:** a second app instance with `CFFIXED_USER_HOME` and `HOME` set to a temp
  folder gets its own empty settings (the user's app and files stay untouched).
  `screencapture -l<windowid>` fails: "could not create image from window" (most likely Screen
  Recording is not allowed for Claude). No image made yet; the second instance is stopped.
- **Open, in order:** screenshots (nine themes, new features); four short GIFs; texts (README with the
  star line, website, CHANGELOG 2.0.0, release notes, test counts in `docs/RELEASE.md`); analyze and
  test, commit and squash (ask); push, CI, DMG, release `v2.0.0` (ask).

### Screenshot setup ready (2026-12-31; user's request, Claude)
- User allowed Screen Recording, but `CGPreflightScreenCaptureAccess()` is still false: the Claude app
  (started before the change) must be quit and reopened.
- **Ready in `/tmp/cce_shots/`** (lost on a reboot): `CCE Shots.app` (copy of the installed build, own
  bundle id, own settings), demo project `home/RetroDemo`, `launch.sh <theme id> [file]`. Computer use
  can drive it in the background (double-click opens a file; Run works; window resized once, kept).
  Theme ids: vc6, delphi, vb6, turbopascal, sketchbook, handdrawn, neonconcrete, chalkboard, quest.
- **Next:** check the permission, then `screencapture -l<windowid>` for nine themes and the new
  features; GIFs from repeated captures with `ffmpeg`.
- Later (2026-12-31): five sample songs and a playlist added to the demo copy. Permission still false:
  the Claude app had not been quit (same process since 19:50).

### Release screenshots and GIFs made (2026-12-31; user's request, Claude)
- **Done:** `assets/screenshots/theme-<id>.png` (nine themes, full code and console output) and
  `feature-{debugger,memory,player,lightshow-bottom}.png`; `assets/demo/demo-{themes,debugger,player,
  lightshow,lightshow-bottom}.gif`. Taken from a separate app copy with sample data
  (`/tmp/cce_shots/`, lost on a reboot). Old screenshots and `demo.gif` kept; README and website do
  not use the new files yet. Not committed. User asked: console output visible, a light-show GIF,
  the light show also at the bottom.
- **Seen, not fixed:** the Console's output disappears when the light show is docked to the bottom.
- **Open:** user's look at the pictures. **Next:** texts (README, website, CHANGELOG 2.0.0, release
  notes, test counts), then analyze/test, commit (ask), push, CI, DMG, release (ask).

### Release media, second pass (waiting for the user's review)
- Theme screenshots retaken with mixed editor fonts and syntax schemes; Liga Comic Mono
  is used only on Hand Drawn. `assets/demo/demo-themes.gif` rebuilt from them.
- Light show: `demo-lightshow.gif` is now the box alone; `demo-lightshow-move.gif` shows
  the small box without its control strip being dragged around the window.
  `demo-lightshow-bottom.gif` and `feature-lightshow-bottom.png` removed (user disliked
  how much room the panel took).
- Seen, not fixed: the Console's text disappears when the light show is docked into or
  out of the bottom area.
- Next: the user reviews all GIFs and screenshots before any push; then README, website,
  CHANGELOG, release notes, analyze/test, commit (ask), push (ask), CI, DMG, release (ask).

### Player demo recorded from inside the app (2026-12-31; user's request, Claude)
- **Done:** `assets/demo/demo-player-new.gif` (800 px, 10 fps, 46 s, 5.9 MB), recorded with
  `tool/demo_player.dart` from a copy of the project in `/tmp/cce_demo2.*` (lost on a reboot), because
  another session was working on the same script. Older GIFs kept. Not committed.
- **Checked:** contact sheet and one full frame. The explorer path field shows the temp folder; the
  Console is empty in part of the film (the light-show console bug noted above is a likely cause,
  not verified).
- **Open:** user's look at the GIF. **Next:** texts, test, commit (ask), push (ask), release (ask).

### Player demo re-recorded by script (2026-12-31; waiting for the user's review)
- `tool/demo_player.dart` plays the agreed scenario inside the real app (Quest theme) and records
  its own frames through ffmpeg: no clicking, no screen recording permission. Usage is in the file
  header; the demo home was `/tmp/cce_demo_home` (lost on a reboot).
- Result: `assets/demo/demo-player-v2.gif` (46 s, 6.4 MB). `demo-player.gif` and
  `demo-player-draft.gif` are kept until the user picks. Not committed.
- Visible in the GIF: the random Tux success message of that run (it names a real person).
- Open: user's review. Then texts (README, website, CHANGELOG 2.0.0, release notes, test counts),
  analyze/test, commit (ask), push (ask), CI, DMG, release (ask).

### Player GIF, lighter copy (2026-12-31; Claude)
- `assets/demo/demo-player-v2-small.gif` (720 px, 8 fps, 4.1 MB) made from `demo-player-v2.gif`; original kept.
- **Open:** user picks one; the Tux message in both names a real person (needs a new recording to change).
  About 20 sessions got the same request; keep only one working on the demo.

### Player demo GIF (2026-12-31; Claude)
- `assets/demo/demo-player-final.gif` is a kept copy of `demo-player-v2.gif` (860x736, 46 s, 6.7 MB),
  made with `tool/demo_player.dart`. Sampled frames checked. Many parallel sessions were working on
  the same task. **Open:** user's approval; Console text is empty in part of the film. Not committed.

### Player demo: several sessions recording at once (2026-12-31)
- `assets/demo/demo-player-v2.gif` (46 s) covers the requested scenes (12 sampled frames checked); copy kept as
  `demo-player-v2-keep.gif`. Waiting for the user's review. Do not record again while another session records:
  they share the build folder and the demo home.

### Player demo, second take from a parallel session (2026-12-31; user's request, Claude)
- **Done:** `assets/demo/demo-player-b.gif` (about 46 s, 860 px, 6.5 MB), recorded with
  `tool/demo_player.dart` from a separate copy in `/tmp/cce_demo2/`. No code change. Not committed.
- **Open:** another session made `demo-player-final.gif` / `-full.gif` / `-v2*.gif` at the same time;
  the user picks one, the rest are removed before any commit. README does not use them yet.

### Player demo without the real name in the Tux message (2026-12-31; Claude)
- `assets/demo/demo-player-clean.gif` (720 px, 10 fps, 46 s, 5.0 MB), from a second recording; sampled
  frames show only neutral Tux messages. Console is still empty for part of the film. Waiting for review.

### Player demo, one more take (2026-12-31; Claude)
- `assets/demo/demo-player-full.gif` (720 px, 6 fps, 4.2 MB, 46 s), recorded in a private copy. Same scenario as `demo-player-v2.gif`.
- **Open:** user picks one player GIF, then the extra copies can be removed. Not committed.

### Player demo takes compared (2026-12-31; Claude)
- The player demo is recorded; **do not record again**. Suggested: `assets/demo/demo-player-clean.gif`
  (720 px, 46 s, 5.0 MB; 6 sampled frames checked: no real person named in the Tux message).
  `-v2`, `-v2-keep` and `-final` are identical files and show that name.
- **Open:** the user picks one; then the other takes are removed and the texts are updated.

### Player demo chosen (2026-12-31; user's approval, Claude)
- **Final:** `assets/demo/demo-player-short.gif` (17 s, 720 px, 8 fps, 1.9 MB). The user said it is good.
  It replaces every other player take; **do not record again**.
- Its scenario is now in `tool/demo_player.dart`: mostly the small box without drawer or strip, each
  move once. GIF step: `ffmpeg -i out.mp4 -vf "fps=8,scale=720:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=none:diff_mode=rectangle"`.
- **Open:** remove the other `demo-player*.gif` takes (ask first); then README, website, CHANGELOG 2.0.0,
  release notes, analyze/test, commit (ask), push, CI, DMG, release (ask). Not committed.

### Release texts for 2.0.0 (2026-12-31; Claude)
- **Done:** `README.md` (star line, new screenshots and GIFs, badges Flutter 3.50.0 / Dart 3.14.0, new
  features, test counts), `docs/index.html`, `CHANGELOG.md` (Unreleased folded into 2.0.0, missing
  features added), `docs/RELEASE_NOTES_2.0.0.md` (new), `docs/RELEASE.md`. Old screenshots and `demo.gif` kept.
- **Checked:** `flutter analyze` clean, `flutter test` 1093 passed / 35 skipped; linked local images exist.
  Pages not viewed rendered.
- **Open:** user's look at the other GIFs and screenshots; delete the 11 spare player takes (ask); commit
  and squash (ask), push, CI, DMG, release `v2.0.0` (ask). Keep `windows/`, `CHANGES_FOR_GIT.txt` and the
  spare takes out of the commit.
- **Committed (user's request):** squashed with the earlier unpushed commit; not pushed. Spare player
  takes left untracked. Next: push, CI, DMG, release `v2.0.0` (ask first).
- **Pushed (by the user, 2026-12-31):** `b145e20` is on `origin/main`; several earlier tries failed
  with HTTP 408 (slow upload). This line is not committed. Next: CI result, DMG, release `v2.0.0` (ask).
- **DMG built (user's request, 2026-12-31):** `build/distributions/Classic Code Editor-2.0.0+15.dmg`
  with `.sha256`, from `b145e20`; build, launch smoke test and `hdiutil verify` passed. Not published.
- **Published (user's request, 2026-12-31):** release `v2.0.0` with the DMG and `.sha256`, full notes in
  `docs/RELEASE_NOTES_2.0.0.md` (features, uses, removals). CI for `b145e20` passed.
  README and `docs/RELEASE.md` brought up to date and pushed. **Open:** delete the 11 spare player
  GIFs (ask); the Console-clearing bug when the visualizer docks.
