---
title: CLI Reference
description: The maxon commands and their options, logging, exit codes, and environment variables.
sidebar:
  order: 1
---

The commands of the compiler (`maxon`, built from `maxon-bin/`), their flags, the targets, and what the old compiler had that
this one does not yet. The compiler is described in `COMPILER.md`.

## Commands

| Command | What it does |
|---|---|
| `maxon build <file\|dir> [--output=<path>] [--target=<arch>-<os>]` | compile; the path given is the project's root, and a directory is a project, one module per directory (see "Modules" in COMPILER.md); `--target` names the target, `x64-windows`, `x64-linux` or `arm64-linux` (see "Targets"), the system the compiler runs on by default. As maxon's, the executable is `--output=`'s path with the target's extension where it does not end in it, or else named for the path: a file is built beside itself (`app.maxon` gives `app.exe`) and a directory into itself under its own name (`app` gives `app/app.exe`, `.` the working directory's name), and a file system's root, which has no name, is refused naming `--output=`. A second path is refused (see "Where it differs from Maxon" in DIFFERENCES.md) |
| `maxon build [<target>] [--output=<path>] [--target=<arch>-<os>]` | with no path, build a target of the `.maxproj` file of the working directory, as maxon's `maxon build` does (see "Project files" in COMPILER.md): its one target, or the target that a lone word names (a `-` in it reads as `_`; a word that names no target is a path) |
| `maxon init [<directory>]` | make a project, as maxon's `init` does (`maxon-bin/projectfile/init.maxon`): `<name>.maxproj`, whose one target `build` describes the build of the directory with no output, so `build` writes `.maxon/<name>`, and a `main.maxon` that prints `Hello, world!`, in the directory (the working directory when none is named, made when it is not there), `<name>` being its name; it prints the two paths and the command that builds them. Both files are checked before either is written: a directory that holds a `.maxproj` file or a `main.maxon` is refused naming it, and one inside another project's tree with `E2074`, each with nothing written and exit 1, as is a second word or a directory with no name |
| `maxon help [<command>]` | print the reference, as maxon's `help` does (`maxon-bin/commandline/reference.maxon`): every command's description and the options it takes, the commands for using the compiler first and then, under `Commands for working on the compiler itself:`, the others; or one command's part of it. A word that names no command is `error: unknown command: <word>` with the short list, and a second word is refused with the usage line, each exit 1 |
| `maxon version` | print `maxon <version> (<commit> <date>) (<host target>)`, maxon's line: the three are constants of `maxon-bin/commandline` that a build may replace with `--define` (`commandline.compilerVersion` and the two beside it), `dev (unknown unknown)` by default, so that what the compiler prints depends on nothing but its source and the build's defines. Every build of the compiler by the gate and its scripts stamps them as maxon's `maxon-bin/maxon.maxproj` does (`versionDefines` in `gate/compilers`): the commit (`git rev-parse --short HEAD`), the day it was committed, and a version only for a tag `v<version>` or a branch `release/<version>`. They are of HEAD alone, never of the clock or the machine, so every compiler of one commit (C1, C2 and C3) is stamped alike and C2 and C3 stay the same bytes |
| `maxon upgrade [--dry-run]` | update the install this compiler runs from to the newest release, as maxon's `upgrade` does (`maxon-bin/driver/upgrade.maxon`): it runs the published install script again (`install.ps1` through Windows PowerShell under `SystemRoot`, `install.sh` downloaded by `curl` and run by `/bin/sh`, without touching `PATH`), with `MAXON_INSTALL` set to the install this executable sits in, `<root>/bin/maxon` beside `<root>/stdlib`; a container image (`MAXON_IMAGE`), a Homebrew keg and a checkout (the root holds `maxon-bin/`) are refused with the command that updates each, and so is any other layout, with the install command. `--dry-run` prints the root and the command and runs nothing |
| `maxon <file>.maxon [args...]` | a first argument ending in `.maxon` runs that file as `execute` does, with the words after it as its arguments, maxon's form for a file whose first line is `#!/usr/bin/env maxon` |
| `maxon execute <file\|dir>` | compile to the compiler's directory of the temporary directory (`minimaxon`, under `TEMP` on Windows and `TMPDIR`, or `/tmp` when that is unset or empty, elsewhere, where every executable the compiler and its tests build goes, so that a scanner can be told to leave that one directory alone), as `minimaxon-execute-<process id>-<name>.exe`, and run; exits with the program's code |
| `maxon check [--tests] [--codegen [--verify-ir]] <file\|dir>` | diagnostics only, exit code 1 when there are any; `check runtime` checks the runtime's source and holds it to the functions the compiler calls (see "The runtime" in COMPILER.md); `--tests` checks every module's files of tests (`.maxtest`) with its source; a `.maxtest` file named as the path is checked as `test` compiles it, with the source of the project around its directory and no other file of tests (`--tests` adds none); `--codegen` also carries every function of the modules, and every instance of a generic they make, through lowering, the optimizer and code generation for the target, whether or not anything calls it, and links and writes nothing, as maxon's `check-stdlib` does for the library (a generic with no instance is checked against its bounds and compiled for none, as there); `--verify-ir` then verifies that code as `build`'s does |
| `maxon corpus [--update-positions] [--behaviours] [--manual] [--slowest=N] [--repeat=N] [--worker-counts=N,N,...] [--env-runner=path] [--executables=N] [--target=<arch>-<os>] [dir\|file.maxon]` | run the corpus (default: the nearest `tests` directory from the executable upward; see "Tests" in COMPILER.md), or the one program at a path, compiled for the target and run through its runner; `--repeat=N` runs each program N times as the jobs `file#1`..`file#N` that share one compile, side by side in the runner's window |
| `maxon spec-test [dir\|file.md] [--filter=PATTERN]... [--shard=K/N] [--network] [--verbose] [--interpret] [--require-passed\|--skip-passed] [--record-passed] [--no-shared-library] [--only-errors] [--executables=N]` | run maxon's spec tests (see "Tests" in COMPILER.md), by default those of the nearest `specs` directory from the executable upward; `--filter=PATTERN` (repeatable) runs only the tests whose label `<spec>/<test>` (the spec file's name without `.md`) holds a pattern, and a pattern that selects no test refuses the run; `--shard=K/N` runs the K-th of N parts of the spec files, a file being in part (H mod N) + 1 for H the first 64 bits, big-endian, of the SHA-256 of its name without `.md`, so every host cuts the same parts (the filters are judged before the cut), as maxon's `spec-test` does |
| `maxon run [<task> [args...]] [--output=<path>]` | run a task of the `.maxtasks` file of the working directory, or with no task list them, as maxon's `maxon run` does (see "Project files" in COMPILER.md); a task that describes a build has it built with the options of `build`, `--output=` among them |
| `maxon test [target] [dir\|file.maxtest] [--filter=P]... [--list [--build]] [--json] [--no-timing] [--isolate] [--bail[=N]] [--timeout=MS] [--color=auto\|always\|never] [--debug-info] [--compile-only] [--manual] [--target=<arch>-<os>]` | maxon's `test`: run the tests of the modules under the directory (the working directory when none is named), or under the source root of the target of its `.maxproj` file, or of one file of tests (see "Project files" in COMPILER.md): the `test` declarations of their files of tests (`.maxtest`), staged with a dispatcher into one executable, which is run once for each file of tests (once for each test with `--isolate`), the files' processes at once, and reported test by test as PASS, FAIL, CRASHED, TIMED OUT, DID NOT RUN or LEAKED (see "Tests" in COMPILER.md); exit 0 when every selected test passed, 1 when one did not or nothing was selected, 2 for a command line it refuses. `--filter=P` (repeatable, comma-separated, case-insensitive) selects the tests whose name or file holds a pattern, and a pattern that selects nothing refuses the run; `--list` prints the selected tests and runs nothing (`--build` builds the executable too); `--json` prints the report as one JSON document; `--bail[=N]` claims no new process after N failures; `--timeout=MS` kills a process that runs longer (default 120000); `--compile-only` builds the executable for the target and runs nothing, and without it a target other than the host's is refused, as the executable runs only on the host |
| `maxon selftest [--compile-only] [--manual]` | run the compiler's own tests: `test maxon-bin`, from the root of the repository; the files of tests named `*.manual.maxtest` are left out, and named under the summary, unless `--manual` |
| `maxon debug --symbolize <exe> <offset\|image=0x<offset>\|rip=0x<address>>...` | name the function, `file:line:column` and the inlined calls of code offsets (decimal or `0x` hex) of an executable that `build --debug-info` made, or of the address of a fault line, from the sidecar beside it, refusing one that describes another build (see "Debug info" in COMPILER.md) |
| `maxon debug --dump-info <exe> [header\|files\|functions\|types\|lines\|inline\|layout]...` | print the sidecar's sections, every one when none is named |
| `maxon debug --batch --commands=<cmd;cmd;...\|@file> [--stop-timeout=<seconds>] <exe> [-- <args>...]` | debug an executable that `build --debug-info` made, on x64 Windows: launch it under the debugger, run the commands and write one JSON event per line, maxon's batch mode (see "Debug info" in COMPILER.md) |
| `maxon debug [--stop-timeout=<seconds>] <exe> [-- <args>...]` | debug it in a conversation, maxon's: the commands are read from standard input after maxon's prompt, `(maxon debug) `, and each is answered in maxon's text (see "Debug info" in COMPILER.md) |
| `maxon monitor [--filter=log\|mm\|sched\|all] <exe> [args...]` | run a program built with `--debugstream` under maxon's monitor: publish the debug stream's segment, print each event of the log family as `[+SSSS.mmm] <event>` and a summary on standard error, and exit with the program's code (see "The debug stream" in SUBSET.md) |
| `maxon cache [trim\|clear]` | say where the build cache is and how many files and bytes it holds; `trim` deletes what a trim would (the files unused for five days) whether one is due or not, `clear` every file the cache wrote (see "Build cache" in COMPILER.md) |
| `maxon rewrite --keyword=old=new <path>...` | rename a keyword by token in the `.maxon` files and the Markdown code under the paths (see "Changing the language" in COMPILER.md) |
| `maxon rewrite --services <path>...` | write `service` for the `type` of each type that a `spawn` in the programs under the paths starts (see "Changing the language" in COMPILER.md) |
| `maxon rewrite --owners <path>...` | write the ends of the owners of services that the programs under the paths leave unended (see "Changing the language" in COMPILER.md) |
| `maxon rewrite --single-line-if [--check] <path>...` | write as a single-line if each block if that says the same in that form (see "The subset" in SUBSET.md); `--check` writes nothing, names the file and line of each one and exits 1 when there is one |
| `maxon ircount <file.ir> (op=NAME\|call=SYMBOL)...` | development only: print how many lines of an `--emit-ir` file are the operation NAME or a call of SYMBOL, as `op=bounds 3`; the counting of the corpus's IR expectations (see "Tests" in COMPILER.md) |
| `maxon qualify <dir>...` | write the module's path before each bare name of another module's declaration in the projects, a project named by a file of tests (`.maxtest`) being that file read with the source around it, of which only the file is changed (see "Changing the language" in COMPILER.md) |
| `maxon rename [--prelude=f,...] [--rules=file] <rule>... <program>...` | rename a built-in type or rewrite the calls of a built-in method by the declaration the checker resolved, never by text: `Array.append=push`, `Array.insert=insert({at}, value: {item})`, `Array.pop.unwrap=try {call} otherwise panic("empty")`, and a free function's whole call: `readFile().unwrap=try File.readText({path}) otherwise panic("unread")` (the rules are in `maxon-bin/driver/rename.maxon`); a program named by a file of tests (`.maxtest`) is that file read with the source around it, of which only the file is changed |
| `maxon fmt [--check] <path>...` | put the `.maxon` files and the Maxon code blocks of the `.md` files under the paths in the one layout; `--check` changes nothing and exits 1 listing the files that are not in it (see "Layout" in SUBSET.md and "Changing the language" in COMPILER.md) |
| `maxon fix [--check] [--choices] <path>...` | apply the change that each diagnostic names, round by round, until the program checks clean or what is left names none (`maxon-bin/driver/fix.maxon`). It makes a change only where it is the one change that keeps what the program means; where several changes differ in what the program does (a copy, where the program may mean one value that two names share), it makes none, and the diagnostic stands, its message naming each. `--choices` makes the change the diagnostic names there too: only a run over the spec files or the library passes it, never a person's `fix` or the converter's. A path is a `.maxon` file, a program of its own; a file of tests (`.maxtest`), checked as `test` compiles it, with the source of the project around the directory that holds it, of which only the file of tests is changed; a project's directory, whose `.maxon` and `.maxtest` files are all fixed; or spec files, whose tests' maxon blocks are fixed (see "Tests" in COMPILER.md). `--check` changes nothing, names each file it would fix and exits 1 when there is one |
| `maxon interp <file\|dir> [--seed=N] [--frees] [--race]` | development only: run under the tracking interpreter, which runs frozen values, services and their messages, and reports a violation of the memory model; `--frees` lists the values freed, in order; `--race` runs the race oracle, which the test runner and `fuzz` always run |
| `maxon fuzz [--seed=N] [--count=N] [--schedules=N] [--keep=DIR] [--native] [--proofs] [--concurrent] [--services] [--dump]` | development only: write random programs, check them and run them under the interpreter (`maxon-bin/fuzz`), each staged in the library tier; `--native` also runs the executable of each that compiles and compares it with the interpreter; `--proofs` writes programs that aim at the range analysis's proofs instead; `--concurrent` programs of parallel loops, async lends and services, each under six schedules whose outputs must agree; `--services` runs the send graphs of up to four services under the interpreter's oracles of backpressure instead (see "Tests" in COMPILER.md) |
| `convert [--specs [--advance-source]] [--write] [--check] [--out=DIR] [--listing=FILE] [<path>...]` | the converter, a Maxon program of its own (`convert/`, which neither the seed nor `maxon-bin/` builds: `maxon build convert --output=bin\convert.exe` builds it, as the gate does once in each run that converts the library or the specs, and the gate's step "converter" checks it with `check convert --tests` and "layout" holds it to `fmt`): convert existing Maxon `.maxon` source files to minimaxon syntax and layout, marking unsupported constructs with `// TODO` comments and warnings on stderr; `--check` writes nothing and prints each kind of warning with its count and files, most frequent first (run `maxon qualify` after converting a project of several modules); `--specs` converts maxon's spec files, which is how `specs/` is made. Formatting each converted snippet with the compiler's `fmt` is most of a conversion, so `--layout-cache=FILE --layout-key=KEY` keeps each snippet's layout in FILE and takes it from there while KEY is the one the file was written for, and `--layout-dir=DIR` has the compiler format the snippets from DIR, not from the directory of temporary files (on Windows reading files just written there took ten times as long); `gate specs` passes `bin\specs-layout.cache`, the digest of what `fmt` runs (`maxon-bin/syntax`, `ast`, `diag`, `table`, `maxon-bin/driver/fmt.maxon`, `runtime/`, `stdlib/`; a change to the checker is none of them) as the key, and `bin\specs-layout\` A source file's top-level declaration of a name that minimaxon has built in (the tables of the built-ins, from which `gen/builtin` writes `convert/builtins_gen.maxon`) is left out, with the comment above it, since the built-in is the declaration every other module uses; a spec test's program keeps one, as a program may declare such a name. Maxon's `WaitDeadlineMs` is written `Count` unless the file declares it (the library's Subprocess does, for its own `MxWaitDeadline`). The types of maxon's Subprocess that the compiler builds in too are declared by the library under the prefix `Mx` (`MxSubprocess`), and a spec test that runs a child through `Subprocess` names them so (see "Where it differs from Maxon" in DIFFERENCES.md). A capability word before a type argument (`Array with immutable Key`) is left out (see "Where it differs from Maxon" in DIFFERENCES.md). A block that is the first operand inside brackets (`let n = (try f() otherwise 'e' ... end 'e') as T`, `xs.push(match x 'm' ... end 'm')`) is bound on lines of its own before the line, since minimaxon reads no line break inside brackets. A spec test whose expected output names a line of its own program (`main.maxon:9`) keeps each blank line inside a body as an empty comment, which the layout keeps, so its lines stay where maxon's are. It lays out what it converts with the compiler's `fmt`: the gate's, `maxon-bin\.maxon\maxon.exe` in the repository, or the compiler the environment variable `MAXON_COMPILER` names A library file's cast of a raw buffer to the bare `__ManagedMemory` (maxon's `as isolated __ManagedMemory`) is left out, since the row's buffer is one already. |
| `bin\sample.exe [-threads] [-top N] [-focus TEXT,...] [-o FILE] <exe> [arg...]` | profile an executable that `build --emit-map` made: `sample/`, a Maxon program over the library's `Sampler` (`maxon build sample --output=bin\sample.exe` builds it), runs it, samples its main thread (with `-threads`, every thread that ran since its last look) every millisecond, walks its `rbp` frames in the stack the `Sampler` copied (64 KiB above the stack pointer), and prints the functions by self and by total samples, with the callers of the 15 top ones and of those whose symbol contains a `-focus` text, and the wall time; code outside the image (a Windows DLL) is charged to the function that called it, found by scanning the copied stack; the program's own output is written when it ends, and `sample` exits with its code. x64 Windows only: on Linux and macOS the `Sampler` captures threads too, but no frame walk or map is written for them, and the tool says so |
| `.\gate.ps1 selfab [--base=REV] [--base-compiler=EXE] [--runs=N] [--full] [--note=TEXT]` | compare the self-build of two versions of the compiler: A (`--base`, a git revision, `HEAD` by default, checked out in a temporary worktree; or `--base-compiler`, a C1 made of its sources) and B (the working tree). Each is built as C1 by its own seed, copied with its C1 into a temporary directory (so the checkout is never touched) with a build cache of its own and built once to warm that cache; then N times (11 by default), a comment line no earlier run wrote is added to the end of one source file of the leaf module `driver` or of the low module `diag`, and the rebuild of `maxon-bin/` is timed on both, interleaved with the order alternating. The tool prints, for each of the two modules, the medians, their ratio and the range of the ratio over the pairs of runs. `--full` times instead `<C1> build maxon-bin` with the cache off (`MAXON_RUN_CACHE_ROOT=off`), after one run of each that is not counted. It also prints the share of a build that `--timings` gives the `bodies` and `verify` stages (the check of function bodies), and the count in the IR that `--emit-ir` writes (after the optimizer) of the `bounds` operations and of the calls of `rt.panicEmptySlot` (counted for both versions by the working tree's `ircount`), the run-time tests that a compiler made by each version still holds; the failures that a `try xs.get(i)` takes to its handler are not among them. `--note`, with `--full`, also prints a row for `docs/self-compile-times.md`. It runs under the machine-wide lock, works on Windows, Linux and macOS, and is a command of the gate written in Maxon (`gate/selfab`, `gate/README.md`); `--base-compiler` is a path from the repository's root |

`build` and `test <module dir>` keep each module's code in the build cache and link the code of a module whose key did not
change from it (see "Build cache" in COMPILER.md); `MAXON_RUN_CACHE_ROOT=off` compiles without it, and `--verify-cache` (development only) compiles every module
and stops with an internal error at the first whose code or summary differs from the entry the cache holds under its key. The
compiler reads its command line as maxon's does (`maxon-bin/commandline`, one roster of the commands and one of the options, each option with the commands that take it): the first word that names a command is the command, and the options may stand anywhere; a lone `-` is a word, and what follows `--` and the word `execute` is a program's. Before anything runs, an option that only other commands take is refused with `error: <option> is taken only by <commands>; <command> does not take it` and the command's `Usage:` line, then the first option no command takes with `error: unknown option: <option>` and the list of the commands on standard output, or the first option that takes a value and is given none (`--output=`) with `error: invalid option value: <option>`, then an empty word with `error: invalid argument: an empty word names nothing`; each exits 1, and 2 for `test`, whose 2 says that nothing ran. A word where the command stands that names none is `error: unknown command: <word>`, and options with no command are `error: no command given; <option> names an option rather than one`, each with the list and exit 1; no argument at all prints the version, maxon's early-preview warning and the list, and exits 0. The list ends with the way to `help`, and a command's own refusal of its words names its usage line and `help <command>`. As maxon's, every argument after the word
`execute` is the program's path and then its arguments, so a flag of the compiler stands before the word (`maxon --target=x64-linux
execute f.maxon a -b`), and the program runs as though started by name: the compiler's standard streams, environment and working
directory are its own and its exit code is the compiler's. `execute` and the test
runner (the corpus and the specs) build their executables in the temporary directory under names that hold the process id
(and, for the runners, the test's number in the run), so two tests and two compilers running at once never write the same
file. A runner deletes each test's
executable when it can, tries again for the others when the run ends, and says in one line on standard error how many it could
not, which never changes the exit code.


`--define=NAME=VALUE`, maxon's, replaces the written-out default of a top-level string constant of the program's own modules
(on `build`, `check` and `run`; `test` and `execute` take none, as maxon's, and refuse it): the
name is the constant's bare name or its module's path and name (`a.b.Name`; a constant of a root-level file has only the bare
spelling), the value is everything after the first `=`, a pair with no `=` is refused with maxon's `error: invalid option value`,
and a later define of a constant wins over an earlier one. The parse of each module of the program binds the defines to the
constants it declares and replaces each default it binds, before any initializer is read, and the project's task `parsed`
(`maxon-bin/driver/defines.maxon`) refuses, with maxon's messages and no place, a define that names no constant (`E3149`), more than
one (`E3150`, naming each with its file, line and column), or one whose initializer is not a lone string literal (`E3151`). The
values a module's constants were given are mixed into the digests of its source and its public text, so a build with another
define compiles the module again, and every module that names it, and a module of the library never depends on a define (see
"Where it differs from Maxon").
`--debug-info` (on `build`) writes the executable's debug info beside it, as `<out>.mxdbg`, and leaves the executable byte for byte the one a build without it makes; `--no-debug-info`, maxon's spelling, writes none, as a build does by default (see "Debug info" in COMPILER.md).
`--emit-ir` writes the IR of every function beside the executable, as `<out>.ir`, in SSA form as instruction selection gets it, and `--emit-map` the map of its code,
as `<out>.map`: a line per function and routine the link kept, in address order, with its RVA and size in hexadecimal
and its symbol, which `sample/` reads. A profile of `maxon-bin/` is three commands:
`.\maxon-bin\.maxon\maxon.exe build sample --output=bin\sample.exe`, `.\maxon-bin\.maxon\maxon.exe build maxon-bin --output=bin\prof.exe --emit-map`, then `.\bin\sample.exe bin\prof.exe check maxon-bin`.
`--verify-ir` checks the IR of every function with the IR verifier (see "The IR" in COMPILER.md) as lowered and again in SSA form, before code is made, and holds
the register allocation of every function to its invariants (spilling's to `verifyPressure`, colouring's to `checkColouring`), and stops the compile
with an internal error naming the rules the first broken function breaks. `--timings` (on `build`, `run`, `execute` and `check`) prints on standard error, once the stages have run, a table with one line for
each stage of the task graph: the wall time its tasks took, in milliseconds, and its share of the total, a `ranges` line for the part of the `verify` stage that the range analysis took, the five modules whose
tasks took longest, and, for a `build`'s link, the instance copies it dropped and their share of the code; a `build` prints it for the runtime's compile, which every build does first, and for the program's. A
`build` or `check` runs its tasks on every core, so the stages' times add up to the work the compile did, which is more than
its wall time. The clock is read twice per task and only when the flag is on.
Beneath the stages, a compile that optimized code splits the lower and inline stages by phase (`opt.OptPhase`): the lowering itself, then
each pass of the optimizer (SSA construction, jump threading, the folds, the expansion, inlining, the analyses the passes after
inlining share, rotation, LICM, CSE and copy elision) and the cache's summary, each by its share of the stage. A compile that
emitted code splits the emit stage by phase (`backend.EmitPhase`): selection, the blocks'
layout, and per spilling round the graph, liveness and pressure, then spilling's sweeps and edits, colouring, the rewrite out of
SSA, `--verify-ir`'s checks and encoding, each by its share of the stage; the clock is read at each boundary of a phase.
`--trace=<file>` (on `build` and `check`) writes the timeline of the compile's tasks to the file in Chrome's trace format
(`chrome://tracing`, Perfetto; `maxon-bin/driver/trace.maxon`): a span for what ran before the tasks (the runtime's compile and the
discovery), one for each task that ran, named by its stage and module, with its number in the graph and the tasks it waited on
in its arguments, and the idle time between them. A behaviour cannot tell which worker runs it, so the spans are laid on lanes,
each on the lowest lane free when it starts: as many lanes as tasks ran at once, never more than the workers, and a gap on a
lane is a worker idle. The clock is read twice per task and the spans kept only when the flag is on. `bin\sample.exe
-threads` samples every thread that ran since its last sample, rather than the main thread only.
`--count-allocations` builds an executable that counts its live heap boxes (see "Counting allocations" in COMPILER.md); it is for
development, and `maxon corpus` always uses it. `--count-bounds-tests` (development only, on `build` and `execute`)
builds an executable that counts the bounds tests it runs, those of an access by index that the range analysis did not prove
(an array's, a view's, a slice's, a word read of bytes, the runtime's checked element entries), and writes `bounds tests: <n>` on
standard error once main returns or `Process.exit` ends the process: each such access adds one to a word of the stub's
(`g.boundsTests`, an atomic add before its test), and main's green thread passes the word to the runtime's `reportBoundsTests`,
as the stub's `rt.reportBoundsAtExit` does where the link settles `Process.exit`'s `rt.boundsTestsAtExit` as it. A build without it emits none of this, so its executable is the same,
and the flag is part of the cache's key. `--fast-preemption` (a debugging aid that usage does not list, on `build`, `execute`,
`run`, `corpus` and `spec-test`, the last two building every program with it) builds an executable whose monitor stops a green
thread after 100 µs rather than Go's 10 ms (`runtime/monitor.maxon`): its lowering calls `rt.preemptSliceFast` wherever the
monitor calls `rt.preemptSlice` (`ir.fastPreemptionSwaps`, `ir.settledTarget`), and every other build copies `rt.preemptSlice`
into the monitor as the constant it is, so a build without the flag is byte for byte what it was before the aid. The flag is
part of the cache's key. A value that a stop between two instructions breaks (a lent place in a frame that has ended, which
`rt.asyncPreempt`'s saving of the registers below the stack pointer overwrites) then shows in minutes rather than in hundreds of
builds. `.\gate.ps1 preempt [--runs=<n>]`, run by hand when the lowering of places, the register allocator or the
runtime's stop moved, builds the compiler with it and has that compiler build `maxon-bin/` n times (30 by default), uncached, three
at once, naming each build that fails; it is no step of the gate, a round taking minutes. `maxon corpus --behaviours
--fast-preemption` runs the programs that schedule behaviours under it. `--reverse-modules` (development only) runs the modules of each stage
in another order that still puts each after the modules it names: the modules that name nothing of each other in the
reverse of their usual order. The executable must be byte for byte the one a plain build makes, since nothing a module
makes depends on when it runs. `--verify-reads` (development only) names the task, in the internal error, that reads a type or
function entry its view of the project does not hold (each task of a module always runs in a view that holds only the
products of the stages it waited on, as the executor of services gives it); the output must be the same as without it
(`check.ps1` checks `maxon-bin` with it). `--update-positions` makes `test` rewrite the `at L:C` of an
`expect-error` whose code was reported at another place, and count the test as passed.


