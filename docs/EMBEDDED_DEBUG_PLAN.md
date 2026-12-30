# Embedded debugging, Live Values and readable panels: task plan

Written 2026-12-30 for a worker agent. The user approved the phases, the deletions of
T2.1 and T2.2, and the design-only status of phase 6.

The user writes C and C++ for microcontrollers. When a choice is open, pick what helps
embedded work (bits, bytes, Flash, RAM, stack), not what a desktop IDE would show.

## Rules for the worker

1. Read `AGENTS.md` and the files named in the task, not the whole project.
2. One session = one group from the table below. Show the plan of the group once, wait for
   the user's OK, then do its tasks one at a time.
3. Talk to the user in Persian. Code, comments and docs stay in English.
4. No commit, no push, no new package. The user asks for one commit at the end.
5. After each task: `flutter analyze` clean, then add its result to `TASKS.md` (done, open,
   next step). Do **not** rerun tests after every change (user, 2026-12-30): run the full
   `flutter test` once at the end of each session (A, B, ...), and the user checks the result. Never claim a
   check that was not run.
6. Write as few tests as possible (user, 2026-12-30). A `Test:` line or a test named in a task
   is optional: add one only when the behaviour cannot be checked another way. Temporary probes
   are deleted after use.
7. `Run > Animate`, stepping and the gutter arrow must keep working. The real check, run once
   at the end of a session that changed a debugger: `BORLAND_REAL_ANIMATE_TEST=1 flutter test test/integration/debug_animator_real_test.dart`
8. Colors come from `ThemeService`, corners stay square, theme-dependent widgets are not
   `const` (AGENTS rules 3 and 8). Widgets never start a process (rule 2).
9. Work only in this project. `editor_and_chat` is a copy with the same debugger code; the
   user moves the result there later. `embedded_lab` is read-only.
10. If reality differs from this plan, stop and say so. Do not invent a workaround.

**Progress file:** after every step, tick it in `docs/PROGRESS.md` (Persian) and update its
"where we are" line. Tick only what was done and checked.

**Work log:** `docs/WORKLOG.md` says which model holds which task and files, and what changed.
Read it before starting or handing out work. Only the supervisor writes it.

## Sessions

| Session | Tasks | Size |
|---|---|---|
| A | T1.1 | hard, alone |
| B | T1.2, T1.3, T1.4 | small |
| B+ | T1.5 | small, editor files: not while T1.1 is being changed |
| C | T2.1, T2.2 | small |
| D | T2.3, T2.4 | medium |
| E | T2.5 | medium, alone |
| F | T2.6, T2.7, T2.8 | medium |
| G | T3.1, T3.2, T3.5 | medium |
| H | T3.3 | hard, alone |
| I | T3.4 | medium |
| J | T4.1, T4.2 | medium |
| K | T4.3, T4.4, T4.5 | medium |
| L | T5.1, T5.2 | medium |
| M | T5.3 | medium |
| N | T5.4 | independent review and hand check |

Order matters. Phase 6 is a design only and must not be implemented.

---

## Phase 1: Bugs

### T1.1 Gutter numbers one row off after a wrapped line
**Seen by the user (2026-12-30, C file, debugger sidebar open):** source line 12 is
`void count_vowels(const char *str) {`. On screen it took three rows: the text, an empty row,
then the indented `{`. The gutter counted two. From line 13 on, every number, the paused
arrow and the current-line band sat one row too high (`printf` is line 24, its number said
25; the status bar correctly said Ln 25 for the last `}`).

**Files:** `lib/ui/editor/code_editor_panel.dart` (`_queueGutterRowsRebuild`,
`_runGutterRowsRebuild`, `_rowsFromRenderer`, `_queueBandUpdate`),
`lib/ui/editor/bracket_code_controller.dart`, `lib/utils/wrap_indent.dart`.

**The cause is not confirmed.** Reproduce first. Two candidates:
- the text is laid out again without a gutter rebuild: the caret on `}` highlights the pair
  and rebuilds the spans, or the sidebar changes the width;
