# Third-party notices

Classic Code Editor is MIT licensed (see [LICENSE](LICENSE)). It bundles the
font files and sprites below; each keeps its own license. The fonts are
redistributed byte-for-byte as published by their authors; the Tux sprites are
adapted (see their section).

---

## Recursive Mono Casual (static faces)

Bundled in [`assets/fonts/`](assets/fonts/):

- `RecursiveMonoCslSt-Regular.ttf`
- `RecursiveMonoCslSt-Bold.ttf`
- `RecursiveMonoCslSt-Italic.ttf`
- `RecursiveMonoCslSt-BdItalic.ttf`

Upstream project: <https://github.com/arrowtype/recursive>
Declared in `pubspec.yaml` under the family alias `RecursiveMonoCasual`.

Copyright 2020 The Recursive Project Authors
(<https://github.com/arrowtype/recursive>)

This Font Software is licensed under the SIL Open Font License, Version 1.1.

The complete, verbatim license text ships unmodified next to the fonts as
[`assets/fonts/OFL.txt`](assets/fonts/OFL.txt) and is also bundled inside the
app as an asset — that file, not this summary, is the authoritative copy.

---

## Menlo and Monaco

Menlo (the last-resort glyph fallback for bundled faces) and Monaco are fonts
bundled with macOS. This
project does **not** redistribute either of them: they are referenced by their
system family names and are only ever used from the host installation, so their
licensing stays with Apple and macOS. No Monaco font file is bundled or shipped
by this project.

---

## Liga Comic Mono (editor font and Tux status monitor messages)

Bundled in [`assets/fonts/`](assets/fonts/):

- `LigaComicMono.ttf`
- `LigaComicMono-Bold.ttf`

Upstream project: <https://github.com/wayou/comic-mono-font> (Comic Mono with
programming ligatures, added with
[Ligaturizer](https://github.com/ToxicFrog/Ligaturizer)). Based on
[Comic Mono](https://github.com/dtinth/comic-mono-font) by dtinth, itself based
on Comic Shanns Mono by Shannon Miwa. Declared in `pubspec.yaml` under the
family alias `LigaComicMono`. The files are redistributed byte-for-byte as
published; the repository's Nerd Font variants are **not** bundled.

Original work Copyright (c) 2018 Shannon Miwa
Modified work Copyright (c) 2019 dtinth

The base glyphs are licensed under the MIT License. The programming ligature
glyphs were copied from Fira Code ("Programming ligatures added by Ilya
Skriblovsky from FiraCode, FiraCode Copyright (c) 2015 by Nikita Prokopov",
from the font's own copyright field), which is licensed under the SIL Open Font
License 1.1 (see the Fira Code section below). Ligaturizer itself is GPL-3.0;
that license covers the tool, not the fonts it produces.

The license text ships next to the fonts as
[`assets/fonts/LICENSE_LIGA_COMIC_MONO.txt`](assets/fonts/LICENSE_LIGA_COMIC_MONO.txt)
(section 1 of the upstream LICENSE, verbatim) and is also bundled inside the
app as an asset; that file is the authoritative copy.

Modified for Classic Code Editor (2026-12-26): in both faces the single glyphs
`= - + < > * ~` were moved onto the vertical axis of the font's own ligatures,
and `=` and `-` were made wider. Ligature glyphs are unchanged.

---

## Fira Code (editor font, default)

Bundled in [`assets/fonts/`](assets/fonts/):

- `FiraCode-Regular.ttf`
- `FiraCode-Bold.ttf`

Upstream project: <https://github.com/tonsky/FiraCode> (version 6.002).
Declared in `pubspec.yaml` under the family alias `FiraCode`. The files are
redistributed byte-for-byte as published.

Copyright 2014-2021 The Fira Code Project Authors
(<https://github.com/tonsky/FiraCode>)

This Font Software is licensed under the SIL Open Font License, Version 1.1.

The complete license text ships next to the fonts as
[`assets/fonts/LICENSE_FIRA_CODE.txt`](assets/fonts/LICENSE_FIRA_CODE.txt) and
is also bundled inside the app as an asset; that file is the authoritative
copy.

---

## Tux status sounds

The six files in [`assets/tux_sounds/`](assets/tux_sounds/) are original works
of this project: they were synthesized from plain sine and square waves with
the Python standard library (`wave`, `math`, `struct`). No third-party
recording or sample was used, so they are covered by this project's MIT
license.

---

## Tux status monitor sprites (SuperTux)

Bundled in [`assets/tux_states/`](assets/tux_states/):

- `idle.gif`, `success.gif`, `syntax_error.gif`, `compile_error.gif`,
  `runtime_crash.gif`, `warning.gif`

These six animated GIFs are **derivative works** of Tux character sprites from
the SuperTux project (<https://github.com/SuperTux/supertux>,
<https://www.supertux.org>), artwork in `data/images/creatures/tux/`. Tux the
penguin was originally created by Larry Ewing; the SuperTux artwork is the work
of the SuperTux team and its contributors (see upstream `data/credits.stxt`).

Changes made: the source sprites were cropped to the head/face, resized to
60x60 pixels with nearest-neighbor sampling, converted to a 255-color indexed
palette with 1-bit transparency, and assembled into looping GIF animations
(250 ms per frame).

License: SuperTux is distributed under the GNU General Public License,
version 3 (GPL-3.0), and most of its data directory, including the artwork, is
also licensed under Creative Commons Attribution-ShareAlike (CC BY-SA). These
adapted sprites are provided under the same GPL-3.0 / CC BY-SA terms. Those
terms apply to the sprite files only, not to the editor's MIT-licensed source
code. Anyone who modifies the sprites must share the result under the same
license.

This asset pack is not endorsed by or affiliated with the SuperTux project.
The app also credits the sprites on Help > About.

The complete notice, including the per-file upstream sources, is shipped next
to the sprites as
[`assets/tux_states/LICENSE_TUX.txt`](assets/tux_states/LICENSE_TUX.txt) and is
bundled into the app with them; that file is the authoritative copy.

---

## Other components

Flutter, `flutter_code_editor`, `highlight`, the Dart Language Server, the Dart
VM Service and LLDB are used under their respective licenses; see
[README > Credits & Attribution](README.md#-credits--attribution).

## CMU Typewriter Text (editor font and music player lettering)

`assets/fonts/cmunt{t,b,x}.ttf` and `cmunit.ttf`, from Computer Modern Unicode
0.7.0, converted by Andrey V. Panov from TeX fonts. Licensed under the SIL Open
Font License 1.1: `assets/fonts/LICENSE_CMU_TYPEWRITER.txt`, shipped inside the
app.

## Colored-pencil artwork (Hand Drawn theme)

The sprites in [`assets/tux_states_pencil/`](assets/tux_states_pencil/) are redrawn
from the SuperTux-derived sprites above and are provided under the same
GPL-3.0 / CC BY-SA terms. The images in [`assets/icons_pencil/`](assets/icons_pencil/)
are pencil-style renderings of the language icons in `assets/icons/`.
