# Maxon CLI Reference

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
| `maxon check [--tests] [--codegen [--verify-ir]] <file\|dir>` | diagnostics only, exit code 1 when there are any; `check runtime` checks the runtime's source and holds it to the functions the compiler calls (see "The runtime" in COMPILER.md); `--tests` checks every module's files of tests (`.maxtest`) with its source; `--codegen` also carries every function of the modules, and every instance of a generic they make, through lowering, the optimizer and code generation for the target, whether or not anything calls it, and links and writes nothing, as maxon's `check-stdlib` does for the library (a generic with no instance is checked against its bounds and compiled for none, as there); `--verify-ir` then verifies that code as `build`'s does |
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
| `maxon qualify <dir>...` | write the module's path before each bare name of another module's declaration in the projects (see "Changing the language" in COMPILER.md) |
| `maxon rename [--prelude=f,...] [--rules=file] <rule>... <program>...` | rename a built-in type or rewrite the calls of a built-in method by the declaration the checker resolved, never by text: `Array.append=push`, `Array.insert=insert({at}, value: {item})`, `Array.pop.unwrap=try {call} otherwise panic("empty")`, and a free function's whole call: `readFile().unwrap=try File.readText({path}) otherwise panic("unread")` (the rules are in `maxon-bin/driver/rename.maxon`) |
| `maxon fmt [--check] <path>...` | put the `.maxon` files and the Maxon code blocks of the `.md` files under the paths in the one layout; `--check` changes nothing and exits 1 listing the files that are not in it (see "Layout" in SUBSET.md and "Changing the language" in COMPILER.md) |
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


### Logging

