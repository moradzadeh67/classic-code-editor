# Changelog

All notable changes to Classic Code Editor are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [2.0.0] - 2026-12-31

### Added
- **Find and Replace.** `Cmd` + `F` opens a retro bar at the top of the editor, `Cmd` + `Option` + `F` adds Replace; **Replace All** is one Undo.
- **Your own shortcuts.** *Tools > Customize Shortcuts...* gives any menu or shell command a key and warns before taking one in use.
- **Music keys and a mute button** in the menu bar player; `Shift` + `F5` stops, `Ctrl` + `Tab` walks the tabs.
- **Chip memory tab** (C, C++): Flash and static RAM for ATmega328P / 2560 / 32, STM32F103C8 / RB and ESP32, largest symbols, stack per function, `malloc` calls and struct layout.
- **Run with Memory Check** (C, C++): AddressSanitizer and UBSan with a clickable summary.
- **Watch tab**, **conditional breakpoints**, a **Bytes view** (C, C++, ARM64), DEC / HEX / BIN in Live Values and a **base converter**.
- **ARM64 views:** changed registers marked, the `N Z C V` flags, signed values and stack words.
- **Window pin button** and **panel animations** that match each theme.
- **`J` + `F`** pressed together moves the closing bracket at the caret past the next expression.
- **Indent on save for code a formatter cannot cope with:** C / C++ with unmatched brackets and Dart with errors are indented by `{}` depth; ARM64 files are indented too.
- **Bracket pair highlighting.** With the caret next to a bracket, it and its partner get a background: yellow for `( )`, green for `{ }`, pink for `[ ]`. With no bracket beside the caret, the bracket the current line leaves open is shown. Brackets inside strings and comments are ignored (Dart `${...}` interpolations count). `lib/utils/bracket_match.dart`.
- **Line editing shortcuts.** `J` + `H` pressed together goes to the first character of the line. `J` + `L` goes to the code on the next line: a blank line gets the block's indentation, and on the last line a new line is opened. `Option` + `Up` / `Down` moves the current or selected lines. `Cmd` + `Shift` + `K` deletes them.
- **Debugger keys, as in Visual C++.** `F9` toggles a breakpoint on the caret line; `F10`, `F11` and `Shift` + `F11` are Step Over, Step Into and Step Out while paused. A Mac may need `Fn` with the function keys.
- **Font Size dialog:** `−` / `+` buttons that apply at once (Cancel restores the old size), a `Default` button and a preview line.
- **Nordic syntax scheme.** A fourth palette under `View > Syntax Colors`, calm and cool next to the warm Standard / Colorful / Earth: indigo keywords `#2F4F9E`, jade strings `#2E8B6F`, rose numbers `#C2587A`, teal types `#1F7F99`, blue calls `#2C6FBB`, slate operators `#5A7D9A` and brackets `#6B7FA3`, grey-blue italic comments, near-black identifiers. Persisted as `syntaxScheme: "nordic"`.
- **Python indentation repair on save.** When `black` rejects a file only because the indentation is slightly off (one space too many, a dedent that matches no open block, `elif` / `else` / `except` / `finally` not lined up with their `if` / `try`), the text is repaired (`lib/utils/python_indent_repair.dart`) and handed back to `black`. The repair is kept only if `black` accepts it; otherwise the file is saved exactly as typed. Valid code is never restructured.
- **A modified Python file is saved before Run.** The toolbar button, *Run > Run* and F5 all wait for the save (and its formatting) first, so Run no longer executes the old text on disk while the editor shows newer edits.
- **Save As suggests the file name with the right extension.** For an unsaved tab the extension follows the chosen language, else the content, else `.c`; an empty buffer is offered as `Untitled.c` and can be saved empty.
- **Retro music player for MP3 files.** A mini player at the right end of the menu bar (playlists, previous, play / pause, stop, next, volume, song position, playing list and time), an upright drawer panel, and a visualizer with three modes (columns, columns with falling caps, columns mirrored from the middle). The visualizer sits in the top corner, floats anywhere inside the window (drag its picture or title) or docks in the Console area. Shuffle, repeat, mute, BASS and a 13-band equalizer with presets.
- **Up to ten playlists.** Add single songs or whole folders, rename, delete, remove a song (the file stays), and see the next three songs, also with shuffle on. A click on the playlist name, in the menu bar or on the visualizer, opens the list. Playlists and player settings are saved.
- **CMU Typewriter Text** joins `View > Font` (six faces) and letters the music player.
- **A deleted quote no longer removes the colors of the whole file.** Only its own line changes.
- **Liga Comic Mono operators:** `=` sits lower and is wider, `-` is longer, and `+ < > * ~` share the ligatures' axis.
- **Neon Concrete, Chalkboard and Quest themes** (nine in total). Themes are now picked from `View > Theme...`.
- **Theme ▾ button** at the right end of the toolbar.
- **Hand-made player controls** in Sketchbook, Hand Drawn and Chalkboard: crooked pencil or chalk lines on the panels under the visualizer, in the theme's colors.
- **Readability and polish in the new themes:** room below the editor tabs (Sketchbook, Neon Concrete), a plain terminal background (Hand Drawn), a lime active tab and splitters (Chalkboard), yellow shadows on the Console buttons (Neon Concrete), and blue-gray squared paper with a dotted console (Sketchbook).
- **Two paper themes: Sketchbook and Hand Drawn.** Hand-drawn frames on paper; Hand Drawn adds colored-pencil hatching, patterned editor and console backgrounds, a shaded File Explorer, its own penguin and language logos and Liga Comic Mono in menus, buttons and tabs.
- **Two bundled code fonts with ligatures: Fira Code and Liga Comic Mono.** `View > Font` now offers five faces: Menlo, Monaco, Recursive Mono Casual, Liga Comic Mono and Fira Code. Fira Code and Liga Comic Mono render their programming ligatures (`=>`, `!=`, `->`, `>=` ...; both under `calt`), Menlo and Monaco keep every character separate. Both ship Regular + Bold only to keep the app small (comments get a synthesized italic), under the aliases `FiraCode` / `LigaComicMono` so an installed copy can never shadow them. Licenses ship next to the fonts and inside the app (`LICENSE_FIRA_CODE.txt`, SIL OFL 1.1; `LICENSE_LIGA_COMIC_MONO.txt`, MIT base glyphs with Fira Code ligature glyphs), with sections in `THIRD_PARTY_NOTICES.md` and a font credit line on *Help > About* (`kFontsCredit`). The gutter stays aligned with the code for every face: measured on the real app with `tool/probe_font_drift.dart` (1000 ASCII / Persian / mixed lines) and `tool/probe_baseline.dart` at sizes 8/13/32.
- **`main` starter templates for every language.** Typing `main` in an empty file offers a ready-to-run entry point through the completion popup: Dart `void main(List<String> args) { }`, C `#include <stdio.h>` + `int main(int argc, char *argv[]) { return 0; }`, C++ the same with `<iostream>`, Python `def main():` + the `if __name__ == "__main__":` guard, ARM64 `.globl _main` with a frame record and `ret`. The caret lands inside the body. Each template was compiled/run with the real `clang`, `clang++`, `python3` and `clang -arch arm64`.
- **`View > Font Size...`** picks the editor size directly: one-click buttons for 10, 12, 13, 14, 16, 18, 20, 24, 28 and 32 (the current size drawn pressed), or type any whole size from 8 to 32. The size is shared by all the fonts and saved; invalid input keeps the prompt open with an error, Cancel changes nothing.
- **Tux Status Monitor.** A 44 px strip under the bottom panel tabs: an animated 40 × 40 Tux on the right and a two-line message (Liga Comic Mono 14, bold) in an even double frame on the left. Six states with 11 to 13 messages each (`idle`, `success`, `syntax_error`, `compile_error`, `runtime_crash`, `warning`), driven only by real events (`TuxActivityTracker`): exit code 0 → `success`; a failed C/C++ build or Dart exit code 254 → `syntax_error` when Diagnostics lists errors, else `compile_error`; any other non-zero exit or signal → `runtime_crash`; Stop → `idle` (not a crash). Diagnostics never change it while you type. 60 s without typing → `warning`; coming back after more than 5 minutes shows a wake-up message (six in the pool) for 5 s. `idle` follows the theme's panel and text colors, the other states keep fixed colors, and `syntax_error` / `runtime_crash` shake. Hidden and silent for ARM64 tabs; `View > Tux Status Monitor` (on by default, saved) hides it everywhere.
- **Tux sounds.** Six original retro `.wav` files in `assets/tux_sounds/` (synthesized with Python's `wave` / `math` / `struct`, no third-party audio), played with macOS `afplay` on a state change only (idle only on a wake-up). The speaker button on the strip mutes them; the choice is saved (`tuxSoundMuted`).
- **Recursive Mono Casual renders its code ligatures** (`calt`, `liga`, `dlig`); Menlo and Monaco keep ligatures off.
- **New syntax categories in all three schemes:** doc comments (`///` and `/** */` in Dart, `/** */` in C/C++), string interpolation (`$name`, `${expr}`, Python f-strings), annotations (Dart `@override`, Python `@decorator`) apart from preprocessor lines (`#include`, assembler directives, which keep their old color). Test: `test/utils/new_syntax_categories_test.dart`.
- **`main` stands out with its body.** `main`, its `( )` and the `{` / matching `}` of its body are bold `#00B6BD` in every scheme (Dart, C, C++); nested blocks keep the ordinary brace color.
- **`S` + `D` pressed together moves the caret exactly one character back** (the mirror of `F` + `D`; `D` is shared, the held partner decides). Nothing is added to the text; at the start of a line the step lands on the previous line.
- **`F` + `D` pressed together moves the caret exactly one character forward.** Nothing is added to the text, the key order does not matter, and it is a physical-key chord (layout- and case-independent), like `J` + `K`. At the end of a line the step lands on the next line.
- **Live Values has its own toolbar button and `View > Live Values` (checked while open).** It no longer depends on Animate: open it before or during any Debug session (Dart, Python, C, C++) and it shows the variables of the current stop (`LiveValuesController` is shared by the button, the menu and `PanelLayout`). It opens even when the Console and Diagnostics are hidden, keeps the last values after the session ends, and closes only with the button, the menu or its ×. An Animate session still opens it automatically.
- **Animate: watch the program run line by line.** A new toolbar button (green arrow with motion lines) and *Run > Animate* start a debug session and press Step Into automatically, so the `▶` marker and the paused-line band move through the code in execution order while the Variables panel updates. *Run > Speed* chooses Slow / Normal / Fast (3.6 s / 2.1 s / 0.9 s per line). The button turns into a pause icon while animating; a manual Step, Continue or Stop takes over. Dart, Python, C and C++; not ARM64 assembly. An Animate session is a "watch it run" view: the debugger sidebar stays closed, the Console reads like Run's (`[Compiling C code with clang...]`, `[Running C executable...]`, the program's output, `[Process exited with code: 0]` — no lldb chatter, C/C++), and a **Live Values** pane on the right quarter of the bottom area (it stays with the last values after the animation or the session ends and closes only with its ×) shows the variables of the current frame and, for C/C++, what the function that just returned returned (`add() → 21`). Structs and arrays show their contents (`p = {x = 1, y = 2}`, `arr = {10, 20, 30}`; they used to be empty). The return value is read from the return register right after the step (lldb only reports it for step-out); void and struct returns are not shown, and Dart/Python have no return value yet. Verified against the real debuggers by the opt-in `test/integration/debug_animator_real_test.dart` (`BORLAND_REAL_ANIMATE_TEST=1`).
- **Monaco is back in `View > Font`** (Menlo, Monaco, Recursive Mono Casual). It is the macOS system face, used by name and not bundled. The Persian-glyph row-height drift that got it removed is prevented by the forced strut; it still has no real bold/italic (macOS synthesizes both).
- **Console font size.** *View > Increase / Decrease / Reset Console Font Size*, and `Cmd` / `Ctrl` + mouse wheel over the Console. The size is separate from the editor's and is saved in `editor_settings.json` (`consoleFontSize`).
- **Explorer path bar.** The open folder's full path (from `/`) is shown in an editable box under the Explorer header. Typing a folder path and pressing `Enter` opens it (`~` expands to the home folder); a path that is not a folder is refused with a message. Folders typed here are saved in the session like the Open Folder dialog.
- **Explorer opens the folder of the active file.** When no folder is open and a file is opened, its parent folder is shown in the tree. A folder closed with *File > Close Folder* is not re-opened automatically.
- **Open Folder button in the Explorer header**, always visible when a folder is open.

