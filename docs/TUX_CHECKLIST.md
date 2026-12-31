# Tux status monitor checklist

States: `success`, `syntax_error`, `compile_error`, `runtime_crash`, `warning`, `idle`.
ARM64 tabs hide Tux.

## Run (F5), checked with real clang, python3 and dart on 2026-12-31: all passed

| Case | C | C++ | Python | Dart |
|---|---|---|---|---|
| Program ends with 0 | success | success | success | success |
| Parse error (missing `;`, `}`, quote, indent) | syntax_error | syntax_error | syntax_error | syntax_error |
| Type / name / linker error | compile_error | compile_error | — | compile_error |
| Crash, throw, non-zero exit | runtime_crash | runtime_crash | runtime_crash | runtime_crash |
| Build warning | warning | (same rule) | — | from Diagnostics |
| Stop on an endless loop | idle | (same rule) | idle | idle |

Run with Memory Check (C): overflow and UBSan error are `runtime_crash`, clean is `success`.

## Debug, checked with real lldb, python3 and dart on 2026-12-31

| Case | C / C++ | Python | Dart |
|---|---|---|---|
| Program ends with 0 | success | success | success |
| Syntax error | syntax_error (C) | syntax_error | syntax_error |
| Crash | runtime_crash (segfault) | runtime_crash | runtime_crash |
| Stop | idle | idle | idle |
| `abort()` / `assert` (C) | runtime_crash, shown on the calling line (fixed 2026-12-31) | | |

## In the app, by hand (not covered above)

- [ ] Each state shows its sprite, color and message; `syntax_error` and `runtime_crash` shake
- [ ] A sound plays on a state change; the speaker button mutes it
- [ ] 60 s without typing gives an idle message; typing brings `idle` back
- [ ] No idle message while a program waits for input or is paused in the debugger
- [ ] A result stays for 60 s after a late Run
- [ ] A Dart file with an unused variable runs to `warning`
- [ ] Run > Animate on a crashing C program shows `runtime_crash`
- [ ] ARM64 tab hides Tux; `View > Tux Status Monitor` hides it everywhere
