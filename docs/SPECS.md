# Maxon Language Specification Format

This document describes the format for Maxon language specification files.

## Overview

Each language feature must have a spec file in the `specs/` directory that serves as the single source of truth. Spec files contain:

1. **YAML Frontmatter** - Metadata about the feature
2. **Documentation** - User-facing prose and examples, read by people; nothing extracts it
3. **Tests** - Test cases, each a program the harness compiles and checks.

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
2
```
```stderr
panic at example.test:3: value 300 is out of range
Stack trace:
  in export::dangerous
  in export::main
```

#### Which calls a case states

A program that dies writes a trace after its message. The runner takes each trace out of standard error before the
comparison and holds it to the program's build ID and code size, so a `stderr` block states no offset. It states the calls
by name, in a block that starts with a line `Stack trace:`, which holds the names that the program writes for its first
thread, the one that failed. Each line under it is indented by two spaces and is `in <name>`, without the place, or the line
for the calls left out of a long list, `...12 left out...`, whose number may be written as the letter `N`, which stands for
any number. The names are compared line for line, so one missing, one extra or two swapped fails the case, as does a
`Stack trace:` with no line under it, or a trace that names its calls where the case states no block for it. A case whose `stderr`
block states calls is built with debug info, which the program reads its names from; a case without one has no debug info
unless it is marked `<!-- DebugInfo -->`, and a `wasm32-wasi` program names none. A second `Stack trace:` block holds the
next trace of the program. Where the calls differ between targets, the case states a `stderr` block for each target that
differs.

### Pinning emitted code

A spec file pins no emitted code. The fences the harness reads are the table of kinds in `maxon-bin/driver/casefile.maxon`
(`FenceKind`): `exitcode`, `stdout`, `stderr`, `maxoncstderr` and `log-trace`. A case that opens any other tagged fence, such
as ` ```RequiredIR `, is a parse failure naming the file and the line.

A claim about the optimized IR of a program is a `// expect-ir:` line of a program under `tests/ir/`, and one about what
`--emit-ir` or `--emit-ir-function=<name>` prints is a case of `tests/servers/`, which starts the compiler at a fixture and
reads the printed IR itself. This is where an emitted-code property that must go RED belongs.

### Executable Examples (Compile Errors)

