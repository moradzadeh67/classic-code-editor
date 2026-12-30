You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Do ONLY task T1.8. The plan is already approved: do not wait for an OK, just do it.
Code and comments are English. End with a short report.

## Rules
- NEVER commit, push, stash, reset, checkout or switch branches. NEVER touch `windows/`,
  `CHANGES_FOR_GIT.txt`, `TASKS.md`, `docs/`. No new package.
- No empty catch blocks. Do not add tests.

## Bug
A Dart breakpoint set before Debug starts is rejected by the VM (`Isolate must be runnable`).
In `lib/services/dart_debugger.dart`, `_attach` mirrors the breakpoints with
`_registerBreakpoint` before anything waits for the isolate; `_awaitIsolateReady` is only
called later, inside `_installEntryBreakpoint`.

## Fix
- In `_attach`, wait until the isolate is runnable BEFORE mirroring the breakpoints.
- `_awaitIsolateReady` today treats a populated `rootLib` as ready. Check that this really
  implies runnable; the VM `Isolate` object has a `runnable` field and a `PauseStart`
  `pauseEvent`. Make the wait require what `addBreakpointWithScriptUri` needs, without
  breaking the entry breakpoint.
- A breakpoint the VM still rejects must not abort the attach (the entry breakpoint and the
  resume must still happen) and must be reported in the Console with `emitOutput`, not lost
  silently.
- A breakpoint toggled while the session is running must keep working.

## Files
`lib/services/dart_debugger.dart` (and `lib/utils/vm_service_client.dart` only if needed).

## Checks
`flutter analyze` (clean), `dart format` on changed files,
`flutter test test/services/dart_debugger_test.dart`. Report what you ran and the results.
