<p align="center">
  <a href="https://github.com/moradzadeh67/classic-code-editor">
    <img src="assets/branding/readme-banner.png" width="100%" alt="Classic Code Editor Banner">
  </a>
</p>

<p align="center">
  <a href="https://github.com/moradzadeh67/classic-code-editor/releases/latest">
    <img src="https://img.shields.io/github/v/release/moradzadeh67/classic-code-editor?style=for-the-badge&color=2e7d32" alt="Latest Release">
  </a>
  <a href="https://opensource.org/licenses/MIT">
    <img src="https://img.shields.io/badge/License-MIT-orange.svg?style=for-the-badge" alt="License MIT">
  </a>
  <a href="https://www.apple.com/macos/">
    <img src="https://img.shields.io/badge/Platform-macOS-black?style=for-the-badge&logo=apple" alt="Platform macOS">
  </a>
  <a href="https://flutter.dev">
    <img src="https://img.shields.io/badge/Flutter-3.50.0-02569B?style=for-the-badge&logo=flutter" alt="Flutter">
  </a>
  <a href="https://dart.dev">
    <img src="https://img.shields.io/badge/Dart-3.14.0-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart">
  </a>
  <a href="https://github.com/moradzadeh67/classic-code-editor/actions/workflows/ci.yml">
    <img src="https://github.com/moradzadeh67/classic-code-editor/actions/workflows/ci.yml/badge.svg" alt="CI Status">
  </a>
</p>

<p align="center">
  <a href="https://github.com/moradzadeh67/classic-code-editor/releases/latest"><b>📥 Download for macOS</b></a> •
  <a href="https://moradzadeh67.github.io/classic-code-editor/"><b>🌐 Website</b></a> •
  <a href="#-features"><b>✨ Features</b></a> •
  <a href="#-architecture"><b>🏗️ Architecture</b></a> •
  <a href="#-installation"><b>🚀 Installation</b></a> •
  <a href="#-troubleshooting--faq"><b>❓ FAQ</b></a>
</p>

<p align="center">
  ⭐ <b>Used it and didn't star? May all your wires be the same color.</b> 🔌
</p>

---

## 🌍 What is Classic Code Editor?

**Classic Code Editor** is a **free, open-source IDE for macOS** that brings back the dense, functional
UI of the 90s — Borland C++, Visual C++ 6.0, Delphi — without giving up modern tooling.

It is a real IDE, not a mock-up:

- ✅ **100% free** — no accounts, no telemetry, no backend
- ✅ **MIT licensed** — read it, fork it, ship it
- ✅ **Real language intelligence** — real language servers over LSP for Dart, C/C++ (`clangd`) and Python (`pyright`/`pylsp`), with diagnostics, hover and completion
- ✅ **Real debuggers** — Dart VM Service, Python `sys.settrace`, C/C++ and ARM64 Assembly via `clang` + `lldb`, with breakpoints and variable inspection
- ✅ **Nine themes** — VC++ 6.0, Borland Delphi, Visual Basic 6.0, Turbo Pascal, Sketchbook, Hand Drawn, Neon Concrete, Chalkboard, Quest
- ✅ **Everything stays on your machine** — code is run and debugged locally

## 💡 Why I Built This

I grew up fascinated by the golden age of IDEs — Borland C++, Visual C++ 6.0, Delphi. They had a **dense, functional, no-nonsense UI** that modern editors have lost in favor of rounded corners and minimalism.

I wanted to build a **real IDE** — not a toy — that:
- Runs natively on macOS (my daily driver)
- Supports multiple languages (Dart, Python, C, C++, ARM64 Assembly)
- Has **real LSP integration** and a **real debugger** with breakpoints and variable inspection
- Brings back the **retro 3D UI** of the 90s

Classic Code Editor is my attempt at a **production-quality IDE** with a retro soul.

## 🎬 Demo

<p align="center">
  <img src="assets/demo/demo-themes.gif" width="760" alt="The same window in all nine themes">
</p>

Nine themes, one IDE shell.

| Retro music player | Debugger |
|:---:|:---:|
| <img src="assets/demo/demo-player-short.gif" width="420" alt="The music player: visualizer, drawer panel and control strip"> | <img src="assets/demo/demo-debugger.gif" width="420" alt="Stepping through a C program while Live Values updates"> |

| Visualizer | Drag it anywhere |
|:---:|:---:|
| <img src="assets/demo/demo-lightshow.gif" width="420" alt="The music visualizer"> | <img src="assets/demo/demo-lightshow-move.gif" width="420" alt="The visualizer box dragged around the window"> |

<p align="center">
  <img src="docs/media/autocomplete.gif" width="860" alt="Inline completion demo: print() is completed from pri, then Timer from import 'dart:async'">
</p>