### Changed
- Live Values docks in the bottom area or floats; a click on a Call Stack row opens its line.
- Editor tabs share one width, shrink and then scroll; the File Explorer and bottom area can be collapsed.
- Nested brackets are colored by depth; wrapped lines hang-indent.
- A taller top bar, larger menu text and a ladybug Debug button.
- **Bold brackets** `( ) [ ] { }` at editor sizes 11 to 16.
- String interpolation marks (`$`, `${ }`, f-string `{ }`) have their own color.
- **Larger chrome text in every theme:** menu bar titles and the File Explorer (title, path bar, file names, folder arrows) are one size up.
- **Hand Drawn:** the toolbar has the window color and the editor tab strip is blue-green; the Console's text is 1 px larger with taller buttons; the File Explorer paper is wider, with larger punched holes and no wire rings.
- **Ruled paper:** the printed lines sit a little lower for Menlo, Monaco and Recursive Mono Casual, so the text stands midway between them.
- **Chalkboard:** more room between the editor tabs, the bottom panel tabs and the Console buttons; a taller menu bar.
- **Neon Concrete:** a light blue (`#DCE7FA`) editor and Console background.
- **Sketchbook:** light blue File Explorer, Console frame, status bar and editor tab strip.
- **Quest:** a dark green shade along the top of the toolbar and more room in the Console title band.
- **Graphics improvements** across the editor, gutter, status bar, panels and themes.
- **Fira Code is the default editor font.** A fresh install, an old settings file without a font, or an unknown/corrupt value now opens in Fira Code instead of Menlo (`EditorFontFamily.defaultFamily`). Menlo stays in `View > Font` and remains the last-resort fallback for glyphs a bundled face lacks.
- **Comic Mono was replaced by Liga Comic Mono** for the Tux messages; the same family is now also an editor font. `ComicMono*.ttf` and `LICENSE_COMIC_MONO.txt` were removed.
- **Numbers, operators and brackets are never bold**, in any scheme, theme or font (Recursive Mono Casual resolved Standard's `w600` numbers to its Bold face). Only `main` and its own `( )` / `{ }` stay bold.
- **The same words are bold in all five fonts.** Keywords are drawn at normal weight in every font (Monaco included); `true` / `false` / `null`, types, built-ins, class and function names, preprocessor lines and annotations use the real Bold weight (never `w600`, which fonts resolved differently). Numbers, operators and brackets stay never bold.
- **The bottom panel can be 150-550 px high** (was 200-400), so the editor can be given more or less room.
- **Gutter line numbers are as large as the code.** They were drawn at 11/13 of the code size (and capped at 27 at size 32), so they looked shrunken next to large code. They now use the code size at every zoom level, and the gutter is 58 px at size 13 (was 52) so four-digit numbers and the markers keep their room. Row height and baseline still come from the code's forced strut, so alignment is unchanged (verified with both real-app probes for all five fonts).
- **Syntax colors.** Standard: numbers `#FC8403` (split from `true`/`false`/`null`, which keep `#E65100`), operators and separators (`= + - * / % , . ; :` ...) `#04C494`, every bracket `( ) { } [ ]` `#7204C7`, comments `#8F8F8F`. Colorful: operators `#F78C00`, square brackets share the braces' blue `#1E64D8`, comments `#8F8F8F`. Earth: keywords `#FF0059`, literals `#0800FF`, operators `#FF00F2`, built-ins (`print`, `printf`) `#8800FF`, numbers `#5C5239`, every bracket `#3C00FF`.
- **`J` + `K` pressed together now only jumps to the end of the current line.** It no longer adds a `;`, and it works in every language (it was Dart / C / C++ only).
- **Tab moves the autocomplete highlight.** `Tab` / `Shift+Tab` now only walk the suggestion list, wrapping at both ends, and never insert a suggestion. `Enter` or a click accepts the highlighted item.
- **Explorer tree is larger and coloured.** The open folder is the first row of the tree with its entries nested below it. Folder and file icons use the theme's own colours (`folderIcon`, `fileIcon`) instead of the text colour, and text, icons, and row height are larger.
- **Editor tabs are taller.** The tab height is 34 px (the tab bar 36 px), with a larger file name, `×`, and `+` button. The unsaved-changes `*` is drawn larger than the file name.

### Fixed
- **ARM64 Step Over** ran the whole program before a local label; **Step Out** in `_main` hung the session.
- Debug stops were lost after output without a newline; `char *` shows its text; Dart breakpoints set before Debug are hit.
- The selection highlight has the same height as the current-line band, in every font and size.
- A missing `)` no longer stops `{ }` from highlighting its partner.
- **Tux** reports the same way in Run and Debug, covers Python, reads the kind of error
  from the compiler's output, shows compiler warnings, and no longer calls a waiting or
  debugged program idle.
- A seek to the very end of a song now moves on; Play after Pause no longer shows as stopped
  after an older error. A C `abort()` / `assert` in the debugger is shown on the calling line.
- The Memory tab headings have their own color; panel animations were reassigned by theme.
- A plain `int` leads `int8_t` and friends inside a `for` header.
- No automatic completion inside quotes.
- **Python programs looked hung in the Console.** Run started `python3` without `-u`; the Console is a pipe, so Python block-buffered every `print` and a menu printed before `sys.stdin.readline()` (or a prompt with `end=""`) never appeared. Run now starts `python3 -u` (`pythonRunArguments`), as the Python debugger already did. Test: `test/services/language_runner_stdin_prompt_test.dart` runs a real menu program and asserts the prompt arrives before `sendInput`.
- **Switching to a tab of another language threw "setState() called during build".** The editor applied the new tab's text inside `didUpdateWidget`; moving the caret notified the status bar (`Ln/Col`) and clearing an empty file's breakpoints notified `PanelLayout` in the middle of the build. Those outward notifications now run right after the frame (`_outsideBuild`); the text itself still switches at once. Regression test: `test/ui/editor/editor_language_switch_rebuild_test.dart`.
- **C/C++ prompts only appeared after the program exited.** Run hands the program a **pipe**, and C stdio fully buffers a pipe, so `printf("Enter two numbers: ")` (no newline) reached the Console only when the process ended — the Console looked hung while the program sat in `scanf`. `_runC` / `_runCpp` now compile a tiny helper (`ide_unbuffer.c` / `ide_unbuffer.cpp`, an `__attribute__((constructor))` that calls `setvbuf(stdout, NULL, _IONBF, 0)`) as a **second** translation unit next to the user's file, so stdout is unbuffered before `main`. The user's source is never modified or prepended to, so a compile error still names its own line. Tests: `test/services/language_runner_stdin_prompt_test.dart` drives the real `clang`/`clang++` (skipped when absent) and asserts the prompt arrives before `sendInput`, `4 5` produces `20`, exit code 0, and `main.c:3:` is still the reported line for a broken line 3.
- **Monaco: the gutter drifted away from the code in long files.** With the app's real theme (`RetroTheme`) the forced strut rounded Monaco's ascent and descent separately, so a code row came out 1-3 px shorter than the gutter row (22 px instead of 23 at size 16, 44 instead of 47 at size 32) and every line added another pixel of drift. The strut now uses `TextLeadingDistribution.even`, which keeps every row exactly `EditorMetrics.lineHeight` for Menlo, Monaco and Recursive at sizes 8-32. Each gutter number also sits in a box exactly one row tall, top-aligned, so Monaco's shorter number box no longer lands half a pixel below the code and the current-line band. `tool/probe_baseline.dart` now runs with `RetroTheme` and prints the real row pitch of the code next to the gutter's (`PITCH ...`); the earlier probes used the default Material theme, which hid the bug.
- **C/C++: stepping past the end of `main` hung the session.** Step Into/Over on `main`'s last line stops in `dyld`start`, which has no source line; that stop was dropped silently, so the program stayed stopped while the toolbar showed it running. A user step that ends in code without source now sends `continue` and the program exits normally.
- **The opening `{` of a class (Dart, C++) or C++ function was painted as plain text.** In `class User {}` the `{` stayed in the default color and not bold while the `}` got the brace color, so the pair looked different and misaligned. highlight 0.7 never re-lexes the character that ends a mode, so the `class` (Dart, C++) and C++ `function` modes now close with `returnEnd` and the shared curly-brace rule paints the `{`. Regression test: `test/utils/class_brace_colors_test.dart`.
- **Explorer showed a file as an empty folder.** A path that names a file is now opened through its parent folder, so a file can never become the root of the tree.

## [1.6.2] - 2026-11-25

### Changed
- **The autocomplete popup no longer pre-selects its first suggestion.**  The list used to open with row 0
  already highlighted, so a stray `Enter`/`Tab` inserted a symbol the user never chose and the only way out
  was `Escape`. The highlight now starts *off* the list (`_selectedCompletionIndex == -1`) and is cleared
  again on every new list: `↓` lands on the first row, `↑` on the last, `Tab` moves the highlight onto the
  first row and only the *next* `Tab` accepts it, `Escape` still dismisses, and a bare `Enter` just types a
  newline. The documentation panel — which can only describe a highlighted row — stays hidden until one is
  picked. See TASK-103.
- **No suggestions while the caret sits inside an empty `{}` or `()`.**  Right after `{}`, `{ }`, an
  auto-indented `{` + newline, or an auto-paired `()` / a bare `foo(` the popup used to offer every keyword
  in the language, which is noise: every mainstream editor waits for the first character.
  `CompletionFilter.isInsideEmptyPair` (with `silentOpeners = {'{', '('}`) now suppresses the request until
  a character is typed, while `{pri`, `${pri`, `foo(ba` and `print(pri` complete exactly as before. `[` is
  deliberately left alone: empty indexing brackets are rare and the same reasoning does not apply. Because
  the rule lives in `CompletionFilter.decide` — the single entry point every language goes through — it
  applies to Dart, Python, C/C++, AArch64 assembly and the offline keyword fallback alike, not just to Dart.
  See TASK-103.
- **Accepting a function no longer types its parameter list.**  The Dart server sends `print` as the
  snippet `print(${1:Object? object})`, and expanding that snippet wrote the placeholder *default* — the
  parameter declaration — into the buffer, so accepting `print` produced `print(Object? object)` and the
  user had to delete `Object? object` by hand. `CompletionInsert.collapseToEmptyCall` now recognises a
  snippet that is a single call whose argument list holds nothing but placeholders (`,` / `[` / `]` / `{` /
  `}` aside) and inserts an empty `name()` with the caret between the parentheses instead. Snippets that
  carry real code keep their body — `setState(() { $0 })` still expands its closure — and declaration
  snippets keep their defaults, so `stless` still inserts `class MyWidget extends StatelessWidget {`. See
  TASK-103.

### Fixed
- **String interpolation variable highlighting.**  In string literals containing interpolated variables (e.g., `print('I am $name, $age years old');`), the `subst` token class was previously mapped to `_SyntaxCategory.string`, causing `$name` and `$age` to be colored identically to the string text. `subst` is now mapped to `_SyntaxCategory.variable`, rendering interpolated variables and expressions in variable color so they stand out clearly from the string literal. See TASK-102.

### Tests
- **693 pass / 8 skipped** (was 678/8). `completion_filter_test.dart` gained the empty-bracket suppression
  cases for `{}` (four shapes, incl. newline + indentation) and for `()` (`()`, `( )`, `foo(`, `print(`,
  multi-line), the “a typed prefix still completes” cases (`{pri`, `${pri`, `void f() { prin`, `foo(ba`,
  `print(pri`) and an `isInsideEmptyPair` unit test (typed word, non-opener predecessor incl. `[`, empty
  string, out-of-range offsets). `code_editor_panel_test.dart` gained “the popup opens with no row
  highlighted”, “Enter dismisses the popup instead of accepting when nothing is highlighted”, “ArrowDown
  selects the first row, then Tab accepts it” and “Tab highlights the first row when nothing is selected
  yet”; the eleven existing acceptance and documentation-panel cases now press `↓` first.
  `completion_insert_test.dart` gained the snippet cases: a parameter placeholder default is dropped
  (`print(${1:Object? object})` → `print()`, caret inside), several parameters collapse to one empty pair
  (`f(${1:int a}, ${2:String b})` → `f()`), a trailing `$0` still collapses, a call snippet with real code
  keeps its body (`setState(() { $0 })`), and a declaration snippet keeps its defaults (`class
  ${1:MyWidget} …`), plus a Python case (`print(${1:value})`) and a C case (`printf(${1:const char
  *format})`) that collapse the same way — the rule has no language branch.

## [1.6.1] - 2026-11-20

### Fixed
- **Completion inside the installed `.app`.**  A copy opened from Finder, Launchpad or `/Applications` inherits `Directory.current == "/"` and launchd's minimal `PATH`, so the language servers were rooted at the whole filesystem, spent minutes indexing it (94 % CPU) and never answered a `textDocument/completion` inside the 20 s JSON-RPC deadline — while `flutter run`, which inherits the project directory, looked perfectly fine. `LspServerManager` now rejects `"/"` and any missing directory (falling back to the per-user temp folder, never `$HOME`), gains `containsPath` and `rebase`, and `IDEShell` roots the servers at the project folder — or the active file's folder when no project is open — *before* the first `didOpen`. Re-rooting is a no-op while the file still belongs to the current root, so tab switches never restart a warm server, and a server that is still indexing can no longer look like a missing feature: the local keyword list appears after `kCompletionServerGrace` (700 ms) and is upgraded when the real answer arrives. `ToolPathResolver` now also resolves `dart`/`clangd`/`pyright-langserver` through the user's login shell and the common install locations (preferring the Dart next to their `flutter`), hands that resolved `PATH` to every child process, and lists every location it tried in the status-bar tooltip and the Console hint. See TASK-098.
- ***Open File*, *Save As* and *Open Folder* did nothing at all.**  `file_picker` 13.3.3 delegates macOS to `file_picker_darwin`, which refuses to build any panel without `com.apple.security.files.user-selected.read-only`/`.read-write` — whether or not the App Sandbox is on — and the Dart side turns that refusal into a silent `null`, so a cancelled dialog and a refused one looked identical. Both entitlements files now declare `com.apple.security.files.user-selected.read-write`, and `FilePicker.skipEntitlementsChecks()` is called immediately before each panel (the API the plugin documents for non-sandboxed apps), so the dialogs open even if a configuration drops the key. The sandbox itself stays off: the IDE must still spawn `dart`, `clang` and `lldb`. See TASK-100.
- **An ARM64 Assembly buffer was offered Dart keywords.**  With no language server for `.s` files the offline list fell through to the Dart branch, so typing `cl` suggested `class`. `CompletionFilter` now has an AArch64 list (`mov`/`movz`/`movk`, `ldr`/`ldp`/`ldrb`, `stp`, `adrp`, `cbz`/`tbz`, `csel`, SIMD `ld1`/`zip1`/`tbl`, `paciasp`/`autiasp`, …) plus `sp`/`wsp`/`xzr`/`wzr`/`lr`/`fp`/`pc`, and nothing else; conditional branches and GAS directives stay out because the extracted query word can never contain a `.`. See TASK-099.

### Tests
- **`lsp_server_manager_test.dart` gained a `workspace root` group.**  `sanitizeWorkspaceRoot` keeps an existing directory and maps `/` and a missing path to the temp directory, `containsPath` covers the `/a/b` vs `/a/bc` edge and the null/empty cases, `rebase` disposes the old services and re-starts on the new root, an unchanged root keeps the warm server, and `"/"` resolves to the temp workspace. `completion_retry_widget_test.dart` proves "a server that never answers still shows the local list": the request is sent, nothing is shown before the grace period, and the keyword list appears afterwards. `completion_filter_test.dart` proves the assembly list (`mo` → `mov`/`movz`/`movk`, `cl` → `cls` and **not** `class`, `ba` → not `await`, a document label still offered). Full `flutter test` **678 pass / 8 skipped**.

## [1.6.0] - 2026-11-12

### Added
- **Git in the IDE (G1–G7).**  See [docs/RELEASE_NOTES_1.6.0.md](docs/RELEASE_NOTES_1.6.0.md): a
  read-only repository segment in the status bar, a Source Control panel with per-row and bulk
  staging, commit (`git commit -F -` with the message on stdin, repository-local identity setup),
  push (with a confirmation dialog and `-u` for a branch without an upstream) and pull
  (`git pull --ff-only` plus the `git fetch` that finally makes `↓behind` non-zero), and a post-pull
  tab reload that refuses to overwrite unsaved edits.
- **README media: the Source Control panel.**  `docs/media/git-panel.png` is a real capture of the running Release build — `lib/services` expanded in the Explorer, `git_service.dart` in the editor, and the **Source Control** tab showing `⌥ main`, `Refresh`, `Stage All`, `Unstage All`, `Pull`, `Push`, `Changes (29)` with a status letter and a `Stage` button on every row plus the commit box — and it now sits in the "Modern languages" gallery with alt text and a caption, next to the four existing images (relative paths, nothing replaced). There is no `git-demo.gif` yet, so the panel is documented with the still alone. No application code changed; the 1.6.0 release gate (analyze, test, build, launch smoke, DMG) is recorded in TASK-096.
- **Docs: refreshed architecture diagrams.**  All three SVGs now stamp `v1.6.0+11` and 26 phases, the
  Service Layer subtitle no longer collides with `DebugService`, the Native card is tall enough for its
  second line, the glance panel says **31** services (it said 29), `pty` became the real `Process` pipe,
  the exit code is traced to `LanguageRunnerService`, `TASKS.md` / `CONTRIBUTING.md` /
  `THIRD_PARTY_NOTICES.md` appear in the tree, and the emoji headings became inline PNG icons so the
  pictures render identically everywhere. `ARCHITECTURE.md` gained the Git status path.
- **Pulling from the Source Control panel (Git G6).**  The panel header gained a `Pull` button labelled with the upstream distance (`Pull ↓3`), enabled only when there is something to pull: not busy, not detached, on a branch with an upstream and `behind > 0`. A disabled button now explains itself — `HEAD is detached. Check out a branch to pull.`, `No remote is configured. In a terminal run: git remote add origin <url>`, `This branch has no upstream. Set one with: git push -u <remote> <branch>`, or `Already up to date with origin/main.` Every press first opens a confirmation dialog with the credential-stripped remote URL, the `remote → local` branch line, `N commits will be pulled.` and the exact command that will run; cancelling runs nothing, and a tracked file with uncommitted changes is refused upfront. `GitService.pull` runs `git pull --ff-only` — never `--no-merge`, `--squash`, `--rebase` or `--force`, so a diverged history stops instead of silently merging — under the G1 environment with a 120 s timeout and a Cancel button that kills the process. **New `GitService.fetch` fixes why this feature would otherwise never turn on:** `behind` is counted from `HEAD...@{u}`, which is only as fresh as the local remote-tracking refs, and nothing in the app moved them — so a remote that had genuinely moved on still reported `behind: 0`. Opening Source Control runs exactly one `git fetch` per mount (and again whenever `Refresh` is pressed — no `--prune`, `--tags`, `--all`, `--depth` or forcing flags; refs only, worktree untouched) through the new `GitController.fetchNow`, with a 60 s timeout; a failed fetch is reported to the Console as `[Git fetch] <one line>` and never as a panel banner, because the user pressed nothing. A status-only refresh trigger (opening a folder, switching tabs, saving, regaining focus) stays instant and offline — it never fetches. Failures map to one line (`Branches have diverged. Resolve this in a terminal (merge or rebase).`, `Commit or stash your changes first.`, `Could not reach the remote…`, the ssh-agent and authentication hints, `Pull cancelled.`, `Pull timed out after 120 s…`), success shows `Pulled` and refreshes immediately so the `↓behind` count drops to zero. Afterwards `FileService.reloadTabsFromDisk()` re-reads every open file-backed tab through an injectable `TabDiskReader`: an unmodified tab takes the new content and stays clean, a tab with unsaved edits keeps them and the Console prints `<path> changed on disk but has unsaved edits; not reloaded`, and a file that vanished from disk is skipped rather than emptied.
- **Pushing from the Source Control panel (Git G5).**  The panel header gained a `Push` button labelled with the ahead count (`Push ↑2`), enabled only when the repository can actually be pushed (not busy, not detached, on a born branch, at least one remote and — with an upstream set — at least one commit ahead of it; with no remote the disabled button explains `No remote is configured. In a terminal run: git remote add origin <url>` and nothing runs). Every press first opens a confirmation dialog with the remote name (a dropdown defaulting to `origin` when several remotes exist and no upstream is set), its credential-stripped URL, the `local → remote` branch line and either the number of commits to push or, for a branch without an upstream, the exact `will run: git push -u <remote> <branch>` line. `GitService.push` runs a plain `git push` with an upstream, `git push -u <remote> <branch>` without one — never `--force`, `--force-with-lease`, `--delete`, `--mirror`, `--all` or `--tags`, and an option-looking remote or branch name is refused before any process starts — under the G1 environment (`GIT_TERMINAL_PROMPT=0`, BatchMode ssh) with a 120 s timeout and a Cancel button that kills the process. Real git output streams to the Console behind `[Git push]`; failures map to one line (`Could not reach the remote…`, `Add your key to ssh-agent (ssh-add --apple-use-keychain).`, `Authentication failed. Push once from a terminal or run \`gh auth login\`, or check your SSH key`, `The remote has new commits. Pull first`, `Push cancelled.`, `Push timed out after 120 s…`); success refreshes the status immediately and shows `Pushed`.
- **Committing from the Source Control panel (Git G4).**  The panel gained a commit area under the two lists: a multi-line message box (first line = subject, with a soft hint when the subject exceeds 72 characters) and a `Commit` button enabled only when something is staged and the message is non-blank. `GitService.commit` runs `git commit -F -` and writes the message to the process's stdin — never an argument or a shell string — with no `--no-verify`, `--amend` or `--all`; real git output is forwarded to the Console. Before the first commit an identity check reads `user.name`/`user.email` and, when either is unset, an inline form explains the values are stored only in this repository and `Save and commit` writes them with repository-local `git config` (a new `setLocalConfig` refuses every other key and every blank value, and never touches `--global`). While committing, the buttons disable, `Cancel` kills the process through the shared cancel token, and a 60 s timeout covers a slow hook. Success clears the box, refreshes the status immediately and prints `Committed <short sha>`; failures map to one line — `Nothing staged to commit.`, `Git identity unknown — set user.name and user.email.`, the exact `index.lock` wording (git never deletes it for you), the timeout notice, `Commit cancelled.`, or the hook's own first output line. `Cmd+Enter` / `Ctrl+Enter` inside the box commits when the button is enabled.
- **A Source Control panel that actually stages changes (Git G3).**  A new "Source Control" tab in the bottom strip lists the repository the status bar has been reporting: `Staged Changes (n)` and `Changes (n)`, each row showing a coloured status letter (staged `A`/`M`/`D`/`R`, worktree `U` for untracked, `M`, `D`, `A`, `R`, and `!` for a conflicted pair) plus a single action button. Stage and Unstage work per row as well as through `Stage All` / `Unstage All`; a conflicted row gets a **disabled** Stage button with a "Resolve conflicts in a terminal" tooltip and is excluded from `Stage All`, and double-clicking a row's path opens the file in an editor — but only when it still exists on disk. `GitService.stage` runs `git add -- <paths>` and `GitService.unstage` picks `git restore --staged --` when the branch has commits or `git rm --cached --` on an unborn branch, where there is no `HEAD` to restore from; both keep the G1 hygiene (argument list, `--` separator so `--amend.txt` stays a path, resolved `PATH`, `GIT_TERMINAL_PROMPT=0`, `GIT_OPTIONAL_LOCKS=0`, timeout, cancellation), treat an empty path list as a no-op success and an unavailable `git` as an install hint rather than an exception. `GitController.stage`/`unstage` refuse to run with no repository and refresh immediately afterwards, so the panel and the status bar never disagree. Operations are single-flight, and a failure prints the real multi-line `git` message to the Console while the panel shows only its first line. The status-bar Git segment is now a button: clicking `⎇ main ● 3` shows the bottom panel on the Source Control tab, through the new public `PanelLayoutState.selectBottomTab`. Four empty states explain why there is nothing to list (`Git is not installed`, `No folder open`, `Not a Git repository`, `No changes`), and the bottom tab strip now scrolls horizontally when it is too narrow for its five buttons.
- **The status bar shows the repository (Git G2).**  A read-only Git segment now sits between the analysis and LSP segments: `⎇ <branch>` (the short SHA on a detached HEAD), `● <n>` when the worktree or index has changes, and `↑<ahead>` / `↓<behind>` against the upstream. Its tooltip carries the repository root, whether HEAD is detached, the upstream and the credential-stripped remote fetch URLs. The new `GitController` reads through `GitService` only and never runs a command until the File Explorer folder (or a file-backed tab) gives it somewhere to look; a burst of triggers (a folder open, a tab switch, a save) collapses into one debounced refresh, a refresh requested during one is not lost but runs once more after, and a directory change discards an in-flight result instead of painting it over the new one. Refreshes are triggered by opening/closing a folder, switching tabs, saving and regaining window focus; the segment is not laid out at all when there is no repository or no `git`.
- **Read-only `GitService` foundation (G1).**  `GitService` now resolves `git` through `ToolPathResolver` (never executing Apple's `/usr/bin/git` stub without Command Line Tools), finds a repository root, reads branch/detached SHA, commit/upstream/ahead-behind state, credential-stripped fetch URLs and `--porcelain=v1 -z` status (renames, untracked, all seven conflict pairs, Persian and spaced names), and runs every command as an argument list with a resolved `PATH`, `GIT_TERMINAL_PROMPT=0`, `GIT_OPTIONAL_LOCKS=0`, `LC_ALL=C`, `-c core.quotepath=false`, a 15 s timeout, cancellation and 5 MB output caps. Status-bar UI arrives in G2 above.

### Tests
- **Pull, fetch and post-pull reload (`git_pull_service_test.dart`, `source_control_panel_pull_test.dart`, `git_controller_test.dart`).**  The pull contract is asserted against a recording fake — exactly `git pull --ff-only`, the 120 s network timeout, cancellation passthrough — and against real temporary repositories. The regression this task exists for lives in one test: after a repository is cloned and the remote takes another commit, `repoInfo` still reports `behind: 0`, `fetch` runs, `behind` becomes `1`, and the worktree file still holds the old content — proving both that the bug was real and that `fetch` is what fixes it. `fetch`'s own contract (single-argument command, 60 s default, cancellation, and the absence of `--prune`, `--tags`, `--all`, `--force`, `--mirror`, `--depth`) plus its failure mapping are covered the same way. Six controller tests prove `fetchNow` fetches once and refreshes, still refreshes after a failure, and starts no process with no repository, no remote or after `dispose`. Sixteen widget tests drive the panel: the `↓3` label and enablement, the disabled states, the dialog's URL / branch line / commit count and a cancel that runs nothing, the diverged banner, fetch-once-per-mount with no refetch on rebuild, no fetch without a remote, the failed-fetch Console line, three tooltip cases, and the post-pull reload where an unmodified tab takes the new content while a tab with unsaved edits keeps it and the Console warns. The reload test describes the disk with an in-memory map, because real file I/O inside `testWidgets` leaves its future pending on the fake clock and hangs the test. 37 new tests; full `flutter test` **669 pass / 8 skipped**.
- **Push service and panel (`git_push_service_test.dart`, `source_control_panel_test.dart`).**  The service contract is asserted against a recording fake: the exact plain and `-u` argument lists, the 120 s network timeout, cancellation passthrough, and a table of inputs (including option-looking remote and branch names) proving none of the six forbidden flags is ever added — a `--force`-shaped remote starts no process at all. The failure mapping covers both ssh and https wordings for the unreachable host, the passphrase / ssh-agent hint, the authentication rejection and the non-fast-forward case. The real flow runs against throwaway temporary repositories with a local bare remote: the first `-u` push sets `origin/main` as the upstream, a second plain push sends new commits, and a divergent second clone makes the push rejected — the Pull hint is shown and the local HEAD is untouched. Nine widget tests drive the panel: the ahead-count label, all four disabled states, the dialog's stripped URL / branch line / commit count (and the exact `-u` line for an upstream-less branch), a dialog cancel running nothing, the rejected push's one-line banner and Cancel killing a held push. 24 new tests; full `flutter test` **632 pass / 8 skipped**.
- **The Source Control panel and real staging (`source_control_panel_test.dart`, `source_control_tab_test.dart`, `git_service_stage_test.dart`).**  Twelve widget tests drive the panel with a canned Git service — all four empty states, the section headings and status letters, per-row Stage/Unstage, `Stage All`/`Unstage All` with the conflicted row excluded, the disabled conflicted button and its tooltip, a failing operation reaching both the Console (full message) and the panel (one line) without wedging its busy state, `unstage` being told the branch is unborn, a double-click opening an existing file, and a very narrow panel that must lay out without overflow. Staging is then repeated against real temporary repositories: stage then unstage with commits, `git rm --cached` on an unborn branch, a Persian file name surviving both directions, a path that looks like an option (`--amend.txt`) staged after the `--` separator, and the controller refreshing itself after both calls. Three more widget tests drive the real `PanelLayout` to prove the tab exists, that tapping it shows the panel and that `selectBottomTab(4)` — what the segment tap does — selects it, and the status-bar test now also proves the segment fires its tap callback. 21 new tests; full `flutter test` **587 pass / 8 skipped**.
- **`git_controller_test.dart`, `git_controller_real_repo_test.dart` and `git_status_segment_test.dart`.**  The controller is covered with a canned Git service: no command at all when neither a folder nor a file is known, the debounce (nothing before 400 ms, one refresh for a burst), the single-flight collapse (a refresh requested mid-refresh runs exactly once more), the folder-over-file directory order and the fallback to the active file's directory, an unavailable `git` stopping before the root lookup, and the label/tooltip shapes (branch + count + arrows, detached SHA, clean tree). A second file repeats the path against real temporary repositories — branch and `● 2`, an `↑2` against a local bare remote, sub-folder root discovery, a plain folder hiding the segment without writing anything, and a detached short SHA — so the fields the controller reads are proven to be the ones `GitService` fills in. The widget side drives the real `RetroStatusBar` and checks the segment text, that the segment is not laid out with no repository, and that it renders without overflow in all four themes.
- **`lldb_command_queue_test.dart` no longer races its own clock.**  The
  "a command is held while the stop output is still arriving" case slept a fixed 30 ms and then read
  `written.single`; the queue writes on its own timer, so on a busy CI runner that tick could land after
  the test's sleep and the test failed with `Bad state: No element` (519 passed / 1 failed on GitHub
  Actions while passing locally). It now polls the expectation with a 2 s deadline, which keeps the
  "nothing written during the stop report" assertion but removes the wall-clock dependency.

## [1.5.0] - 2026-10-28

### Fixed
- **The editor got the keyboard on launch, and language servers were found in a Finder-launched `.app`.**  
  A release build started with an empty Untitled tab left the text field unfocused, so the custom caret never painted and typing went nowhere until a click; the editor now takes focus after the first frame and after every tab change. Separately, a `.app` opened from Finder inherits only launchd's `PATH` (`/usr/bin:/bin`), so `dart` (kept in the Flutter SDK) was never found and the Dart server — and with it completion for an unsaved buffer — silently fell back to a keyword-only offline list. `ToolPathResolver` now looks in the caller's absolute candidates, the user's login shell (`zsh -lic`, then `-lc`, cached, 2 s timeout), and the common install locations (Homebrew, `/usr/local/bin`, `/usr/bin`, `~/.pub-cache/bin`, `~/flutter/bin/cache/dart-sdk/bin`, the login `PATH`), preferring the Dart next to the user's `flutter`. The resolved `PATH` is also handed to the language-server, Run and Debugger child processes, and the tooltip/Console hint list every location that was tried.

### Added
- **README media: an inline-completion walkthrough and two screenshots.**  
  `docs/media/autocomplete.gif` (12 s, 760 px, under 0.5 MB) shows `print(` completed with its documentation panel and then `Timer` arriving from `import 'dart:async';`; `docs/media/explorer-tabs.png` and `docs/media/explorer-tabbar.png` show the Explorer tree and the tab bar with the new-tab `+`; `docs/media/colorful-dart.png` and `docs/media/console-output.png` show a Dart buffer and its Console output. The GIF is trimmed from a 45 s screen recording (dead air, the language dropdown and the repeated run output are cut) and kept well under GitHub's 10 MB limit by scaling to 760 px at 10 fps with a 128-colour palette.
- **The editor's right-click menu is a compact retro popup at the pointer.**  
  It used to fill the window with the items in the top-left corner, because the toolbar slot Flutter provides for `contextMenuBuilder` comes with window-sized tight constraints. The menu is now a content-sized panel (`IntrinsicWidth`, 180–280 px wide, four 26 px rows with one neutral hairline above Select All) anchored at the secondary click and shifted to stay inside the window with a 4 px margin; the full-screen part is only an invisible barrier that closes it (as does `Esc`). Row text sets `TextDecoration.none` explicitly, because otherwise it inherited the toolbar's ambient style and every label and shortcut carried a yellow underline. Items, enabled rules and clipboard handling are unchanged.
- **Right-click menu in the editor: Cut / Copy / Paste / Select All.**  
  The code area now has its own retro menu (`EditorContextMenu`, via the field's `contextMenuBuilder`), so a secondary click — right click or Control+click — always opens it at the pointer, including on an empty buffer that was never focused. Cut/Copy need a selection, Paste follows the clipboard and Select All needs text; every action runs through the field's own `EditableTextState`. The menu uses the menu bar's `RetroMenuMetrics`/hover styling in all four themes, closes the completion popup first and leaves an existing selection where it was.
- **The language server follows the tab's effective language.**  
  A saved `Untitled 23.c` holding Dart with the dropdown on Dart used to keep clangd's errors and warnings. `TabLanguageServerSync` now takes `LanguageConfig.resolveTab()` — the same resolver Run, colours and the logo use — and keeps the real path only when the extension already means that language; otherwise the buffer is documented as `<basename>.<effective ext>` in the temp workspace (with clangd's `compile_flags.txt`), so the right server is chosen and the right language id is sent with `didOpen`. Switching closes the old document on the old server (sending `didClose` and dropping its diagnostics, so no stale Errors/Warnings count remains) and opens the new one; Auto restores extension-based behaviour, and saving still writes the real file.
- **Completion rows show a kind badge and the item's detail.**  
  Every suggestion starts with a 16 px retro square holding one letter for its LSP kind — **M** method/function/constructor, **F** field/property, **V** variable, **C** class/interface/struct, **E** enum, **K** keyword, **S** snippet, **#** constant, **P** module, **·** anything else — painted with the active `View > Syntax Colors` palette (function, number, type, keyword colours) so it follows Standard/Colorful live. The server's `detail` (e.g. the signature) now sits on the same line, right-aligned, dimmed and ellipsized, so rows keep their height and the popup keeps its width.
- **Every launch starts on one empty Untitled editor.**  
  Tabs are no longer replayed from `session.json` (an older file that still contains `openPaths` loads without error and has no effect), so a re-install can never reopen a stale sample or another build's last file. The recent-files list (`File > Open Recent`) and the File Explorer's remembered folder are untouched.
- **The File Explorer is a real, lazy folder tree.**  
  *File > Open Folder...* (`Cmd+Shift+O`) and an empty-state button pick a folder with `file_picker`; *File > Close Folder* forgets it. `FileExplorerService` reads one directory at a time (folders first, case-insensitive, dot files and `build` / `.dart_tool` / `node_modules` / `__pycache__` / `.DS_Store` hidden, 2000 entries then a "… N more not shown" row, unreadable folders empty). The new `FileExplorerPanel` draws a sunken retro tree with disclosure triangles, language logos, click-to-expand and double-click-to-open through the existing open path, highlights the active tab and expands its parents, refreshes on demand and after a save, and refuses files over 2 MB or with a NUL byte in the first 4 KB (one Console line). The folder path is stored in `SessionService` and reopened only if it still exists.
- **Gutter upgrade: sunken separator, current-line emphasis and error/warning markers.**  
  A 1 px retro edge (`borderDark` + `borderLight`) now separates the gutter from the code in every theme. The caret's line number is bold in the theme text colour with the same `selection @ 0.14` tint as the current-line band, and other numbers are dimmed to 70 % (full strength on marked or paused lines). Diagnostics of the active document paint an 8x8 square at the gutter's inner edge — red `#D32F2F` for errors, amber `#F9A825` for warnings, error first when a line has both — on the first row of each logical line only. Hovering a marker shows a retro tooltip with up to three messages; it never steals focus, and tapping the marker still toggles the breakpoint. Nothing added to the gutter's width or row model.
- **Thicker caret (5 px).**  
  The editor uses Flutter's built-in caret with `cursorWidth` 5.0 (`kEditorCaretWidth`) instead of the default 2.0. Blink speed is not configurable in Flutter; the custom overlay that replaced the built-in caret to get a 300 ms blink was removed because it did not paint in the release build.
- **The editor and the console share one near-white surface, and Colorful comments are grey `#666666` (italic).**  
  The code background lives in one constant, `kEditorBackgroundColor` (`#fbfbf9`), used by all four themes and both syntax schemes **and** by the console's output area, so the two panes are exactly the same surface. In the Colorful scheme only, comments are neutral grey `#666666` (was olive `#596E48`) and strings are `#409175` (was `#007A1F`); Standard stays byte-for-byte identical. Band, selection, hover, gutter and popup colors are unchanged.
- **Autocomplete opens immediately on trigger characters (`.`) for LSP-backed files.**  
  The client now reads `capabilities.completionProvider.triggerCharacters` from the server's `initialize` response and fires completion on any trigger character with `triggerKind = 2`. Minimum 1-character prefix (vs 3 offline) for LSP-connected files.
- **Manual "Trigger Completion" command (`Ctrl+Space` / `Cmd+Space`).**  
  Edit > Trigger Completion menu item, keyboard shortcut, and About > Shortcuts entry. Calls the same completion code path with `triggerKind = 1` (Invoked), ignores the minimum-prefix rule and debounce, works on empty prefix. Refreshes popup if already open.
- **Tab accepts selected autocomplete item** — same code path as `Enter` when popup is visible; hidden-popup behavior (indentation) unchanged.
- **Correct caret placement after accepting a completion.**  
  `snippet_expander.dart` handles LSP snippet syntax (`$0`, `$1`, `${n:...}`); callable items (`method`/`function`/`constructor`) get `()` with caret between; snippet format uses first tab stop (`$1`) then final (`$0`).
- **Improved completion ranking** — match tiers (exact prefix → case-insensitive → word-start/camelCase → subsequence), in-memory MRU (200-entry cap), server `sortText` fallback, label alphabetical. No UI changes; pure `lib/utils/completion_filter.dart`.
- **Built-in Dart/Flutter snippets in the completion list.**  
  Eight snippets (`stless`, `stful`, `main`, `fori`, `forin`, `try`, `init`, `dispose`) are offered by both the LSP and offline completion paths in Dart files only, and never after `.`. Accepting one expands its LSP-syntax body through `snippet_expander.dart` with the current line's indentation, caret on the first tab stop.
- **Completion documentation panel.**  
  The item under the selection is resolved (`completionItem/resolve`) after a 150 ms pause; its dartdoc is shown in a retro sunken panel beside the list (below it when there is no horizontal room) as plain text. Stale answers are dropped, results are cached per popup, and an item's own `documentation` is shown when resolve is unsupported. No focus or keyboard changes. (The panel's *display* later became a 2 s idle delay — see below.)
