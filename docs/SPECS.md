# Maxon Language Specification Format

This document describes the format for Maxon language specification files.

## Overview

Each language feature must have a spec file in the `specs/` directory that serves as the single source of truth. Spec files contain:

1. **YAML Frontmatter** - Metadata about the feature
2. **Documentation** - User-facing prose and examples, read by people; nothing extracts it
3. **Tests** - Test cases, each a program the harness compiles and checks. The cases whose subject is the
   emitted code (`ir-specs/`, `TargetIr` pins) are not carried by this release; they return in a later release
   (see [Pinning emitted code](#pinning-emitted-code)).

## Spec File Structure

```markdown
---
feature: feature-name
status: stable|experimental|deprecated
keywords: [keyword1, keyword2, ...]
category: category-name
---


## Documentation

User-facing documentation with examples.

## Tests

Executable test cases.
```

## Code Block Format

### Non-Executable Sample Code

For code snippets that demonstrate syntax but are NOT meant to be executed as tests:

```text
var x = abs(-5.5)  // Shows syntax only
var y = 10 + 20    // Not extracted as a test
```

Use `` `text `` blocks for examples that don't need to compile or run.

### Executable Examples (Success)

For code that should compile and run successfully:

```maxon
function main() returns ExitCode
	let x = 10 as ExitCode
	return x
end 'main'
```
```exitcode
10
```

Optionally include stdout and/or stderr output:

```maxon
function main() returns ExitCode
	print("42")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
```

Leaving out the ```` ```exitcode ```` block asserts nothing about the exit code, whereas
leaving out ```` ```stdout ```` asserts the program printed nothing. A case whose subject is ownership (drops,
clones, moves, frozen values, copy-on-write) pins ```` ```exitcode ```` `0`: a crash during teardown, or the leak
gate's exit 99, happens after the last `print` and passes a stdout-only case.

#### Per-target stdout

When a program's stdout differs by target (e.g. `FilePath` prints `\` on
x64-windows but `/` on x64-linux), add a target-qualified `Stdout:<target>`
block beside the bare `stdout` block. The runner holds the test to the block
qualified for the target under test, and every other target to the bare block:
a qualified block never keeps the test off another target, so a test with a
`Stdout:x64-windows` block and no bare one asserts that every other target
prints nothing. `Exitcode:<target>`, `Stderr:<target>`,
`Maxoncstderr:<target>` and `Log-trace:<target>` take the qualifier the same way.

```Stdout:x64-windows
C:\Users\test
```
```Stdout:x64-linux
/home/test
```

Runtime stderr (e.g., a panic's message) can be verified with a `stderr` block:

```maxon
function dangerous(value Count) returns ExitCode
	panic("value {value} is out of range")
end 'dangerous'

function main() returns ExitCode
	return dangerous(300)
end 'main'
```
```exitcode
1
```
```stderr
panic at example.test:2: value 300 is out of range
```

### Pinning emitted code

This compiler's runner reads no `TargetIr`, `RequiredFunctions`, `RequiredData` or `RequiredRdata` block, and `ir-specs/` is
not carried. A case that holds one of those blocks, or carries `<!-- PoisonFreed -->`, is a counted skip whose reason names
the kind (`pins the code the compiler emits, …: left for its feature (RequiredFunctions)`), and its spec file is read as any
other: each is a known kind of block, so none is a parse failure. A claim about the optimized IR of a program is a
`// expect-ir:` line of a program under `tests/ir/` here. The rest of this section describes the format the blocks have in
maxon.

The fences the harness knows are the table of kinds in `maxon-bin/driver/specread.maxon` (`FenceKind`): `exitcode`, `stdout`,
`stderr`, `maxoncstderr` and `log-trace`, which it reads, `mm-trace`, which it skips, and the four above. A
case that opens any other tagged fence, such as ` ```RequiredIR `, is a parse failure naming the file and the line.

Three things pin what the compiler emits:

- **A `TargetIr:<target>` block** holds the Target IR the compiler renders for the case on that lane: every
  function of the case's own source that the build keeps out of line, plus the withheld bodies a
  `RequiredFunctions` block names. It is a gate on
  the lane it names. When the run's lane has a block, a compile that renders different text fails the case
  and the failure shows the first differing line; only the block for the run's own lane is compared. The
  fence is always qualified, and the target is one of `x64-windows`, `x64-linux`, `arm64-macos` or `arm64-linux`: an
  unqualified fence, or one naming another target, is a parse failure. A pin is
  compared against the COMPILE, so a lane this host cannot run (`--target=arm64-macos` on Windows) still
  checks it, and its cases report NOTRUN. A case carrying any `TargetIr` block always compiles and runs on its own. The cases that pin
  emitted code live in `ir-specs/`, and `specs/` pins none.

  The blocks of an inline slab pop, where an asynchronous stop is declined, carry `[async-unsafe]` after their
  labels. A function a stop can land in ends with one `async-unsafe [a, b)` line per code range those blocks
  occupy, the bounds being hexadecimal offsets from the function's start.

- **A `RequiredFunctions` block**, one name per line, which names every function the case's subject lives
  in: a body the Target IR would otherwise withhold — an emitted runtime function, or a `stdlib/` body the
  program reaches — or one of the program's own functions. The compiler keeps a named function out of
  line and refuses a build that does not render every name, so the pin of a named program function shows
  it as an out-of-line build emits it. The block is the one way a case keeps a function in view: its
  program carries no scaffolding to defeat the inliner (a function value, a second call site, recursion,
  `__Raw.ownFrame`). A case whose helper is meant to inline names nothing, and a case whose subject is
  the inliner's own decision about a function leaves that function unnamed.
  `ir-specs/emitted-runtime-body.md` is the subject and the canonical example. It says nothing about the
  run, so it does not count as a block that pins a result: a case carrying it still owes an exit code, a stdout or a
  stderr block.
- **A case of `tests/servers/` over `--emit-ir` or `--emit-ir-function=<name>` output**, which starts the compiler at
  a fixture and reads the printed IR itself. This is where an emitted-code property that must go RED
  belongs.

### Rdata Verification

To verify the exact contents of the `.rdata` section in the compiled PE executable, include a `RequiredRdata` block. This performs an exact match — the concatenated bytes from the typed values must equal the full `.rdata` section contents (trailing zero-padding from PE alignment is trimmed before comparison).

Each line is a typed value:

- `f64 3.14` — 8 bytes, IEEE 754 little-endian double
- `i64 42` — 8 bytes, little-endian int64
- `i64[] 10, 20, 30` — N×8 bytes, consecutive little-endian int64s
- `utf8 "hello world\0"` — variable length, UTF-8 encoded (supports `\0`, `\n`, `\t`, `\\`)

Example:

```maxon
function main() returns ExitCode
	let x = 3.14
	if x == 3.14 'check'
		return 1
	end 'check' else 'other'
		return 0
	end 'other'
end 'main'
```
```exitcode
1
```
```RequiredRdata
f64 3.14
```

The `RequiredRdata` block is optional. When present, the test compiles the source to an executable, reads the `.rdata` PE section, and compares it byte-for-byte against the expected values. This compiler's runner skips a case that carries one (see [Pinning emitted code](#pinning-emitted-code)).

### Data Section Verification

To verify the `.data` section (the image's writable bytes, which hold the runtime's own state), include a `RequiredData` block. Same format as `RequiredRdata`, with additional types:

- `i8 1` — 1 byte, signed int8
- `i16 256` — 2 bytes, little-endian int16
- `i32 42` — 4 bytes, little-endian int32
- `f32 1.5` — 4 bytes, IEEE 754 little-endian float
- `pad 7` — N zero bytes (alignment padding)

Example:

```maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```
```RequiredData
i64 0
```

Note: Globals are sorted largest-first in the data section to minimize alignment padding. A block pins a prefix of the section, so it cannot be empty. This compiler's runner skips a case that carries a `RequiredData` block, as it skips `RequiredRdata`.

### Executable Examples (Compile Errors)

For code that demonstrates compile/parse errors:

```maxon error
function main() returns ExitCode
	let x = "not a number"
	return x + 5
end 'main'
```
```maxoncstderr
error E2004: <fragment>:3:11: Cannot operate on String and int
```

### Multi-File Tests

To test cross-file behavior (e.g., export visibility, multi-file builds), use `// --- file: name.maxon` markers inside a single `maxon` code block:

```maxon
// --- file: lib/helper.maxon
export function helper() returns ExitCode
	return 42
end 'helper'

// --- file: main.maxon
function main() returns ExitCode
	return helper()
end 'main'
```
```exitcode
42
```

When `// --- file:` markers are present, each section is a file of a multi-file project, which the compile holds in memory. Error messages in `maxoncstderr` blocks name the location as `<fragment>:line:column`, whichever file it is in:

```maxon
// --- file: lib/helper.maxon
function privateHelper() returns ExitCode
	return 99
end 'privateHelper'

// --- file: main.maxon
function main() returns ExitCode
	return privateHelper()
end 'main'
```
```maxoncstderr
error E3008: <fragment>:9:10: function 'privateHelper' is not exported
```

When no `// --- file:` markers are present, behavior is unchanged (single-file test).

## Code Block Rules

1. **`text` blocks** are for non-executable sample code
   - NOT extracted as test fragments
   - Used for syntax examples and snippets
   - No output block needed

2. **`maxon` blocks** must be followed by EITHER:
   - `` `exitcode `` + optional `` `stdout `` and/or `` `stderr `` (for successful execution)
   - `` `log-trace `` (debug-stream trace assertion; see below)
   - `` `maxoncstderr `` (for compile/parse errors)

3. **In the Documentation section:** nothing is extracted and nothing is compiled. The runnable region
   begins at the `## Tests` heading, so a `maxon` block above it needs no output block and is never a gate.

4. **In Tests section:**
   - Use `<!-- test: test-name -->` comment before each test
   - Test name is prefixed with spec filename (e.g., `abs.float`)
   - ALL `maxon` blocks in Tests MUST have output blocks

5. **Lint rules.** The runner compiles every case with the lint rules, as `maxon lint` does (see
   [CLI_REFERENCE.md](CLI_REFERENCE.md#commands)), so a case's scaffolding uses every result it computes, reads every
   local it binds and uses every declaration it makes. A library a case gives (a `stdlib-overlay:` section) is audited
   whole, every module of it, against the uses `maxon lint stdlib` counts (its modules' files of tests and the cases staged in
   them), so its modules name each other qualified (`core.OverlayCount`).

## Documentation Examples

Every code example in the **Documentation** section is illustrative: the parser's runnable region starts at
the `## Tests` heading, so a ` ```maxon ` block above it is never extracted, compiled or run, and it needs
no expected-output block.

⚠ **A DOCUMENTATION EXAMPLE IS UNVERIFIED PROSE.** It rots exactly as a comment does, and no gate reports
it. An example a reader is meant to be able to trust belongs under `## Tests`, where the harness runs it.

Prefer ` ```text ` over ` ```maxon ` for pseudo-code, desugarings and intermediate representations, so a
reader can tell at a glance what is not a program.

`maxon fmt` reads a spec file as the harness does: it leaves every block of a case as written, since the
case tests that text, and formats a ` ```maxon ` block that belongs to no case, as in any document. The
gate's layout step (`fmt --check .`) holds the Documentation sections to the layout.

## Test Section

The **Tests** region runs from the `## Tests` heading to the end of the file, and every case in it runs. A
case runs from its marker to the next test marker or `## ` heading. Each test needs:

- **Test marker**: `<!-- test: test-name -->`
- **Maxon code block**: The source code
- **Output block**: Expected results

Optional per-test directives go between the test marker and the case's first fence, one directive per
line. A comment line's body is the text between `<!--` and `-->` with the white space at both ends left out, so
`<!--  test: x -->` and a tab before the `-->` read as `<!-- test: x -->`.
A directive that takes a value is written with its colon (`<!-- Args: -->` is an empty value, `<!-- Args -->` has none and is refused), and a test marker names its case after the colon:

| Directive | Effect |
|-----------|--------|
| `<!-- Args: ... -->` | The argv the compiled program is spawned with, space-separated; a double-quoted run is one argument and may be empty (`""`). Capital `A`, matched exactly |
| `<!-- unsupported-targets: t1, t2 -->` | Exclude the case from the named targets (`x64-windows`, `arm64-macos`, …; comma-separated); it runs on every other target, and is a counted skip, `unsupported on <target>`, on a named one, where its row of `specs/passed.txt` is kept, never LOST. A missing or blank marker excludes nothing; a name that is no target of this compiler, a name listed twice, or a list naming every target is a parse failure |
| `<!-- targets: ... -->` | Retired. The parser refuses it: nothing reads it, so a case carrying it would run everywhere. Spell the lanes that cannot serve the case with `unsupported-targets:` instead |
| `<!-- MmTrace -->` | maxon's memory-manager trace capture (see [mm-trace blocks](#mm-trace-blocks)). Not provided: this compiler has no per-allocation trace, and a case carrying it is skipped with that reason |
| `<!-- LogTrace -->` | The same capture mode for the other family of the debug stream — the events the program writes through `__DebugStream` — compared to a ` ```log-trace ` block. A case selects one family, never both |
| `<!-- AsyncTrace -->` | maxon's `--async-trace` capture of the scheduler's events. The case is compiled on a runtime given `--async-trace`; its ` ```stderr ` block pins the trace's lines, in Go's runtime/trace names (DIFFERENCES.md) |
| `<!-- DebugInfo -->` | Compile this case with debug info on, the way `maxon build` does; every other case compiles with it off |
| `<!-- Bootstrap -->` | Compile this case as a build by a seed does, with `--bootstrap`: `bootstrap(true)` holds in its conditions and `bootstrap(false)` does not, where every other case has the reverse |
| `<!-- PoisonFreed -->` | maxon's `--poison-freed` build of a case that pins Target IR. This runner builds every case with `--poison-freed`; a case carrying the marker pins the code of that build, and is skipped as the `TargetIr` pins are |
| `<!-- network: live -->` | The case opens a socket to a real external host. It is left out of a default run and runs only under `--network`; `live` is the only value |
| `<!-- host: ipv6 -->` | The case needs a capability of the machine it runs on, which no run chooses: `ipv6` is a kernel that binds the IPv6 loopback `::1`. The runner probes for it once, after it has selected the cases and only when one it runs names a capability, where the cases run: a probe program that binds `::1` on port 0 and closes it, started through the run's runner, exits 0 where the host has IPv6 and 1 where it lacks it, and any other end of it stops the run. On a host that lacks it the case is a counted SKIP, `needs a host with IPv6 (host: ipv6), which this host lacks`, and its row of `specs/passed.txt` is kept, never LOST, as a case its target leaves out is. `ipv6` is the only value; any other is a skip of its own, and a listed case that carries one is LOST |
| `<!-- procs: N -->` | Run the program with `MAXON_MAX_PROCS=N` in its environment, pinning the scheduler's processor count; `N` is decimal digits with an optional leading `+`, from 1 to 2147483647, the same values the scheduler honours |
| `<!-- preempt: off -->` | Run the program with `MAXON_PREEMPT=off` in its environment, so the monitor takes no processor from the thread holding it; `off` is the only value |
| `<!-- env: NAME=VALUE -->` | Run the program with `NAME` set to `VALUE` in its environment, on every lane. Repeatable, one variable per line. `NAME` is letters, digits and `_`, not starting with a digit, and is none of the variables the harness sets itself (`MAXON_MAX_PROCS`, `MAXON_PREEMPT`, `MAXON_TRACK_DESCENDANTS`, which it sets on macOS; use `procs` and `preempt` for the first two); `VALUE` is printable text and may be empty. A line with no `=`, a name set twice, or a value holding a control character is a parse failure. `MAXON_HASH_SEED` or `MAXON_HASH_TIER` set here replaces the run's value for this case's program |
| `<!-- stdin: hold -->` / `<!-- stdin: after "<line>" -->` | Give the program a stdin that blocks. `hold` is a pipe nobody ever writes to, so a read blocks for the program's whole life; `after "<line>"` writes one line (`hello`) and closes the pipe once the program's stdout shows `<line>`, so the read blocks and then completes. The line is one non-empty double-quoted run, matched against whole stdout lines exactly. The feed waits on the program's output alone, so the order "the program printed `<line>`, then the read returned" holds by construction; a program that never prints `<line>` keeps a stdin that blocks as `hold`'s does. This compiler's runner feeds `after "<line>"` and skips a case that says `hold`, which feeds nothing and ends only at the deadline. Without the marker stdin is the null device and every read answers at once with EOF, whatever the runner's own standard input is |
| `<!-- runs: alone -->` | Run the case's program with no other case's program running beside it: the harness runs a spec's `alone` cases as a job of their own, after every other job has finished, and starts nothing else while it runs. It is for a program whose peak memory is set by a runtime limit, such as a green thread's stack grown to its 1 GiB maximum; `alone` is the only value |
| `<!-- tier: stdlib -->`, `<!-- tier: stdlib/<module> -->` | Compile the case as library-tier source: its files are staged inside a private copy of `stdlib/`, so the case may name what only sources of the `stdlib/` and `runtime/` the running compiler compiles with and of the `maxon-bin/` of the checkout that built it or pins it as its seed may (`__Builtins`, `.managed`, `__ManagedMemory`, `cstring`; E3185 elsewhere) and sees the unmarked declarations of `stdlib/` that a program outside it cannot (E3008). An unmarked declaration is visible in its declaring directory's subtree, so `stdlib` stages the case at the `stdlib/` root, where it sees the root files' unmarked declarations, and `stdlib/<module>` (for example `stdlib/net/tls`) stages it in that module's directory, where it sees that module's as well as the root files', and compiles with the module's files of tests that are not run by hand, whose helpers it may call (the replay seams of `stdlib/net/tls`); a directory that is no module of the library is a parse failure naming it. `maxon lint` of the library reads such a case as module code, as it reads a file of tests: its uses count as uses of that module's declarations (a seam that only staged cases call is no `E3219`), and nothing of the case is judged. It is for a case whose subject is that surface; a case that only uses one reaches it through the safe standard-library API. The case runs in a program of its own. The directive stages a case only in a spec file below the `specs/` of the compiler's home, which only a checkout's compiler has; in any other `.md` file it is a fault of the file, refused at the directive's line, and no case of the file runs. |
| `<!-- process: own -->` | Accepted and needs nothing: every case compiles and runs in a program of its own. It marks a case that observes state the whole process shares |

A spec file of this repository's `specs/` also carries the lines of the conversion from maxon's specs, which are claimed comment lines like the directives above and which "The spec tests" in [COMPILER.md](COMPILER.md#the-spec-tests) describes: `<!-- skip: reason -->`, `<!-- skip-on: targets: reason -->`, `<!-- manual: reason -->` and `<!-- deadline: reason -->`.

#### Which lanes a case excludes

The `unsupported-targets` marker names the lanes that cannot serve a case, never the ones that can, so a
backend that lands inherits every unmarked case. A case that runs nowhere is fixed or deleted.

A case whose source names a library type that a target's system lacks (the facility rows of
`maxon-bin/backend/targets.tsv`, none at present) is a counted skip on that target before it compiles,
`unsupported on <target>: <why>`; a marker removes the case from a target with the reason `unsupported on <target>`
alone. A marker is for a case that would otherwise go RED — an ISA-specific codegen reading (register pressure,
`.rdata`, emitted symbol names) or a POSIX or Windows shell spelling — and the prose above it states its reason.

#### Blocks

A case holds one block of each kind: one ` ```maxon ` program, one ` ```exitcode `, one each of the portable
` ```stdout `, ` ```stderr ` and ` ```maxoncstderr `, one target-qualified block per target, and one
` ```log-trace ` block (or maxon's ` ```mm-trace `, which a case skipped here carries). ` ```RequiredData `, ` ```RequiredRdata ` and
` ```RequiredFunctions ` blocks accumulate. A fence is three or more backticks after the line's indent, then the
block's tag, which holds no backtick (a line such as ` ```x ``` and more ` is prose with inline code); a block closes on a line holding only as many backticks or more.

Prose blocks, a bare ` ``` ` fence or ` ```text `, are skipped whole wherever they sit in the region, so
a marker or fence quoted inside one reads as prose.

On `arm64-macos`, every image the harness builds carries the `get-task-allow` entitlement in its signature,
which macOS requires of a process before another may take its task port, so a case may sample its own
child. No marker asks for it.

The harness reads a spec strictly. A claim a spec file makes is honoured or refused, and each refusal is a
parse failure naming the file and line, and the run exits 1. It refuses:

- a test marker above `## Tests`, or one with no `-->` of its own;
- a `<!-- … -->` comment line in the region that no directive claims, inside a case or outside any (a
  misspelling, or a marker newer than the parser); the failure lists the directives above;
- two comments on one line, a directive repeated in one case (`env` repeats, once for each variable), a second
  `manual`, `deadline` or `positions` line, or a comment line written after the case's first fence;
- a flag written with a value: `MmTrace`, `LogTrace`, `AsyncTrace`, `DebugInfo`, `Bootstrap` and `PoisonFreed` match by their
  whole body, so `<!-- DebugInfos -->` is a comment line that no directive claims;
- a valued directive with an unrecognized value, an `env` line that sets a variable the harness sets itself, and
  a `tier` that names no directory of the library;
- an `unsupported-targets` or `skip-on` list that names a target twice, names one this compiler does not have, or
  names every one;
- a tagged fence outside any case other than ` ```text `, a case with no ` ```maxon ` block, a second ` ```maxon `
  block, and a case with no block that pins a result (a `TargetIr`, `RequiredFunctions`, `RequiredData` or
  `RequiredRdata` block pins none);
- a result fence of no kind this document names, a second block of a kind the case holds one of, an unqualified
  `TargetIr` fence, and a target-qualified fence naming no target of this compiler;
- a block the file ends inside, and a tagged fence opened inside a block;
- a case whose trace markers and capture blocks name more than one family between them: `<!-- MmTrace -->` and
  `<!-- LogTrace -->`, a marker and a block of another family, or an ` ```mm-trace ` and a ` ```log-trace ` block,
  refused at the marker or block that brings in the second family.

A comment line is one comment, the case's marker as any other. Each refusal names the line of what it refuses, and a
file with several is refused at the earliest of them.

### mm-trace blocks

An ` ```mm-trace ` block, with the `<!-- MmTrace -->` directive that selects the same mode, is maxon's assertion of a
program's memory-management events: heap allocations, reference-count transitions and frees, read from the
`--debugstream` ring under `maxon monitor --filter=mm`. This compiler has no such events: a value has one owner and its
drop is emitted where its scope ends, and the debug stream carries the log family alone (see
[MEMORY_MANAGEMENT.md](MEMORY_MANAGEMENT.md#debugging-memory)). A case that carries the block or the directive is
skipped. What a case about memory pins here is its ` ```exitcode `, since an
executable built with `--count-allocations` (the spec tests are built with it) exits with 99 when a box is still
live after `main`.

A ` ```log-trace ` block asserts the log family the same way: the case's program is built with `--debugstream`, run
under the monitor, and the events it wrote through `__DebugStream` are compared to the block after their timestamps and
depth indentation are stripped.

## Example: Complete Spec File

````markdown
---
feature: abs
status: stable
keywords: [abs, absolute value, math]
category: math-intrinsic
---

## Documentation

# abs

Calculate the absolute value of a number.

**Signature:** `abs(x float) float`

**Example (non-executable syntax):**

```text
let x = -5.5
let y = abs(x)  // Returns 5.5
```

**Example (illustrative — the Documentation section runs nothing):**

```maxon
function main() returns ExitCode
	let x = abs(-5.0)
	return try trunc(x) as ExitCode otherwise 1
end 'main'
```

## Tests

<!-- test: abs.float -->
```maxon
function main() returns ExitCode
	let x = abs(-5.5)
	return try trunc(x) as ExitCode otherwise 1
end 'main'
```
```exitcode
5
```

<!-- test: abs.zero -->
```maxon
function main() returns ExitCode
	return try trunc(abs(0.0)) as ExitCode otherwise 1
end 'main'
```
```exitcode
0
```
````

## Workflow

### Staged files and diagnostic paths

A case compiles from memory: its program, or the files of a multi-file case, are held by the compiler and
nothing is written for the compile. A case with a `// --- stdlib-overlay: <file>` or `// --- runtime-file: <file>` section
compiles against a private copy of the tier it names, made in the run's temporary directory and removed when
its compile ends, so no two cases share one. Like the `tier:` directive, such a section is read only in a spec file below the
`specs/` of the compiler's home; in any other `.md` file it is a fault of the file, refused at the section's line, and no case
of the file runs.
A ```` ```maxoncstderr ```` block names the case's file as `<spec directory>/<spec>/<test>.maxon:<line>:<column>` — for
a case in `specs/arrays.md` named `push`, `<spec directory>/arrays/push.maxon:3:5` — or by the placeholder
`<fragment>:3:5`. Whichever spelling an expectation uses, the harness rewrites it and the compiler's
output to one form before comparing, so the path decides nothing. A multi-file case keeps the directory
prefix of each file ahead of the name (`app/specs/arrays/push.maxon:10:13`).

The block is the compiler's diagnostics exactly, trimmed: the lines `maxon` prints for them in the order it prints them, so the message,
every note and continuation line, the place and the count of errors all match. A text that differs on one target is a block qualified for
it, ` ```Maxoncstderr:<target> `, which holds on that target alone. `maxon spec-test --update-errors` writes the compiler's text into the block of a test that
fails only for its text, one that lists the compiler's codes in order; a block that lists other codes fails and is not rewritten.

### What a case leaves behind

A case's program runs with its working directory in `.spec-run-<space>-<pid>/`, a directory of the run's own
beside the specs directory (the checkout's root, for `specs/`), so a relative path resolves the same way on every lane:
`../bin` names the checkout's `bin/`. Each run names its directory by the tag of its pid space and its own process id,
so a `spec-test` that a case starts has one of its own. A run removes the directories that runs of its pid space whose
process has ended left, and never those of another space (a run under WSL beside one on Windows), and starts
from an empty one of its own. The directory holds what the cases make and nothing else: the run's executables,
tier copies and build cache are in `minimaxon-spec-<space>-<pid>` of the compiler's directory of the temporary directory, which
a run removes at its end and, for runs that have ended, at its start. Every entry still in the run's directory when the run ends is
reported after the summary as `left .spec-run/<name>`, and the run exits 1, as it does when the run cannot remove
one of its own directories. Under `--sanitize` the case's program is built and run again in `.spec-sanitized-<space>-<pid>/`,
beside it at the same depth: a report of the sanitizer ends a run before the case removes what it made,
so that directory is removed at the run's end without naming its entries, and only an entry it cannot remove fails the run.
What it cannot remove of an ended run's is one line on stderr, and changes no exit
code. Removing waits up to about 2 s for an entry another process holds against deletion (on Windows a
process outside the run can hold a program that has just run, or the directory it ran in, for a moment), and gives an
entry that a case denied itself its access back once.

On every native lane a case that leaves a process running FAILS, naming each one as `<pid> <name>`, and
the process is ended. A process's name is certain once its exec has finished, so one that a case started through a shell
(`sh -c "sleep 3600 &"`) may be named for the shell. The harness ends the program's process tree the moment it sees the
program exit, however it ended (`Configuration.endsTreeAtExit`), and names each process it ended; through WSL the
program's launcher ends its Linux tree once it has ended and names each on a stderr line of its own, written in one
write as `@@maxon-spec@@!<pid> <name>`, a tab and the token. The token is `<harness pid>-<serial>`. On macOS the
harness also sets `MAXON_TRACK_DESCENDANTS=A<token>` for every execution: the program's runtime arms itself from it
and, when the program ends, ends each process of the groups it holds still running and names it in such a frame. The
harness takes out of the stderr the case is compared against the frames that carry its own token; every other line, a
child's echoed frame included, is output the case is compared on. A process the case waited for has
ended by then; a case that
starts a detached child opens it (`Process.open`) and waits for its end (`waitExit`); a case that holds no pid ends its
children with `Process.endDescendants()`. A host that refuses the tracking
ends the program with the fatal `the host refused to track this process's descendants`. On macOS a
descendant is found in the process groups the program holds: each start leads its own group, and a process
that leaves its group (a detached start, or a child that a Maxon program the case started starts) is found
while the program is its parent, and not once its parent has ended.

### The hash seed and tier

Every program a run starts is handed the run's drawn `MAXON_HASH_SEED` and its `MAXON_HASH_TIER`, the build with
`--sanitize` of a case included, unless the run or the case names one. The report of a case that fails after its program has run ends with the pair the program ran under (a compile failure has
run nothing and names none; [`maxon spec-test`](CLI_REFERENCE.md#commands)). The report of a wrong exit code, a crash or a timeout shows the end of each
stream, its last 20 lines and at most 2000 bytes, never its head. A case whose output follows a hash, such as a map's
iteration order, differs from run to run; a case whose subject is one seed or one tier pins it with
`<!-- env: MAXON_HASH_SEED=<16 hex digits> -->` or `<!-- env: MAXON_HASH_TIER=<tier> -->`.

### How a run compiles

Each case is compiled alone, as a program of its own, and run once from an executable of its own; there is no batching of
cases into shared programs. A run of many cases compiles the standard library once, after the runtime, and links every case
with those units, so a case adds, parses and checks only its own modules. A case whose compile cannot share that library (one
with `<!-- DebugInfo -->` or `<!-- Bootstrap -->`, or one that stages a library or runtime file of its own) is compiled on the run's own build cache.
`docs/COMPILER.md`, "The spec tests", has the details. `<!-- process: own -->` is accepted and needs nothing, since every
case runs in a process of its own.

#### Commands

```bash
# Run only tests matching a pattern
./maxon-bin/.maxon/maxon.exe spec-test --filter=arithmetic

# Run several specs in one run: every case any pattern selects
./maxon-bin/.maxon/maxon.exe spec-test --filter=arithmetic/ --filter=tuples/

# Compile every case of one lane without running it
./maxon-bin/.maxon/maxon.exe spec-test --target=arm64-macos --compile-only --filter=arithmetic/

# Only the tests that specs/passed.txt does not list, and record the new passes
./maxon-bin/.maxon/maxon.exe spec-test --skip-passed --record-passed

# Only two spec files, held to their rows of specs/passed.txt; the record rewrites their rows and writes every other row back
./maxon-bin/.maxon/maxon.exe spec-test specs --only=strings.md --only=arrays.md --require-passed --record-passed

# Every case that passes is built again with --sanitize and run once more: it fails for a `sanitizer:` report or a timeout alone
./maxon-bin/.maxon/maxon.exe spec-test --sanitize --filter=arithmetic/
```

#### Adding Tests

1. Create or edit `specs/<feature-name>.md`.
2. Run `spec-test --filter=<feature-name>`.
3. Implement until tests pass. A case that pins emitted code belongs in `ir-specs/<feature-name>.md` in maxon, which
   this release does not carry (see [Pinning emitted code](#pinning-emitted-code)).
4. Check the case against the list below.

What a case must pin:

- Every feature gets at least one case that pins a concrete value. A case asserting only a relation
  between two computed values (`f(x) == f(y)`, `h != 0`) is blind to a defect that perturbs both sides
  identically. Use distinctive inputs, not round ones whose expected answer is 0.
- A case asserting that a resolver picked X must make the resolver's do-nothing outcome (first
  declaration, bare key, identity mapping) the WRONG answer, so non-selection fails instead of printing
  the right result by accident. An ownership probe uses a heap `String`: a freed `int` slot reads `0`, a
  plausible answer. Build the value at run time, through interpolation, and hand it over from a `var`: a
  string literal is a static constant owning no heap, so a missed transfer is silent.
- A control must be able to fail. When a pass changes what a case's scaffolding does (an inliner splices
  the call that kept a function alive), re-root every case sharing that scaffolding, the negative control
  first, and read the control's pinned output: it must still show the construct the rule is about. A
  probe that reports absence needs a positive control known to be present. An `#if` or marker that is
  true on every target tests nothing. A case claiming a compiler rule is shown red with the rule disabled
  before it is committed, and a case that cannot be is deleted, not re-described.
- A line added inside a spec program, a comment included, shifts every `:line:col` an expected
  `maxoncstderr` or `stderr` block cites; explain a deliberate spelling in the prose above the fence.
- A case carrying `<!-- unsupported-targets: x64-windows -->` is never compiled on a Windows host, so a
  green host suite says nothing about it. `spec-test --target=<lane> --filter=<spec>/` compiles each case
  that lane selects without running it, in seconds: cross-compile every lane the marker leaves it on.
- A case that pins only ` ```stdout ` passes while leaking: a leaking program exits 99 and prints what a
  correct run prints, and an unpinned exit code is not checked. A case whose subject is ownership or memory
  pins ` ```exitcode ` 0, and a file claiming leak coverage pins it on every case.
- The leak gate counts allocations, so exit 99 cannot see a leaked OS handle. A case about a resource that
  is not memory pins an observable consequence instead: a live unclosed handle keeps the lock it holds, so a
  second `FileLock.tryAcquire` of its file is refused.
- A case that exists to fail if a mechanism breaks must not rest on a missing feature: it goes silently inert
  the day the feature lands. Build its failure on a contradiction the program cannot outgrow.
- A file can be green with its subject unimplemented: every case can observe behaviour that is identical
  without the mechanism the file is named for. Ask what each case would still pass with the mechanism REMOVED,
  and grep the cases for the mechanism's own vocabulary (a size, a representation, a flag): if it appears only
  in the prose, no case tests it.
- A case whose subject is WHEN (lazy, cached, deferred, ordered) cannot be tested by reading the value: an
  eager implementation also runs once and prints the same. Ask what program behaves differently with the
  feature absent. For a lazy feature, that is the program that never touches the thing.
- When prose states a rule for N sites, cover the N. A rule stated for arguments, `return` and assignment and
  tested only through arguments is one site tested.
- When a feature's stated purpose is a round trip, pin the round trip. Two ends each pinned, with nothing
  composing them, pass while the trip fails.
- Two guards added together each own a case: a pin for one reads as a pin for both, and the unpinned one can
  be deleted under a green suite. Say which half of an invariant a case set pins.
- A spec's cases can all sit on one polarity of their subject, such as `int` elements on a path whose managed
  arm owns the value. An ownership path gets three: the managed shape, an `int` control, and a source
  the caller keeps reading afterwards (lent, or given a `clone()`).
- `_ = call()` drops the result at that statement, not at scope exit. A case whose subject is a value's
  liveness keeps a binding and reads it after the thing being observed.
- A `typealias` added to an existing spec program goes at the END of the block: a trailing alias resolves for
  returns, parameters and fields, so no pinned `:line:col` moves.
- A single-file case cannot test byte 0: the harness prepends a `// Test: <name>` line
  (`SpecTestRunner.fragmentSource`). A rule keyed on a file's first bytes (a shebang, a BOM) uses the
  multi-file `// --- file: main.maxon` form, which is written verbatim, and says why in the prose
  (`specs/shebang.md`). The `:line:` numbers in its pins count the merged block a reader sees, so predict them
  before running.
- Order-dependent naming is caught by swapping declarations, not by reordering blocks. Two cases with the same
  program and the same file NAMES, declarations swapped between the files, both pin one byte-identical
  sentence naming both types. The harness stages files under the same names whatever their order in the block.
- A pin of a size, offset or stack figure must hold on every target, or it carries an
  `<!-- unsupported-targets: … -->` marker naming why.
- A case at `<!-- procs: 1 -->` still has the system monitor: a loaded host holding the process off a core for
  10 ms of wall time causes preemptions and retakes no code caused, and a take of the event queue by the monitor (which
  `preempt: off` leaves on) that readies a network wait before its processor looks, so such a red is a pure reordering or a
  non-zero monitor counter that does not reproduce locally. Attribute it by reading the mechanism, not by
  re-running. Where the monitor is not the subject, add `<!-- preempt: off -->`. Where it is, that marker makes
  the pin vacuous: let one attempt own its disturbance by reading the counters around the window, discarding a
  disturbed attempt and retrying to a cap, so a real regression fails every attempt (`sched-preempt`'s
  `a-main-preempted-between-two-spawns-runs-the-earlier-one-first`, `netpoll-socket`'s
  `n-concurrent-reads-do-not-serialise`). Never loosen the pin to a tolerance.

## Model-derived specs

`specs/model-*.md` are written by the generator below. Their programs come from **capmodel**, the executable model of
the region and capability design (a Python repository outside this tree), and each case is pinned to the model's
verdict on it: a program the model accepts runs and exits 0, and one it refuses fails to compile with the
compiler's own diagnostic. A case's prose names the model rule, the model program and the red-team report it comes
from. The files are grouped by what the program exercises: acquired states (whose cases the conversion skips, since there is no `acquire` here), windows over isolated
regions, linear values, services, unions, and records and frozen data.

A case is written only where the model and the compiler agree, so the suite goes red the day the compiler stops
agreeing with a verdict the model pinned. A program they disagree on is in no spec: the generator's report lists
it, and it joins the specs the day the disagreement closes.

```text
python tools/scripts/model-specs/generate.py --model <capmodel checkout> [--ruleset core-m3w-fa24]
```

The generator judges every program of the corpora with the model (the hand corpora and the minimal programs of the
red teams that `--hands` and `--findings` name), reduces each to the declarations `main` reaches and judges the
reduction again, canonicalises it (a `match` arm binding its body never reads is dropped, and the model judges
the program again, because Maxon refuses an unused binding), translates it to Maxon (`mx_translate.py`), compiles every translation as a one-case spec in a
scratch directory with the compiler in this tree's slot (`--compiler` names another), sorts the results, writes
`specs/model-*.md`, and runs the written specs once. It exits non-zero unless every written case passes and the
harness ran as many cases as the files hold markers. `--work` names the scratch directory that keeps `report.md`
and `entries.json`, `--cache` and `--compile-cache` name files that keep the model's verdicts and the compiler's
answers between runs (each goes stale by itself when the model or the compiler binary changes), and `--no-write`
classifies and reports without touching `specs/`. Re-run it when the model moves to a new rule set, and read the
diff.

The report sorts every translated program:

| Bucket | Meaning |
|--------|---------|
| agree | the model and the compiler both accept, or both refuse; the case is written |
| model refuses, compiler accepts | a soundness candidate; the report gives the program, the model's rule and the model's oracle on the program as written |
| model accepts, compiler refuses | a wrong refusal, or a rule the compiler has not followed the model to yet |
| the compiler crashed or did not terminate | a defect; the report names the panic |
| both accept, the program fails when it runs | a defect in the code the compiler emitted or in the translation; the report lists the case |
| the model's oracle flags the accept | the model's own hole: the program is not pinned |
| the translation is unfaithful | the compiler refused the translation for a reason that is not a capability rule (a name, an unused binding); the translator is wrong |

A program the translator cannot express is skipped, and the report counts the skips by reason. The Maxon spelling
of a construct decides the reason: a `match` arm holds one statement, an `Array` of `isolated` elements has no
spelling, a `swap` of a local or of a field that is not `isolated` has none either, and generics, closures,
coroutines, interfaces and `throw` are not translated. `rules.py` maps each
model rule to the diagnostics it is expected to produce and names the diagnostics that count as the compiler
refusing for a capability reason at all; a refusal outside the expectation is pinned and noted in its prose. A
refusal's pin omits the `MAXON_HASH_SEED` line the harness prints.