- the painted break plus the padded `WidgetSpan` of a lone `{` makes an extra empty row when
  the text before it fills the row almost exactly.

**Do**
1. Reproduce with that line, sweeping the editor width in 1 px steps, with the caret on the
   last `}` and elsewhere, and with a debug session opening and closing the sidebar.
2. Fix the cause. The lone `{` must not leave an empty row, and the gutter must follow every
   relayout. Keep AGENTS rules 9 and 10: no prediction, no silent give-up.

**Test:** add the width sweep to `test/ui/editor/editor_wrapped_gutter_test.dart`: each
number's row equals the caret row of its line, before and after the pair highlight.
**Done when:** the test fails without the fix and passes with it, and
`flutter run -d macos -t tool/probe_click_line.dart` and `tool/probe_baseline.dart` are clean.

### T1.2 Show the text of `char *`
**Files:** `lib/services/c_debugger.dart`, function `_format` in `_lldbHelperSource`.
`value.GetValue() or summary` always takes the address, so `str` shows
`0x0000000100000650`. Show `"iewOeAfug" (0x100000650)` when a pointer has a summary, and
shorten long addresses by dropping leading zeros. Other pointers show the address only. A
NULL pointer shows `NULL`. A wild pointer must not break the snapshot.
**Done when:** a real lldb run shows `str`, a NULL and an uninitialized pointer correctly.

### T1.3 Run menu ignores the language chosen for the tab
**Files:** `lib/ui/shell/retro_menu_bar.dart` (value `run`), `lib/ui/shell/ide_shell.dart` (F5).
The toolbar passes `preferredLanguage: activeTab.languageOverride`; the menu does not. Use one
shared run action for toolbar, menu and F5, and check what F5 does today.
**Done when:** an unsaved tab set to C runs as C from all three. One test in
`test/ui/shell/per_tab_language_test.dart`.

### T1.4 The splitter beside the debugger does nothing
**Files:** `lib/ui/shell/panel_layout.dart` (`onDragUpdate: (delta) {}`),
`lib/ui/debugger/debugger_sidebar.dart` (fixed `width: 240`).
Make the width state of `PanelLayoutState`, default 240, limits 200 to 480.
**Done when:** dragging resizes it and the editor keeps its gutter in step (T1.1).

### T1.5 Breakpoint dot and diagnostic square do not fit the gutter strip
**Seen by the user (2026-12-30, screenshot):** a line with a breakpoint and a diagnostic draws
the red dot and the square crowded past the darker strip. Probably in every theme.
**Files:** `lib/ui/editor/code_editor_panel.dart` (the marker `Row` in the gutter),
`editor_metrics.dart` (`gutterStripWidth`). The paused arrow may be there as well.
**Done when:** all three fit inside the strip in all nine themes at sizes 8, 13, 16 and 32.

### T1.6 The stop snapshot is lost after output without a newline
**Seen in the user's run (2026-12-30, `giggo.c`):** `printf("Enter a ,b:")` then a step printed
`Enter a ,b:@@BORLAND_SNAP {...}` to the Console. `c_debugger.dart` (line ~380) only accepts the
marker with `startsWith`, so that stop's variables, stack and paused line are not updated.
**Fix idea:** find the marker anywhere in the line, emit the text before it as program output and
parse the rest. Check the Python helper for the same pattern.
**Done when:** stepping over a `printf` without `\n` updates Live Values and shows no raw marker.

---

## Phase 2: Cleanup, Live Values, readable panels

### T2.1 Remove unused files
Move to the Trash, do not delete for good (`.theme_backup` is not in git):
- `assets/diagrams/project-structure.png`, `architecture-layers.png`, `data-flow.png`
  (README uses the `.svg` files, keep those)
- `docs/previews/`, `design_mockups/`, `.theme_backup/`, `android/`, `web/`

Keep `windows/` (not in git, and Windows support is on the roadmap), `assets/demo`,
`assets/screenshots`, `samples/`. Do not touch `build/`.

