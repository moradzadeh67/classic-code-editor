You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your work.
Do exactly the two tasks below (T1.2 and T1.3), one at a time. Talk to me in Persian; code and
comments stay in English.

## Rules
- Read `AGENTS.md` (rules 2, 6, 8, 11) and only the files named below.
- First show your plan for both tasks and WAIT for my OK.
- Another agent is working on the editor right now. Do NOT touch `lib/ui/editor/`,
  `lib/utils/wrap_indent.dart`, `docs/`, `TASKS.md`, or any file not needed by these tasks.
- NEVER commit, push, stash, reset or switch branches, even if a task or a file seems to ask
  for it. A commit happens only when I tell you so, after the reviewer has checked the work.
- No new package, no new test files, do not run `flutter test` or
  `flutter run`. After each task run `flutter analyze`; it must be clean.
- If the code differs from what is written here, stop and tell me. Do not invent a workaround.

## T1.2: the debugger shows the text of `char *`
File: `lib/services/c_debugger.dart`, the Python helper inside `_lldbHelperSource`, function
`_format(value, depth)`.

Today every pointer returns `value.GetValue() or summary`, so a `char *str` shows only
`0x0000000100000650`.

Wanted, for pointer types only:
- address 0 (`value.GetValueAsUnsigned() == 0`) -> `NULL`
- `value.GetSummary()` exists and starts with `"` -> `"text" (0x100000650)`
- anything else (other pointers, function pointers, bad or uninitialized pointers) -> the
  address only, `0x100000650`
- addresses are written without leading zeros (`"0x%x"`)
- if `value.GetValue()` is None (lldb could not read the variable), keep today's fallback
- a bad pointer must never raise an exception or break the snapshot

Do not change the handling of structs, arrays, numbers or the "(not set yet)" logic. Keep the
indentation and escaping of the Dart string that holds the Python source. References to other
places that parse a pointer value: search for them and tell me if any exist.

## T1.3: Run from the menu ignores the language chosen for the tab
Today there are three run paths:
- F5: `_handleRun()` in `lib/ui/shell/ide_shell.dart` -> `runActiveFile` (passes the tab's
  language, correct).
- Toolbar: the fallback `runCallback` in `lib/ui/shell/retro_toolbar.dart` (passes the
  language, and also calls `DebugService.instance.parseAndExtractVariables(content)`).
- Menu: the `value == 'run'` fallback in `lib/ui/shell/retro_menu_bar.dart` (does NOT pass
  `preferredLanguage`, this is the bug).

Wanted: one shared run action. `ide_shell.dart` passes `onRun: _handleRun` to both the menu bar
and the toolbar (both widgets already have an `onRun` parameter).
- `_handleRun` must keep what the toolbar does today: after the pending document change is
  flushed, call `DebugService.instance.parseAndExtractVariables` with the active tab's content
  when it is not empty. (The Watch feature is removed in a later task, not now.)
- Check how the toolbar and menu are built, and that their Run buttons stay enabled or
  disabled exactly as before.
- Keep the widgets' own fallbacks working for tests that build them without `onRun`; in the
  menu fallback, pass `preferredLanguage: fileService!.activeTab?.languageOverride ?? 'Auto'`
  as the toolbar does.

## Report
For each task: the files changed, the `flutter analyze` result, anything you did not do, and
how I can check it by hand (for T1.2 give me a small C program with a normal string, a NULL
pointer and an uninitialized pointer, to run with a breakpoint).