- **Dart completions from unimported libraries, verified against the installed SDK.**  
  The Dart spec asks for `suggestFromUnimportedLibraries` and the client advertises `workspace.applyEdit` (required before the server includes those items) plus `workspace.configuration` for `enableSnippets`. Accepting such an item now applies the server's `additionalTextEdits`, so `Timer` without an import inserts `import 'dart:async';` and keeps the caret on the symbol. `completeFunctionCalls` is left at the server default; LSP kind 15 now maps to `snippet` so server snippets use the snippet expander.
- **`workspace/applyEdit` requests are now answered properly.**  
  The client keeps advertising `workspace.applyEdit` (the Dart server requires it for completions from unimported libraries) and replies with a spec-shaped `ApplyWorkspaceEditResult` — `{"applied": false, "failureReason": "not supported by this client"}` — instead of `null`. The edit is not applied, because accepting a completion already applies the item's own `additionalTextEdits` in the editor.
- **Document sync before position-based requests (`-32004`, auto-import in Untitled buffers).**  
  The `didChange` debounce now lives in `LspService`; a single `_ensureSynced` helper flushes the pending change before every completion, `completionItem/resolve` and hover request, so the server can no longer answer for older text. A `-32004` failure is logged once with its method, position and document version, and the auto-import is applied only while the document is still at the version that was resolved. `Timer` in an Untitled Dart buffer now offers `Timer` and inserts `import 'dart:async';` (probe: the temp workspace needs no `pubspec.yaml`, only the workspace-folder registration it already gets).
