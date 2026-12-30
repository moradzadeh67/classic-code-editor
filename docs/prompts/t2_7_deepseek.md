You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Do ONLY task T2.7. The plan is already approved: do not wait for an OK, just do it.
Code and comments are English. End with a short report.

## Rules
- Read `AGENTS.md` (rule 11), "Rules for the worker" and section T2.7 of
  `docs/EMBEDDED_DEBUG_PLAN.md`, and only the files below (plus what they directly need).
- NEVER commit, push, stash, reset, checkout or switch branches. NEVER touch `windows/`,
  `CHANGES_FOR_GIT.txt`, `TASKS.md`, `docs/`. No new package. The tree already holds
  uncommitted work of earlier tasks: keep it.

## Files
`lib/services/dart_debugger.dart`, `test/services/dart_debugger_test.dart`;
`lib/utils/vm_service_client.dart` only to read. Formatting may go in a new pure file
`lib/utils/dart_value_format.dart`.

## Design
1. After `getStack`, fetch the content of `InstanceRef`s with `getObject`
   (`isolateId`, `objectId`): `List`/`Set` -> `[1, 2, 3]` / `{1, 2}`, `Map` -> `{a: 1}`, at
   most 16 entries then `...` (pass `count` so a huge list is not transferred; typed data
   lists count too). Own objects: `Point {x: 1, y: 2}`, ONE level deep: a field or element that
   is itself a collection or object shows only its class name. Strings in quotes, at most 200
   characters (handle `valueAsStringIsTruncated`); this holds for top-level strings too.
   Numbers, bools and null stay as today.
2. Sentinel values (not initialized, optimized out; `type` is `Sentinel` or `@Sentinel`):
   `(not set yet)`.
3. Read the values BEFORE the pause is published, so Animate shows line and values together:
   state, paused line, variables and call stack change in one notification. Give each stop a
   sequence number and drop answers of an older stop; a resume, stop, exit or dispose also
   makes pending answers stale. If fetching takes over 300 ms, publish what is there (class
   name for the rest). A late answer of the SAME stop may be ignored. A failing `getObject`
   never throws and never blocks the pause. Fetch in parallel, not one by one.
4. `applyStackSnapshot` stays usable by the existing tests (synchronous, no VM). Make the
   fetching testable with an injected `getObject` function.
5. Live Values marks a variable as changed by comparing value strings between stops, so the
   same data must always format the same way (no object ids or hashes in the text).

## Tests and checks
Add a few tests to `dart_debugger_test.dart` that format recorded VM Service JSON (list over 16,
map, object, string, sentinel, stale stop). Do NOT spawn a real process in the suite. Run
`flutter analyze` (clean), `dart format` on the files you changed, and only
`flutter test test/services/dart_debugger_test.dart`. Report files changed, what you ran,
results, anything not done.
