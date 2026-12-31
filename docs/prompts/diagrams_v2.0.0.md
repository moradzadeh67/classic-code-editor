# Redraw the three README diagrams for v2.0.0

You are working in the classic_code_editor repository. Follow AGENTS.md. Keep answers short.

## Goal
Redraw these three files for **v2.0.0+15**. Keep their names, their 1520 px width and their
current visual style (colors, cards, soft shadow, arrows). The height may change to fit.

- `assets/diagrams/project-structure.svg`
- `assets/diagrams/architecture-layers.svg`
- `assets/diagrams/data-flow.svg`

## Allowed changes
- The three SVG files above.
- `tool/diagrams/generate.py`: one Python 3 script (standard library only) that writes all
  three SVGs, so the next version needs only a new number, not a redraw by hand.
- A copy of the SVGs and one note in the Obsidian vault (see "Obsidian").
- Nothing else. No git commit or push. No new packages or plugins. Do not touch `windows/` or
  `CHANGES_FOR_GIT.txt`.

## Source of truth
Read, do not guess: `directory-tree.txt` (folder map, updated 2026-12-31), `pubspec.yaml`,
`lib/`, `test/`, `ARCHITECTURE.md`, `README.md`, `CHANGELOG.md`. Where a document disagrees
with the code, the code wins; report the difference.

Leave out of the diagrams: `windows/`, `build/`, hidden folders, `CHANGES_FOR_GIT.txt`.

## Numbers (verify each with a command; if one differs, stop and report)
| Fact | Value |
|---|---|
| Version | `v2.0.0+15` |
| Dart files in `lib/` | 171 |
| models / services / ui / utils | 11 / 41 / 84 / 33 |
| plus in `lib/` root | `main.dart`, `app.dart` |
| Test files (`*_test.dart`) | 140 |
| Tests | 1093 passed, 35 opt-in skipped (run `flutter test`) |
| Themes | 9: VC++ 6.0, Borland Delphi, Visual Basic 6.0, Turbo Pascal 7.0, Sketchbook, Hand Drawn, Neon Concrete, Chalkboard, Quest |
| Languages | 5: Dart, Python, C, C++, ARM64 Assembly |
| Debugger engines | 4: Dart VM Service, Python `sys.settrace`, C/C++ lldb, ARM64 lldb |
| Editor fonts | 6 |

- Write no other version number anywhere (no 1.6.x, no 2.0.3).
- Do **not** show a phase count ("28 phases DONE" is out of date): remove that card and footer text.

## Content that must be new
- `ui/` folders: `fx/` (panel animations), `player/` (music player and visualizer), `memory/`,
  `tux/`, `git/`, `debugger/` (watch, bytes, live values), besides the existing ones.
- Services: music, chip memory, Tux status and sound, shortcuts, window pin, watch, bytes.
- Data flow: add short examples for "Debug a C program" and "Play music" (read the real call
  path in the code first). Native side: `dart`, `python3`, `clang`, `lldb`, `clangd`,
  `pyright`, `git`, `afplay`, and the macOS native channels (music, window pin).

## Layout rules (strict; this failed before)
1. No text may overlap another text, a shape, an arrow or a border.
2. Text stays fully inside its card with at least 12 px padding on every side.
3. At least 16 px between neighbouring cards and groups; 24 px from the canvas edge.
4. Arrows run only through empty space: never across a card or a label.
5. Nothing is cut off by the viewBox.
6. If text does not fit, wrap it or enlarge the card and canvas. Never shrink below 13 px.
7. Plain SVG only: `<text>` for words, no `foreignObject`, no external fonts or images.

`generate.py` must check rules 1, 2, 3 and 5 itself from the boxes it lays out (estimate text
width generously: 0.62 × font size per character, 0.68 for bold) and exit with an error on any
violation.

## Obsidian (required)
Use the **Obsidian app installed on this Mac** (`/Applications/Obsidian.app`) to view the result.

- Vault: `/Users/reza/Documents/Obsidian Vault`, folder `classic-code-editor/`.
- The folder holds the old diagrams: first move them to `classic-code-editor/old-v1.6.2/`
  (delete nothing).
- Copy the three new SVGs there and write `classic-code-editor/diagrams-v2.0.0.md` that embeds
  them (`![[project-structure.svg]]` and so on).
- Open it: `open "obsidian://open?vault=Obsidian%20Vault&file=classic-code-editor%2Fdiagrams-v2.0.0"`
- Look at all three in Obsidian and fix any overlap. If you cannot see images, say so plainly;
  do not claim a visual check you did not make.

## Report
STATUS / CHANGED / VERIFY (the number commands, the script's check result, what you saw in
Obsidian) / NOTES. Then stop.