For code that demonstrates compile/parse errors, the case holds its program in a ` ```maxon ` block, with no word after
`maxon`, and the refusal in a `maxoncstderr` block after it:

```maxon error
function main() returns ExitCode
	let x = "not a number"
	return x + 5 // E2004: Cannot operate on String and int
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
| `<!-- targets: ... -->` | Refused by the parser: nothing reads it, so a case carrying it would run everywhere. Spell the lanes that cannot serve the case with `unsupported-targets:` |
| `<!-- LogTrace -->` | The same capture mode for the other family of the debug stream — the events the program writes through `__DebugStream` — compared to a ` ```log-trace ` block. A case selects one family, never both |
| `<!-- AsyncTrace -->` | The `--async-trace` capture of the scheduler's events. The case is compiled on a runtime given `--async-trace`; its ` ```stderr ` block pins the trace's lines, in Go's runtime/trace names (DIFFERENCES.md) |
| `<!-- DebugInfo -->` | Compile this case with debug info on, the way `maxon build` does; every other case compiles with it off |
| `<!-- Bootstrap -->` | Compile this case as a build by a seed does, with `--bootstrap`: `bootstrap(true)` holds in its conditions and `bootstrap(false)` does not, where every other case has the reverse |
| `<!-- network: live -->` | The case opens a socket to a real external host. It is left out of a default run and runs only under `--network`; a `--compile-only` run, which reaches no host, compiles it without the flag. `live` is the only value |
| `<!-- host: <capability> -->` | The case needs a capability of the machine it runs on, which no run chooses. `ipv6` is a kernel that binds the IPv6 loopback `::1`. `openssl` is OpenSSL 1.1.1 or later as the `openssl` of `PATH`; LibreSSL is not it, nor is an `openssl` that cannot start or that exits 0 naming another library, and `MAXON_OPENSSL` is not read. `submillisecond-wake` is kernel waits that end within a quarter of a millisecond, measured on Linux alone (the lower quartile of 100 runs of `sleep 0.001` at most 1.25 ms above that of 100 runs of `sleep 0`) and held present on every other system. The runner probes for each once, after it has selected the cases and only when one it runs names it, where the cases run: a probe program, started through the run's runner, exits 0 where the host has the capability and 1 where it lacks it, and any other end of it stops the run. On a host that lacks it the case is a counted SKIP, such as `needs a host with IPv6 (host: ipv6), which this host lacks`, and its row of `specs/passed.txt` is kept, never LOST, as a case its target leaves out is. Any other value is a parse failure |
| `<!-- procs: N -->` | Run the program with `MAXON_MAX_PROCS=N` in its environment, pinning the scheduler's processor count; `N` is decimal digits with an optional leading `+`, from 1 to 2147483647, the same values the scheduler honours |
| `<!-- preempt: off -->` | Run the program with `MAXON_PREEMPT=off` in its environment, so the monitor asks no green thread to stop and takes no processor from one that runs; a processor in a blocking call is still taken; `off` is the only value |
| `<!-- schedule: held -->` | Run the program with `MAXON_ASYNC_TRACE=held` in its environment, so that the host's timing chooses no step of the scheduler and an `AsyncTrace` case has one trace: the monitor makes no round; a processor with nothing to run waits for the event of a green thread that waits on the network (`GoBlockNet`), such as a dial, before it stops; an accept or a receive with no deadline waits where it is, holding its processor, until what it takes has arrived, so it never parks, and so does a call of the system's resolver, on macOS and Windows; and a timer fires only once the processor has stopped, so a sleep that leaves nothing else to run is always `GoSleep`, `ProcStop`, `ProcStart`, `GoUnblock`. A case whose trace holds a dial, an accept, a receive or a sleep carries it. An accept or a receive that another green thread of the program has yet to answer would wait for good. `held` is the only value, and a case that carries it without `<!-- AsyncTrace -->` and `<!-- procs: 1 -->` is a parse failure |
| `<!-- env: NAME=VALUE -->` | Run the program with `NAME` set to `VALUE` in its environment, on every lane. Repeatable, one variable per line. `NAME` is letters, digits and `_`, not starting with a digit, and is none of the variables the harness sets itself (`MAXON_MAX_PROCS`, `MAXON_PREEMPT`, `MAXON_ASYNC_TRACE`, `MAXON_TRACK_DESCENDANTS`, which it sets on macOS, and `MAXON_SPEC_PART` and `MAXON_TEST_VECTOR`, which it sets for a case with a `vectors:` line; use `procs`, `preempt`, `schedule` and `vectors` for those a directive sets); `VALUE` is printable text and may be empty. A line with no `=`, a name set twice, or a value holding a control character is a parse failure. `MAXON_HASH_SEED` or `MAXON_HASH_TIER` set here replaces the run's value for this case's program |
| `<!-- vectors: <owner>/<name> [parts=N] [awaiting] -->` | Run the case's program over the vectors of the saved Canra spec `<owner>/<name>`, whose text the program names `SpecText`; with `parts=N` (1 to 64, decimal digits) the one executable is run N times, each run over one part of the vectors; with the word `awaiting` last, the vectors of `awaiting/<name>.jsonl` beside the spec file run too, whose text the program names `AwaitingText`. The owner is 3 to 40 small letters, digits, `-` and `_` that starts with a letter and ends with a letter or a digit, and the name is at most 100 small letters, digits and hyphens that starts with a letter. See [Saved Canra specs](#saved-canra-specs) |
| `<!-- covers: <path>, ... -->` | On a case with a `vectors:` line, which must have one: the files and directories, from the repository's root and separated by commas, whose behaviour the saved spec holds. It changes nothing of the run. The gate's spec step refuses a missing line and a path that does not exist, and `gate land` names the spec when a landing changes a covered path |
| `<!-- stdin: after "<line>" -->` | Give the program a stdin that blocks: it writes one line (`hello`) and closes the pipe once the program's stdout shows `<line>`, so the read blocks and then completes. The line is one non-empty double-quoted run, matched against whole stdout lines exactly. The feed waits on the program's output alone, so the order "the program printed `<line>`, then the read returned" holds by construction; a program that never prints `<line>` keeps a stdin that blocks until its deadline. Without the marker stdin is the null device and every read answers at once with EOF, whatever the runner's own standard input is |
| `<!-- runs: alone -->` | Run the case's program with no other case's program running beside it: the harness runs a spec's `alone` cases as a job of their own, after every other job has finished, and starts nothing else while it runs. It is for a program whose peak memory is set by a runtime limit, such as a green thread's stack grown to its 256 MiB maximum; `alone` is the only value |
| `<!-- tier: stdlib -->`, `<!-- tier: stdlib/<module> -->` | Compile the case as library-tier source: its files are staged inside a private copy of `stdlib/`, so the case may name what only sources of the `stdlib/` and `runtime/` the running compiler compiles with and of the `maxon-bin/` of the checkout that built it or pins it as its seed may (`__Builtins`, `.managed`, `__ManagedMemory`, `cstring`; E3185 elsewhere) and sees the unmarked declarations of `stdlib/` that a program outside it cannot (E3008). An unmarked declaration is visible in its declaring directory alone, so `stdlib` stages the case at the `stdlib/` root, which holds no file of the library, and `stdlib/<module>` (for example `stdlib/net/tls`) stages it in that module's directory, where it sees that module's unmarked declarations and no other module's, and compiles with the module's files of tests that are not run by hand, whose helpers it may call (the replay seams of `stdlib/net/tls`); a directory that is no module of the library is a parse failure naming it. `maxon lint` of the library reads such a case as module code, as it reads a file of tests: its uses count as uses of that module's declarations (a seam that only staged cases call is no `E3219`), and nothing of the case is judged. It is for a case whose subject is that surface; a case that only uses one reaches it through the safe standard-library API. The case runs in a program of its own. The directive stages a case only in a spec file below the `specs/` of the compiler's home, which only a checkout's compiler has; in any other `.md` file it is a fault of the file, refused at the directive's line, and no case of the file runs. |
| `<!-- process: own -->` | Accepted and needs nothing: every case compiles and runs in a program of its own. It marks a case that observes state the whole process shares |