- **Tab and Shift+Tab stay in the editor.**  
  Tab accepts the highlighted completion, otherwise inserts two spaces (indenting every line of a selection); Shift+Tab outdents by up to two spaces. The caret can no longer be moved out of the editor by focus traversal.
- **Function and method completions insert `()` with the caret inside.**  
  Raw `CompletionItemKind` is kept on the model, so `print` (kind 3, no parentheses) becomes `print(|)` while `setState` (a snippet that already carries its own `() {}`) is expanded unchanged.
- **Autocomplete popup and documentation panel are anchored to the caret inside the editor.**  
  Placement uses the editor Stack's own bounds instead of the window size: below the caret, flipped above when there is no room, clamped horizontally, list scrolls when neither side fits; the doc panel goes right, left, or below/above and never paints outside the editor (previously it could sit behind the Console panel).
- **"Trigger Completion" works, with a shortcut macOS does not intercept.**  
  New `Ctrl+Shift+Space` (Ctrl+Space still bound, `Cmd+Space` removed from the docs and About); the Edit menu command restores editor focus and opens the popup at the caret, and an empty server answer now shows nothing instead of an offline keyword list.
- **Completion documentation appears after 2 s idle — and now works in Untitled buffers.**  
  The panel waits for `kCompletionDocPanelDelay` (2 s) with the selection unchanged and no key presses (any selection change, key press or popup close hides it at once), while the item is still resolved after 150 ms so docs and auto-imports are cached before accept. An Untitled buffer now asks the server about its virtual `untitled.dart` path instead of the tab name `Untitled`, which returned no completion items at all — the real reason the panel never showed for `print`, `List` or `DateTime`; `detail` is used as a documentation fallback.
