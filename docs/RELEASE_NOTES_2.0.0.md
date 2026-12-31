# Classic Code Editor — v2.0.0 release notes

**The biggest release so far: nine themes, a retro music player, and much more for C, C++ and ARM64.**

## Highlights

- **Nine themes.** Sketchbook, Hand Drawn, Neon Concrete, Chalkboard and Quest join the four classic
  ones, with panel animations that match each theme.
- **Retro music player** for your MP3 files: playlists, visualizer, 13-band equalizer and keyboard keys.
- **Embedded C and C++:** a Memory tab for ATmega, STM32 and ESP32, Run with Memory Check, a Watch
  tab, conditional breakpoints, a Bytes view and a base converter.
- **ARM64:** clearer registers and flags, a Bytes view, and Step Over / Step Out fixed.
- **Editor:** Find and Replace, your own shortcuts, bracket pairs, line editing keys and six code fonts.
- **Tux** reports Run and Debug results, with sounds you can mute.
- **Animate** walks through a program line by line while Live Values updates.

The full list is in [CHANGELOG.md](../CHANGELOG.md).

## Requirements

- macOS 12+ (Monterey or later); Apple Silicon for ARM64 Assembly
- Dart SDK / Flutter for Dart; `clang` + `lldb` for C/C++ and ARM64; `python3` for Python
- Optional: `clangd`, `pyright` or `pylsp`; `git` for Source Control
- Optional, for the Memory tab: `avr-gcc`, `arm-none-eabi-gcc` or the Arduino IDE's `esp32` package

## Known limitations

- The Console's output can disappear when the visualizer is docked into or out of the bottom area.
- There is no language server for ARM64 Assembly.
- The build is unsigned and not notarized: first launch needs **System Settings → Privacy & Security →
  Open Anyway**, or
  `xattr -dr com.apple.quarantine "/Applications/Classic Code Editor.app"`.

## Verification

- `flutter analyze` — clean.
- `flutter test` — 1093 pass, 35 opt-in real-tool tests skipped.

## Install

1. Download `Classic.Code.Editor-2.0.0+15.dmg` from the release page.
2. Drag **Classic Code Editor** into `Applications`.
3. On first launch use **Open Anyway** (see above).
