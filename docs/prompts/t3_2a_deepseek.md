You are a worker on the Flutter macOS project "classic_code_editor". A reviewer checks your
result. Do ONLY the pure number functions described here (first half of T3.2/T3.5). The plan
is already approved: do not wait for an OK, just do it. Code and comments are English.

## Rules
- Read sections T3.2 and T3.5 of `docs/EMBEDDED_DEBUG_PLAN.md`.
- NEVER commit, push, stash, reset, checkout or switch branches. NEVER touch `windows/`,
  `CHANGES_FOR_GIT.txt`, `TASKS.md`, `docs/`. No new package.
- Other workers edit this tree right now: create ONLY `lib/utils/number_format.dart` and
  `test/utils/number_format_test.dart`. No UI, no other file.

## Design
Pure Dart, no Flutter import, all arithmetic with `BigInt` (64-bit unsigned must work).
- Sizes 8, 16, 32, 64 bits; signed or unsigned.
- Format DEC (`165`, `-91`), HEX (`0xA5`), OCT (`0o245`) and BIN (`0b1010_0101`), padded to
  the size of the type (groups of 4 bits in BIN); two's complement for negative numbers.
  Never cut: a value that does not fit the size is an error.
- Parse `165`, `-91`, `0xA5`, `0b1010_0101`, `0o245` (underscores allowed). Define clearly
  what a hex/bin/oct input means for a signed size (a bit pattern: `0xFF` in signed 8 bit is
  -1). Invalid or out of range input returns an error result with a short message, no throw.
- A helper that lists the set bits, and one that lists bits changed between two values.

## Tests and checks
Tests for 8, 16, 32 and 64 bits, signed and unsigned, limits and errors. Run `dart format`,
`flutter analyze` on the two files and that one test. End with a short report that lists the
public API.
