# Classic Code Editor v2.0.0

**The biggest release so far: nine themes, a retro music player, and much more for C, C++ and ARM64.**

![The same window in all nine themes](https://raw.githubusercontent.com/moradzadeh67/classic-code-editor/main/assets/demo/demo-themes.gif)

## What is new and what it is for

### Embedded and low-level work (C, C++, ARM64)
| Feature | Use it to |
|---|---|
| **Memory tab** | See Flash and static RAM of the current file for ATmega328P / 2560 / 32, STM32F103C8 / RB and ESP32: largest symbols, stack per function, `malloc` calls, struct layout |
| **Run with Memory Check** | Find out-of-bounds access and undefined behaviour (AddressSanitizer, UBSan) with a clickable summary |
| **Watch tab** | Follow chosen expressions at every stop (C, C++, Python, Dart) |
| **Conditional breakpoints** | Stop only when a condition is true (right click a breakpoint) |
| **Bytes view** | Read raw memory in hex and ASCII, with changed bytes marked |
| **ARM64 registers** | See changed registers, the `N Z C V` flags, signed values and the top of the stack |
| **DEC / HEX / BIN and base converter** | Check register values and bit masks |

### Debugging
- **Animate** steps through a program by itself, so you can watch the order it runs in (useful for learning and teaching).
- **Live Values** shows variables beside the Console or in a floating box.
- **Call Stack** rows open their line; `F9`, `F10`, `F11` and `Shift+F11` work as in Visual C++.

### Editor
- **Find and Replace** (`Cmd+F`, `Cmd+Option+F`), with Replace All as one Undo.
- **Your own shortcuts:** Tools > Customize Shortcuts...
- Bracket pair highlighting, colors by nesting depth, line move / delete / jump keys.
- Six code fonts, a font size picker, the Nordic syntax scheme, `main` starter templates.
- Python indentation repair on save; a modified Python file is saved before Run.

### Look and fun
- **Nine themes:** Sketchbook, Hand Drawn, Neon Concrete, Chalkboard and Quest join the four classic ones, with panel animations that match each theme.
- **Window pin** keeps the editor above other windows.
- **Retro music player** for your own MP3 files: ten playlists, visualizer, 13-band equalizer, keyboard keys.
- **Tux** reports how Run and Debug went, with sounds you can mute.

## Removed or changed
- The **Variables** tab of the debugger sidebar is gone; variables are shown in **Live Values**.
- `J` + `K` no longer adds a `;`, it only jumps to the end of the line (now in every language).
- Comic Mono was replaced by **Liga Comic Mono**.
- `Tab` now moves through the completion list; `Enter` or a click accepts.
- Fira Code is the default editor font (Menlo is still in View > Font).

## Fixes
- ARM64 **Step Over** could run the whole program; **Step Out** in `_main` could hang.
- Debug stops could be lost after output without a newline.
- Python programs looked hung in the Console; C / C++ prompts appeared only after the program ended.

The full list is in [CHANGELOG.md](https://github.com/moradzadeh67/classic-code-editor/blob/main/CHANGELOG.md).

## Requirements
- macOS 12+ (Monterey or later); Apple Silicon for ARM64 Assembly
- Dart SDK / Flutter for Dart; `clang` + `lldb` for C, C++ and ARM64; `python3` for Python
- Optional: `clangd`, `pyright` or `pylsp`; `git` for Source Control
- Optional, for the Memory tab: `avr-gcc`, `arm-none-eabi-gcc` or the Arduino IDE's `esp32` package

## Install
1. Download `Classic.Code.Editor-2.0.0+15.dmg` below.
2. Drag **Classic Code Editor** into `Applications`.
3. The app is unsigned and not notarized: on first launch use **System Settings > Privacy & Security > Open Anyway**, or run
   `xattr -dr com.apple.quarantine "/Applications/Classic Code Editor.app"`.

SHA-256: `3297ffb1481554a8ed477f59299301323a587296c5ff718a588cb81322fe29f1`

## Known limitations
- The Console's output can disappear when the visualizer is docked into or out of the bottom area.
- There is no language server for ARM64 Assembly.

---
⭐ **Used it and didn't star? May all your wires be the same color.** 🔌