- **Colorful syntax colors now have distinct categories for operators, curly braces and square brackets.**  
  The operators (`= + - * / % | & ^ ~ ! ? < > , . ; :` and combined forms) are now `#687d01` bold; curly braces `{` `}` are `#1e64d8` bold; square brackets `[` `]` are `#00796f` bold. This split is consistent for Dart, C, C++, Python and the ARM64 grammar, and survives inside Python/C f-string or interpolation substitutions. The Standard scheme stays identical to before.

### Added
- **The language dropdown now belongs to each tab.**  
  `TabFile.languageOverride` (default **Auto**, in memory only) stores the choice per tab, so switching tabs shows that tab's value and closing it drops it. `LanguageConfig.resolveTab()` is the one function behind Run (F5 and the toolbar), Debug, `MultiLanguageHighlighter.createController` and the language logo: an explicit selection wins, otherwise the existing extension/content resolver answers. Selecting a language re-highlights the open buffer immediately — text, caret and scroll position stay untouched — and the logo follows in the same frame. The selector itself is now a compact retro field (28 px instead of Material's 48 px minimum, retro popup border, 30 px rows, current value in bold) so it fits the 44 px panel header. *Known limitation:* the language server for a tab still comes from its extension/content, not the per-tab selection.
- **A "+" button beside the editor tabs.**  
  A raised retro `+` — bold, 18 px, tooltip **New File** — sits outside the scrolling tab strip and stays pinned at the right edge when the tabs overflow. It calls the same `FileService.createNewFile()` path as *File > New*, producing `Untitled`, `Untitled 2`, … (first free name), and each untitled tab now gets its own virtual language-server document (`untitled.dart`, `untitled-2.dart`, …) instead of overwriting another buffer's diagnostics.