Then: `tool/run_checks.command` writes to `.theme_backup/check.txt`; send it to
`build/check.txt`. Remove the `web/**` and `android/**` excludes from `analysis_options.yaml`
and the android block from `.metadata`.
**Before moving,** run `git grep` for every name again and stop if something still uses it.
**Done when:** analyze, tests and `flutter build macos` pass. Report the space saved.

### T2.2 Remove dead code and the fake Watch
- Delete `lib/ui/retro/retro_panel.dart`, `lib/utils/dart_highlighter.dart` and `DebugEvent`
  in `lib/models/debugger_models.dart`. Nothing uses them.
- Delete `lib/services/debug_service.dart`, `lib/ui/retro/retro_watch_window.dart` and
  `test/services/debug_service_test.dart`. That Watch only parses the source text on Run and
  shows the first literal (`count = 0` while the program has 2). T3.3 brings a real one.
- Remove `DebugService` from `retro_toolbar.dart` and the Watch tab from `panel_layout.dart`.

**Trap:** bottom tabs are bare numbers. `ide_shell.dart` calls `selectBottomTab(4)` for
Source Control and `selectBottomTab(1)` for Diagnostics. Replace the numbers by an enum
`BottomTab` first, then remove Watch.
**Keep** the `DartRunnerService` alias; many files use it.
**Done when:** Source Control and Diagnostics still open from their shortcuts and menus.

### T2.3 One text standard for all panels
**New file:** `lib/ui/retro/panel_text.dart`. It is the only place for panel text styles.

| Role | Font | Size |
|---|---|---|
| Panel title | Arial bold | 13 |
| List row, label, button | Arial | 13 |
| Column header | Arial bold | 12 |
| Secondary text, hints | Arial | 12 |
| Code and values | Menlo | the Console font size setting, never under 12 |

- Nothing in a panel is smaller than 12. Row height at least 22, title bar 24.
- No faded text through `alpha` and no `Colors.grey`. Secondary text is a theme color.
- Contrast at least 4.5:1 for all text, in all nine themes.
- Data areas are opaque: `RetroBorder.sunken`. `RetroBorder.panel` turns see-through on paper
  themes, which put the leather texture behind the Watch rows.

**Test:** `test/ui/retro/panel_text_contrast_test.dart` computes the contrast of title, body,
secondary and value colors on their backgrounds for every `ThemeType`.

### T2.4 Apply the standard
**Files:** everything in `lib/ui/debugger/`, `lib/ui/analyzer/diagnostics_panel.dart`,
`lib/ui/console/console_panel.dart` (labels only), `lib/ui/terminal/terminal_panel.dart`,
`lib/ui/git/source_control_panel.dart`, and the language dropdown in `panel_layout.dart`.
Replace fixed `Colors.red` by the theme's error color. Leave the editor, menus, toolbar,
player and Tux strip alone. Check every panel at 200 px width for overflow.
**Done when:** the user gets screenshots of Console, Diagnostics, Source Control and the
debugger in the notebook/leather theme, VC++ 6.0, Turbo Pascal and Chalkboard.

### T2.5 Live Values: always beside the others, floating when there is no room
**What the user asked for:** Live Values always sits next to the other bottom panels. Only if
it does not fit there does it become a floating black "Matrix" window inside the app that can
be dragged anywhere. If there is room it stays docked.

**Files:** `live_values_controller.dart`, `live_values_panel.dart`, `panel_layout.dart`,
`ide_shell.dart`. **New:** `lib/ui/debugger/live_values_dock.dart`.
**Pattern to copy:** `lib/ui/player/player_dock.dart` (`Stack`, `Positioned`, clamped inside
the window, `onDrag` from the title bar). Do not put this into `PlayerDock`.

- Open automatically on every debug session, not only Animate. If the user closes it with x,
  it stays closed until the next session.
- **Docked** when the bottom body is at least 560 px wide: the body keeps at least 320 px and
  Live Values gets 25 %, within 220 to 420 px. The music visualizer can take that room, so
  measure the real width with the existing `LayoutBuilder`.
- **Floating** below 560 px. Go back to docked only above 600 px, so it does not flicker while
  the window is resized. The change must not happen during `build`.