### Exit Codes

| Code | Meaning |
|------|---------|
| `0` | Success |
| `1` | The command ran and failed: a compile error, a failing check, a command line it cannot act on |
| `2` | A command that needs a path was given none (its usage line is printed); `check --verify-ir` without `--codegen`; and, for `maxon test`, a command line it refuses or a run that could not happen (`1` is a failed or empty selection) |

Some commands forward another process's exit code instead: `maxon execute` returns the program's, `maxon run` the task's,
a project file's program that exits non-zero without describing a build ends the command with its code, and `maxon upgrade`
returns the install script's.

A compiled program ends with its own `main`'s code, or with one of the runtime's:

| Code | Meaning |
|------|---------|
| `1` | A panic, and a bad `MAXON_HASH_SEED` or `MAXON_HASH_TIER` (below) |
| `70` | A fatal error of the runtime: `fatal error: <reason>` on standard error |
| `99` | The leak check: a program built with `--count-allocations` (as `maxon test` and `maxon corpus` build every program) returned from `main` with a box, a behaviour or a green thread still live. `maxon test` reports it as `LEAKED` |
| `141` | On Linux and macOS, a write to a standard stream whose reader has gone, where SIGPIPE did not already end the process |

### Environment Variables

**Read by the compiler:**

| Variable | Read by | Effect |
|----------|---------|--------|
| `MAXON_RUN_CACHE_ROOT` | every `build`, `check`, `run`, `test` and `cache` | The build cache lives under `<value>/maxon`. Consulted first; the value `off` turns the cache off |
| `USERPROFILE` (Windows), `HOME` (elsewhere) | the same | The cache lives under `<value>/.maxon/cache` when `MAXON_RUN_CACHE_ROOT` is unset or names no directory the compiler can make |
| `LOCALAPPDATA` | the same, on Windows | Then `<value>\maxon` |
| `TEMP` (Windows), `TMPDIR` (elsewhere) | the same | Last resort for the cache, `<value>/maxon`; also the directory the compiler's own subdirectory of temporary files (the runner of a project file, `execute`'s executables, the test runners') is made in |
| `NO_COLOR`, `TERM` | `test --color=auto` | Set `NO_COLOR`, or `TERM=dumb`, to turn colour off |
| `MAXON_IMAGE` | `upgrade` | Marks the container image; `upgrade` refuses and names `docker pull` |
| `MAXON_INSTALL` | `upgrade` (written, not read) | `upgrade` sets it for the install script to the install the running compiler sits in |
| `SystemRoot` | `upgrade`, on Windows | Where Windows PowerShell is found to run the install script |
| `MAXON_BUILD_DESCRIPTION` | the program of a project or task file (written, not read by the compiler) | The file the program's `Build` calls write the description of the build to; see [Describing a build](/docs/cli/project-structure/#describing-a-build) |
| `MAXON_COMPILER` | the program of a project or task file (written, not read) | The path of the compiler running it, so the program can ask that compiler, for example for its `maxon version` |
| `MAXON_SECOND_STAGE` | `build` (project target) | Set to `1` for the program a build with `rebuild_with_output` runs; a build that finds it set ends at its own output. See [Building again with the written program](/docs/cli/project-structure/#building-again-with-the-written-program) |
| `MAXON_MAX_PROCS` | `test`, `spec-test` | Sets the worker count of the runner's own processes, and reaches each program it starts |
| `MAXON_TEST_SCRATCH`, `MAXON_TEST_PROJECT_SCRATCH` | `test` (written, not read) | Set for each test process to its two scratch directories, read through [`TestScratch`](/docs/stdlib/testing/#testscratch) |
| `MAXON_HASH_SEED`, `MAXON_HASH_TIER` | `interp` and the runners | The interpreter reads them as a compiled program does (below) |

**Read by a compiled program at run time:**

| Variable | Effect |
|----------|--------|
| `MAXON_MAX_PROCS` | The number of processors the green-thread scheduler runs on. Default: the processors the process may use. A decimal number from 1 to 2147483647, optionally led by `+`, sets it exactly, above the machine's count as well as below it; any other value is ignored. `Scheduler.processorCount()` answers the resulting count |
| `MAXON_PREEMPT` | `off` stops the scheduler from preempting a green thread that holds a processor, for a deliberate, reproducible run. Unset, empty or `on` is normal preemption. Any other value aborts the program at start |
| `MAXON_HASH_TIER` | Forces the tier the seeded hash ([`Hasher`](/docs/stdlib/data/#hasher), [`KeyedHasher`](/docs/stdlib/data/#keyedhasher), and every `String`, `Character` and `Array` `hash()`) runs on: `aes` or `software`. Unset or empty takes the best tier the host has. A value that names no tier ends the program before `main` with exit code 1 and `MAXON_HASH_TIER=<value> is not a hash tier: expected aes or software` on standard error, and a tier the host lacks with `... is not available on this host: its best hash tier is <best>` |
| `MAXON_HASH_SEED` | Pins the process's hash seed, otherwise drawn from the operating system at startup, and the sequence of seeds [`HashSeed.random()`](/docs/stdlib/data/#hashseed) draws. The value is 16 hexadecimal digits, upper or lower case. Unset or empty draws a seed; any other value ends the program before `main` with exit code 1 and `MAXON_HASH_SEED=<value> is not a hash seed: expected 16 hexadecimal digits` |
| `MAXON_TRACK_DESCENDANTS` | Set by `maxon test` and `spec-test` for every program they run. A value starting `A` arms descendant tracking when the program starts, so [`Process.endDescendants()`](/docs/stdlib/io/#process) finds every process it started; the text after the `A` is the token the program ends each standard-error frame with when it names a process left running; the program then rewrites the `A` to `D`, so the processes it starts inherit the variable without arming. With any other value, or unset, a program that calls `Process.endDescendants()` tracks its descendants from startup, for that call alone |
| `MAXON_COUNT_PREEMPTS`, `MAXON_COUNT_SLOWED_SENDS` | `on` writes, on standard error once the scheduler is drained, the counts of what preemption did or of the sends that backpressure slowed. For measuring the runtime |
| `MAXON_DEBUGSTREAM` | Names the shared segment a `--debugstream` program writes its events to; `maxon monitor` sets it, and you do not |

`MAXON_HASH_SEED` and `MAXON_HASH_TIER` are a testing switch: a program reads them only when it was built with `--hash-env`
(a flag of `build`, `execute` and `interp` that usage does not list, which `corpus`, `spec-test`, `test`, `selftest` and
`fuzz` imply for every program they build), and checks both before `main`. A program built without it draws its seed from
the system's entropy and takes the best tier. A pin is readable by the program and inherited by the processes it starts, and
gives no collision resistance against anyone who knows it, so a deployed program runs unpinned.

The compiler keeps no log of its own: `--log=`, the memory censuses and the other diagnostic options of the old compiler's
`build` are not in this one. `--timings` and `--trace=<file>` (above) show where a compile spends its time. They return in a
later release.

## Not yet in this compiler

The old compiler had these; the compiler of `maxon-bin/` brings them back in a later release, and until then the command or
flag is refused or absent.

- `maxon lint` (#414) and `maxon check-scriptlib`, and scriptlib (`.maxon` scripts that import the compiler's script library) (#423).
- The language server (`maxon lsp`, #405) and the VS Code extension's features that need it (#406); `vscode-extension.yml` stays off until it returns.
- The MCP server (`maxon mcp`), and the agent instructions it served (#407).
- The debugger on Linux and macOS (#408; `maxon debug` runs on x64 Windows; `--symbolize` and `--dump-info` work everywhere), its missing REPL commands (#409), and `dap-server` (#411).
- WebAssembly output (#425), the sanitizer (#424), and coverage (#412).
- `scale-test` and the scale-rows workflow (#415).