### Fixed
- **Run/Debug no longer compile a buffer whose content clearly belongs to another language.**  
  A Dart program saved as `main.s` used to be handed to `clang` as assembly. One resolver (`LanguageConfig.resolve`) now returns both the language and a `mismatch` reason for the runner, the highlighter and the language logo; the extension stays authoritative and an explicit dropdown choice still wins. On a mismatch nothing is spawned: the Console is cleared and shows one line (`main.s looks like Dart, not ARM64 Assembly. Use Save As with a .dart extension, or choose Dart in the language dropdown.`), and Run/Debug return to idle. Untitled buffers and unknown extensions behave exactly as before.
- **A `.s` file holding a C/C++ program is reported as such instead of compiled as assembly.**  
  TASK-054's blanket "`#include` in assembly is never a mismatch" rule also swallowed real C/C++ code, so `#include <iostream>` + `std::` went to `clang -arch arm64` and failed with `'iostream' file not found`. A bare `#include` (quoted or angle-bracket alone) is still preprocessed assembly and reports nothing; `#include <` **together with** `int main(` / `void main(`, `std::`, `using namespace`, `<iostream>`, `<vector>` or `<string>` now reports **C++** when a C++ marker is present, otherwise **C**. Dart/Python signals and all other extensions are unchanged, and the Console still shows the single mismatch line naming the detected language.

### Changed
- **The explorer's "Open Folder..." button is the panel's clear main action.**  
  It keeps the Console header buttons' `RetroButton` style and text, but fills the panel width and is a little taller (`kOpenFolderButtonHeight`, 28 px), with its label centered horizontally and vertically. Verified in all four themes.

## [1.4.3] — 2026-10-25

### Added
- **Unsaved buffers are analyzed by a real language server.** An `Untitled` tab is now exposed to the server as
  `untitled.<ext>` (the extension its content resolved to) inside a per-session temp workspace that also carries
  `compile_flags.txt`, so `clangd`, `pyright` and the Dart server analyze it exactly like a saved file — real
  diagnostics, hover and completion before you ever press Save. Nothing is written for the buffer itself
  (`didOpen` carries the text) and nothing outside that temp directory is touched. New:
  `UnsavedBufferWorkspace`.

### Fixed
- **C and C++ showed dozens of errors for code that compiles and runs.** The generated `compile_flags.txt` was
  written in a format clangd does not accept: the file has **no comment syntax**, so the `# …` header lines were
  passed to the compiler as arguments, the command became invalid and clangd lost the macOS SDK headers
  (`'iostream' / 'stdio.h' file not found`) and then reported every `std::` use as an error — 21 errors on a
  correct C++ file, 3 on a correct C file. The file now contains one argument per line (`-isysroot` and its path
  on separate lines) and nothing else, is not written at all when the SDK path is unknown, and a file this app
  generated in the old broken format is repaired automatically. Verified against the real clangd: 21 → 0
  diagnostics for the C++ sample, 3 → 0 for the C sample.
- **Invented diagnostics for unsaved buffers.** Because a server derives grammar, package context and build
  flags from the document path, an `Untitled` tab used to be analyzed as a fake file in the app's working
  directory: clangd reported missing SDK headers and the Dart server flagged `Untitled.dart` as "isn't a
  lower_case_with_underscores identifier". The virtual workspace above removes both; if no writable temp
  directory exists the editor reports **LSP: Off** with a tooltip instead of guessing.

### Changed
- **The blue Console guide lines are lighter again.** w600 was too heavy; `[Running Python 3...]` and
  `[Compiling C++ code with clang++...]` now sit at w500 — legible, still lighter than the w600 program output.

## [1.4.2] — 2026-10-25

### Changed
- **The blue Console guide lines are easier to read.** `[Running Python 3...]`,
  `[Compiling C++ code with clang++...]` and the other bracketed status lines were the only text rendered at
  normal weight next to w600 program output, so they looked washed out; they now use the same weight as the
  output they introduce.

### Fixed
- **The Console carried the previous run's output over to the next one.** Running C++ and then a Python buffer
  left the old blue `[Compiling C++ code with clang++ ...]` banner (and the old program's output) above the new
  program's output. `LanguageRunnerService.clearConsole()` now fires a dedicated clear event that
  `ConsolePanel` obeys, and every run — and every debug session — calls it before it prints anything, so each
  run starts on an empty Console whatever the previous language was.
- **An unsaved C++ (or Python) tab reported "Dart language server: connected".** The language server was chosen
  from the file path alone, and an untitled buffer has none, so it kept the Dart server while the editor colored
  the same buffer as C++ and Run compiled it with `clang++`. Server selection and the `languageId` sent in
  `textDocument/didOpen` now use the same resolver as coloring (`LanguageConfig.fromPathOrContent`), so an
  untitled buffer is analyzed by the server for the language it actually contains, and an extensionless buffer
  is opened with the resolved extension (`Untitled` → `Untitled.cpp`) because clangd picks the grammar from the
  file name. Verified against the real clangd: it publishes diagnostics for such an in-memory document.

## [1.4.1] — 2026-10-25

### Added
- **Language servers for C/C++ and Python.** The LSP layer no longer hard-codes `dart language-server`.
  `LspServerSpec` declares each server (binary candidates, arguments, language ids, install hint) and
  `LspServerManager` keeps **one warm instance per language**, swapping with the active tab instead of
  restarting a process on every switch: `clangd` for `.c`/`.cpp`, `pyright` then `pylsp` for `.py`, the Dart
  server for `.dart`. Nothing is installed automatically — a missing server prints its install hint to the
  Console **once** (`xcode-select --install`, `npm install -g pyright`, `python3 -m pip install
  python-lsp-server`) and the editor falls back to offline completion; ARM64 Assembly gets no server at all
  (`Off`). Apple's clangd is launched without `--stdio` (it rejects the flag), pyright with it.
  Tests: `lsp_server_spec_test`, `lsp_server_manager_test` (reuse, fallback order, one-time hint),
  opt-in `clangd_presence_test` (real `initialize` handshake, 8 ms on this Mac).
- **`compile_flags.txt` is generated for clangd** on the first C/C++ file, with a comment header and
  `-isysroot $(xcrun --show-sdk-path)`, so clangd sees the macOS SDK headers instead of reporting
  `'stdio.h' file not found`. An existing file is never overwritten. Tests: `compile_flags_test`.
- **Completion warm-up retry.** An empty completion is retried once after 200 ms, because the first request
  after `initialized` lands while clangd/pyright are still indexing. Tests: `lsp_service_test`.
- The status bar's LSP segment now has a tooltip naming the active server and the reason it is not running.
- **`View > Syntax Colors` with two palettes: Standard (the classic colors, default) and Colorful (11
  high-contrast colors). The choice applies live in all four themes for every language and is remembered in
  `editor_settings.json` (`syntaxScheme: "standard" | "colorful"`, unknown values fall back to Standard).

### Fixed
- **Python syntax highlighting was black in the editor.** Three separate gaps: the shell hands the panel a
  bare `CodeController()` (no language), and `CodeEditorPanel.initState` never applied one — so a file open
  when the panel mounted rendered every token in the default text color; unsaved tabs called `Untitled` had no
  extension, so `LanguageConfig` fell back to the Dart grammar; and the Python grammar's own gaps left
  `print`/`exec` (a bare rule without `className`) and f-string `{...}` interpolations (`subst` class, absent
  from the style map) black. The editor now applies the grammar on mount, resolves the language with shared
  extension→content sniffing (`LanguageConfig.fromPathOrContent`, also used by Run/Debug), styles `subst` from
  the existing string color and colors Python builtins through a rule added before the bare one. Tests:
  `python_syntax_colors_test` (real `SpanBuilder` path, one case per theme).
- **Parentheses in C++ and Python signatures were not the bracket color.** The bundled grammars give a
  parameter list its own `params` mode that owns its `(` and `)`, so those two characters were painted in the
  params color while every other bracket was blue; patching such a mode with a bracket rule made it worse,
  because a `contains` rule wins over the mode's `end` and the mode then never closed (in C++ that swallowed
  the rest of the file and made call parentheses switch colors mid-line). The paren-owning modes are removed
  and their inner rules kept, so the shared bracket rule colors every parenthesis; the rules added to a mode
  now never contain its own end character.
- **ARM64 Assembly labels and separators were mis-colored.** Labels (`msg:`, `_main:`) were tagged `symbol`, which the
  palette resolves to the operator green — they read like operators — and while `,` / `[` / `]` / `!` stayed in the
  default text color. Labels now use the shared label/function color (`title`), and commas, writebacks and brackets
  pick up the operator / bracket colors already used by the other languages.
- **The first file opened during server startup could never reach the language server.** `startServer` is now
  a shared future, so `openFile` waits for the handshake instead of returning while the status was still
  `starting` (the document was silently dropped until the next keystroke).
- **The static-analysis fallback ran `dart analyze` on C and Python files.** It is now limited to Dart; other
  languages rely on offline completion and the Console hint instead.

## [1.4.0] — 2026-10-21

### Fixed
- **A gutter breakpoint in C/C++/assembly could be silently lost, and stopping a session could leave the program
  running.** lldb's stdin is a pipe, so a command written while lldb was still printing a stop report arrived
  split (`breakpoint set -a 0x…` reached lldb as `b` + `reakpoint set -a 0x…`), the breakpoint was never
  installed and the program ran to completion; separately, SIGKILLing lldb alone left `borland_*_exec` alive.
  All stdin now goes through one queue (`LldbCommandQueue`): one command in flight, gated on a 40 ms quiet
  window, verified with a `script print("@@ACK n")` sentinel, and retried once - idempotently, because a
  resync deletes the ids it owns first - when the ack is lost. Continue/Step jump the queue. Stop closes the
  queue, then sends `process kill` + `quit`, waits 2 s, SIGKILLs lldb and finally the inferior pid.
  Tests: `lldb_command_queue_test` (fake-lldb transcripts) and the opt-in
  `lldb_session_lifecycle_test` (C, C++ and stop-while-paused; asserts `pgrep` is empty afterwards).
- **The opt-in ARM64 entry-stop test could never pass.** Its gate (`BORLAND_REAL_ASM_TEST=1`) was not enough:
  every debugger short-circuits under `FLUTTER_TEST`, so `startDebugging` returned with `state == running`
  after one banner line and lldb was never started. It now sets `DebuggerEnvironment.allowRealProcesses`
  (restored in `tearDown`), polls for the pause instead of asserting immediately, and asserts the pausing
  line, `mainAddress`, `x0..x28`/`fp`/`lr`/`sp`/`pc`/`cpsr` and a `pc=0x` Console line.