- Floating window: 300 x 240, 2 px square border, title bar to drag, a grip to resize
  (min 220 x 140, max 80 % of the window), x to close. It stays inside the window after a
  resize and never takes the keyboard focus.
- Default place is the lower right of the editor, away from the paused line. Position and size
  are kept while the app runs, not saved to disk.
- Colors stay `liveValuesBackground` and `liveValuesText` in every theme.
- Values must survive the switch between docked and floating. Today they live in the widget
  state and would be lost: move the captured values into the controller.
- While it floats, the bottom area may be collapsed (Cmd+J) without closing it. Today
  `_bottomOpen` and `_toggleConsole` tie the two together.

**Tests:** extend `test/ui/shell/live_values_toggle_test.dart`: docked when wide, floating when
narrow, back again with the values kept, drag clamped, closed stays closed in that session.
Watch for a covered toolbar or overflow at the smallest window size.

### T2.6 Live Values: type and changed values
Show `count  2  int`, with the type dimmer but still 4.5:1. A value that differs from the last
stop is bright and bold until the next stop; one entering scope is not marked. The returned
value stays on top. Long values stay on one line, with the full text in a tooltip.
**Test:** the changed mark, in `live_values_panel_test.dart` (update its text finders).

### T2.7 Live Values for Dart
**File:** `lib/services/dart_debugger.dart`. Dart variables already appear, but a list, map or
object only shows its class name. After `getStack`, fetch the content of `InstanceRef`s with
`getObject`:
- `List` / `Set`: `[1, 2, 3]`, `Map`: `{a: 1}`, at most 16 entries, then `...`
- own objects: `Point {x: 1, y: 2}`, one level deep. Strings in quotes, at most 200 characters.
- Read values before the pause is published, so Animate shows line and values together. Give
  each stop a number and drop answers of an older stop. After 300 ms publish what is there.
- Skip variables the VM reports as sentinel (not initialized, optimized out): `(not set yet)`.

**Test:** formatting from recorded JSON in `dart_debugger_test.dart`. Check in the app with a
list that grows in a loop under Animate.

### T2.8 Debugger sidebar without the duplicate
Live Values is now the one place for variables. Remove the `Vars` tab and
`variables_panel.dart`. Tabs become `Stack` and `Breakpoints`; ARM64 also gets `Registers`
(new `registers_panel.dart`: name, hex, decimal), because its "variables" are registers.
- `Stack` is the default tab, `Registers` for ARM64. For ARM64, Live Values does not open by
  itself.
- The shell must not ask for a language: add `bool get showsRegisters => false` to
  `BaseDebugger`, true in `AsmDebugger`.

---

## Phase 3: Data the embedded way

### T3.1 Raw integers in the stop payload
Add optional `raw` (integer as a decimal string), `size` (bytes) and `signed` to `vars` in the
C/C++ and Python helpers, to `DebugSnapshot` and to `Variable`. Old payloads without them must
still parse. `int` in Python has no size; Dart fills `raw` for `int`. Pointers give `raw` too.
**Test:** `DebugSnapshot.tryParse` with and without the fields.

### T3.2 Decimal, hex and binary
**New file:** `lib/utils/number_format.dart` (pure): `165`, `0xA5`, `0b1010_0101`, padded to the
size of the type, two's complement for negative numbers. Never cut to 32 bits.
- A `DEC | HEX | BIN` switch in the Live Values title bar for all integers; the choice is saved
  in `EditorSettingsService`.
- A click on an integer opens a bit view below the row: bit numbers above, set bits
  highlighted, bits that changed since the last stop marked, 8 bits per row when narrow.

**Test:** the pure functions for 8, 16, 32 and 64 bits, signed and unsigned.