A case may also carry the marks `<!-- manual: reason -->`, which a run leaves the case out for unless it is given `--manual`, and a `<!-- skip: ... -->` line whose reason names the filed issue the case waits on, `maxon-lang/maxon#N`. They are claimed comment lines like the directives above ("The spec tests" in [COMPILER.md](COMPILER.md#the-spec-tests)). A `skip` line with any other reason is a parse failure: a case is left out by its target, its host or its flags. No line gives a case a longer deadline: an executable whose link starts a process of the host has 30 seconds, and any other 10 ("The spec tests").

#### Which lanes a case excludes

The `unsupported-targets` marker names the lanes that cannot serve a case, never the ones that can, so a
backend that lands inherits every unmarked case. A case that runs nowhere is fixed or deleted.

A case whose source names a library type that a target's system lacks (the facility rows of
`maxon-bin/backend/targets.tsv`, none at present) is a counted skip on that target before it compiles,
`unsupported on <target>: <why>`; a marker removes the case from a target with the reason `unsupported on <target>`
alone. A marker is for a case that would otherwise go RED — an ISA-specific codegen reading (register pressure,
`.rdata`, emitted symbol names) or a POSIX or Windows shell spelling — and the prose above it states its reason.

A case that a target refuses with `E3104` (a call that lowers to a runtime entry the target has no implementation of, a library
type or an intrinsic its system lacks) needs no marker: where the case does not expect `E3104`, whether it is a run case or an error
case that expects another code, its compile for that target is no verdict, and the run reports it as a counted skip,
`unsupported on <target>: E3104 <the refusal, naming the entry>`, whatever the other errors of its compile. The reason is the
compiler's own, so no spec file keeps a list of the targets that lack an entry. A case of the run's passed list that falls to `E3104` is
LOST under `--require-passed`, as any listed case that is skipped; a case that expects `E3104` is judged against its block.

A case with a `vectors:` line is the exception: a target that refuses it with `E3104` FAILS it, naming the target and the call, so
that no target leaves the vectors of a saved spec unrun with nothing in the file saying so. Its `unsupported-targets` line leaves
such a target out, as it does for any case.

`wasm32-wasi` is one of the targets a marker may name, for a case it cannot serve for a reason that is no `E3104` refusal:
`<!-- unsupported-targets: wasm32-wasi -->`. A case that only `wasm32-wasi` runs, because it is about a WebAssembly program, names the four
native targets, `<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->` (the converter writes that order), which is not a list of every target.
`spec-test --target=wasm32-wasi` holds the cases it runs to `specs/passed.wasm32-wasi.txt`, the target's own list of unscoped
rows, and `specs/passed.txt` is the native targets'.

#### Blocks

A case holds one block of each kind: one ` ```maxon ` program, one ` ```exitcode `, one each of the portable
` ```stdout `, ` ```stderr ` and ` ```maxoncstderr `, one target-qualified block per target, and one
` ```log-trace ` block. A fence is three or more backticks after the line's indent, then the
block's tag, which holds no backtick (a line such as ` ```x ``` and more ` is prose with inline code); a block closes on a line holding only as many backticks or more.

Prose blocks, a bare ` ``` ` fence or ` ```text `, are skipped whole wherever they sit in the region, so
a marker or fence quoted inside one reads as prose.

On `arm64-macos`, every image the harness builds carries the `get-task-allow` entitlement in its signature,
which macOS requires of a process before another may take its task port, so a case may debug its own
child. No marker asks for it.

The harness reads a spec strictly. A claim a spec file makes is honoured or refused, and each refusal is a
parse failure naming the file and line, and the run exits 1. It refuses:

- a carriage return anywhere in the file (a CR LF line ending), refused at the first one: the program's output is compared
  with a block as written after the program's own carriage returns are dropped, so such a file fails every case; save it with LF line endings;
- a test marker above `## Tests`, or one with no `-->` of its own;
- a `<!-- … -->` comment line in the region that no directive claims, inside a case or outside any (a
  misspelling, or a marker newer than the parser); the failure lists the directives above;
- two comments on one line, a directive repeated in one case (`env` repeats, once for each variable), a second
  `manual` or `skip` line, or a comment line written after the case's first fence;
- a flag written with a value: `LogTrace`, `AsyncTrace`, `DebugInfo` and `Bootstrap` match by their
  whole body, so `<!-- DebugInfos -->` is a comment line that no directive claims;
- a valued directive with an unrecognized value, an `env` line that sets a variable the harness sets itself, and
  a `tier` that names no directory of the library;
- a `vectors` line on a case with a `stdin` line, a `LogTrace` line, a ` ```log-trace ` block or a ` ```maxoncstderr `
  block, and a case with a `vectors` line whose program declares `SpecText` at the top level of a file, refused at the
  declaration;
- an `unsupported-targets` list that names a target twice, names one this compiler does not have, or
  names every one;
- a tagged fence outside any case other than ` ```text `, a case with no ` ```maxon ` block, a second ` ```maxon `
  block, and a case with no block that pins a result;
- a result fence of no kind this document names, a second block of a kind the case holds one of, and a target-qualified fence naming no target of this compiler;
- a block the file ends inside, and a tagged fence opened inside a block;
- a case whose trace markers and capture blocks name more than one family between them: `<!-- AsyncTrace -->` and
  `<!-- LogTrace -->`, or `<!-- AsyncTrace -->` and a ` ```log-trace ` block, refused at the marker or block that
  brings in the second family.

A comment line is one comment, the case's marker as any other. Each refusal names the line of what it refuses, and a
file with several is refused at the earliest of them.

### Trace blocks

A case about memory pins its ` ```exitcode `: an executable built with `--count-allocations` (the spec tests are built with
it) exits with 99 when a box is still live after `main` (see [MEMORY_MANAGEMENT.md](MEMORY_MANAGEMENT.md#debugging-memory)).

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
it, ` ```Maxoncstderr:<target> `, which holds on that target alone. `maxon-dev spec-test --update-errors` writes the compiler's text into the block of a test that
fails only for its text, one that lists the compiler's codes in order. A block that lists other codes fails and is not rewritten.
The command updates the target's existing block if it has one. Otherwise it updates the default, even on a different host
from the one that wrote it. Add a qualified block by hand only when the diagnostic depends on the target.
An override that now repeats the default is removed. `gate specs --record` records passes in the list, leaving these blocks alone.

### What a case leaves behind

A case's program runs with its working directory in `.spec-run-<space>-<pid>/`, a directory of the run's own
beside the specs directory (the checkout's root, for `specs/`), so a relative path resolves the same way on every lane:
`../bin` names the checkout's `bin/`. Each run names its directory by the tag of its pid space and its own process id,
so a `spec-test` that a case starts has one of its own. A run removes the directories that runs of its pid space whose
process has ended left, and never those of another space (a run under WSL beside one on Windows), and starts
from an empty one of its own. The directory holds what the cases make and nothing else: the run's executables,
tier copies and build cache are in `maxon-spec-<space>-<pid>` of the compiler's directory of the temporary directory, which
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
write as `@@maxon-spec@@!<pid> <name>`, a tab and the token that `Wsl.maxonRun` drew for the run (`WslRun.token`). On macOS the
harness also sets `MAXON_TRACK_DESCENDANTS=A<token>` for every execution, with a token `<harness pid>-<serial>`: the program's runtime arms itself from it
and, when the program ends, ends each process of the groups it holds still running and names it in such a frame. The
harness takes out of the stderr the case is compared against the frames that carry the execution's token; every other line, a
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
run nothing and names none; [`maxon-dev spec-test`](CLI_REFERENCE.md#commands)), and its record goes on with a `rerun:`
line that runs the case again under that pair. The report of a wrong exit code, a crash or a timeout shows each
stream, and of a long one its first 20 lines and its last 20, each part at most 2000 bytes, with `...` between them. A case whose output follows a hash, such as a map's
iteration order, differs from run to run; a case whose subject is one seed or one tier pins it with
`<!-- env: MAXON_HASH_SEED=<16 hex digits> -->` or `<!-- env: MAXON_HASH_TIER=<tier> -->`.

### How a run compiles

Each case is compiled alone, as a program of its own, and run from an executable of its own, once, or once for each part of its
`vectors:` line; there is no batching of cases into shared programs. A run of many cases compiles the standard library once, after the runtime, and links every case
with those units, so a case adds, parses and checks only its own modules. A case whose compile cannot share that library (one
with `<!-- DebugInfo -->` or `<!-- Bootstrap -->`, or one that stages a library or runtime file of its own) is compiled on the run's own build cache.
`docs/COMPILER.md`, "The spec tests", has the details. `<!-- process: own -->` is accepted and needs nothing, since every
case runs in a process of its own.

#### Commands

```bash
# Run only tests matching a pattern
./maxon-bin/.maxon/maxon-dev.exe spec-test --filter=arithmetic

# Run several specs in one run: every case any pattern selects
./maxon-bin/.maxon/maxon-dev.exe spec-test --filter=arithmetic/ --filter=tuples/

# Compile every case of one lane without running it
./maxon-bin/.maxon/maxon-dev.exe spec-test --target=arm64-macos --compile-only --filter=arithmetic/

# Only the tests that specs/passed.txt does not list, and record the new passes
./maxon-bin/.maxon/maxon-dev.exe spec-test --skip-passed --record-passed

# Only two spec files, held to their rows of specs/passed.txt; the record rewrites their rows and writes every other row back
./maxon-bin/.maxon/maxon-dev.exe spec-test specs --only=strings.md --only=arrays.md --require-passed --record-passed

# Every case that passes is built again with --sanitize and run again: it fails for a `sanitizer:` report or a timeout alone
./maxon-bin/.maxon/maxon-dev.exe spec-test --sanitize --filter=arithmetic/
```

#### Adding Tests

1. Create or edit `specs/<feature-name>.md`.
2. Run `spec-test --filter=<feature-name>`.
3. Implement until tests pass. A claim about emitted code belongs in `tests/ir/` (see [Pinning emitted code](#pinning-emitted-code)).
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
  re-running. Where the monitor is not the subject, add `<!-- preempt: off -->`. It leaves on the retake of a
  processor from a blocking call, so a case that pins an order keeps every print and other blocking call out of the
  window that order depends on. Where the monitor is the subject, that marker is no answer, since it makes a pin on
  the monitor's requests vacuous and leaves the retakes: let one attempt own its disturbance by reading the counters
  around the window, discarding a disturbed attempt and retrying to a cap, so a real regression fails every attempt (`sched-preempt`'s
  `a-main-preempted-between-two-spawns-runs-the-earlier-one-first`, `netpoll-socket`'s
  `n-concurrent-reads-do-not-serialise`). Never loosen the pin to a tolerance.

## Saved Canra specs

Exact copies of published [Canra](https://canra.dev) specifications for the standard library are saved under
`.canra/specs/<owner>/<name>/`, with `<name>.spec.md` and `metadata.json` (`owner`, `name`, `version`,
`content_hash`). `.canra/.gitattributes` sets `* -text` so checkouts on Windows keep the exact bytes. The gate
verifies the layout, ASCII-only bytes (no carriage returns), and SHA-256 hashes offline whenever `.canra/` changes.

### A case that runs a saved spec's vectors

A case connects a saved spec to the functions it describes with a `vectors:` line and a program that checks the spec's text with
[`SavedSpec.of`](STDLIB_REFERENCE.md#saved-specs):

````markdown
<!-- test: canra-base64.vectors -->
<!-- vectors: canra/base64 -->
<!-- covers: stdlib/text/base64 -->
```maxon
type Base64Answers implements SpecAnswers
	...
end 'Base64Answers'

function check() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/base64")
	spec.leaveOut(SpecSet.argument("pad", value: "false"), reason: "Base64.encode always pads")
	try spec.check(Base64Answers.create())
end 'check'

function main() returns ExitCode
	try check() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
````

**What is left out.** A `leaveOut` line names a [`SpecSet`](STDLIB_REFERENCE.md#specset). `SpecSet.argument` reaches a value
nested in an argument by a dotted path, such as `config.groups`, and takes a vector whose list there holds the value.

**What it covers.** The `covers:` line names the library's files and directories that the spec holds. When the diff of a landing
touches one, `gate land` prints `covered by canra/base64 (specs/canra-base64.md): say Canra: none, awaiting, suggested or published`
and copies the `Canra:` trailer of the branch's commits, or `Canra: not stated`, into its `Landed:` line. It refuses no landing for it.

**Vectors that await publication.** A bug that every published vector passed gets its reproduction as a vector of
`specs/awaiting/<name>.jsonl`, one vector to a line, until the spec publishes it. The line then ends in `awaiting`, and the
program gives the text to [`awaitingText`](STDLIB_REFERENCE.md#savedspec) before it checks:

```text
<!-- vectors: canra/url awaiting -->

	var spec = try SavedSpec.of(SpecText, name: "canra/url")
	try spec.awaitingText(AwaitingText, path: "specs/awaiting/url.jsonl")
```

The file and the word go together: a file that the line does not take fails the case, and so does the word with no file, and a
program that never names `AwaitingText`. A vector that the saved spec holds too fails the check: take its line out, and with the
last line the file and the word.

**The text.** The runner reads the saved file from the project of the spec file: the first directory from the spec file's own
upward that holds `.canra/specs` or a `.maxproj`, and the spec file's directory where none does. The bytes of
`<name>.spec.md` must have the SHA-256 that `metadata.json` states. No metadata, a file that is missing or changed, a link,
a file that is too large, or metadata that is damaged, another spec's or the one that Canra's own tool writes, fails the case,
`--compile-only` included, naming the spec or the file and the fix. A compiler built by the bootstrap seed reads no saved spec,
and fails every case that has a `vectors:` line. The text is
the constant `SpecText` of the case's program, declared after its block, so no line of the block moves; the program declares no
`SpecText` of its own, and one that never names it fails, since it checks no saved spec. It reaches every compile of the case,
and nothing is written into the tree. `SavedSpec.of` opens no file,
so the case runs on every target, `wasm32-wasi` included.

**The runs.** The case is compiled once. With `parts=N` its executable is run N times, one after another, each with
`MAXON_SPEC_PART=K/N`, which gives the check every N-th vector from the K-th on; with no parts it is run once, with the
variable empty. Every run has `MAXON_TEST_VECTOR` empty, both whatever the runner's environment holds, and the token of the run
as `--descendant-token=`, after the arguments of the case's `Args` line, which has `testing/specs` write its records. Each run has
the case's own deadline and is held to the case's blocks. Under `--sanitize` the sanitized build runs the same parts.

**The verdict.** The records are taken out of standard error before it is compared with the case's block or shown in a failure.
The case passes when every run passes and holds exactly one check of the spec that the line names, of the part asked for, that
held. A run fails with what its records say: it made no check of the spec, it checked another spec or the same one twice,
`SavedSpec.of` threw, a spec was opened and never checked, a check held with a vector neither run nor left out (the program
set `MAXON_TEST_VECTOR` itself), or a check failed, whether or not the program went on past the failure. A failed check's
message, which names the vectors that fail, is shown with it, and a run that crashes or runs past its deadline names the vector
it was running (`while vector canra/base64 encode-032 ran`). A case with parts says which part each failure is of.

**The counts.** Every run of the runner prints what the case's checks counted, whether it passes or not and without `--verbose`,
under its `PASS`, `FAIL` or `LOST` line, in the form [`maxon test` prints them](CLI_REFERENCE.md#saved-specs-in-a-test-run):

```text
PASS canra-base64.md: canra-base64.vectors
    canra/base64: 44 of 190 vectors pass, 146 left out
      29 left out: Base64 has the standard alphabet alone
```

With parts there is one summary for the case: the vectors, passes and failures of the parts added, the reasons' counts added, and
the data lines, which every part counts whole, once. Where a run made no check, more than one, or one of another part,
each check that was made is shown apart, with its part. The counts are kept with the result in the file of `--save-results=`, so
a replayed pass prints them too.

### The saved specs

| Spec | Stdlib | Maxon cases |
|---|---|---|
| `sha-2` | `stdlib/crypto/sha2/Sha2.maxon` | `specs/canra-sha-2.md`, `specs/sha2.md`, `specs/sha256.md` |
| `hmac` | `stdlib/crypto/sha2/Hmac.maxon`, `stdlib/crypto/sha2/Hkdf.maxon` | `specs/canra-hmac.md` |
| `base64` | `stdlib/text/base64/Base64.maxon` | `specs/canra-base64.md`, `specs/base64.md` |
| `json` | `stdlib/text/json/Json.maxon` | `specs/canra-json.md`, `specs/json-nesting-depth.md`, `specs/json-number-range.md` |
| `pem` | `stdlib/crypto/pem/Pem.maxon` | `specs/canra-pem.md`, `specs/pem.md` |
| `secure-random-bytes` | `stdlib/random/Random.maxon` | `specs/canra-secure-random-bytes.md`, `specs/random.md` |
| `aes` | `stdlib/crypto/aes/Aes.maxon`, `stdlib/crypto/aes/AesBitsliced.maxon`, `stdlib/crypto/aes/AesGcm.maxon` | `specs/canra-aes.md`, `specs/aes.md`, `specs/aes-gcm.md` |
| `chacha20-poly1305` | `stdlib/crypto/chacha/ChaCha20.maxon`, `stdlib/crypto/poly1305/Poly1305.maxon`, `stdlib/crypto/poly1305/ChaCha20Poly1305.maxon` | `specs/canra-chacha20-poly1305.md` |
| `x25519` | `stdlib/crypto/curves/Curve25519.maxon` | `specs/canra-x25519.md`, `specs/x25519.md` |
| `ed25519` | `stdlib/crypto/curves/Curve25519.maxon` | `specs/canra-ed25519.md`, `specs/ed25519.md` |
| `ecdh` | `stdlib/crypto/curves/NistCurves.maxon` | `specs/canra-ecdh.md`, `specs/ecdh.md` |
| `ecdsa` | `stdlib/crypto/curves/NistCurves.maxon` | `specs/canra-ecdsa.md`, `specs/ecdsa.md` |
| `rsa` | `stdlib/crypto/rsa/Rsa.maxon` | `specs/canra-rsa.md` |
| `x509` | `stdlib/crypto/x509/X509.maxon` | `specs/canra-x509.md`, `specs/x509.md` |
| `tls` | `stdlib/net/tls/Tls13KeySchedule.maxon`, `stdlib/net/tls/Tls12Prf.maxon`, `stdlib/net/tls/TlsRecordProtection.maxon`, `stdlib/net/tls/TlsHandshakeMessage.maxon`, `stdlib/net/tls/TlsClientHandshake.maxon`, `stdlib/net/tls/TlsServerHandshake.maxon`, `stdlib/net/tls/Tls12ClientFlow.maxon`, `stdlib/net/tls/Tls12ServerFlow.maxon` | `specs/canra-tls.md`, `specs/tls13-key-schedule.md`, `specs/tls12-prf.md`, `specs/tls-record.md`, `specs/tls-handshake-codec.md`, `specs/tls-handshake.md`, `specs/tls-handshake-negotiation.md`, `specs/tls-handshake-server.md`, `specs/tls12-handshake.md`, `specs/tls12-handshake-server.md` |
| `tar` | `stdlib/archive/tarformat/`, `stdlib/archive/archiveentry/ArchivePath.maxon`, `stdlib/archive/extraction/` | `stdlib/archive/tarformat/CanraTar.maxtest`, `stdlib/archive/extraction/CanraTarNames.maxtest` |
| `zip` | `stdlib/archive/zipformat/`, `stdlib/archive/zip/`, `stdlib/archive/archiveentry/ArchivePath.maxon`, `stdlib/archive/extraction/` | `stdlib/archive/zipformat/CanraZip.maxtest`, `stdlib/archive/zip/CanraZipReader.maxtest`, `stdlib/archive/extraction/CanraZipNames.maxtest` |