### Changed
- **Monaco removed — `View > Font` now offers two faces: Menlo (default) and Recursive Mono Casual.**
  Monaco ships no real bold or italic (macOS synthesizes both), and its metrics made the row height follow
  the fallback font of a Persian glyph. `EditorFontFamily` lost the `monaco` value, the menu lost its row,
  and a settings file that still says `"fontFamily": "monaco"` resolves to `menlo` through `fromId`'s
  fallback - nobody is left without a font. All font tests, the probe and the docs were narrowed to two
  families; `editor_font_settings_test` gained the migration case.

### Added
- **Editor font choice (`View > Font`)** — **Menlo** (default, pixel-identical to before) or
  **Recursive Mono Casual**, with a check mark on the active one. The choice is persisted next to `fontSize`
  in `editor_settings.json` as a stable id (`menlo` | `recursive`); an unknown or corrupt value
  falls back to Menlo, and older files without the key keep working. It applies to the code **and** the
  gutter line numbers, while the rest of the UI stays on Arial: the glyph advance and the wrapped-row
  measurement are now keyed by **both** size and family, so switching fonts cannot leave the gutter
  carrying a stale cache (the TASK-019 drift). Ligatures are disabled for both.
- **Recursive Mono Casual is bundled** (`assets/fonts/`, four static faces + `OFL.txt`, ~1.5 MB) and
  declared in `pubspec.yaml` under the alias `RecursiveMonoCasual`, so the lookup never depends on a font
  installed on the host. New `THIRD_PARTY_NOTICES.md`; README gained a *Fonts and licensing* section.
- New tests: `editor_font_settings_test.dart`, `editor_font_metrics_test.dart`, `editor_font_gutter_test.dart`
  (both families × sizes 8/13/32, arrow marker, cache invalidation), `view_menu_font_test.dart`, and
  `editor_font_measure_test.dart`, which measures the **real** glyph advance and line height per family and
  documents the strut finding below.