### T3.5 Base converter (asked by the user, 2026-12-30; do it right after T3.2)
`Tools > Base Converter...`: a small window that works without a debug session and for every
language (embedded C/C++ and Dart). Type a number as `165`, `-91`, `0xA5`, `0b1010_0101` or
`0o245`; it shows DEC, HEX, OCT and BIN at once, each selectable for copy. Size 8, 16, 32 or
64 bits, signed or unsigned, two's complement for negative numbers. A value that does not fit
or does not parse shows an error, never a cut result.
It opens from a real `RetroButton` on the toolbar as well as from the menu. Size (8, 16, 32, 64)
and signed/unsigned are push buttons in the window, the chosen one drawn sunken.
Reuse `lib/utils/number_format.dart` from T3.2 and add octal and parsing there.

### T3.3 A real Watch
**New files:** `lib/services/watch_service.dart` (the expressions, kept in memory),
`lib/ui/debugger/watch_panel.dart`. The Watch tab returns to the bottom area.
The user types `str[i]`, `p.t` or `reg & (1 << 2)`; it is evaluated at every stop.

**Contract:** `BaseDebugger` gets `void setWatchExpressions(List<String>)`,
`List<WatchResult> watchResults` and `bool get supportsWatch`. `WatchResult` has the expression,
value, type, raw fields as in T3.1, and an error.

**How: evaluate inside the stop snapshot, so there is no second round trip.**
- **C/C++:** the lldb helper keeps the list. A command `borland_watch <hex>` sets it (JSON, UTF-8,
  hex encoded, so quotes cannot break the command) and also prints the results when paused.
  Send it with `enqueueLldbUnit`, never directly (AGENTS rule 11); it is safe to repeat.
  Use `frame.EvaluateExpression` with `SetAllowJIT(False)`, `SetIgnoreBreakpoints(True)`,
  `SetSuppressPersistentResult(True)` and a 200 ms timeout. Tried on this Mac:
  `str[i]`, `p.t` and `reg & (1<<2)` work; function calls are refused, which is what we want.
- **Trap: `i=9` in a watch really changed the program's variable, even without JIT.** Refuse
  assignment, compound assignment, `++` and `--` before anything is sent. `==`, `<=`, `>=`
  and `!=` stay legal, and text inside quotes does not count.
- **Python:** a new driver command `WATCH <hex>`. **Trap:** `_read_command` upper-cases the whole
  line; hex survives that, base64 would not. Use `eval` with the frame's globals and locals.
  Python can call functions here; say so in the empty-state text.
- **Dart:** `evaluateInFrame` with `frameIndex` 0 after `getStack`, with `disableBreakpoints`.
- **ARM64:** `supportsWatch` is false. The panel says so.

