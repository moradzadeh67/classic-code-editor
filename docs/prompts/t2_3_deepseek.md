You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Do ONLY task T2.3. The plan is already approved: do not wait for an OK, just do it.
Code and comments are English. End with a short report.

## Rules
- Read `AGENTS.md`, section T2.3 (and T2.4, for context) of `docs/EMBEDDED_DEBUG_PLAN.md`,
  `lib/services/theme_service.dart`, `lib/ui/retro/retro_border.dart`,
  `lib/ui/retro/retro_colors.dart`, and the panel files only to see which roles they need.
- NEVER commit, push, stash, reset, checkout or switch branches. NEVER touch `windows/`,
  `CHANGES_FOR_GIT.txt`, `TASKS.md`, `docs/`. No new package.
- Do NOT change any panel yet (that is T2.4).

## T2.3
Create `lib/ui/retro/panel_text.dart`, the only place for panel text styles:

| Role | Font | Size |
|---|---|---|
| Panel title | Arial bold | 13 |
| List row, label, button | Arial | 13 |
| Column header | Arial bold | 12 |
| Secondary text, hints | Arial | 12 |
| Code and values | Menlo | `EditorSettingsService.instance.consoleFontSize`, never under 12 |

- Also expose there the metrics: minimum row height 22, title bar height 24, and the title bar
  fill color.
- Colors come from `ThemeService` (current theme at call time; the styles are getters or
  methods, never cached or const). No `alpha` fading, no `Colors.*`.
- Secondary text is a theme color: add it to `ThemeColorsData` for all nine themes (visibly
  dimmer than `text` where possible, but at least 4.5:1 on `panel` AND `highlight`).
- Error text in panels uses the theme's `error`. If a theme's `error` is below 4.5:1 on its
  `panel`, do not change the `error` field (other widgets use it): add a panel error color.
- Also add to `ThemeService` the colors the Terminal panel needs on its black background
  (normal output, prompt, error), each at least 4.5:1 on 0xFF000000 and 0xFF141414.
- One new test is allowed: `test/ui/retro/panel_text_contrast_test.dart`. For every
  `ThemeType` it computes the WCAG contrast of title (on the title bar fill), body, column
  header, secondary, error and value colors on the backgrounds they are used on. Keep it short.

Then run `flutter analyze` (must be clean) and that one test. Report what you ran and the
results, and the chosen colors per theme.
