You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Do exactly the task below (T1.6). Talk to me in Persian; code and comments stay in
English.

## Rules
- Read `AGENTS.md` (rules 2, 4, 6, 11) and only the files named below.
- First show your plan and WAIT for my OK.
- NEVER commit, push, stash, reset, checkout or switch branches.
- Do not touch `docs/`, `TASKS.md`, `windows/`, `CHANGES_FOR_GIT.txt`, `lib/ui/`, or any file
  not needed by this task.
- No new package, no new test files, do not run `flutter test` or `flutter run`.
  `flutter analyze` must be clean at the end.
- If the code differs from what is written here, stop and tell me. Do not invent a workaround.

## T1.6: the stop snapshot is lost after output without a newline
Seen in a real C session: `printf("Enter a ,b:")`, then a step, printed
`Enter a ,b:@@BORLAND_SNAP {...}` to the Console. The program's output and the debugger's
protocol share one stdout, so the unfinished prompt and the marker arrive as one line. The
handlers only accept the marker with `startsWith`, so variables, call stack and paused line of
that stop are not updated.

Fix the same pattern in all three handlers:
- `lib/services/c_debugger.dart`, `_onStdoutLine`, `snapshotMarker`
- `lib/services/asm_debugger.dart`, `handleStdoutLine`, `CDebugger.snapshotMarker`
- `lib/services/python_debugger.dart`, `_onStdoutLine`, `pauseMarker`

Wanted:
- Find the FIRST occurrence of the marker anywhere in the line.
- Text before it (if any) goes through the normal handling of that same class, as if it were a
  line of its own, BEFORE the snapshot is handled. So program output reaches the Console and
  lldb chatter such as `(lldb) ` stays hidden.
- Everything after the marker is the JSON payload, as today.
- A line that starts with the marker behaves exactly as today.
- Keep it small. Share a helper only if it makes the three places simpler. Do not change the
  Python code inside the helper strings, and do not touch `lldb_command_queue.dart`.

## Look and report only (do not change)
1. `LldbCommandQueue.handleStdoutChunk` only accepts `@@ACK n` at the start of a line. Can
   unfinished program output glue itself in front of it in practice? Say why or why not.
2. A prompt without a newline stays inside `LineSplitter` until a newline arrives, so it is not
   visible while the program waits in `scanf`. Is that right? What would the smallest fix be?

## Report
Files changed, the `flutter analyze` result, the answers to the two questions, anything you did
not do, and a small C program (with `printf` without `\n` and a `scanf`) with the steps to
check the fix by hand. Do the same for Python in a few lines.