Every command but `cache`, `dap-server`, `fmt`, `help`, `mcp-server` and `upgrade` accepts a logging
option. With [`maxon execute`](#maxon-execute), a `--log=` after the path belongs to the program; written
before the command word (`maxon --log=compiler:debug execute app.maxon`) it is the driver's, and it also
brings back the build output `execute` otherwise keeps quiet.

| Option | Description |
|--------|-------------|
| `--log=LEVEL` | Set every category to `LEVEL` |
| `--log=CATEGORY:LEVEL` | Set one category to `LEVEL` |

**Levels:** `none`, `error`, `info` (the default), `debug`, `trace`

**Categories:** `compiler`, `lexer`, `parser`, `semantic`, `ir`, `codegen`, `binary`, `testing`

Log lines go to stderr, prefixed with the category and level (`[CMP] INFO: …`). An unrecognized spec
stops the command before it runs, with `error: invalid option value: <arg>` and exit 1 (2 for
`maxon test`). `maxon test` lowers the level to `error` unless you pass
`--log=`, so its stdout is only the report, and `maxon lsp-server` lowers it the same way for its whole
session.

```bash
maxon build app.maxon --log=codegen:trace
maxon build app.maxon --log=compiler:debug   # per-phase time and memory as a table
maxon build app.maxon --log=error            # only errors
```

**The type-name table.** `--log=compiler:debug` also prints one line for each source file a fold merges —
`typeNames <path>: <N> names, <B> bytes, reserved <RN> names / <RB> bytes, rehashes <H>, regrowths <G>` —
the names that file interned and the arena bytes they occupy, what its table reserved ahead of them, and
how many times the table rehashed or had to grow. A compile's first fold merges every file; a later fold
merges only the files from the first one whose parse changed, so a file can report more than once.

**The merge.** The front end folds every file's parse into one module, and folds again each time that
module reaches a standard-library body the round before left unbuilt. Each of those rounds prints
`merge: <K> fold(s), <R> of <N> file(s) re-merged` — the folds the round took, and how many of the
program's `N` files its last fold merged; it kept the other `N − R` from the fold before.

**The shared library memo.** A process that compiles many programs — a `spec-test` worker, the MCP
server, the language server — keeps each library file's tokens and parse across compiles, and
`--log=compiler:debug` prints one `shared stdlib memo` line per compile: the token, active-token and
producer-mask hits, the files admitted and held, then the parse artifacts held, the parse hits, misses and
publishes, how many held parses missed because ids they reference moved, and whether this program may
share library parses at all (`shareable`, or the reason it parses the library cold: `shadowed`,
`namesOverlap`, `rootInsideStdlib`). A view or parse loaded from the [library cache](#the-library-cache)
counts as a hit here.

**The library cache.** After its front end, every compile prints one line:

```text
library cache — baseline <loaded|built|unused>, <n> loaded, <n> written, <n> rejected, <n> library file(s) swept, <n> library file(s) parsed
```

`baseline` says where the library's declarations came from: `loaded` from the cache, `built` by this
compile (which then wrote them), or `unused` when the program sweeps the library itself. The counts are the
cache entries this compile loaded, wrote and rejected, then the library files whose declarations it swept
and the library files it parsed. `rejected` includes the entries removed, and a damaged `hash-seed`
replaced, when this compile wrote the tier's seed. The lines prefixed `library cache:` say why an entry was
rejected or a baseline went unused, or, as `no library cache: <reason>`, why the compile ran without it.

**The whole-program index.** After the front end, `the whole-program index after the front end: <field>=<value> …`
lists the fields of the index's fingerprint, each a count or a digest, so two compiles of one program can be
compared field by field.

**The scratch band.** A compile that enforces the lint rules runs each lint-only audit over a scratch band of
the index, and `a scratch band rewound <R> instance rows, <W> journaled writes` says how much one audit wrote
before the index was put back as it was.

**The front-end pool.** `front end: <W> worker(s) over <P> processor(s), <n> file(s), <n> adopted` sizes
the pool that lexed and parsed the files no memo held. `adopted` counts the workers handed the signature
index before they parse: a warm compile of a one-file program adopts at most one. The next line,
`front end index overlay: <n> allocations`, is the allocation count of creating the overlay a parse
writes into over the index the workers share. The line after it, `front end index copy: <n> allocations`, is
the allocation count of one whole copy of that shared index, the figure the overlay's count is read against. A compile that keeps that work on the compiling thread prints
`front end: serial, in process, <n> file(s) — <reason>`. The work stays there when the compiler's runtime
cannot move a shared-record graph between threads, and under [`--allocations-by-tag`](#maxon-build), whose
tally attributes each stage to the thread that runs it.

**The Std fan-out.** `--log=codegen:debug` prints `stdFanOut: <N> of <M> function(s) hold an op`: the
per-function Std passes run on a worker pool over the `N` of the module's `M` functions that hold at least
one op. An unreached library body holds none, so `N` follows what the program reaches. The next line,
`stdFanOut: <W> worker(s) over <P> processor(s), <N> function(s)`, sizes that pool.

**The census by tag.** [`--census-by-tag`](#maxon-build) adds a third table under the residency one: the
live heap at each phase boundary broken down by the type each allocation was tagged with. It prints the
top five buckets for every phase sampled, then the whole table for the phase whose *live* level was
highest (or for the named phase, when one is named), and closes with three lines that bound what the table
can be trusted to say — the OS-direct mappings and allocator overhead no row counts, how many live slots
carry no box header (those are attributed by whatever their first word holds, so they land in
`(unattributable)` or in a bucket that is not theirs), and a self-check comparing the buckets' sum and the
tally's own walk against `slabLiveBytes`. A tag past the end of the table is `(overflow)`, and bucket 0,
which no type's tag occupies, is `(untagged)`.

The census samples the heap once per boundary: `lex` and `directives` at the end of the front end's lexing
drain, from one walk of the heap, and `parse` at the end of its parse drain. A phase that runs on the
Std-pass or backend worker pools (`isel` and `encode` inside `regalloc`, the Std passes inside
`stdFanOut`) has no boundary of its own, because the work of concurrent workers cannot be told apart.
Naming one yields a report that says so and names the driver phase to name instead.

Without `--log=compiler:debug` the flag still samples, but the numbers go only to `--metrics=<path>`.

```bash
maxon build app.maxon --log=compiler:debug --census-by-tag
maxon build app.maxon --log=compiler:debug --census-by-tag=regalloc  # one phase, on a large compile
```

**The allocations by tag.** [`--allocations-by-tag`](#maxon-build) answers the other question: not what
the heap is *holding* at a boundary but what the phase *asked for* between two of them, which is the
figure an allocation that is freed before the boundary appears in at all. It prints the top five buckets
for every phase, then the whole table for the phase that allocated most, and closes with a self-check:

```text
Σ over the sampled phases and buckets = <X> (and <N> more outside the phases sampled), the run's own allocation total at the last boundary = <Z> — equal
```

Each interval between two phase boundaries is credited to the innermost phase open across it, so a phase
that excludes a nested one (`load` and `loadRuntime`) owns only its own allocations. Allocations made
between phases, and those of every phase the run did not name, are the `<N>` outside the phases sampled,
and the two sides are equal exactly. The tally is armed inside `loadProject`, so `load` is credited from
there and the moments before count as outside. The front end runs serially on the compiling thread, so
`lex`, `directives` and `parse` are tallied like any other phase. A phase that runs on the Std-pass or
backend worker pools (`isel` and `encode` inside `regalloc`, the Std passes inside `stdFanOut`) cannot be
named: the report says so and names the driver phase to name instead. A compiler built without
`--debugstream` carries no tags, so every allocation is counted under `(untagged)`, per phase, and the
headline says so.

```bash
maxon build app.maxon --log=compiler:debug --allocations-by-tag
maxon build app.maxon --log=compiler:debug --allocations-by-tag=regalloc   # one phase
```

### Exit Codes

| Code | Meaning |
|------|---------|
| `0` | Success |
| `1` | The command ran and failed: a compile error, a failing check, a command line it cannot act on |
| `2` | Nothing ran: the tree is not in a state to work on (another command holds its [tree lock](#the-tree-lock) or the output's [build lock](#the-build-lock), or a compiler binary is older than its sources), or a `maxon test` run could not happen |
| `101` | A program's leak check found an allocation still held at exit. The program reports it, not the driver; `maxon test` reports it as `LEAKED`. |

Some commands forward another process's exit code instead: [`maxon execute`](#maxon-execute) returns the
program's, and [`maxon upgrade`](#maxon-upgrade) the install script's. For those, only `1` is ever the
driver's own. `maxon monitor`, `maxon coverage` and `maxon profile` have their own tables on
[Debugging and Profiling](#debugging-and-profiling).

### Environment Variables

**Read by the compiler:**

| Variable | Read by | Effect |
|----------|---------|--------|
| `MAXON_RUN_CACHE_ROOT` | `run`, `build`, `cache`, every compile (the [library cache](#the-library-cache)) | Maxon caches under `<value>/maxon`. Consulted first |
| `USERPROFILE` | `run`, `build`, `cache`, every compile (the [library cache](#the-library-cache)) on Windows | Maxon caches under `<value>\.maxon\cache` when `MAXON_RUN_CACHE_ROOT` is unset or cannot be created |
| `HOME` | `run`, `build`, `cache`, every compile (the [library cache](#the-library-cache)) elsewhere | Maxon caches under `<value>/.maxon/cache` when `MAXON_RUN_CACHE_ROOT` is unset or cannot be created |
| `LOCALAPPDATA`, then `TEMP` | `run`, `build`, `cache`, every compile (the [library cache](#the-library-cache)) on Windows | Last resort, under `<value>\maxon`, when the two above name no directory Maxon can create |
| `TMPDIR` | `run`, `build`, `cache`, every compile (the [library cache](#the-library-cache)) elsewhere | Last resort, under `<value>/maxon`, when the two above name no directory Maxon can create |
| `NO_COLOR`, `TERM` | `test --color=auto` | Set `NO_COLOR`, or `TERM=dumb`, to turn colour off |
| `MAXON_IMAGE` | `upgrade` | Marks the container image; `upgrade` refuses and names `docker pull` |
| `MAXON_INSTALL` | `upgrade` (written, not read) | `upgrade` sets it for the install script to the install the running compiler sits in, whatever your shell says |
| `MAXON_COMPILER` | `build` (project target), `run` (written, not read) | Set for the project file or task program to the path of the compiler running it, so the program can ask that compiler, for example its `maxon version` |
| `MAXON_SECOND_STAGE` | `build` (project target), `run` | Set, with any value, it makes a build asking for [`rebuild_with_output`](#building-again-with-the-written-program) end at its own output. The driver sets it to `1` for the program it runs |
| `MAXON_SOURCE_ORDER` | every compile; `spec-test` (test-only) | `reversed`, the only value, reverses the order the compiler reads the program's and the library's files in, and the order of each file's top-level declarations, so a suite run under it checks that no result depends on file or declaration order. A declaration's block must close with an `end` in the same column as the declaration's first token; a top-level line that starts no declaration, or a block closed any other way, is the error `<path>:<line>: MAXON_SOURCE_ORDER=reversed reverses top-level declarations, and it cannot place the top-level declaration at this line`; `spec-test` counts a case that error stops as SKIPPED. Any other non-empty value is the error `MAXON_SOURCE_ORDER is '<value>', and its only value is 'reversed'`. `spec-test` exits with an error naming the variable for a target whose suite runs in a copy of the compiler inside the OrbStack machine, because the variable does not reach that copy. A build records the value, so changing it rebuilds (`option sourceOrder changed`). Unset or empty reads files in the order the walk finds them |
| `MAXON_TEST_SERVICE_TAIL_STALL_MS` | every compile (test-only) | A count of milliseconds from 0 to 60000. Each compile worker sleeps that long after it sends an answer, before the answer's payloads are released, so a test can check that a memory report does not depend on how soon a worker finishes. Unset reads as 0; a value that is not a count in range is a panic. Counted allocation bytes follow the length of the environment, so two runs compared set it to values of equal length |
| `MAXON_TEST_SCRATCH`, `MAXON_TEST_PROJECT_SCRATCH` | `test` (written, not read) | Set for each test process to its two scratch directories, read through [`TestScratch`](STDLIB_REFERENCE.md#testscratch): see [`maxon test`](#maxon-test) |

**Read by a compiled program at run time:**

| Variable | Effect |
|----------|--------|
| `MAXON_MAX_PROCS` | The number of processors the green-thread scheduler runs on. Default: the machine's processor count. A decimal number from 1 to 2147483647, optionally led by `+`, sets it exactly, above the machine's count as well as below it; any other value is ignored. `Scheduler.processorCount()` answers the resulting count. |
| `MAXON_HASH_TIER` | Forces the tier the seeded hash ([`Hasher`](STDLIB_REFERENCE.md#hasher), [`KeyedHasher`](STDLIB_REFERENCE.md#keyedhasher), and every `String`, `Character` and `Array` `hash()`) runs on: `aes` or `software`. Unset or empty, the program takes the best tier the host has, `aes` before `software`; `software` is one function on every target, and the only tier `wasm32-wasi` has. A value that names no tier ends the program before `main` with exit code 1 and `MAXON_HASH_TIER=<value> is not a hash tier: expected aes or software` on stderr, and a tier the host lacks with `MAXON_HASH_TIER=<value> is not available on this host: its best hash tier is <best>`. A program reads this variable and `MAXON_HASH_SEED` only when it contains the hash runtime, and then checks both before `main`, whether or not it reaches a hash; a program with no hash runs whatever they hold. The compiler reads it too, and its library cache keeps one directory per tier. |
| `MAXON_HASH_SEED` | Pins the process's hash seed, the one `Hasher` and every `hash()` fold from, which is otherwise drawn from the operating system at startup, and the sequence of seeds [`HashSeed.random()`](STDLIB_REFERENCE.md#hashseed) draws, which is otherwise fresh entropy at each call. Under a pin, the n-th draw of a process is the same seed on every run and on every tier, whichever thread makes it, and a pinned process asks the operating system for no entropy at startup. The value is 16 hexadecimal digits, upper or lower case, read in order as the seed's 8 bytes. Unset or empty draws a seed. Any other value ends the program before `main` with exit code 1 and `MAXON_HASH_SEED=<value> is not a hash seed: expected 16 hexadecimal digits` on stderr. A pin is readable by the program and inherited by the processes it starts, and a pinned process has no collision resistance against anyone who knows the pin, so a deployed program runs unpinned. [`scale-test`](#maxon-scale-test) sets it for every compile it measures, and [`spec-test`](#maxon-spec-test) and [`maxon test`](#maxon-test) for every program they run. |
| `MAXON_PREEMPT` | `off` stops the scheduler from preempting a green thread that holds a processor, for a deliberate, reproducible run. Unset, empty or `on` is normal preemption. Any other value aborts the program at start. |
| `MAXON_TRACK_DESCENDANTS` | Set by `maxon test` and `spec-test` for every program they run on a native target. A value starting `A` arms descendant tracking when the program starts, so [`Process.endDescendants()`](STDLIB_REFERENCE.md#process) finds every process it started; the text after the `A` is the token the program ends each stderr frame with, naming a process left running (`@@maxon-spec@@!<pid> <name>`, a tab, the token); the program then rewrites the `A` to `D`, so the processes it starts inherit the variable without arming. A host that refuses the tracking ends the program at start with a fatal naming it. With any other value, or unset, a program that calls `Process.endDescendants()` tracks its descendants from startup, for that call alone; every other program runs untracked. |

`MAXON_DEBUGSTREAM` is set by `maxon monitor`, and by `maxon debug --trace`, to attach a `--debugstream`
program to the ring the driver created. You do not set it yourself.

## Project Structure

A Maxon project is a directory of `.maxon` files marked by a `<name>.maxproj` project file at its root.
This page covers what the command-line tools read from and write into a project. The language side of
project and task files is described in [Build System](LANGUAGE_REFERENCE.md#build-system), and how files
map to namespaces in [Namespaces](LANGUAGE_REFERENCE.md#namespaces).

```text
myproject/
├── myproject.maxproj    # the project file: marks the root, describes the builds
├── myproject.maxtasks   # optional: the tasks `maxon run` offers
├── main.maxon           # the entry point (contains main)
├── utils.maxon
├── lib/
│   ├── math.maxon
│   └── io.maxon
├── pricing.maxtest      # tests: compiled by `maxon test` only
└── fixtures/
    ├── .maxonignore     # this directory is skipped
    └── sample.maxon
```

Each kind of file has its own extension, and each command reads its own kinds:

| File | Read by |
|------|---------|
| `*.maxon` | every build, `maxon test` and `maxon execute` |
| `*.maxtest` | `maxon test`, beside the project's `.maxon` sources, or alone when named |
| `<name>.maxproj` | `maxon build` with no path or with a target word |
| `<name>.maxtasks` | `maxon run` |

A directory holds one `.maxproj` file and one `.maxtasks` file at most; two of one kind in one directory
are refused, naming both. A file named `project.maxon` or `tasks.maxon` is an ordinary source file.

### Which files a build includes

`maxon build <directory>` compiles every `.maxon` file beneath the directory as one program, except
anything under a `.maxonignore` (below). `.maxproj`, `.maxtasks` and `.maxtest` files are outside every
build: test sources are a separate category that only `maxon test` compiles.

**One project per tree.** A `.maxproj` file inside the tree of another project is refused with
[E2074](../maxon-bin/Compiler/ErrorCodeRegistry.maxon#e2074), whichever of the two projects is built, and
`maxon init` refuses to create one there.

The standard library is part of every compilation; the compiler finds it by walking up from its own
executable, so nothing in the project refers to it. See the [Standard Library](STDLIB_REFERENCE.md).
A program whose root is one file also compiles the [scriptlib](#the-scriptlib-directory) packages beside
`stdlib/`.

A file of the compiler's own `stdlib/` or `runtime/` that a build names — as its path, or in a
described build's `sources` beside a program — is read once, as part of the library. A `runtime/` file
is compiled as runtime-tier source wherever it is named from, with the tier's rules
([The runtime tier](STDLIB_REFERENCE.md#the-runtime-tier)); built on its own it has no `main`, so the
build stops at [E3001](../maxon-bin/Compiler/ErrorCodeRegistry.maxon#e3001).

### The project file

`maxon build` with no path looks for the **`.maxproj`** file in the current directory, compiles it, runs
the chosen target, and performs the build that target describes.

**A project file is a program.** It is ordinary Maxon with the whole standard library available, so a
build can compute what it compiles (read a directory, choose by host, derive a version from git) as well
as list it. **Its targets are its exported (or `public`) functions of no parameters returning
`ExitCode`**, declared at the left margin. A non-zero return or a crash fails the build and nothing is
compiled. Every exported or `public` function of the file is a target, and every build checks all of
them when the project file compiles, before anything runs: one that declares a parameter, a defaulted
one included, is [E3225](../maxon-bin/Compiler/ErrorCodeRegistry.maxon#e3225), one that does not return `ExitCode` is
[E3002](../maxon-bin/Compiler/ErrorCodeRegistry.maxon#e3002), and one that throws is [E3054](../maxon-bin/Compiler/ErrorCodeRegistry.maxon#e3054).
So `maxon build app` is refused when another export `helper` has the wrong shape; a helper drops its
`export` (or `public`). A function an inactive `#if` excludes is no target of the build.

```maxon
// myapp.maxproj
export function build() returns ExitCode
	Build.build("src", version: "1.4.2")
	return 0
end 'build'
```

The project file is compiled **for the host**, whatever `--target` says, because this machine runs it.
It is compiled on its own (the project's other files are outside it) and kept in the
[run cache](#the-run-cache), outside the project.

That compile is **silent**, and says only which of the two things happened to it:

```text
Compiled the build runner (myapp.maxproj)     # nothing in the cache matched, so it was compiled
Used the cached build runner (myapp.maxproj)  # the cache had it, and nothing was compiled
```

The line goes to stdout, ahead of the build's own report. The runner is scaffolding, so a reader gets
one line about it in place of a second build's worth of output mixed into the answer they asked for —
and **silenced is still heard**: a project file that fails to compile prints its diagnostics, and
`--log=` anywhere on the command line leaves the runner's compile as loud as any other.

#### Describing a build

A target describes **one** build by calling `stdlib/Build.maxon`, which writes it as JSON to the file the
driver names in **`MAXON_BUILD_DESCRIPTION`**. The compiler reads that file back. A target or task that
describes a second build in one run is refused.

**The description has a channel of its own so that stdout stays the program's.** A target or a task can
print whatever it likes as it works, and it streams to the caller live. With the variable unset, the
description goes to stdout, which is the one way to inspect it directly.

The program runs, and exits, before the build it describes starts. The driver names itself in
**`MAXON_COMPILER`** — the path of the compiler running the command — so a target or task can ask the
compiler that is about to build, for example which commit its `maxon version` reports.

| Call | Meaning |
|---|---|
| `Build.build(source, output:, debugInfo:, version:, defines:, rebuildWithOutput:, inputs:)` | Build one file or directory to one output. The common case. |
| `Build.buildWithConfig(config)` | Build one `BuildConfig`, which can list several sources, compiled as one program in order. |
| `Build.delegate(directory, target:, inputs:)` | Hand the whole description to a target of another directory's `.maxproj` file. |

`output` defaults to `""`, `debugInfo` to `true`, `version` to `""`, `defines` to an empty list,
`rebuildWithOutput` to `false` and `inputs` to an empty list. **A
build that states no output is written to `.maxon/<name>`**, `<name>` being the project file's name
without its extension (for a task, the `.maxtasks` file's). The keys the driver reads from the JSON are:

| Key | Type | Meaning |
|-----|------|---------|
| `output` | string, required unless `directory` | Where the executable goes, without the extension. The compiler adds `.exe` for Windows, `.wasm` for `wasm32-wasi`, and nothing for Linux and macOS. Relative to the current directory. Empty means `.maxon/<name>`. |
| `sources` | list of strings, required unless `directory` | The files and directories to compile, in order. An empty list is refused. |
| `directory` | string | A directory whose own `.maxproj` file describes this build. Stating it alongside `sources` or `rebuild_with_output` is refused, and so is an empty string. |
| `target` | string | With `directory`, which of the delegated project's targets to build, as `maxon build` spells it; without it, its sole one. An empty string is refused. |
| `debug_info` | `true` or `false` | Whether to write the `.mxdbg` sidecar (default `true`). |
| `version` | string | A dotted version stamped into the binary: a `VS_VERSIONINFO` resource on Windows and `LC_SOURCE_VERSION` on macOS. Linux and `wasm32-wasi` binaries carry no product version. Without it, the binary reports `0.0.0.0`, and a missing component is 0. A component that is not a number is refused on every target, and one the target's field cannot hold is refused too: each Windows component holds 0 to 65535 (four at most); on macOS the first holds 0 to 16777215 and the next four 0 to 1023. |
| `defines` | list of `name=value` strings | The same as [`--define=`](#defines) on the command line. |
| `rebuild_with_output` | `true` or `false` | Run the written program with this command's own arguments once the build succeeds (default `false`). See [Building again with the written program](#building-again-with-the-written-program). |
| `inputs` | list of strings | Files besides `sources` whose contents the description depends on, resolved against the project file's directory. The language server runs the project file again when one changes; see [`maxon lsp-server`](#maxon-lsp-server). With `directory`, they join the delegated project's own. A directory is refused: ``error: myapp.maxproj's `inputs` holds `<entry>`, which is a directory, not a file``. |

A field that is present but malformed is **refused**, naming the key, for example
``error: myapp.maxproj's `sources` is not a list of strings``. A description that fails to parse as JSON
is refused with what the target wrote, and a target that exits 0 having written none is refused as
describing no build.

#### Delegating to another directory

A target can hand the whole description to a target of another directory's `.maxproj` file:

```maxon
export function build() returns ExitCode
	Build.delegate("maxon-bin")
	return 0
end 'build'
```

The compiler runs that directory's project file **with the directory as its working directory**, and
resolves the relative `sources` and `output` it states against it — so the delegated project builds the
same thing whether it is reached from above or built from inside. `target:` picks one of its targets the
way `maxon build <word>` does; left empty, a project with one target builds it and one with several
lists them and refuses. The command line's `--output=`, `--target`, `--define` and `--no-debug-info` are
applied afterwards, exactly as they are to a build described in place. Delegation more than eight deep
is refused as a cycle.

The delegated project owns the rest of the description, so a delegating one that also states `sources`
or `rebuild_with_output` is refused, naming the key:

```text
error: maxon.maxtasks states both a `directory` and `rebuild_with_output`.
A delegated build hands the whole description to that directory's `.maxproj` file; it cannot also state `rebuild_with_output` of its own.
```

#### The task file

A `<name>.maxtasks` file holds the tasks [`maxon run`](#maxon-run) offers in its directory. It sits
wherever tasks are wanted — beside a project file, or in a directory that is no project at all. The two
kinds of file have separate jobs:

- **The `.maxproj` file says what the project IS.** Its presence marks where a project begins — the
  editor's project root ([Editor Support](#editor-support)) — and its targets describe the builds.
- **The `.maxtasks` file says what a person DOES here.** It marks nothing, so a directory of scripts
  holding one stays a directory of scripts.

Both stand apart from the program (see [Which files a build includes](#which-files-a-build-includes)).

Every target a `.maxproj` file declares and every task a `.maxtasks` file declares counts as an entry
point, whichever one was asked for: the runner reaches the others by name, so an exported target or task
is an entry point and stays clear of
[E3092](../maxon-bin/Compiler/ErrorCodeRegistry.maxon#e3092).

#### Several targets

```maxon
// myapp.maxproj
export function app() returns ExitCode
	Build.build("src")
	return 0
end 'app'

export function gen_tool() returns ExitCode
	Build.build("tools/gen.maxon", output: ".maxon/gen")
	return 0
end 'gen_tool'
```

```bash
maxon build            # with one target, builds it; with several, lists them and exits 1
maxon build app        # builds the target `app`, into .maxon/myapp
maxon build gen-tool   # builds the target `gen_tool`
```

The listing spells each target as `maxon build` takes it, with each `_` written `-`. A target name
**outranks a path of the same spelling**: `maxon build app` builds the target even if a directory `app/`
exists. A word no target declares is a path, so `maxon build some/file.maxon` builds that file in any
project. Two or more positionals are always paths.

#### The command line wins

| Command line | Described build | Result |
|--------------|-----------------|--------|
| `--output=<path>` | `output` | The command line's path |
| `--define=<name>=<value>` | `defines` | Both apply; for the same name, the command line's value wins |
| `--no-debug-info` | `debug_info` | Either one can turn the sidecar off; it is written only when both allow it |
| `--target=<cpu>-<os>` | *(no key)* | The built program uses the command line's target; the project file itself is always built for the host |

#### Rebuilding a running compiler

A build whose output is the compiler running the command (such as the Maxon repository's own) can still
build. The new binary is written into the build's staging directory, as every build's is (see
[`maxon build`](#maxon-build)). Once the compile succeeds, the compiler renames its running image to
`maxon.previous` (`maxon.previous.exe` on Windows) and renames the new binary into the empty slot. If an older
`maxon.previous` is itself still running, for example an editor's language server, it is renamed aside to
`maxon.retired.<tag>.<start>.<pid>.<serial>`. A later build into that slot deletes the retired images nothing
runs any longer, whether it is the compiler rebuilding itself or another compiler building into a slot that
has a `maxon.previous` beside it. A **failed** build leaves
the running compiler in place. Such a build always compiles: every build of the compiler changes the compiler identity a
[build record](#up-to-date) would be checked against.

#### Building again with the written program

A build that states `rebuild_with_output` (`Build.build(…, rebuildWithOutput: true)`) is repeated by
the program it writes. Once the build succeeds, whether it compiled or found its output
[up to date](#up-to-date), the driver releases the build's locks, prints

```text
Repeating this build with the program it just wrote, <absolute path of the output>
```

and runs that program with this command's own arguments, word for word, in the same working directory
and with the same streams, adding `MAXON_SECOND_STAGE=1` to its environment. The command exits with
that program's exit code. A build that finds `MAXON_SECOND_STAGE` already set ends at its own output,
so the repetition happens once.

It serves a compiler building itself: a compiler emits its runtime into every program it writes, so
the compiler a build writes carries the runtime of the compiler that built it, and a second build by
the new compiler gives it its own. A program built for another target than the host's is left as
written, and the build says why:

```text
Not repeating this build with the program it wrote: dist/maxon is built for x64-linux, and this host is x64-windows.
```

### Ignoring directories

Place a `.maxonignore` file in a directory to exclude it, and everything beneath it, from builds,
`maxon test` discovery and `maxon fmt`. The file is a flag; its contents are never read.

The marker means "do not sweep me into somebody else's program", not "this may not be compiled":
**it excludes a directory the walk discovers, and never a path you named**. `maxon build
fixtures/sample.maxon` compiles that file and `maxon fmt fixtures/sample.maxon` formats it; so do
`maxon build fixtures` and `maxon fmt fixtures`, and so does naming a directory with a marker in an
ancestor above it. Only a marker *below* the path you named can exclude anything.

### The `.maxon/` directory

`.maxon/` holds a project's build products and is safe to delete or ignore in version control:

- `maxon test` stages its build in `<project>/.maxon/test/`, and a test file's run alone in
  `<its directory>/.maxon/test/<file name>/`, under a `.maxonignore` in `.maxon/test/`.
- `maxon lint --tests` stages the same program in `<project>/.maxon/lint/`, and a test file's alone in
  `<its directory>/.maxon/lint/<file name>/`, under a `.maxonignore` in `.maxon/lint/`.
- A project target's build that states no output is written there, as `.maxon/<name>` for the project
  file `<name>.maxproj`, and the compiler creates the output directory if it is missing.

A plain `maxon build <directory>` without `--output=` writes the executable into the directory, named
for it (`maxon build app` writes `app/app.exe` on Windows). Pass `--output=` or build a project target
to choose the location.

### The tree lock

Two commands writing the same output directories at once would corrupt each other's work, so some
commands take a lock on the **checkout** they write into: the nearest directory above the path's physical
spelling (every symbolic link followed) that holds a `stdlib/` directory (a Maxon source checkout or
install). A project with no `stdlib/` above it takes no lock.

The lock is the file `.maxon-tree.lock` at that root. It is taken by `spec-test`, `scale-test` (but not
`scale-test --check-row`, which writes nothing), and by a
`build` of a directory without `--output=`. `run`, `test`, `fmt` and builds with `--output=` take none.

The lock file is a record of `key=value` lines: the holder's `pid`, a `token`, `sinceUnix`, `heldSeconds`,
its command line as `argv`, and `host`, an identity of the machine and process namespace it runs in. Every
change to the record is made under a second file, `.maxon-tree.lock.claim`, which one command at a time
creates: a command creates the claim, waits a random 10–40 ms, and proceeds only if the claim still holds
its own token. The record is written to a `.maxon-tree.lock.staged-*` file and renamed over the lock, so a
reader sees a whole record or none.

A command that finds the lock held prints the record it found, how long ago the holder last made progress,
and whether its process is still running, then exits **2** without doing anything:

```text
error: this checkout is BUSY — another maxon command holds its tree lock, and two of them in one tree corrupt each other's output directories. Nothing was run.
  lock:  C:\work\maxon\.maxon-tree.lock
  held by:
    pid=21480
    ...
  last progress: 3 s ago (a live holder refreshes the record every 5000 ms)
  is it still alive? yes — process 21480 is running
  Wait for it to finish, or end that process. A holder that refreshes nothing for 60 s, or a holder on this machine whose process has ended, is taken over automatically, with a line saying so.
```

The same headline, ending `is claiming its tree lock` or `is using its tree lock's claim file`, means another
command held the claim file for the whole 2 s this one waits for it, backing off a random 20–120 ms between
attempts. That refusal also exits **2**, and so does `error: the tree lock could not be taken — <reason>`,
which a command prints when it cannot write the lock's files, for example in a checkout root it may not
write.

A command takes the lock over, printing a `warning: taking over …` line that quotes the old record, when:

- the record names a process on this machine (the same `host`) that has ended;
- the record names this command's own process id, which the operating system has reused; or
- nothing has refreshed the record for 60 seconds. A live holder refreshes it every 5 seconds, and warns once
  when it has gone 30 seconds without a refresh.

Ages are measured against the filesystem's own clock, read from a `.maxon-tree.lock.claim.probe-*` file the
command writes beside the lock, the same clock that stamps the files' modification times. A claim file untouched for
10 seconds belongs to a command that ended mid-claim and is removed, with a warning. The same applies to the
leftover `.maxon-tree.lock.claim.probe-*`, `.maxon-tree.lock.claim.removing-*` and
`.maxon-tree.lock.staged-*` files of a command that ended before cleaning up.

A holder that finds its lock taken over by another command says so, stops refreshing the lock, and leaves
it to the new holder.

### The build lock

Two builds of one output would overwrite each other's executable and [build record](#up-to-date), so
every `maxon build` — `--output=` builds included — and every `maxon lint --output=` locks its **output**
before it decides whether the output is up to date, and holds the lock until the build record is written. The lock is
`<cache>/build/locks/<key>.lock`, `<key>` being the hash of the output's physical path the build record is named by,
with its claim file `<key>.lock.claim` beside it, so a build takes it only where a cache root is usable.

It works as [the tree lock](#the-tree-lock) does: the same record, claim file, refresh, takeover and
leftover files. A build that finds it held prints the same report and exits **2**, headed:

```text
error: app.exe is BUSY — another maxon command holds its build lock, and two builds of one output corrupt each other's output and build record. Nothing was run.
```

The lock is released before a [`rebuild_with_output`](#building-again-with-the-written-program) second
stage starts, since that stage builds the same output. If the `build/locks/` directory is removed while a
build is creating its claim file there, the build creates the directory again once; removed a second time,
the build stops with `error: the build lock for <output> could not be taken — …` and exits **2**.

## Targets

`--target=<arch>-<os>` (on `build`, `run`, `check`, `test` and the runners `selftest`, `corpus` and `spec-test`; `execute` takes none, as maxon's) names what a compile is for, as maxon spells it: `x64-windows`, a PE
executable that imports kernel32, or `x64-linux` or `arm64-linux`, a static ELF executable (`ET_EXEC` at maxon's fixed load
address, 0x400000, with no interpreter, no dynamic section and no relocation, `EM_X86_64` or `EM_AARCH64`) that calls the kernel
itself; the one it makes for a program that runs a child process needs Linux 5.3 or later, whose `pidfd_open` the run watches the child's exit with (on a kernel without it the run stops with a message that says so, and never polls instead). A name of no target is refused
with the list of the targets and exit code 1, as maxon's is. The default is the system the compiler runs on (`hostTarget`, the
`#if`s of `maxon-bin/driver/targets.maxon`: the architecture and the system the compiler was compiled for), and a `build` with no `--output=` names its executable with the target's extension, `.exe` or
none. The target picks the branches of every `#if` of the compile, the runtime's among them (see "The runtime" in COMPILER.md), and is part of
the key of every module in the build cache. Code generation is one IR for every target, and on each architecture one
selection and one internal convention; what differs is stated in tables (the target table `maxon-bin/backend/targets.tsv`, its target model and systems,
the ABI table `maxon-bin/backend/abi.tsv`'s imports and Linux numbers, the arm64 kernel's among them) and behind one choice per place. The target
model is generated (`maxon-bin/ast/targets_gen.maxon`): an `ast.Target` is an architecture (`ast.TargetArch`: x64 and arm64) on a
system (`ast.TargetSystem`: Windows, Linux and macOS), each system with its format of executable (`imageFormatOf`: PE, ELF, Mach-O), the way its programs
reach it (`systemReach`: imports or system calls, each refused by the backend on a system that reaches it the other way),
the suffix of an executable's name, and `knownTargets`, every architecture on each system its table runs. The backend
matches on the architecture where its code is the processor's (the selection, the encoder, the entry stub) and on the
system's table where it is the system's: the entry stub (`entry.maxon`, `entry_linux.maxon`, `entry_arm64.maxon`,
`entry_macos.maxon`), the writer
of the executable (`buildImage`, `writePointers` and `writeImage`: `pe.maxon`, `elf.maxon` or `macho.maxon`), the host and
system call conventions (`x64HostArg(system, index:)`), and the read of a thread's context (`x64ThreadContext`, which
`x64.rules` reads; on arm64-linux `tpidr_el0` holds the context itself). The runtime's Linux source is one for both
architectures: the arm64 kernel's numbers and layouts that differ are `layout_gen.maxon`'s rows under `#if arch(arm64)`, and
the few calls that arm64's kernel lacks (`mkdir`, `unlink`, `rename`, `epoll_wait`) are made by the one relative to a
directory or with a signal mask in an `#if arch(arm64)` at their place. `maxon corpus --target=x64-linux` on Windows
compiles each test for Linux and runs its executable through WSL (`wsl.exe --exec` and the executable's path under `/mnt/`,
in the default distribution), as maxon's `targets.tsv` names a runner for each target, and `--target=arm64-linux` on a host that is not arm64 Linux refuses, as a target with no runner does
(its executables run only on an arm64 Linux host); the executables' count of workers
reaches WSL through `WSLENV=MAXON_MAX_PROCS`, which the caller sets, and `--verify-ir` has `test` compile every program with
it. A program that the target cannot run says so with `// unsupported-targets: x64-linux` (maxon's directive of a spec
test), and a run for that target prints it as `SKIP` and counts it as not supported; `os-io`, `subprocess`,
`file-permission` and `conditional-compilation` are Windows', `os-io-on-linux`, `subprocess-on-linux` and
`file-permission-on-linux` Linux's (which macOS runs too, its paths and programs being POSIX's), as
`children-started-at-once-each-read-their-own-output-on-posix` is the twin of the cmd.exe one that WSL runs too, and the two
programs that E5001 refuses for x64's register count are not arm64's, which has more registers.
The two programs that listen on IPv6's wildcard, `::`, are `unsupported-targets: x64-windows`, since Windows Firewall asks the
user to allow a program that listens on a non-loopback address, once for each executable path, and each test executable has a path
of its own: no gate run raises a prompt. Every other listener of the corpus, the benchmark and the spec tests binds a loopback
address. Each of the two says in its comment how it is run by hand on Windows.
On macOS a listener on `::` with port 0 may be given a port that another program already listens on at 127.0.0.1, since the
system chooses the port of a bind of IPv6 among the ports that no IPv6 socket holds, and a listener on a wildcard (`::` or
`0.0.0.0`) at a port the caller chose binds beside such a listener, as it takes SO_REUSEADDR as Go's does. In both cases an IPv4
connection to 127.0.0.1 goes to the more specific listener, the other program's, as it does with Go's and maxon's listen. A program
whose clients are local listens on the loopback address; the two programs above accept with a deadline and listen again where the
port they were given was taken so.
The compiler cross-compiles itself: `build maxon-bin --target=x64-linux` makes a Linux compiler, which checks and builds programs
under WSL, and builds itself there to the same bytes. On Linux a compiler finds `runtime/` as on Windows and joins paths
with `/` (`nativeSeparator` of `maxon-bin/project`); its build cache is in maxon's cache root as Linux has it (`HOME`, then `TMPDIR`; see
"Build cache"), and `execute` and `test` put their executables under `TMPDIR`.

`--target=arm64-macos` builds an arm64 macOS executable. Apple's system calls are not a stable interface, so every call of
the system is one of a libSystem function: the runtime's macOS source (`macos.maxon`, `macos_green.maxon`,
`macos_subprocess.maxon`, all of it in `#if os(macOS)`, beside the Linux files they mirror) calls them by
`__Raw.callImportN("name", ...)`, the C name, and the entry stub by `arm64CallImport`. The ABI table (`maxon-bin/backend/abi.tsv`) lists the functions
a macOS executable may call (`macosImports`, each variadic one with the words it fixes: `open`'s mode goes on the stack, as
Apple's AAPCS64 passes every variadic argument) and macOS's numbers and layouts (its macOS rows: the flags, `struct stat`,
`struct dirent`, the errno values, `struct sigaction` of libSystem's wrapper, `stack_t`, `siginfo_t`, the `ucontext_t` whose
`uc_mcontext` points at the registers, `struct kevent`, the sizes of the pthread objects). A call is `adrp`/`ldr` of its
`__got` slot and `blr`; the link binds only the functions its live code calls, numbered in the order of `macosImports`
(`LinkImports`), as a PE binds only the kernel32 functions its live code calls, in the order of their names. A libSystem function that fails returns -1 with the error in errno,
which the runtime's `checked` turns into -errno, so the macOS source reads its calls as the Linux source reads system calls,
and an `int` result is sign-extended from its lower half (`intResult`), which AAPCS64 leaves the upper half of undefined.
dyld calls the entry, `LC_MAIN`, as C's main: the entry keeps the word before the arguments as where the process started
(the kernel lays out the count, the arguments and the environment as Linux's does), makes the `pthread_key_create` key
whose slot of a thread's TSD array (`tpidrro_el0`) holds its context, gives the main thread its context there, moves to a
stack of the reserve, gives each thread a `sigaltstack` and the fault handler (`SIGSEGV`, `SIGBUS`, `SIGFPE`) through
libSystem's `sigaction`, whose trampoline the handlers return through, and exits by `_exit`. A worker starts in
`rt.threadStart`, which `pthread_create` runs on a stack of the reserve (`pthread_attr_setstacksize`); a parked thread
waits on a mutex and a condition of its own (macOS 13, maxon's floor, has no futex); preemption is `SIGURG` through
`pthread_kill`, as on Linux; the event queue is a kqueue whose user events (`EVFILT_USER`) break its wait and signal each user
event's event entry, and whose read and write filters (`EV_CLEAR`) report a handle's; a run of a program is `posix_spawn` with `POSIX_SPAWN_CLOEXEC_DEFAULT`.

The executable is written by `macho.maxon`, after maxon's `MachOWriter.maxon`: a PIE `MH_EXECUTE` for arm64 with 16 KB
pages, `__PAGEZERO` over the low 4 GB, `__TEXT` from the start of the file at 0x100000000 (the headers, `__text` and `__const`, the read-only data),
`__DATA` (`__data`, then `__got` on a page of its own) and `__LINKEDIT`, and 14 load commands: the four segments,
`LC_SYMTAB` and `LC_DYSYMTAB` (with no symbol), `LC_LOAD_DYLINKER`, `LC_MAIN`, `LC_UUID` (the first 16 bytes of the code's
SHA-256), `LC_LOAD_DYLIB` of libSystem, `LC_BUILD_VERSION` (macOS 13.0), `LC_SOURCE_VERSION`, `LC_DYLD_CHAINED_FIXUPS`, an empty
`LC_DYLD_EXPORTS_TRIE` and `LC_CODE_SIGNATURE`; maxon's `LC_SOURCE_VERSION` is left out, since a program here has no
version. `buildMachOImage` is given the Mach-O symbols to bind (`_exit`, the C name with the platform's underscore), one 8-byte slot of `__got` each, bound by name
through chained fixups (`DYLD_CHAINED_PTR_64_OFFSET`, `DYLD_CHAINED_IMPORT`), and `writePointers` makes each word of the
data that holds an address a chained rebase of the target's offset from the base, each page of `__DATA` a chain of its
own. `writeImage` signs a Mach-O image under its file's name, as ld64 does (`codesign.maxon`): an ad-hoc, linker-signed
CodeDirectory (version 0x20400, its executable segment `__TEXT`) of the SHA-256 of each 4 KB page of the file before the
signature, hashed by the library's `sha256` (`crypto/sha2`), as the build id of the code and the parts of a sharded spec run
are. The tests of `maxon-bin/backend` build an executable that calls `_exit(0)` and one that writes through a rebased pointer
and exits with a byte that another one points to, and read them back: the load commands, the segments, the fixup chains
from the page starts, and the signature's hashes.


## Not yet in this compiler

The old compiler had these; the compiler of `maxon-bin/` brings them back in a later release, and until then the command or
flag is refused or absent.

- `maxon lint` and `maxon check-scriptlib`, and scriptlib (`.maxon` scripts that import the compiler's script library).
- The language server (`maxon lsp`) and the VS Code extension's features that need it; `vscode-extension.yml` stays off until it returns.
- The MCP server (`maxon mcp`), and the agent instructions it served.
- The debugger on Linux and macOS (`maxon debug` runs on x64 Windows; `--symbolize` and `--dump-info` work everywhere).
- WebAssembly output, the sanitizer, and coverage.
- `scale-test` and the scale-rows workflow.