- **ARM64 Assembly source-line debugging** — clicking the gutter of a hand-written `.s` file now sets a
  breakpoint that stops on exactly that line, anywhere in the file, including code assembled *before*
  `_main`. `Arm64AsmParser` maps every instruction to a 4-byte offset **relative to the entry symbol**
  (negative before it, because Apple's toolchain ships no DWARF line table for `.s`), and `AsmDebugger`
  installs the breakpoints with `breakpoint set -a <main + offset>` once the entry stop reveals the load
  address. The `▶` marker, the register file (`x0`..`x28`, `fp`, `lr`, `sp`, `pc`, `cpsr`) and one
  `pc=0x… <instruction>` Console line now appear at every stop, and Step Into/Step Over move both the
  arrow and the registers by one instruction.
- `samples/array_sum_arm64.s` — a helper function assembled before `_main`, `.data`/`__cstring` sections and
  a real `bl _printf`, used as the fixture for the mapping tests and for the opt-in lldb test.
- New tests: `arm64_asm_map_test.dart`, `asm_debugger_transcript_test.dart` (replayed real lldb transcript)
  and `test/integration/arm64_asm_breakpoint_test.dart` (opt-in, real `clang`+`lldb`).
- Turbo Pascal + ARM64 Assembly screenshots (`assets/screenshots/tp-editor|tp-debugger|tp-terminal.png`)
  in the README gallery, and refreshed architecture diagrams (SVG sources + PNG exports).

### Fixed
- **First open with a big pasted, wrapping document numbered the rows wrong until a resize.** The exact row
  model is measured from the renderer in a post-frame pass, and that pass used to **give up silently** when
  the editable was not measurable yet (absent, or still `debugNeedsLayout`) - which is exactly the first frame
  after the app opens with a large paste. The *predicted* rows then stayed in place, and only a resize threw
  them away and re-measured. The pass now retries (bounded, requesting a frame) until the renderer is
  measurable, and rejects a measurement that reports fewer rows than the document has logical lines (a line
  can never occupy less than one row) - the signature of a layout that still belongs to the previous text.
  Regression test: `editor_wrapped_gutter_test.dart` "a big paste at first open still numbers every row
  correctly".
- **A continuation row in the gutter created a breakpoint on line 0.** A wrapped line's second and later
  rows have no line number (`0`), but the gutter row was still tappable and called `setBreakpoint(path, 0)` —
  an entry every debugger rejects, and one that painted a bullet on a row that has no number. Continuation
  rows are now inert, and `_toggleBreakpoint` ignores non-positive lines. Regression test:
  `editor_wrapped_gutter_test.dart` (tap the continuation row → no breakpoint; tap the numbered row →
  breakpoint on that line).
- **The hover tooltip/autocomplete anchor was clobbered on mouse move.** `MouseRegion.onHover` overwrote
  `_cursorScreenOffset` with `event.position + 24px` before the (debounced) hover request ran, so a hover that
  found nothing left the popup anchored 24px below the pointer. The anchor now comes only from the caret.
- **A wrapped line was highlighted on its first row only.** The current-line band was a fixed `lineHeight`
  tall, so the second and third segments of a wrapped logical line stayed unhighlighted - unlike every
  desktop editor, where the whole line is marked. The band now spans every visual row of the caret's logical
  line (its height is `(caret(after the newline) - caret(line start)) / lineHeight` rows), and stays one row
  for a normal line. Locked by `editor_wrapped_gutter_test.dart` (wrapped line → two rows tall and starting on
  the gutter's number row; normal line → one row) and asserted per-click in `editor_click_line_test`.
- **The current-line band sat 1px above the line numbers.** The band was positioned at the caret rect's
  `top`; Flutter inflates that rect ~1px above its line box, so the highlight always started a pixel higher
  than the number of the same row (measured in the running app: `numberRow - caretRow = +1` for Menlo and
  Recursive at 8/13/32). The band now takes only the *row* from the renderer and draws at `row * lineHeight`,
  the same grid the gutter uses. Verified in the app with `tool/probe_baseline.dart`
  (`bandVsNumber = 0.0` for every font × size) and locked by `editor_click_line_test` (band top must equal the
  number row within 0.01px).
- **Wrapped rows broke the gutter.** Narrowing the editor made the numbers drift and the wrapped (second)
  row of a long line look unselectable. The gutter *predicted* how many rows a line occupies: a monospace
  character-count gate, then a `TextPainter` laid out at an assumed width. A prediction cannot be right - a
  Persian string is set in the fallback font, where a glyph is wider than the measured advance, and the
  painter's width is not the `TextField`'s width - so a line counted as one row rendered as two and every
  number below it sat a row too high. The rows now come from the **renderer**: the row count is the caret
  travel from the first to the last offset divided by `lineHeight`, and each logical line is placed at the row
  its caret actually occupies. The `TextPainter` path survives only as a one-frame stopgap while the first
  layout is still pending. Regression test: `editor_wrapped_gutter_test.dart` (both fonts, 520px and 400px
  editors that provably wrap: numbers on their own row, blank continuation rows, clicking a wrapped row
  selects its line).
- **Gutter numbers sat a pixel or two above the code** (worst with Recursive Mono Casual). The digits were
  laid out with the code's strut but with *their own* font size (11px), so their baseline depended on the
  `height`/leading that the editor theme leaks into the gutter: the theme's `TextHeightBehavior` distributed
  the leading evenly, which lifted the digit above the code's baseline, and the offset grew with the font
  size. The number now sets `height: lineHeight / lineNumberFontSize` and an explicit **proportional**
  `TextHeightBehavior`, so its baseline is `ascentRatio * lineHeight` - the same value the code's forced strut
  uses. Note for future readers: `RenderEditable.computeDistanceToActualBaseline` reports ~1px **less** than
  where a forced strut actually paints, which is how this stayed green in `gutter_alignment_test` while being
  visible on screen; that test now derives the reference from the strut geometry instead.
- **The current-line band could sit a few rows off the caret, and the status bar never showed the caret.**
  The band was positioned from `_caretLine` + the gutter's wrap-aware row cache, and that value was
  measured during `build` - before the field's own "scroll caret into view" (and, after an edit, before the
  new layout existed). The result was the reported "I click line 400, line 396 gets selected": the band (and
  the bold gutter number) were drawn a row per discrepancy above the caret while the numbers still looked
  aligned. The band is now positioned from **the renderer's caret rect** (`getLocalRectForCaret`), measured
  again in a post-frame pass so it uses the frame's final layout. The status bar's `Ln/Col` was never wired
  either - `RetroStatusBar.positionText` kept its `'Ln 1, Col 1'` default - so the editor now reports the
  caret through `CodeEditorPanel.onCaretChanged` and the shell passes `Ln n, Col m` to the status bar.
  Regression tests: `editor_click_line_test.dart` (click → selection, reported position, band top and gutter
  number must agree, in wrapped documents with Persian text; plus `goToLine` and an edit above the caret).
- **Monaco drifted away from the gutter in the real app — fixed by forcing the strut for every family.**
  The earlier Monaco "fix" (letting `height` alone set the row) was wrong: **without** `forceStrutHeight`
  the row is set by the font of whichever glyph is on the line, so a line containing Persian text fell back
  to another face and grew — Monaco's rows became 13/20/49px at sizes 8/13/32 instead of 12/19/47. Measured
  in the running macOS app on a 1000-line document: the caret of line 400 sat **399px** (8/13) and **799px**
  (32) below where the gutter had reserved space, i.e. ~4–8 rows of drift by line 400, plus wrong
  click-to-line hits and a current-line band in the wrong place. Every family now forces the strut at the
  plain `lineHeight / fontSize` factor, and the probe reports `d=0.0` for ASCII, Persian and mixed text at
  8/13/32 over 1000 lines. Menlo is untouched (same style, same factor, pixel-identical); Monaco was later
  removed entirely (see Changed).
  Note for future readers: `TextPainter.height` floors the strut halves, so a painter can report a forced
  row 1–3px short while the editor's `RenderEditable` rounds `fontSize × height` and renders it exactly.
  Calibrating the factor for that painter number is what made the editor render 20px rows at size 13.
- **`View > Font` kept its check mark on the previous font.** The rows were built in the menu bar's
  `build()` and captured by `itemBuilder`, and the bar listens only to `SessionService`, so choosing a font
  changed the editor but nothing rebuilt the bar: the next popup still showed the old row. The rows are now
  built **when the popup opens**, which fixes the theme rows on the same path. Regression test:
  `test/ui/shell/font_menu_live_check_test.dart` (choose → reopen → read the check, with no rebuild).
- **Verification tooling:** `tool/probe_font_drift.dart`
  (`flutter run -d macos -t tool/probe_font_drift.dart`) measures a real `TextField` in the running app for
  every family × size × text kind over 1000 lines and prints `OK`/`DRIFT` per case — the instrument that
  found both bugs, since `flutter_tester` has no CoreText and no system fonts.
- **ARM64 Assembly: the Variables panel and the `▶` marker came back empty.** The lldb stdout stream was
  wired to `CDebugger`'s private line handler, so `AsmDebugger`'s override never saw the `@@BORLAND_SNAP`
  payload and the C-shaped snapshot parser silently dropped it (no `file`, no `line`). The stream now goes
  through the virtual `handleStdoutLine`, and the loader's `_dyld_start` stop is ignored so the arrow never
  flashes onto line 1 before `main`.
- **ARM64 Assembly: breakpoints landed past the end of `main`.** Offsets were counted from the top of the
  file instead of from `_main`, and they were applied with `-R` (address slide), which also rejects a
  negative slide — `-n main -R -20` resolved to the unrelated address `0x2000004bc`. Offsets are now
  entry-relative and applied as absolute addresses with `-a`.
- **ARM64 Assembly: duplicate and pending breakpoints.** The second `breakpoint set --name _main` is gone
  (lldb knows the symbol as `main`), and a breakpoint plan is deduped by address before it is issued.
- **ARM64 Assembly: `error: No breakpoints exist to be deleted.` on every restart.** The ids of the
  previous lldb session survived teardown, so the next session tried to delete them. They are cleared when
  a session ends and when a new one starts, and only ids this session created are ever deleted.
- **ARM64 Assembly: the Console said `[C debugging stopped]`.** `CDebugger` now exposes an overridable
  `debuggerLabel`, so the engine announces itself as `ARM64 Assembly`.
- **ARM64 Assembly: `.section __TEXT,__cstring,…` was parsed as code** because its *segment* name contains
  `__TEXT`; the second comma-separated token now decides, so string literals no longer shift every offset.
- Gutter breakpoints added or removed during a session were not re-synced for the Assembly engine: the
  `setBreakpoint`/`removeBreakpoint` overrides called the private resync instead of the virtual one.
- Saving a **Dart** file spawned a second copy of the IDE instead of the formatter: `_formatCode`
  started `Platform.resolvedExecutable` (the app binary inside a packaged `.app`), which opened an
  empty black "Classic Code Editor" window and left the file unformatted. It now runs `dart format`
  from `PATH`, like `clang-format` and `black`.
- Save As no longer opens the extra un-themed panel window (`FileType.any`, panel deferred to the next
  frame).

### Added
- **Unsaved-changes guard** — closing a modified tab (the tab's ✕, `Cmd + W`, File > Close Tab) or
  quitting (`Cmd + Q`, the red window button, File > Exit) asks `Save changes to <name>?` with
  Save / Don't Save / Cancel. One shared helper (`lib/ui/shell/close_guard.dart`) drives all paths;
  a cancelled or failed Save As counts as Cancel; only the active window's cancel aborts quitting.
- **Edit menu + shortcuts** — Select All (`Cmd + A`), Go to Line (`Cmd + L`), Toggle Comment
  (`Cmd + /`), Duplicate Line (`Cmd + Shift + D`), plus `Cmd + O` (Open) and `Cmd + W` (Close Tab).
  Go to Line uses a retro number prompt, `EditorMetrics` line height and the wrap-aware visual row,
  and gives focus back to the editor. Toggle Comment reads the language's `commentPrefix`
  (`//` Dart/C/C++/ASM, `#` Python) and is a no-op for unknown languages.
- **Session restore + recent files** — new `SessionService` writes `session.json` (open paths, active
  path, 10 most recent files) in Application Support; tabs reopen on launch (missing files skipped,
  untitled buffers never restored) and the File menu shows a numbered MRU block with
  "Clear Recent Files".
- **Retro menu chrome** — `RetroMenuItem` / `RetroMenuSeparator` / `RetroPopupShape`: 22px rows,
  shortcut column sized from the real text, check mark on the active theme, etched separators,
  full-width `menuActive` highlight for both hover and keyboard focus.
- New tests: `retro_menu_bar_test.dart`, `unsaved_guard_test.dart`, `toggle_comment_test.dart`,
  `session_service_test.dart`. Suite: **230 tests** (1 opt-in skipped).

### Changed
- README/ARCHITECTURE/AGENTS/PRIVACY document the session file and the new editor commands.

## [1.3.0] — 2026-10-19

### Added
- **ARM64 Assembly (`.s`) support** — a fifth language, end to end:
  - `language_config.dart`: `.s` → *ARM64 Assembly*, `clang -g -arch arm64`, highlight language `armasm`.
  - `multi_language_highlighter.dart`: a purpose-built `arm64Asm` grammar (AArch64 registers
    `x0`..`x30` / `w0`..`w30` / `sp` / `fp` / `lr` / `pc` / `xzr` / `wzr` / `cpsr`, `//` and `/* */`
    comments, `.directives`, labels, `#immediates`) — `highlight` 0.7's own `armasm` mode targets
    32-bit ARM and has neither the 64-bit registers nor `//` comments. No new package.
  - `language_runner_service.dart`: Run assembles and executes `.s` sources, gated on
    Apple Silicon (`uname -m == arm64`).
  - `asm_debugger.dart` (new): `AsmDebugger extends CDebugger` — assembles with
    `clang -g -arch arm64`, installs a dedicated LLDB stop-hook that reports the register file
    (`x0`..`x28`, `fp`, `lr`, `sp`, `pc`, `cpsr`) as Variables and a one-instruction disassembly,
    and maps Step Into/Over/Out to `thread step-inst` / `thread step-inst-over` / `thread step-out`.
  - `debugger_factory.dart`: dispatch for `.s` (four debuggers now).
  - `assets/icons/asm.png` (new): blue heptagon `ASM` logo in the editor header, with a vector
    fallback painter; `panel_layout.dart` also detects `.s` and sniffs assembler directives.
  - `samples/hello_arm64.s` (new) — runnable sample that sums 1..5 and prints via `_puts`.
  - *ARM64 Assembly* added to the manual language dropdown.
- **Fourth theme: Turbo Pascal 7.0** — DOS navy desktop, gray 3D dialogs and cyan menu highlight;
  selectable from the View menu and the toolbar theme dropdown, persisted like the other three.
  The editor surface and syntax palette stay identical to the other themes by design.
- **Current-line highlight** — the caret's row is tinted full-width with a hairline outline, its
  gutter number is emphasised, and clicking the empty space past the end of a line selects that row.
- Tests: `asm_debugger_test.dart`, `highlighter_asm_test.dart`, `language_runner_asm_test.dart`,
  `editor_current_line_test.dart`, `language_logo_test.dart`, `integration/asm_debug_test.dart`
  (opt-in, `BORLAND_REAL_ASM_TEST=1`). Suite: **204 tests** (1 opt-in skipped).

### Changed
- **Gutter layout:** line numbers moved to the left of the gutter and 10px reserved on the right for
  the gutter's own scrollbar, so the numbers and the slider can no longer overlap.
- **Breakpoint bullet** is now a painted dot at `0.7 × lineHeight` — roughly twice the size of the
  old `●` glyph — while still fitting inside one row.
- **Debugger sidebar only opens while debugging**: `PanelLayout` shows it for a `running`/`paused`
  session instead of "any debugger that has breakpoints", and `PanelLayout` now listens to the
  active debugger so it opens/closes with the session.
- `EditorSettingsService` resolves its settings file once and writes synchronously afterwards;
  this removes an ordering race where a queued async save could land after the file was rewritten.
- `pubspec.yaml` version bumped to `1.3.0+5`.
- Documentation refreshed: `README.md`, `ARCHITECTURE.md`, `TASKS.md`, `docs/PHASE_DETAILS.md`,
  `docs/DEBUGGING.md`, `docs/RELEASE.md`, `docs/RETRO_DESIGN.md`.

## [1.2.0] — 2026-10-18

### Added
- Editor zoom service (`EditorSettingsService`) with persistence (`editor_settings.json`) via `path_provider`.
- `EditorMetrics` pure value class for font-size-driven line height, gutter width, marker sizes, and text/strut styles.
- Dynamic editor panel (`code_editor_panel.dart`) that reacts to font-size changes with cache invalidation.
- Gutter alignment regression tests across sizes {8, 13, 20, 32} (`gutter_alignment_test.dart`).
- Editor zoom interaction tests (`editor_zoom_test.dart`): breakpoint toggle, paused-line arrow, and zoom-while-paused.
- Keyboard zoom shortcuts (`Cmd +` / `Cmd -` / `Cmd 0`) wired through `app_shortcuts.dart` and `ide_shell.dart`.
- View-menu font-size items (`font_increase`, `font_decrease`, `font_reset`) in `retro_menu_bar.dart`.
- About-dialog shortcuts tab updated with zoom shortcuts (`retro_about_dialog.dart`).

### Changed
- Updated documentation (`README.md`, `ARCHITECTURE.md`, `TASKS.md`, `AGENTS.md`) for Phase 18 features.
- `pubspec.yaml` version bumped to `1.2.0+4`.

## [1.1.0] — 2026-10-14

### Fixed
- Fixed code editor gutter line numbers drifting out of alignment with rendered code lines on wrapped lines, long files, and narrow window widths:
  - Accounted for `letterSpacing: 0.5` inherited from Material `bodyLarge` / `titleMedium` in character advance measurements.
  - Replaced the `fontSize * 0.62` character-width estimate in `_gutterRows` with exact, style-measured character advances (`_charAdvance`).
  - Applied `editorStrutStyle` to gutter line numbers so digits sit precisely on the code's baseline across desktop and mobile typography.
  - Added a comprehensive multi-width (420px–1600px) and multi-platform (macOS/Android) regression test suite verifying line number positioning against actual editor caret positions.

### Added
- `docs/RELEASE.md`, `docs/PRIVACY.md`, `SECURITY.md` and this changelog.
- CI workflow (`ci.yml`): `flutter analyze` + `flutter test` on every push and PR to `main`.
- A crawlable project site on GitHub Pages (landing page with download links, screenshots and metadata).
- Demo GIF in the README, captured from the running macOS app.

### Changed
- Refined editor syntax palette across all themes and languages: keywords updated to `#C842F5` (bold), operators to `#00BF69` (bold), and comments to `#596E48` (italic). Added backslash (`\`) and backtick (`` ` ``) to operator symbol patching.
- README restructured: "What is Classic Code Editor?", Demo, Key Dependencies, Privacy & Security,
  Build & Release, CI/CD, Known Limitations, FAQ and Requirements; badges upgraded and a CI badge added.
- Leftover template bundle id for the test target fixed
  (`com.example.borlandDart.RunnerTests` → `com.moradzadeh67.classicCodeEditor.RunnerTests`).

### Notes
- A maintenance release for the macOS app: refreshed documentation and a rebuilt universal DMG.
- No application-source changes that affect runtime behaviour.

## [1.0.1] — 2026-10-13

### Fixed
- LSP stale diagnostics bug.

### Added
- Custom branding: logo, app icon, README banner and social preview.
- 6 new tests (113 → 119 passing).
- Development Environment section in the README.

## [1.0.0] — 2026-10-13

First public release.

### Added
- 🎨 Three authentic retro themes — VC++ 6.0, Borland Delphi, Visual Basic 6.0.
- ⌨️ Multi-language editor — Dart, Python, C, C++ (syntax highlighting + completion).
- 🧠 Real LSP integration — live diagnostics, hover and autocomplete.
- 🐛 Real debuggers — Dart VM Service, Python `sys.settrace`, C/C++ via `clang` + `lldb`, with
  breakpoints and variable inspection.
- 🖥️ Integrated terminal and console, with a debug-output bridge.
- ✅ 113 tests passing on a fully offline test suite.
- macOS DMG packaging (`scripts/release_gate/`).