<p align="center">
  <a href="#media">🎬 Inline completion: type <code>print(</code>, press <code>⌥/Option I</code> (auto-complete), edit it, and close it with <code>Esc</code></a>
</p>

## 📸 Screenshots

### Nine themes

| VC++ 6.0 | Borland Delphi | Visual Basic 6.0 |
|:---:|:---:|:---:|
| <img src="assets/screenshots/theme-vc6.png" width="280" alt="VC++ 6.0 theme"> | <img src="assets/screenshots/theme-delphi.png" width="280" alt="Borland Delphi theme"> | <img src="assets/screenshots/theme-vb6.png" width="280" alt="Visual Basic 6.0 theme"> |

| Turbo Pascal 7.0 | Sketchbook | Hand Drawn |
|:---:|:---:|:---:|
| <img src="assets/screenshots/theme-turbopascal.png" width="280" alt="Turbo Pascal 7.0 theme"> | <img src="assets/screenshots/theme-sketchbook.png" width="280" alt="Sketchbook theme"> | <img src="assets/screenshots/theme-handdrawn.png" width="280" alt="Hand Drawn theme"> |

| Neon Concrete | Chalkboard | Quest |
|:---:|:---:|:---:|
| <img src="assets/screenshots/theme-neonconcrete.png" width="280" alt="Neon Concrete theme"> | <img src="assets/screenshots/theme-chalkboard.png" width="280" alt="Chalkboard theme"> | <img src="assets/screenshots/theme-quest.png" width="280" alt="Quest theme"> |

### Debugger, chip memory and music player

| Debugger and Live Values | Memory tab | Music player |
|:---:|:---:|:---:|
| <img src="assets/screenshots/feature-debugger.png" width="280" alt="A C program paused at a breakpoint with Live Values in HEX"> | <img src="assets/screenshots/feature-memory.png" width="280" alt="The Memory tab measuring Flash and RAM for an ESP32"> | <img src="assets/screenshots/feature-player.png" width="280" alt="The music player with its visualizer and drawer panel"> |

### Modern languages (Dart / LSP)

The retro shell now driving real LSP + an integrated Explorer. Two of the three media assets on
this page belong here: the Explorer with its tab bar and new-tab “+”, and a Dart buffer with the
Console output of its run.

**🗂️ Explorer**

| Explorer | Tabs and the new-tab “+” |
|:---:|:---:|
| <img src="docs/media/explorer-tabs.png" width="380" alt="Explorer with an open project and its folder tree"> | <img src="docs/media/explorer-tabbar.png" width="380" alt="Tab bar with three open files and the + new-tab button"> |

**✨ Inline completion (also a full-screen walkthrough above)**

| Inline completion |
|:---:|
| <img src="docs/media/autocomplete.gif" width="860" alt="Inline completion: print() is completed from pri, then Timer from import 'dart:async', with the docs panel open"> |

**💡 Dart editor and Console**

| Editor | Console |
|:---:|:---:|
| <img src="docs/media/colorful-dart.png" width="380" alt="Dart buffer with syntax colours and a breakpoint bullet in the gutter"> | <img src="docs/media/console-output.png" width="380" alt="Console panel showing a Dart program's run output and exit code 0"> |

**🔀 Source Control (Git)**

The **Source Control** tab in the bottom strip is the Git workflow inside the IDE: a
`⌥ <branch>` header with `Refresh`, `Stage All`, `Unstage All`, `Pull ↓n` and `Push ↑n`, every changed
file with its status letter and its own `Stage` button, and a commit box whose first line is the subject.

| Source Control |
|:---:|
| <img src="docs/media/git-panel.png" width="860" alt="Source Control panel on branch main listing 29 changed files, each with a status letter and a Stage button, above the commit message box"> |

## ✨ Features

### 🎨 Authentic Retro UI
- **9 themes. 4 classic:** VC++ 6.0 (gray), Borland Delphi (beige), Visual Basic 6.0,
  Turbo Pascal 7.0 (DOS navy desktop with gray 3D dialogs)
- **3 Paper Themes:** Sketchbook and Hand Drawn (hand-drawn frames) and Quest (a character
  sheet with green title bands and gold trim)
- **2 Bold Themes:** Neon Concrete (flat color blocks) and Chalkboard (dark, chalk lines)
- Themes are picked from the **Theme ▾** button on the toolbar or `View > Theme...`
- **Hand-made player controls:** in Sketchbook, Hand Drawn and Chalkboard the panels under the
  visualizer are drawn with crooked pencil or chalk lines in the theme's colors
- **3D Raised/Sunken Borders:** Authentic Windows 95/98 look — no rounded corners
- **Toolbar:** New, Open, Save, Analyze | Cut, Copy, Paste | Undo, Redo | Run (green),
  Stop (red) | Debug (ladybug icon), and **Theme ▾** at the right end. Buttons are always raised and
  sink only while pressed
- **Theme Persistence:** Your theme choice is saved across restarts
- **Panel animations:** panels open and close with an effect that matches the theme (CRT, genie,
  zoom, fold, eraser, flicker, scroll)
- **Window pin:** the pin button on the toolbar keeps the window on top
- **Retro Panels:** Console, Terminal, Diagnostics, Debugger, Live Values, Breakpoints

### ℹ️ Help & About
- **Help menu:** About, Keyboard Shortcuts, and System Info
- **About dialog:** three retro tabs — *About & Developer*, *Shortcuts*, and
  *System Info* (Flutter/Dart versions, active theme, platform)

### 🗂️ File Explorer
- **Real folder tree:** *File > Open Folder...* (`Cmd+Shift+O`) opens any folder
  lazily — one level at a time, folders before files, tool directories and dot
  files hidden, 2000 entries per directory with a "… N more not shown" row
- **Retro tree rows:** disclosure triangles, per-language icons for Dart, C/C++,
  Python and ARM64, single click to open a folder, double-click to open a file
  in a tab; the active tab is highlighted and its parents expanded
- **Open-folder button and path bar:** the header always has an *Open Folder*
  button. The open folder's full path (from `/`) sits in an editable box: type a
  path and press `Enter` to open that folder, `~` works, and a path that is not a
  folder is refused with a message
- **Automatic folder:** opening a file with no folder open shows its parent folder
  in the tree; a folder you closed with *File > Close Folder* is not re-opened
- **Refresh button** plus an automatic re-read after a save; the folder is
  remembered across restarts
- **Right-click menu:** New File, New Folder, Cut, Copy, Paste, Duplicate, Rename,
  Move to Trash, Copy Path, Copy Relative Path, Reveal in Finder, Refresh
- **Move to Trash:** deletes go to the macOS Trash (via `/usr/bin/trash`) and close
  the file's tabs, asking about unsaved edits first; renamed or moved files keep
  their open tabs
- **Safe opening:** files over 2 MB or containing a NUL byte in their first 4 KB
  are refused with one line in the Console

### ⌨️ Smart Code Editor
- **Multi-Language Support:** Dart, Python, C, C++, ARM64 Assembly (`.s`,
  Apple Silicon)
- **Syntax Highlighting:** Per-language syntax colors, IntelliJ-style —
  keywords purple (`#C842F5`), operators and separators green (`#04C494`),
  numbers orange (`#FC8403`), comments grey (`#8F8F8F`, italic), every bracket
  `( ) { } [ ]` purple (`#7204C7`). Numbers, operators and brackets are
  never bold. The **Colorful** scheme splits symbols further: operators orange
  (`#F78C00`), curly braces and square brackets blue (`#1E64D8`), parentheses
  `#031CFC`, comments grey (`#8F8F8F`). The **Earth** scheme uses keywords
  `#FF0059`, literals `#0800FF`, operators `#FF00F2`, built-ins such as `print`
  `#8800FF`, numbers `#5C5239` and one `#3C00FF` for every bracket. The **Nordic**
  scheme is calm and cool: indigo keywords, jade strings, rose numbers, teal
  types and slate operators. The same words are bold in all six fonts. The code
  surface is `#e9e9e8` in every scheme and all four classic themes
- **Program entry point:** `main`, its `( )` and the `{ }` of its body are bold
  `#00B6BD` in every scheme (Dart, C, C++); nested blocks inside keep the
  ordinary brace color
- **Extra token categories:** doc comments (`///`, `/** */`), string
  interpolation (`$name`, `${expr}`, Python f-strings), annotations
  (`@override`, `@decorator`) and preprocessor lines (`#include`, assembler
  directives) each have their own color in all three schemes
- **Language Logos:** Real per-language icons in the panel header — including
  the `ASM` heptagon for ARM64 Assembly (with a vector fallback when an asset is
  missing)
- **Per-tab language selection:** the toolbar dropdown belongs to the tab (Auto
  by default, memory only). An explicit choice drives Run, Debug, the syntax
  colors and the logo together, and switching tabs restores each tab's value
- **Auto-Indentation:** Smart indentation on Enter, auto-dedent on closing brackets
- **LSP Integration:** Real-time diagnostics, hover tooltips and autocomplete from
  the server that matches the file — Dart, `clangd` for C/C++, `pyright`/`pylsp`
  for Python. Servers are started once and stay warm while you switch tabs, and
  an untitled buffer is analyzed too (it is exposed to the server under a
  lowercase `untitled.<ext>` name in a temp workspace).
- **Completion:** Server completions ranked by `sortText`, match tier and MRU,
  with built-in Dart/Flutter snippets and a `main` starter template for every
  language (type `main` in an empty file: Dart, C, C++, Python, ARM64), `()`
  inserted with the caret inside for
  functions and auto-import via the item's `additionalTextEdits`. Accept with
  `Enter` or a click; `Tab` / `Shift+Tab` only move the highlight through the list
  (repeated presses cycle through the suggestions); `Ctrl+Shift+Space` triggers it manually
- **Documentation Panel:** the selected item's docs appear next to the list after
  the selection has stayed put for 2 s (`kCompletionDocPanelDelay`); any key press
  or move hides it, while the item itself is resolved in 150 ms so accepting is
  instant
- **Offline Completion:** Falls back to a built-in per-language keyword/API list
  when the language server is unavailable
- **Breakpoint Gutter:** Click a line number to toggle breakpoints; markers sit
  in their own strip on the left and the numbers are right-aligned
- **Bracket Pairs:** the pair at the caret is highlighted, in one color each for
  `( )`, `{ }` and `[ ]`
- **Current-Line Highlight:** the caret's row is tinted full-width with a
  hairline outline, and its line number is emphasised — clicking anywhere on a
  row, including the empty space past the last character, selects that row
- **Tab Bar:** Multiple files with modified indicators; closing a modified tab
  (or quitting) asks **Save / Don't Save / Cancel**. A pinned **+** button at the
  right edge opens a new Untitled tab (`Cmd + N` does the same), auto-numbered
  `Untitled`, `Untitled 2`, … with its own language-server document
- **Clean Start, Remembered Recent Files:** every launch opens one empty **Untitled**
  editor; the recent-files list (`File > Open Recent`, 10 entries) and the File
  Explorer's folder are still remembered
- **Right-Click Menu:** Cut / Copy / Paste / Select All in the code area, in the app's
  retro menu style (also Control+click), with the same `Cmd` shortcuts
- **Find and Replace:** a retro bar at the top of the editor (`Cmd + F`, `Cmd + Option + F`);
  **Replace All** is one Undo
- **Edit Menu:** Select All (`Cmd + A`), Go to Line (`Cmd + L`), Toggle Comment
  (`Cmd + /`), Duplicate Line (`Cmd + Shift + D`), Open (`Cmd + O`), Close Tab (`Cmd + W`)
- **Editor Zoom:** `Cmd +` / `Cmd -` / `Cmd 0` changes font size (8..32) with live gutter alignment;
  `View > Font Size...` picks a size directly (one-click 10, 12, 13, 14, 16, 18, 20, 24, 28, 32, or
  type any whole size). The size is shared by all six fonts and is remembered
- **Editor Font:** `View > Font` picks **Fira Code** (default), **Menlo**, **Monaco**,
  **Recursive Mono Casual**, **Liga Comic Mono** or **CMU Typewriter Text**; the choice is remembered and applies to the code
  *and* the gutter line numbers. Recursive Mono Casual, Liga Comic Mono and Fira Code render their
  programming ligatures (`calt`, `liga`, `dlig`: `=>`, `!=`, `->`, `>=`, `++`, `//` …); Menlo and
  Monaco keep them off
- **Syntax Colors:** `View > Syntax Colors` switches the code palette between **Standard**
  (the classic colors, default), **Colorful**, **Earth** and **Nordic** (calm, cool tones) live in every theme and for
  every language; the choice is remembered

### 🐛 Real Multi-Language Debuggers
- **Debug Controls:** Debug, Stop, Step Over, Step Into, Step Out, Continue
- **Live Values:** the table button on the toolbar (or `View > Live Values`)
  opens a pane on the right quarter of the bottom area with the variables of the
  current stop. It works with any Debug session, not only Animate, keeps the last
  values after the program ends, and closes with the button, the menu or its ×.
  While the Console is closed or too narrow for the pane, it floats over the
  window as a box you can drag
- **Animate (slow motion):** the green arrow button on the toolbar (or
  `Run > Animate`) starts a debug session and Steps Into automatically, so the
  `▶` marker walks through the program in execution order (e.g. 1 → 4 → 5 → 2)
  while the Variables panel updates. `Run > Speed` picks Slow (3.6 s), Normal
  (2.1 s) or Fast (0.9 s) per line. Press the button again (it turns into a
  pause icon) to stop on the current line. While it runs, the debugger sidebar
  stays closed, the Console shows only what Run would show, and a **Live Values**
  pane on the right quarter of the bottom area lists the current variables
  (structs and arrays expanded: `p = {x = 1, y = 2}`) and, for C/C++, the value a
  function just returned (`add() → 21`); any manual Step, Continue or Stop
  takes over. Available for Dart, Python, C and C++ (not ARM64 assembly, which
  steps one instruction at a time)
- **Breakpoint Gutter:** Click a line number to set/unset a breakpoint; the
  paused line shows a `▶` marker drawn alongside the `●` bullet (drawn as a
  painted dot, twice the size of the old glyph)
- **Debugger Panel Only While Debugging:** the sidebar appears when a session
  starts and closes when it stops — setting a breakpoint while editing no longer
  pops the whole panel open
- **Breakpoints Panel:** Set, remove, clear all breakpoints (auto-cleaned when
  the surrounding code is edited away)
- **Variables:** shown in **Live Values** (above) at the paused frame
- **Call Stack Panel:** Full call stack visualization
- **Per-language engines:** Dart drives a real **Dart VM Service** client
  (JSON-RPC over WebSocket — no extra package), Python runs a `sys.settrace`
  tracer, C/C++ compile with `clang -g -O0` and attach **lldb**, and ARM64
  Assembly assembles with `clang -g -arch arm64` and debugs through the same
  lldb driver
- **Instruction-level assembly debugging:** every stop reports the `x0`..`x28` /
  `fp` / `lr` / `sp` / `pc` / `cpsr` registers as Variables plus a one-line
  disassembly of the instruction at `pc`; Step Into/Over map to `thread
  step-inst`; Step Over uses `thread step-inst-over` on calls (`bl` / `blr`), and Step Out uses
  `thread step-out`
- **Stops in *your* code:** every language installs an entry breakpoint in your
  `main`, so Debug pauses inside your file instead of VM or linker internals
- **Modular Architecture:** `BaseDebugger` interface + `DebuggerFactory`
  dispatch — the shell never learns which languages exist

### 🔬 Looking at data
- **Live Values:** types and changed values, DEC / HEX / BIN with a bit view,
  docked or floating
- **Watch** (C, C++, Python, Dart) and **conditional breakpoints** (right click a
  breakpoint > `Condition...`)
- **Bytes view** (C, C++, ARM64): raw memory in hex and ASCII, changed bytes marked; in assembly it
  takes `sp`, a register, a label or an address
- **ARM64 registers:** changed registers marked, the `N Z C V` flags, signed values and the top of
  the stack
- **Call Stack:** click a frame to open its line
- **Base converter:** `Tools` menu or the `0xA5` gauge in the bottom tab row
- **Run with Memory Check** (C, C++): AddressSanitizer and UBSan with a
  clickable summary; leaks are not checked

### 🔌 Chip memory (C, C++)
The **Memory** tab builds the current file for ATmega328P, ATmega2560, ATmega32,
STM32F103C8 / RB or ESP32 and shows Flash and static RAM, the largest symbols,
stack per function, `malloc` calls and (ARM) struct layout. It needs `avr-gcc`,
`arm-none-eabi-gcc` or the Arduino IDE's `esp32` package; on ARM and ESP32 only
your own code is measured.

### 🐧 Tux Status Monitor
- **A strip under the bottom panel tabs:** an animated 40 × 40 Tux on the right and
  a witty two-line message (Liga Comic Mono) in a framed readout on the left
- **Reacts to real results, on Run and Debug:** `success` (exit code 0),
  `syntax_error` (a parse error from clang or Dart, `SyntaxError` /
  `IndentationError` in Python), `compile_error` (any other build failure),
  `runtime_crash` (a non-zero exit, a signal, a crash stop in the debugger or a
  memory-check error), `warning` (C / C++ built with warnings, or Dart warnings in
  Diagnostics). Errors that appear *while you type* never change it, and Stop is
  not a crash
- **Idle:** after 60 s without typing Tux turns to `warning`, never while a program
  runs or is being debugged; typing brings it back. Coming back after more than 5
  minutes gets a sarcastic wake-up message first
- **Colors:** idle uses the active theme's panel and text colors; every other
  state has its own fixed color, and `syntax_error` / `runtime_crash` shake
- **Sounds:** six original retro sounds (synthesized, no third-party audio), one per
  state change, played with macOS `afplay`; the speaker button mutes them and the
  choice is remembered
- **Dart, C, C++ and Python:** hidden and silent for ARM64 tabs; turn it off
  entirely with `View > Tux Status Monitor`

### 🎵 Retro Music Player
- **Plays your own MP3 files** from a mini player at the right end of the menu bar:
  previous, play / pause, stop, next, volume, song position, the playing list and time
- **Up to ten playlists:** add songs or folders, rename, delete, and see the next
  three songs (also with shuffle on). Click the playlist name to open its list
- **Visualizer** with three modes; keep it in the corner, drag it anywhere inside the
  window or dock it in the Console area. Click the picture to change the mode
- **Controls:** drawer panel, shuffle, repeat, mute, BASS and a 13-band equalizer
  with presets. Playlists and settings are remembered

### 🖥️ Integrated Terminal & Console
- **Terminal:** Full shell access with colored output
- **Console font size:** *View > Increase / Decrease / Reset Console Font Size*, or
  `Cmd` / `Ctrl` + mouse wheel over the Console. It is independent of the editor's size
  and is saved across restarts
- **Console:** Live program output with color-coded lines; the blue run/compile
  guide lines match the output's weight, and every new run starts on a clean
  Console (the previous program's output and banner are dropped first)
- **Debug Output Bridge:** Debugger banners, pauses and exit codes stream into
  the Console, so a session is never silent
- **Interactive Stdin:** Send input to running programs
- **C/C++ prompts appear before you type:** Run compiles a tiny helper next to
  your file (never inside it) whose constructor switches stdout to unbuffered,
  so a `printf` without a newline shows up while the program waits in `scanf`.
  Python runs as `python3 -u` for the same reason: a menu printed before
  `sys.stdin.readline()` is visible at once
- **Copy All / Copy Errors:** One-click clipboard export

### ⌨️ Keyboard Shortcuts
The keys below are the defaults. **Tools > Customize Shortcuts...** gives any menu or
shell command your own key; it warns before taking a key from another command, and
**Reset** / **Reset All** bring the defaults back. Undo, Redo, the clipboard keys, the
keys macOS keeps and the letter pairs (`J` + `K` and the rest) are fixed. A new key
needs `Cmd` or `Ctrl`, or is an F key. Menus and **Help > Keyboard Shortcuts** always
show your current keys. Where a default is written with `Cmd`, `Ctrl` works too for the
File, Find, Go to Line, Comment and font size commands.

- `F5` — Run code
- `Shift+F5` — Stop the running program and the debugger
- `F9` — Toggle a breakpoint on the caret line
- `F10` / `F11` / `Shift+F11` — Step Over / Step Into / Step Out (while paused; a Mac may need `Fn`)
- `Cmd+S` — Save & auto-format
- `Cmd+Shift+S` — Save as
- `Cmd+N` — New file
- `Cmd+O` — Open file
- `Cmd+Shift+O` — Open folder
- `Cmd+W` — Close tab (asks Save / Don't Save / Cancel when modified)
- `Ctrl+Tab` / `Ctrl+Shift+Tab` — Next / previous tab
- `Cmd+Z` / `Cmd+Y` — Undo / Redo
- `Cmd+A` — Select all
- `Cmd+F` — Find (the selected text is filled in); `Enter` / `Shift+Enter` go to the next / previous match, `Esc` closes
- `Cmd+Option+F` — Find and Replace (**Replace All** is one Undo)
- `Cmd+G` / `Cmd+Shift+G` — Next / previous match
- `Cmd+L` — Go to line
- `Cmd+/` — Toggle line comment
- `Cmd+Option+P` / `Cmd+Option+S` — Play or pause / stop the music
- `Cmd+Option+B` / `Cmd+Option+N` — Previous / next song
- `Cmd+Option+U` — Mute / unmute the music
- `Cmd+Shift+D` — Duplicate line
- `Ctrl+D` — Duplicate line (all languages)
- `Option+↑` / `Option+↓` — Move the current or selected lines up / down
- `Cmd+Shift+K` — Delete the current or selected lines
- `J` + `H` pressed together — Go to the first character of the line
- `J` + `K` pressed together — Go to end of line (all languages, adds nothing)
- `J` + `L` pressed together — Go to the code on the next line (a blank line is indented to its block; on the last line a new line is opened)
- `F` + `D` pressed together — Move the caret exactly one character forward (all languages, adds nothing; at the end of a line it steps onto the next line)
- `S` + `D` pressed together — Move the caret exactly one character back (all languages, adds nothing; at the start of a line it steps onto the previous line)
- `Cmd+X` / `Cmd+C` / `Cmd+V` — Cut / Copy / Paste
- `Cmd+B` / `Cmd+J` — Show / hide the File Explorer / Console
- `Cmd+` / `Cmd-` / `Cmd0` — Editor font size (increase / decrease / reset)
- `↑` / `↓` — Navigate autocomplete
- `Enter` — Accept autocomplete (`Tab` / `Shift+Tab` move the highlight)
- `Tab` / `Shift+Tab` — Indent / outdent line or selection
- `Esc` — Dismiss autocomplete
- `Ctrl+Shift+Space` — Trigger Completion (manual autocomplete). `Ctrl+Space` also works, but macOS may use it to switch keyboard input sources.

> **Test coverage:** Automated tests cover the toolbar Cut / Copy / Paste / Undo / Redo buttons and their
> raised / sunken press state, the explorer right-click menu (menu items, Rename, Move to Trash, New File),
> `Ctrl+D`, `J` + `K`, `F` + `D` and `S` + `D` (not when typed one after the other), `Tab` /
> `Shift+Tab` indent and popup navigation, `Enter` / `Esc` / `↑` / `↓` in autocomplete, the font zoom key
> mapping, `Cmd+Enter` to commit in Source Control, Find / Replace, and Customize Shortcuts
> (conflicts, saving, a moved key). Most other shell keys are not covered by automated tests
> (their toolbar and menu paths are). `Cmd+Shift+Z` is not bound by the app.

> `Cmd+Q` is left to macOS: like every Mac app it terminates the app. Modified buffers are protected
> when closing a *tab*; quitting with unsaved tabs is the user's call.

## 🛠️ Tech Stack

- **Framework:** Flutter 3.x (macOS Desktop)
- **Language:** Dart 3.13.2+
- **Code Editor:** [`flutter_code_editor`](https://pub.dev/packages/flutter_code_editor)
- **Syntax Highlighting:** [`highlight`](https://pub.dev/packages/highlight)
- **File Picker:** [`file_picker`](https://pub.dev/packages/file_picker)
- **Path Handling:** [`path_provider`](https://pub.dev/packages/path_provider)
- **State Management:** Service-oriented + `ChangeNotifier`
- **LSP:** JSON-RPC over stdio via custom `JsonRpcClient`; one server per
  language (`dart language-server`, `clangd`, `pyright-langserver`/`pylsp`)
- **Debugger:** Dart VM Service (JSON-RPC over WebSocket), Python `sys.settrace`, C/C++ and ARM64 Assembly `clang` + `lldb`
- **Architecture:** Layered (UI / Services / Models / Utils)

### Key Dependencies

| Package | Version | Purpose |
|---|:---:|---|
| `flutter_code_editor` | `^0.3.5` | The code editor surface (with the `highlight` language modes) |
| `highlight` | `^0.7.0` | Syntax highlighting for Dart, Python, C and C++; the ARM64 (`armasm`) grammar ships with the app |
| `file_picker` | `^8.0.0` | Native macOS open/save dialogs |
| `path_provider` | `^2.1.0` | Locating the app's support directory |
| `cupertino_icons` | `^1.0.8` | macOS-style icon set |

> 💡 **Note:** Versions are the constraints declared in `pubspec.yaml`. The LSP, VM-service and debugger
> clients are **hand-written** on `dart:io` (`WebSocket`, `Process`) — no extra package is pulled in for
> them ([Technical Decisions](#-technical-decisions)).

## ✅ Testing

The suite runs fully offline — no language server, compiler or VM is spawned.

```bash
# Static analysis must report zero issues
flutter analyze

# Unit + widget tests (1093 pass; 35 opt-in real-tool tests are skipped)
flutter test

# Opt-in: really spawn a Dart VM and attach over a real WebSocket
BORLAND_REAL_VM_TEST=1 flutter test test/integration/dart_vm_pause_test.dart

# Opt-in: really compile + debug with clang/lldb (asm, C, C++, session lifecycle)
BORLAND_REAL_ASM_TEST=1 flutter test \
  test/integration/asm_debug_test.dart \
  test/integration/arm64_asm_breakpoint_test.dart \
  test/integration/lldb_session_lifecycle_test.dart
```

`DebuggerEnvironment` short-circuits every debugger while `FLUTTER_TEST` is set,
so the default `flutter test` run never launches `dart`, `python` or
`clang`/`lldb`. An opt-in test must therefore also set
`DebuggerEnvironment.allowRealProcesses = true` in `setUp`; the env gate alone
leaves the debugger short-circuited. See
[docs/DEBUGGING.md](docs/DEBUGGING.md) for the full debugging architecture,
the lldb command queue and troubleshooting guide.

## 🔧 Build & Release

The macOS DMG is produced by the release gate in `scripts/release_gate/`, which runs the whole chain in
order — analyze → test → release build → launch smoke test → package:

```bash
scripts/release_gate/01_analyze.sh      # flutter analyze (must be clean)
scripts/release_gate/02_test.sh         # flutter test (offline)
scripts/release_gate/03_build_macos.sh  # flutter build macos --release
scripts/release_gate/04_launch_smoke.sh # launch the built app
scripts/release_gate/05_make_dmg.sh     # package the .app into a DMG (hdiutil)
```

`05_make_dmg.sh` names the artifact `Classic Code Editor-<version>.dmg` from `pubspec.yaml`, so **the
pubspec version, the git tag and the DMG name stay in sync** (`2.0.0+15` → tag `v2.0.0` →
`Classic Code Editor-2.0.0+15.dmg`).

> [!NOTE]
> The local artifact keeps its spaces. GitHub rewrites them to dots in the asset name it serves, so the
> file you actually download is `Classic.Code.Editor-2.0.0+15.dmg` — same bytes, same checksum.

> [!NOTE]
> The app is **unsigned and not notarized** (that needs a paid Apple Developer account). Every user must
> therefore use **System Settings → Privacy & Security → Open Anyway** once on first launch, or clear the
> quarantine flag from a terminal:
> `xattr -dr com.apple.quarantine "/Applications/Classic Code Editor.app"`

Full details and the pre-release checklist: [docs/RELEASE.md](docs/RELEASE.md).

## 🔄 CI/CD

| Workflow | Trigger | What it does |
|---|---|---|
| [`ci.yml`](.github/workflows/ci.yml) | push & PR to `main` | Runs `flutter analyze` and `flutter test` on `macos-latest` (Flutter 3.50.0) |

The DMG is **not** built in CI yet — releases are produced locally by the release gate above.

## 🏗️ Architecture

Classic Code Editor follows a clean layered architecture with strict separation of concerns:

### Project Structure

<img src="assets/diagrams/project-structure.svg" alt="Project Structure" width="800">

### Architecture Layers

<img src="assets/diagrams/architecture-layers.svg" alt="Architecture Layers" width="800">

### Data Flow

<img src="assets/diagrams/data-flow.svg" alt="Data Flow" width="800">

> The diagrams are stamped with the current release (`v2.0.0+15`).

### Layer Breakdown

```text
lib/
├── main.dart              → Entry point
├── app.dart               → MaterialApp + ThemeService
│
├── models/                → Pure Dart data classes
├── services/              → Business logic + SDK interaction: files, run, debuggers,
│                            language servers, Git, chip memory, music, themes
├── ui/                    → Flutter widgets
│   ├── shell/             → IDE shell (menu, toolbar, panels, status bar)
│   ├── editor/            → Code editor, tabs, find/replace, autocomplete, hover
│   ├── retro/             → Retro design system and dialogs
│   ├── debugger/          → Registers, call stack, breakpoints, Watch, Bytes, Live Values
│   ├── memory/            → Memory tab
│   ├── player/            → Music player and visualizer
│   ├── fx/                → Panel animations
│   ├── console/ terminal/ → Program output and integrated shell
│   ├── analyzer/ git/     → Diagnostics and Source Control
│   └── explorer/ tux/     → File explorer and Tux status monitor
└── utils/                 → Pure helpers (parsers, highlighting, shortcuts, text edits)
```

## 🎨 Retro Design System

### Themes

| Theme | Background | Panel | Editor BG |
|-------|:---:|:---:|:---:|
| **VC++ 6.0** | `#0055EA` (blue XP) | `#ECE9D8` | `#e9e9e8` |
| **Borland Delphi** | `#D2BA7E` (warm beige) | `#DFCD9B` | `#e9e9e8` |
| **Visual Basic 6.0** | `#2C4A8E` (dark blue) | `#C0C0C0` | `#e9e9e8` |
| **Turbo Pascal 7.0** | `#0000A8` (DOS navy) | `#8FB8B8` | `#e9e9e8` |
| **Sketchbook** | `#E9EEF4` (blue-gray squared paper) | `#E9EEF4` | `#FFFFFF` |
| **Hand Drawn** | `#FFFFFF` (white paper) | `#FFFFFF` | `#FFFFFF` |
| **Neon Concrete** | `#F5F5F5` (concrete) | `#F5F5F5` | `#DCE7FA` |
| **Chalkboard** | `#141414` (blackboard) | `#141414` | `#0D0D0D` |
| **Quest** | `#E9DBB5` (old paper) | `#F1E6C6` | `#F7EFD6` |

Two of the paper themes draw their frames by hand: **Sketchbook** (blue-gray squared paper, black pen lines)
and **Hand Drawn** (white paper, colored-pencil hatching, its own penguin and language
logos, Liga Comic Mono in the chrome). **Quest** looks like a role-playing
character sheet: cream paper, dark green title bands and a gold line inside each frame. **Neon Concrete** uses straight black frames
with indigo, yellow, cyan and pink blocks; **Chalkboard** is a dark theme with neon code colors.

> The editor surface is `#e9e9e8` in all four classic themes on purpose: the syntax palette is
> shared by them, so a light editor keeps the code readable regardless of
> the chrome around it. The console's output area paints the very same constant
> (`kEditorBackgroundColor`), so both panes are one near-white surface.

### Design Rules
- **NO rounded corners** (`BorderRadius.zero`) — internal widgets only
- **2px borders** for 3D raised/sunken effects
- **No gradients, no transparency**
- **Dense spacing** (4-8px padding)
- **Fonts:** Arial for UI; code uses Fira Code (default), Menlo, Monaco, Recursive Mono Casual Liga Comic Mono or CMU Typewriter Text — see
  [Fonts and licensing](#-fonts-and-licensing)
- **Button height:** 22px (fixed)
- **Colors come from ThemeService** — never hardcoded

## 📱 Platform Support

| Platform | Status | Notes |
|---|:---:|---|
| 🖥️ macOS | ✅ Released | macOS 12+ (Monterey or later), Apple Silicon for ARM64 assembly — v2.0.0 · [download the DMG](https://github.com/moradzadeh67/classic-code-editor/releases/latest) |
| 🪟 Windows | 🔜 Planned | Next major target (v1.x) |
| 🐧 Linux | 🔜 Planned | After Windows |
| 📱 iOS / Android | ❌ Not planned | An IDE needs a keyboard and a real shell |
| 🌐 Web | ❌ Not planned | Requires a backend — out of scope |

> **Note:** This app spawns external processes (`dart`, `python3`, `clang`, `lldb`). The macOS App Sandbox is **disabled** (`com.apple.security.app-sandbox = false`) to allow `Process.start`, and the bundle declares `com.apple.security.files.user-selected.read-write` so the native file and folder dialogs may open.

## 🔒 Privacy & Security

> [!IMPORTANT]
> - **Local only.** No accounts, no analytics, no crash reporting, no backend. Your code, file names and terminal output never leave your machine.
> - **Local processes.** Running, debugging and the language server all start processes on *your* machine; the VM Service connection is bound to `localhost`.
> - **Sandbox disabled by design.** An IDE must be able to spawn compilers, debuggers and shells, so `com.apple.security.app-sandbox = false`. The one file entitlement (`com.apple.security.files.user-selected.read-write`) only unlocks the Open/Save panels — it grants nothing beyond what you pick in them. The app has the same file access as any normal unsigned macOS app — only run code you trust.
> - **No secrets in this repository**, and the app needs none.

Details: [docs/PRIVACY.md](docs/PRIVACY.md) · Vulnerability reports: [SECURITY.md](SECURITY.md).

## 🚀 Installation

### Download Pre-built Release

1. Download the latest `.dmg` (`Classic.Code.Editor-2.0.0+15.dmg` — GitHub turns the spaces in the built
   name into dots) from [Releases](https://github.com/moradzadeh67/classic-code-editor/releases/latest)
2. Open the `.dmg` and drag `Classic Code Editor.app` to `Applications`
3. **First launch (Gatekeeper):** the app is not notarized, so macOS blocks it — click **Done** on the dialog, then open **System Settings → Privacy & Security → Open Anyway** ([Apple: Safely open apps on your Mac](https://support.apple.com/en-us/102445))
4. **Or skip the dialog from a terminal** — the quarantine flag is the only thing macOS is enforcing, so removing it once is enough:

```bash
xattr -dr com.apple.quarantine "/Applications/Classic Code Editor.app"
```

### Build from Source

```bash
# Clone
git clone https://github.com/moradzadeh67/classic-code-editor.git
cd classic-code-editor

# Install dependencies
flutter pub get

# Run
flutter run -d macos

# Build release
flutter build macos --release
```

### System Requirements

- macOS 12+ (Monterey or later), **Universal** (Intel and Apple Silicon Macs); ARM64 Assembly run/debug requires Apple Silicon (arm64)
- Dart SDK (bundled with Flutter — used at runtime for executing Dart code)
- Python 3 (for running Python code)
- Clang (for running C/C++ code — comes with Xcode Command Line Tools)
- LLDB (for debugging C/C++ code — ships with the Xcode Command Line Tools)
- The same `clang` / `lldb` pair assembles and debugs `.s` files
  (`clang -g -arch arm64`); on an Intel Mac the app refuses with a clear message

### Optional language servers (LSP)

Nothing is installed automatically. The editor looks for these binaries at
start-up (per file type) and prints an install hint to the Console when one is
missing; until then the built-in offline completion and `dart analyze` fallback
keep working.

| Language | Server (in order) | Install |
|---|---|---|
| Dart | `dart language-server` | ships with the Dart SDK |
| C / C++ | `clangd` | `xcode-select --install` (ships `/usr/bin/clangd`) or `brew install llvm` |
| Python | `pyright-langserver` → `pylsp` | `npm install -g pyright` or `python3 -m pip install python-lsp-server` |

On the first C/C++ file the editor creates a `compile_flags.txt` in the project
directory (with `-isysroot` and `$(xcrun --show-sdk-path)` on separate lines — the
file has one argument per line and **no comment syntax**) so clangd can see the
macOS SDK headers. An existing `compile_flags.txt` is **never** overwritten —
yours wins; only a file this app generated in its old broken format is repaired.

## ⚠️ Known Limitations

- **Unsigned / not notarized** — Gatekeeper blocks the first launch until you choose *Open Anyway*.
- **Replacing a saved file's content with another language is not re-detected** — the extension of the opened
  file wins (Run, colors and the language logo). Workaround: pick the language in the toolbar dropdown instead of
  `Auto`, or use *Save As* with the right extension. Tracked as TASK-054.
- **External toolchain required** — running and debugging needs `dart`, `python3`, `clang` and `lldb` on your `PATH`; without them the editor still works but Run/Debug fails with a clear message.
- **Language servers are optional** — C/C++ needs `clangd` and Python needs
  `pyright` or `pylsp`; without them the editor falls back to offline completion
  and says so in the Console (Dart works out of the box).
- **Assembly support is Apple-Silicon only** — `.s` files are assembled with
  `clang -g -arch arm64`, so Run/Debug reports that ARM64 needs an arm64 macOS
  host instead of silently producing an Intel binary.
- **macOS only** — Windows and Linux are planned; iOS/Android/Web are out of scope for an IDE.
- **Not sandboxed** — see [Privacy & Security](#-privacy--security) for why.

## ❓ Troubleshooting & FAQ

<details>
<summary><b>1. macOS says the app "can't be opened because Apple cannot check it for malicious software".</b></summary>

The DMG is unsigned. Click **Done** on the dialog, then open **System Settings → Privacy & Security**,
scroll to the security section and choose **Open Anyway** for *Classic Code Editor*. You only need to do
this once. See [Apple's guide](https://support.apple.com/en-us/102445).

If you prefer the terminal, one command does the same thing (it removes the download's quarantine flag,
which is what macOS is enforcing):

```bash
xattr -dr com.apple.quarantine "/Applications/Classic Code Editor.app"
```
</details>

<details>
<summary><b>2. Run / Debug does nothing or reports a missing tool.</b></summary>

Install the toolchain: Xcode Command Line Tools give you `clang` and `lldb`
(`xcode-select --install`); Python 3 comes from python.org, Homebrew or Xcode; `dart` is used at runtime
for Dart programs. Verify with `which dart python3 clang lldb` in a terminal.
</details>

<details>
<summary><b>3. The status bar says "LSP: Disconnected".</b></summary>

The language server starts when a Dart file is open. Open a `.dart` file from *File → Open* and give it a
moment; if it stays disconnected, make sure `dart` is on `PATH` (the app spawns `dart language-server`).
When the app is launched from Finder or Launchpad it inherits launchd's minimal `PATH`, so `dart` (kept in
the Flutter SDK) can be invisible; since v1.6.1 the app resolves it through your login shell and the common
install locations, and the segment's tooltip lists every location it tried. If it still cannot find `dart`,
run `xcode-select --install` or add the Flutter SDK's `bin` to your `PATH`.
</details>

<details>
<summary><b>3b. Autocomplete is empty, or Open File / Open Folder does nothing.</b></summary>

Both were defects of builds before **v1.6.1** and are fixed there: the language servers are now rooted at
the project folder (not `/`), and the Open/Save panels carry the `files.user-selected.read-write`
entitlement. If completion still looks empty, open the project with *File → Open Folder* first so the Dart
server can see the package context, then check that the status bar reads `LSP: Connected` (hover it for the
reason it is not). Get the latest build from [Releases](https://github.com/moradzadeh67/classic-code-editor/releases/latest).
</details>

<details>
<summary><b>4. Why does everything look like Windows 95/98?</b></summary>

That is the point. The retro design system uses **2px raised/sunken borders, zero rounded corners, no
gradients and no transparency**, and the four classic themes are colour-matched to Visual C++ 6.0, Borland Delphi,
Visual Basic 6.0 and Turbo Pascal 7.0. See [Retro Design System](#-retro-design-system).
</details>

<details>
<summary><b>5. How do I change the theme?</b></summary>

Use the **Theme ▾** button at the right end of the toolbar, or **View > Theme...**. The choice is saved to
`theme_settings.json` in the app's Application Support folder.
</details>

<details>
<summary><b>6. How do I change the editor font?</b></summary>

**View → Font** offers Fira Code (default), Menlo, Monaco, Recursive Mono Casual, Liga Comic Mono and CMU Typewriter Text; the choice is saved in
`editor_settings.json` and applies to the code and the gutter line numbers. See
[Fonts and licensing](#-fonts-and-licensing).
</details>

## 💻 Development Environment

This project is actively developed and tested using:

- **Hardware:** MacBook Pro (Apple M3 Pro)
- **OS:** macOS 27.3
- **IDE:** VS Code / Android Studio
- **Xcode:** 27.0
- **Flutter:** 3.50.0 (stable)
- **Dart SDK:** 3.14.0

### Requirements

- Dart SDK: `^3.13.2`
- macOS 12+ (Monterey or later)
- Xcode Command Line Tools (for `clang` and `lldb`)

## 🗺️ Roadmap

- [x] Phase 01 — Project Skeleton
- [x] Phase 02 — Retro UI Design System
- [x] Phase 03 — IDE Shell
- [x] Phase 04 — Code Editor
- [x] Phase 05 — Dart Runner
- [x] Phase 06 — Console
- [x] Phase 07 — File Management
- [x] Phase 08 — Tabs & Projects
- [x] Phase 09 — Dart Analyzer (Static)
- [x] Phase 10 — Dart LSP (Real-time)
- [x] Phase 11 — IDE Intelligence (Autocomplete, Hover)
- [x] Phase 12 — Terminal
- [x] Phase 13 — Debugger
- [x] Phase 14 — Multi-Language Support
- [x] Phase 15 — Multi-Language Debugging
- [x] Phase 16 — Debugger Hardening & Test Coverage
- [x] Phase 17 — Release Smoke Gate
- [x] Phase 18 — Editor Zoom & Gutter Metrics
- [x] Phase 19 — ARM64 Assembly, Turbo Pascal theme & editor UX
- [x] Phase 23 — Language servers for C/C++ (`clangd`) and Python (`pyright`/`pylsp`)
- [x] Phase 24 — Completion, documentation panel, File Explorer, per-tab language, Finder launch fixes & Colorful palette
- [x] Phase 25 — v1.5.0 README media & test de-flaking
- [x] Phase 26 — Git in the IDE (status bar, Source Control, commit/push/pull)
- [x] Phase 27 — v1.6.0 release, Finder-launch completion, file dialogs
- [x] Phase 28 — v1.6.1 maintenance release (gate, docs, DMG)
- [x] v2.0.0 — Music player, five new themes, chip memory, richer C/C++ debugging, Find / Replace
  and your own shortcuts
- [ ] On-device ML for code suggestions

See [ROADMAP.md](ROADMAP.md) for the canonical phase list and
[docs/PHASE_DETAILS.md](docs/PHASE_DETAILS.md) for per-phase scope.

## 🛠️ Technical Decisions

Every technical choice was made with simplicity, performance, and authenticity in mind:

- **Flutter Desktop for macOS:** The only way to get a native macOS app with a single Dart codebase.
- **Service-oriented architecture:** All business logic lives in `lib/services/`. UI widgets never call Process or the Dart SDK directly — they observe services via ChangeNotifier.
- **BaseDebugger + DebuggerFactory:** A single abstract debugger surface lets `DebuggerFactory` map a language to the right engine, so adding a language never touches the UI.
- **Hand-rolled Dart VM Service client:** The VM Service speaks JSON-RPC over a WebSocket; `VmServiceClient` wraps `dart:io`'s `WebSocket`, avoiding a new package while giving real breakpoints, stepping and call stacks.
- **LSP over JSON-RPC:** Connects to the official Dart language server via stdio, giving real diagnostics, autocomplete, and hover.
- **flutter_code_editor over custom:** Building a code editor from scratch is a project on its own — we layer syntax highlighting via `highlight`.
- **macOS App Sandbox disabled:** Required because the app spawns external processes.
- **No rounded corners:** Authentic to the 90s aesthetic.

## 🤖 Development Approach

This project was built with a **phase-gated, specification-first workflow**: the scope of each
phase was written before implementation, the file structure and coding rules were fixed up front
(`AGENTS.md`, `ARCHITECTURE.md`), and nothing moved forward without explicit approval.

Implementation was carried out by **AI coding agents** operating under those written rules — they
implement, run the checks, and report back for review. Architecture, scope, and the final call
stayed with me. This is honest AI-assisted development: agents accelerate the work, humans own
the design.

## 🤝 Contributing

Contributions, issues, and feature requests are welcome! Feel free to check the
[issues page](https://github.com/moradzadeh67/classic-code-editor/issues). Please read
[CONTRIBUTING.md](CONTRIBUTING.md) for guidelines on how to get started.
Security problems: please **do not** open a public issue — see [SECURITY.md](SECURITY.md).
Release history: [CHANGELOG.md](CHANGELOG.md).

## 🔤 Fonts and licensing

The editor offers six faces (`View > Font`). All, including CMU Typewriter Text (a typewriter face), are monospace, so the gutter
measures one character advance and stays aligned with the code. Recursive, Liga
Comic Mono and Fira Code render their programming ligatures (`=>`, `!=`, `->`,
`>=` ...); Menlo and Monaco keep every character separate.

| Font | Source | License |
|---|---|---|
| **Menlo** | macOS system font (glyph fallback) | Bundled with macOS, not redistributed by this app |
| **Monaco** | macOS system font | Bundled with macOS, not redistributed by this app |
| **Recursive Mono Casual** | Bundled in `assets/fonts/` (static faces) | SIL Open Font License 1.1 |
| **Liga Comic Mono** (also the Tux messages) | Bundled in `assets/fonts/LigaComicMono{,-Bold}.ttf`, from [wayou/comic-mono-font](https://github.com/wayou/comic-mono-font) | MIT, ligature glyphs from Fira Code (`assets/fonts/LICENSE_LIGA_COMIC_MONO.txt`) |
| **Fira Code** (default) | Bundled in `assets/fonts/FiraCode-{Regular,Bold}.ttf`, from [tonsky/FiraCode](https://github.com/tonsky/FiraCode) | SIL Open Font License 1.1 (`assets/fonts/LICENSE_FIRA_CODE.txt`) |
| **CMU Typewriter Text** (also the music player lettering) | Bundled in `assets/fonts/cmunt{t,b,x}.ttf` and `cmunit.ttf`, Computer Modern Unicode 0.7.0 | SIL Open Font License 1.1 (`assets/fonts/LICENSE_CMU_TYPEWRITER.txt`) |

Liga Comic Mono and Fira Code ship Regular and Bold only, to keep the app small;
comments are drawn with a synthesized italic.

Monaco ships no real bold or italic (macOS synthesizes both), so bold keywords look
heavier and less crisp than in Menlo. Its row height no longer follows the
fallback font of a Persian glyph because the strut is forced for every family.

The four bundled Recursive faces (`RecursiveMonoCslSt-{Regular,Bold,Italic,
BdItalic}.ttf`, Mono Casual Static) are declared under the family alias
`RecursiveMonoCasual`, so the lookup never depends on a font installed on the
host. The full license text ships with them as
[`assets/fonts/OFL.txt`](assets/fonts/OFL.txt), is bundled in the app as an asset, and is also in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Recursive is © 2020 The Recursive Project Authors
(<https://github.com/arrowtype/recursive>), licensed under the SIL Open Font
License, Version 1.1.

The Tux Status Monitor writes its messages in Liga Comic Mono (above) and bundles
one more third-party asset, with its license next to the files and in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md):

| Asset | Files | License |
|---|---|---|
| **Tux sprites**, adapted from SuperTux | `assets/tux_states/*.gif` | GPL-3.0 / CC BY-SA (`assets/tux_states/LICENSE_TUX.txt`) |

The six Tux sounds in `assets/tux_sounds/` are original works of this project
(synthesized from sine and square waves) under its MIT license. The sprite and
font credits are also shown on *Help > About*.

## 🙏 Credits & Attribution

Built on top of [Flutter](https://flutter.dev), 
[flutter_code_editor](https://pub.dev/packages/flutter_code_editor), 
[highlight](https://pub.dev/packages/highlight), 
the [Dart Language Server](https://github.com/dart-lang/sdk/tree/main/pkg/analysis_server), 
the [Dart VM Service](https://github.com/dart-lang/sdk/tree/main/pkg/vm_service), 
and [LLDB](https://lldb.llvm.org/). 
Editor fonts: [Recursive](https://github.com/arrowtype/recursive) (SIL OFL 1.1),
[Fira Code](https://github.com/tonsky/FiraCode) (SIL OFL 1.1) and
[Liga Comic Mono](https://github.com/wayou/comic-mono-font) (MIT; based on
[Comic Mono](https://github.com/dtinth/comic-mono-font) by dtinth and Comic Shanns
by Shannon Miwa, ligatures from Fira Code), plus the macOS system faces Menlo and
Monaco.
Tux Status Monitor: Tux sprites adapted from [SuperTux](https://www.supertux.org)
(Tux created by Larry Ewing; GPL-3.0 / CC BY-SA, not endorsed by the SuperTux
project); its messages use Liga Comic Mono.
Design inspired by Visual C++ 6.0, Borland Delphi, and Visual Basic 6.0.

## 📄 License

This project is licensed under the MIT License — see the [LICENSE](LICENSE) file for details.

Copyright © 2026 Mohammadreza Moradzadeh ([@moradzadeh67](https://github.com/moradzadeh67))