**UI:** columns Expression, Value, Type; add with Enter, edit by double click, delete per row; the
DEC/HEX/BIN choice of T3.2 applies. One bad expression shows its short error (the line with
`error:`, not lldb's note about ISO C++) and does not disturb the others. Without a session the
values are empty, never invented.
**Tests:** the assignment check, the hex round trip, result parsing, plus one opt-in real C test.

### T3.4 Bytes view
A `Bytes` tab in the debugger sidebar for C/C++. Enter a variable, an expression or `0x...`;
it shows 64 bytes as offset, hex and ASCII, with next and previous. Bytes that changed since the
last stop are marked. The word size can be 1, 2 or 4, little endian, and is named as such.
- Read with `process.ReadMemory` in the same helper and the same hex-encoded way as T3.3, with
  the same assignment check. A bad address shows an error.
- Label it "Mac memory": these addresses are not those of a chip.

**Done when:** a `malloc` block, a global array and a struct are shown correctly in a real run.

---

## Phase 4: Memory of the chip

The numbers come from the real chip compiler, not from the Mac program. Checked on this Mac on
2026-12-30: `avr-gcc`, `avr-size`, `avr-nm`, `arm-none-eabi-gcc`, `-size`, `-nm` and `-gdb` are in
`/opt/homebrew/bin`. Find them through `ToolPathResolver`; the app may be started from Finder.
Scope: the one active C or C++ file. No STM32Cube, PlatformIO or Arduino projects.

### T4.1 Chip profiles and build
**New files:** `lib/models/chip_profile.dart`, `lib/services/chip_memory_service.dart`.

| Profile | Flags | Flash | RAM |
|---|---|---|---|
| ATmega328P | `avr-gcc -mmcu=atmega328p` | 32768 | 2048 |
| STM32F103RB | `arm-none-eabi-gcc -mcpu=cortex-m3 -mthumb` | 131072 | 20480 |

- Common flags `-Os -g -fstack-usage -ffunction-sections -fdata-sections`; `g++` for C++ with
  `-fno-exceptions -fno-rtti`. Confirm the sizes in the data sheets. ESP32 comes later, so keep
  the profile a plain data class.
- **AVR:** link with `-Wl,--gc-sections`; the result is the whole program.
- **ARM:** compile with `-c` only. Without a startup file and linker script a link pulls in about
  5 KB of host-style library code and lies about the size. Label it "your code only, without
  startup and libraries".
- Flash = text + data. Static RAM = data + bss.
- Build in a temp folder and remove it. Time limit 20 s. Real processes stay off under
  `FLUTTER_TEST`, through `DebuggerEnvironment` as the debuggers do.
- Missing compiler: say which one and the `brew` command. Never install anything.
- Compile errors go to the panel. Say that Mac-only headers cannot build for a chip.

**Tests:** parsing of recorded `size`, `nm -S --size-sort` and `.su` output.

### T4.2 Memory tab
**New file:** `lib/ui/memory/memory_panel.dart`, a new bottom tab `Memory`, for C and C++ tabs.
Chip selector (saved), `Measure` button, two bars (Flash, RAM) with bytes and percent: normal,
warning above 75 %, error above 90 %, always with the number and not by color alone. After an
edit the old result stays, marked "outdated". Measure only on the button, never while typing.

### T4.3 What takes the room
Below the bars: the largest functions and variables, sorted by size, each with its section
(code, constant, initialized, zero) and bytes. A click jumps to the line (`nm -l`). Hint on
variables that `const` (ARM) or `PROGMEM` (AVR) would move out of RAM, only where the symbol is in
`.data` and never written in this file; if that cannot be decided safely, leave the hint out.

### T4.4 Stack per function and `malloc`
Read the `.su` files: function, bytes, and `static`, `dynamic` or `bounded`. Mark `dynamic` (a
variable-length array or `alloca`) and any frame above 10 % of the chip's RAM. The compiler names
the files differently for compile and link runs, so search the folder for `*.su`.
Say clearly: this is one call each, **not** the deepest call chain, and interrupts come on top.
List calls of `malloc`, `calloc`, `realloc`, `free`, `new` and `delete` with their lines, and one
sentence on why small chips avoid them. Do not count comments and strings.

### T4.5 Struct layout
For each struct in the file: offset, size and holes of every member, the total, and the total if
members were ordered by size. **ARM:** `arm-none-eabi-gdb -batch -ex 'ptype /o struct X' file.o`
was tried on this Mac and prints the holes. **AVR:** there is no padding on this 8-bit chip; say
that and show nothing else (the installed `avr-gdb` does not start).
**Test:** parsing of recorded `ptype /o` output, with nested structs and bit fields.

---

## Phase 5: Memory check and better breakpoints

### T5.1 Run with memory check
`Run > Run with Memory Check` for C and C++ only. Compile with
`-g -O1 -fno-omit-frame-pointer -fsanitize=address,undefined`, then run as usual.
Tried on this Mac: it reports array overflow, use after `free` and signed overflow with the line.
- Show a short summary first ("heap-buffer-overflow, line 12"), clickable, then the full report.
- Apple's version does not find leaks. Do not promise that.
- The normal Run stays exactly as it is.

**Test:** the summary parser with recorded reports.

### T5.2 Jump from the call stack
A click on a frame opens its line in the editor. For C/C++ also show that frame's variables: select
the frame in lldb and send a new snapshot, but keep the paused arrow on the top frame. Going back
to the top frame, any step and Animate return to normal. Python and Dart: jump only. Show
`file:line` with the file name, and the full path as a tooltip.

### T5.3 Conditional breakpoints
Right click on a breakpoint: `Condition...`, for example `i == 5`. It is drawn with a `?` in the
gutter and listed in Breakpoints. `Breakpoint` gets `String? condition`.
- **C/C++:** `breakpoint set ... --condition '<expr>'`, quoted safely, in `_resyncCommands`, so a
  repeat stays harmless.
- **Python:** `BPS` carries only numbers and is upper-cased; send the conditions hex encoded.
- **Dart:** evaluate at the stop and resume when false, without publishing the pause.
- **ARM64:** not offered.
- The assignment check of T3.3 applies. A broken condition stops the program and says why.

**Tests:** one per engine at protocol level, plus an opt-in real C test.

### T5.4 Final review
A separate session. Review the whole change against AGENTS.md, run all tests including the opt-in
real ones, list redundant tests and delete them only after the user approves the list, update the file lists in `AGENTS.md`, `ARCHITECTURE.md`, `README.md` and
`docs/DEBUGGING.md`, and give the user a short checklist in Persian. Then ask about the commit.

---

## Phase 6: Chip simulator. DESIGN ONLY, DO NOT IMPLEMENT

`~/Developer/embedded_lab` already does most of this. The user will join the two projects. Nothing
of it may be rebuilt here.

**What exists there (read on 2026-12-30)**
- `sim/avr_bridge.c`: a small program on the simavr library for ATmega328P, ATmega8, ATmega32 and
  ATtiny85. It speaks lines over stdin/stdout: `r <us>` runs, `d` sets a pin, `a` an ADC voltage,
  `u` sends a serial byte; it answers with pin states, output changes, serial bytes and stops.
- `app/lib/services/avr_runner.dart` on `bridge_runner.dart`, and `chip_spec.dart` with chip data.
- STM32 through Renode (`renode_client.dart`, `renode_runner.dart`, board files) and ESP32 in
  `sim/esp`.

**What is missing for line-by-line debugging:** the bridge runs for a time span. It has no
breakpoint, single step, or reading of RAM and registers.

**Proposed join**
1. This editor stays the place for code, breakpoints, Live Values, Watch and Memory.
   `embedded_lab` stays the place for circuits, boards and lessons.
2. The shared part is the bridge **program and its protocol**, not Dart code. Each app starts it
   itself; the protocol gets a version line, so an old bridge is recognized.
3. New bridge commands, added **in `embedded_lab` by its own agent** (the user has a separate
   prompt for it). They all start with a capital `D` (`D break`, `D step`, `D cont`, `D regs`,
   `D read`, `D write`), and so do their answers, because `d`, `p`, `m`, `e`, `s`, `x` and `n`
   are already taken there. Breakpoint, single step and reading a global from RAM were tried on
   simavr 1.8 on 2026-12-30 and work. Wait for that work before joining the projects.
4. Here, an `AvrDebugger extends BaseDebugger`. Address to line comes from
   `avr-objdump --dwarf=decodedline` (tried, works), and stepping a line means single steps until
   the line changes. So the broken `avr-gdb` is not needed.
5. Global variables from `avr-nm` plus the debug info. Local variables are the hard part: at `-Os`
   many live only in registers. First version: globals, registers, `-Og` builds.
6. A Registers view for `PORTB`, `DDRB`, `PINB`, `TCNT0`, `ADCSRA` with the bit view of T3.2 and
   the bit names from the avr-libc headers.
7. The highest stack use while running, next to the numbers of T4.4.
8. STM32 the same way through Renode's GDB server with the working `arm-none-eabi-gdb`. Known trap
   from its docs: the first TCP connection starts the program, so never probe the port.

**Prepared by the phases above:** `ChipProfile` (T4.1) maps to `ChipSpec.id`, the bit view (T3.2),
`showsRegisters` (T2.8), the Watch contract (T3.3).
**To decide at the join:** where the bridge source lives, who builds it, the simavr license
(GPL-3.0) for a distributed app, and whether the circuit page opens from here.

---

## Left out on purpose
- A map of all heap blocks of the Mac program: its addresses and limits say nothing about a chip.
- Memory views for Python and Dart.
- Real Step Over for Python (today it equals Step Into); worth a later task.
- Splitting `code_editor_panel.dart` (3671 lines).
