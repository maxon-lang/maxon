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
| `maxon build <file\|dir> [--output=<path>] [--target=<arch>-<os>]` | compile; the path given is the project's root, and a directory is a project, one module per directory (see "Modules" in COMPILER.md); `--target` names the target, `x64-windows`, `x64-linux` or `arm64-linux` (see "Targets"), the system the compiler runs on by default. As maxon's, the executable is `--output=`'s path with the target's extension where it does not end in it, or else named for the path: a file is built beside itself (`app.maxon` gives `app.exe`) and a directory into itself under its own name (`app` gives `app/app.exe`, `.` the working directory's name), and a file system's root, which has no name, is refused naming `--output=`. A file of tests (`.maxtest`) is refused as a path to build (exit 1) naming `maxon test <path>`, which builds and runs it. A second path is refused (see "Where it differs from Maxon" in DIFFERENCES.md) |
| `maxon build [<target>] [--output=<path>] [--target=<arch>-<os>]` | with no path, build a target of the `.maxproj` file of the working directory, as maxon's `maxon build` does (see "Project files" in COMPILER.md): its one target, or the target that a lone word names (a `-` in it reads as `_`; a word that names no target is a path). It first reports on standard error the breaking changes since the compiler release that last built the project, and records this compiler's release once the build succeeds (see [Breaking changes since the last build](/docs/cli/project-structure/#breaking-changes-since-the-last-build)) |
| `maxon breaking-changes [<path>] [--since=X.Y.Z] [--json]` | print on standard output what a build of the project reports on standard error of the breaking changes since the compiler release that last built it, line for line, and nothing where there is none: the project is the one whose `.maxproj` file governs the path (the working directory when none is named; see [Which project a path is in](/docs/cli/project-structure/#which-project-a-path-is-in)), and its record is read, never written, nor anything made for it. `--since=X.Y.Z` lists the changes since that release instead, under the first line `Breaking changes since maxon X.Y.Z:`, and reads no record and needs no project. `--json` prints one JSON document instead: `recordedVersion` (the release recorded or named; absent where the project has no record), `compilerVersion` (this compiler's version) and `changes`, each `{version, change, fix}`, newest first. Exit 0 when it answered; 1 for a path that is not there or in no project, a record the build would refuse (with the build's words; see [Breaking changes since the last build](/docs/cli/project-structure/#breaking-changes-since-the-last-build)), or a `--since=` that names no release; 2 for a command line it refuses, a second path among them |
| `maxon init [<directory>]` | make a project, as maxon's `init` does (`maxon-bin/projectfile/init.maxon`): `<name>.maxproj`, whose one target `build` describes the build of the directory with no output, so `build` writes `.maxon/<name>`, and a `main.maxon` that prints `Hello, world!`, in the directory (the working directory when none is named, made when it is not there), `<name>` being its name; it prints the two paths and the command that builds them. Both files are checked before either is written: a directory that holds a `.maxproj` file or a `main.maxon` is refused naming it, and one inside another project's tree with `E2074`, each with nothing written and exit 1, as is a second word or a directory with no name |
| `maxon help [<command>]` | print the reference, as maxon's `help` does (`maxon-bin/commandline/reference.maxon`): every command's description and the options it takes, the commands for using the compiler first and then, under `Commands for working on the compiler itself:`, the others; or one command's part of it. A word that names no command is `error: unknown command: <word>` with the short list, and a second word is refused with the usage line, each exit 1 |
| `maxon version` | print `maxon <version> (<commit> <date>) (<host target>)`, maxon's line: the three are constants of `maxon-bin/commandline` that a build may replace with `--define` (`commandline.compilerVersion` and the two beside it), `dev (unknown unknown)` by default, so that what the compiler prints depends on nothing but its source and the build's defines. Every build of the compiler by the gate and its scripts stamps them as maxon's `maxon-bin/maxon.maxproj` does (`versionDefines` in `tools/gate/compilers`): the commit (`git rev-parse --short HEAD`), the day it was committed, and a version only for a tag `v<version>` or a branch `release/<version>`. They are of HEAD alone, never of the clock or the machine, so every compiler of one commit (C1, C2 and C3) is stamped alike and C2 and C3 stay the same bytes |
| `maxon upgrade [--dry-run]` | update the install this compiler runs from to the newest release, as maxon's `upgrade` does (`maxon-bin/driver/upgrade.maxon`): it runs the published install script again (`install.ps1` through Windows PowerShell under `SystemRoot`, `install.sh` downloaded by `curl` and run by `/bin/sh`, without touching `PATH`), with `MAXON_INSTALL` set to the install this executable sits in, `<root>/bin/maxon` beside `<root>/stdlib`; a container image (`MAXON_IMAGE`), a Homebrew keg and a checkout (the root holds `maxon-bin/`) are refused with the command that updates each, and so is any other layout, with the install command. `--dry-run` prints the root and the command and runs nothing |
| `maxon <file>.maxon [args...]` | a first argument ending in `.maxon` runs that file as `execute` does, with the words after it as its arguments, maxon's form for a file whose first line is `#!/usr/bin/env maxon` |
| `maxon execute <file\|dir>` | compile to the compiler's directory of the temporary directory (`minimaxon`, under `TEMP` on Windows and `TMPDIR`, or `/tmp` when that is unset or empty, elsewhere, where every executable the compiler and its tests build goes, so that a scanner can be told to leave that one directory alone), as `minimaxon-execute-<process id>-<name>.exe`, and run; exits with the program's code |
| `maxon check [--tests] [--codegen [--verify-ir]] <file\|dir>` | diagnostics only, exit code 1 when there are any; `check runtime` checks the runtime's source and holds it to the functions the compiler calls (see "The runtime" in COMPILER.md); `--tests` checks every module's files of tests (`.maxtest`) with its source, and a project with a file of tests and no `main` is clean for it (a check makes no executable, so it owes no entry; one with neither a file of tests nor a `main` is `E3001`); a `.maxtest` file named as the path is checked as `test` compiles it, with the source of the project it is in (see [Which project a path is in](/docs/cli/project-structure/#which-project-a-path-is-in)) and no other file of tests (`--tests` adds none); a project file (`<name>.maxproj`) named as the path is checked alone, as a program whose entry is its first target, as a build of that target compiles it, with every other exported function held to the shape of one, so it reports no `E3001` for want of a `main` (one that declares no target is checked with `main` as its entry; see "Project files" in COMPILER.md); `--codegen` also carries every function of the modules, and every instance of a generic they make, through lowering, the optimizer and code generation for the target, whether or not anything calls it, and links and writes nothing, as maxon's `check-stdlib` does for the library (a generic with no instance is checked against its bounds and compiled for none, as there); `--verify-ir` then verifies that code as `build`'s does; a second path is refused naming the fix, as `build` refuses it |
| `maxon lint [--tests] [--fix] [<file\|dir>]` | `check` with the lint rules too, which `build`, `check` and `fix` leave out (the codes whose tier is `lint` in `maxon-bin/diag/codes.tsv`, which the error codes' page names): the path is read as `check` reads it, and is the working directory when none is named, and a second path is refused naming the fix, as `build` refuses it; `--tests` reads every module's files of tests (`.maxtest`) with its source, as `check --tests` does. It compiles as far as the lowered bodies the rules read, makes no code and writes no build cache. Exit 0 when the program is clean, and stdout says `Linted <path>`, the path as typed or the working directory; 1 when a diagnostic stands, printed on stderr as `check` prints it. The lint rules are `E3064` (a discarded pure result) and `E3065` (an impure result dropped by a bare call); `--fix` first rewrites the program's own files with the repair of every finding that is the one change keeping the program's meaning, the repairs `fix` makes, round by round (for `E3064` deleting the statement, where nothing in it has an effect or can fail; for `E3065` writing `_ = ` before it), and names each file it rewrote, `Fixed <n> finding(s) in <path>`, in path order, on stdout; then it lints what is left. A repair that is one of several changes (`fix --choices`) is not made. `maxon spec-test` and the language server check the lint rules too |
| `maxon corpus [--update-positions] [--behaviours] [--manual] [--slowest=N] [--repeat=N] [--worker-counts=N,N,...] [--env-runner=path] [--executables=N] [--target=<arch>-<os>] [dir\|file.maxon\|file.fix]...` | run the corpus (default: the nearest `tests` directory from the executable upward; see "Tests" in COMPILER.md), or the programs and projects that the paths take, compiled for the target and run through its runner: a directory takes every one within it, and a program's own path takes it, even one that says `// runs: manual`; several paths are one run of all they take, each once and sorted by path, each named by its path below the `tests` directory that holds it; `--repeat=N` runs each program N times as the jobs `file#1`..`file#N` that share one compile, side by side in the runner's window. The flags of the spec files (`--record-passed`, `--skip-passed`, `--require-passed`, `--save-results=`, `--replay-results=`, `--no-shared-library`, `--only-errors`, `--only=`, `--filter=` and `--shard=`) are refused |
| `maxon corpus --list --reaching=<module>[,<module>...] [--target=<arch>-<os>] [dir\|file.maxon\|file.fix]...` | development only: print, one a line and in the corpus's order, each case that the paths take (default: the nearest `tests` directory) whose module graph after resolve holds a named module of the standard library, directly or through the modules it names; a module is named by its directory below `stdlib/` (`net/http`). The library is parsed and resolved once, and each case is resolved on it and compiled no further; nothing runs. A case that does not parse reaches nothing, and neither does a program of `tests/runtime`, which is compiled without the library. A path is printed below the working directory with slashes, a project by its directory and a fix case by its `.fix` file. A name that is no module of the library is refused, and so are `core` and `_helpers`, the library's base, which every module depends on: a change of it is held by `tests/library`. The focused gate selects by it the cases a change of a library module reaches (see "Tests" in COMPILER.md) |
| `maxon spec-test [dir\|file.md] [--only=FILE.md]... [--filter=PATTERN]... [--shard=K/N] [--network] [--verbose] [--interpret] [--require-passed\|--skip-passed] [--record-passed] [--no-shared-library] [--only-errors] [--save-results=FILE] [--replay-results=FILE] [--executables=N] [--list [--json]]` | run maxon's spec tests (see "Tests" in COMPILER.md), by default those of the nearest `specs` directory from the executable upward; `--only=FILE.md` (repeatable) runs only the spec files of the directory it names, by file name (`--only=strings.md`), and a name the directory does not hold is refused, except with `--record-passed`, where it names a deleted file whose rows the record drops; `--filter=PATTERN` (repeatable) runs only the tests whose label `<spec>/<test>` (the spec file's name without `.md`) holds a pattern, and a pattern that selects no test of the named files refuses the run; `--shard=K/N` runs the K-th of N parts of the spec files, a file being in part (H mod N) + 1 for H the first 64 bits, big-endian, of the SHA-256 of its name without `.md`, so every host cuts the same parts (the filters are judged before the cut), as maxon's `spec-test` does. A run that `--only=`, `--filter=` or `--shard=` selects is held, with `--require-passed`, to the rows of `specs/passed.txt` of the tests it selects that are unscoped or name the host; with `--record-passed` it rewrites the row of each test it ran, drops the rows of its tests that their files no longer hold, and writes every other row back as it was, scope included; `--save-results=FILE` and `--replay-results=FILE` keep and replay the results of each selected test (replay exits 3 when the kept file's tests do not match the run's in order) and are refused with `--skip-passed`, `--only-errors`, `--only-scoped-elsewhere`, `--compile-only` or an empty path. `--list` prints the tests that a run with the same options selects, and runs none: by spec file in the run's order, each test that the run leaves out (`--skip-passed`, `--only-errors`, `--only-scoped-elsewhere`, a test run by hand) marked with the reason, and the count line (` 2 tests across 1 file, 1 left out.`); `--list --json` prints it as one JSON document: an object whose `root` is the absolute directory of the spec files and whose `tests` hold, for each test, `file` (`abs.md`, what `--only=` names), `name`, `line` (its marker's), `key` (`abs.md: <test>`, the key a file of `--save-results=` keeps), `label` (`abs/<test>`, what `--filter=` matches), `feature` (the value of the `feature:` field of the front matter that opens its spec file, where the file names one) and, for a test the run leaves out, `leftOut` (the reason); and `--json` is refused without `--list`. `--list` is refused (error E1906) with `--record-passed`, `--require-passed`, `--save-results=` and `--replay-results=`, which keep, read or judge the results of a run, one error for each; exit 0 when it lists, 2 when it is refused |
| `maxon lsp` | serve the Language Server Protocol to an editor on standard input and standard output: JSON-RPC under `Content-Length` framing, full text synchronisation, and every diagnostic `maxon check` reports for the open documents' texts, each document checked in its project, with the compiler's quick fixes, hover, definition, completion, rename, semantic tokens, outline, folding, linked editing and formatting; exit 0 after `shutdown` then `exit`, 1 otherwise. An editor starts it; see [The language server](#the-language-server) |
| `maxon mcp` | serve the Model Context Protocol to an agent over standard input and standard output, or over loopback Streamable HTTP (`--http[=<port>]`): protocol revision 2025-11-25, and the tools `build`, `execute`, `test`, `spec_test`, `fmt`, `check`, `dump_ir`, `lookup_error_code`, `version` and `breaking_changes`, each but `lookup_error_code` running a child `maxon <command>` chosen by the call's path, and the eleven `debug_*` tools (`debug_start`, `debug_break`, `debug_clear`, `debug_continue`, `debug_step`, `debug_backtrace`, `debug_locals`, `debug_eval`, `debug_pause`, `debug_trace`, `debug_threads`, `debug_gt` and `debug_stop`) that drive one `maxon debug` session for each client; exit 0 on `interrupt`, `terminate`, or end of standard input (on stdio, or on HTTP with `--exit-on-stdin-eof`), 1 when the command line is refused, binding fails, or a read of standard input fails. See [The MCP server](#the-mcp-server) |
| `maxon run [<task> [args...]] [--output=<path>]` | run a task of the `.maxtasks` file of the working directory, or with no task list them, as maxon's `maxon run` does (see "Project files" in COMPILER.md); a task that describes a build has it built with the options of `build`, `--output=` among them |
| `maxon test [target] [dir\|file.maxtest] [--filter=P]... [--list [--build]] [--json] [--no-timing] [--isolate] [--bail[=N]] [--timeout=MS] [--color=auto\|always\|never] [--no-debug-info] [--compile-only] [--manual] [--target=<arch>-<os>]` | maxon's `test`: run the tests of the modules under the directory (the working directory when none is named), or under the source root of the target of its `.maxproj` file, or of one file of tests (see "Project files" in COMPILER.md), a directory or a file of tests compiled from the root of the project it is in (see [Which project a path is in](/docs/cli/project-structure/#which-project-a-path-is-in)): the `test` declarations of their files of tests (`.maxtest`), staged with a dispatcher into one executable, which is run once for each file of tests (once for each test with `--isolate`), the files' processes at once, and reported test by test as PASS, FAIL, CRASHED, TIMED OUT, DID NOT RUN or LEAKED (see "Tests" in COMPILER.md); exit 0 when every selected test passed, 1 when one did not or nothing was selected in any branch, 2 for a command line it refuses or a file of tests that does not parse (its diagnostics printed). A directory below which other projects hold files of tests is run only for the tests of its own root: those of the other projects compile from their own roots, so a run of it is refused (exit 2), naming their roots, and each of them is run by name; `--list` lists them after its own tests, each under `<root> is another project's root:`, or with why its tests could not be listed where its project file refuses it. The tests are found from each file's parse for the target: a test in an `#if` branch the target does not build is left out, never compiled, selected or run, marked `left out by #if` under its file by `--list` (`"leftOut": true` and no `select` with `--list --json`), and counted where there are any, on the count line (`2 tests across 1 file, 1 left out by #if.`) and as `leftOut` in the run's JSON. `--filter=P` (repeatable, comma-separated, case-insensitive) selects the tests whose name or file holds a pattern, and a pattern that selects no test in any branch refuses the run (`no test matched 'P'`, exit 1); one that selects only left-out tests names them (`1 test matching 'P' is left out by #if on x64-windows`, `K tests matching 'P' are left out by #if on x64-windows` for K above one), and a run whose selection holds only left-out tests runs nothing and exits 0; a run with no filter in which every test is left out prints `K tests are left out by #if on <target>` and exits 0, while a run of files that hold no test in any branch exits 1; `--list` prints the selected tests and runs nothing (`--build` builds the executable too); `--json` prints the report as one JSON document, and `--list --json` the listing, each with `root`, the absolute root of the project the tests are compiled from (the root of the project that holds the directory or file of tests named, which a run stages), and the listing's `tests` are those of that root alone, while its `roots` name every project whose files of tests the path holds: one entry for each, that root's first when it lists a test and then the others in the order the walk meets them, each with its `root` and either its `tests` or `refused`, the text of why its tests could not be listed (a file of tests that does not parse, or a project file that refused it, whose directory is then the `root`); a result of the report whose test a failure of its body ended has `failedAt`, the `file` and `line` of the operation of the test's body whose failure ended the test, which the compiler's test boundary writes when the error leaves the body: an assertion the body makes, the body's call of a helper whose assertion failed (not the assertion inside it), or the call or `throw` that raised an error other than `TestFailure` (also named, with its type and case, by `threw`), while a failure the body caught names nothing and a test that panicked, crashed or timed out has no `failedAt`; `--bail[=N]` claims no new process after N failures; `--timeout=MS` kills a process that runs longer (default 120000); `--compile-only` builds the executable for the target and runs nothing, and without it a target other than the host's is refused, as the executable runs only on the host. The tests of a target of a `.maxproj` file report the breaking changes since the compiler release that last built the project as `build` of the target does, and record this compiler's release once every selected test passed, or once `--compile-only` built the executable (see [Breaking changes since the last build](/docs/cli/project-structure/#breaking-changes-since-the-last-build)) |
| `maxon selftest [--compile-only] [--manual]` | run the compiler's own tests: `test maxon-bin`, from the root of the repository; the files of tests named `*.manual.maxtest` are left out, and named under the summary, unless `--manual` |
| `maxon debug --symbolize <exe> <offset\|image=0x<offset>\|rip=0x<address>>...` | name the function, `file:line:column` and the inlined calls of code offsets (decimal or `0x` hex) of an executable that a build without `--no-debug-info` made, or of the address of a fault line, from the sidecar beside it, refusing one that describes another build (see "Debug info" in COMPILER.md) |
| `maxon debug --dump-info <exe> [header\|files\|functions\|types\|lines\|inline\|consts\|globals\|layout]...` | print the sidecar's sections, every one when none is named |
| `maxon debug --complete=<partial line> <exe>` | print the completions of a partial command line of a session, one word to a line, and exit 0, running nothing: for its first word the commands' spellings and aliases that start with it, in the order `help` lists them; for the word after `break`, `clear` or `until` (and their aliases) the functions of the program a target names, each once, written past its module (`Account.deposit`), one of whose spellings (its symbol, the symbol past its module, its last name) starts with it, the runtime's code and its inlined copies left out; nothing for any other word. It reads the sidecar beside the executable alone, as `--dump-info` does, so it answers on every host; the partial line is not empty, as no option's value is |
| `maxon debug --batch --commands=<cmd;cmd;...\|@file\|-> [--stop-timeout=<seconds>] [--trace] [--env=<NAME=VALUE>...] [--cwd=<dir>] <exe> [-- <args>...]` | debug an executable that a build without `--no-debug-info` made, on x64 Windows: launch it under the debugger, run the commands (listed with `;`, the lines of `@file`, or with `-` the lines of standard input, one command each) and write one JSON event per line, maxon's batch mode, then end the program (see "Debug info" in COMPILER.md). After the launch and after each command's events it writes `{"event":"ready","state":"parked\|stopped\|running\|detached\|detach-failed\|ended"}`, the state of the program; `help` answers `{"event":"help","commands":[...]}`, one entry for each command the debugger answers, its name and then its aliases (`"break, b"`); `quit` ends the session with no event and no `ready`; after `detach`, which answers `{"event":"detached"}`, the end of the commands waits for the program's own end and writes its `exit` event. A command that moves the program (`run`, `continue`, `step`, `next`, `finish`, `until`) or `pause` is answered once the program stops or ends, or once `--stop-timeout` (10 seconds by default) passes, with `{"event":"timeout","waitingFor":"a stop"}` (`"a step"` for `step`, `next` and `until` with no target): the motion is still pending and the program runs on, `pause` settles it, and `run`, `continue` and every command that needs a stop are refused with `the program is running: ...` while it runs. A stop or end the pending motion comes to while the session waits for its next command is written at the head of that command's answer, after the program's output and before the command's own events. The session exits 1 when it ends with a motion pending. `--env=<NAME=VALUE>` (repeatable; a later one of the same name wins, and the value is everything after the first `=`) sets an environment variable for the program on top of the debugger's own, and `--cwd=<dir>` starts the program in that directory instead of the debugger's own; the executable is read against the debugger's own working directory, as its sidecar is, whatever `--cwd=` names. An `--env=` with no `=` or an empty name, one naming `MAXON_DEBUGSTREAM` (which `--trace` sets itself), and a `--cwd=` that is no directory are refused by name, with exit 1, before any sidecar is read. With `--trace` the program runs with the debug stream on, as under `maxon monitor`, and the session keeps the latest 4096 lines it writes there; `trace [n]` answers the latest `n` of them (default 20, at most 4096) as `{"event":"trace","lines":["[+SSSS.mmm] <event>",...],"dropped":<n>}`, the monitor's lines of the log family, oldest first, and the count of events the program dropped while its ring was full. `threads` answers `{"event":"threads","scheduler":<bool>,"os":[{"id","green"?,"stopped","function"?,"file"?,"line"?},...],"green":[{"id","status","held","os"?,"function"?,"file"?,"line"?},...],"truncated":<bool>}`: the program's OS threads, each with the green thread it runs, and its green threads by id (at most 1024, then `truncated`), each `running`, `new`, `ready` or `waiting`, whether a hold keeps it, and its innermost frame in program code (none for one that never ran); a program that started no scheduler lists none. `gt-backtrace [id]` answers the `backtrace` event of a green thread with `"green":<id>`, walked from its OS thread's registers while it runs and from where it last switched away otherwise, of the selected one with no id; `gt <id>` selects one (`{"event":"gt","result":"selected","id":<id>}`), so that `backtrace`, `print` and `locals` answer about its innermost program frame (a local held in a register answers `unavailable` with `in-register` unless that frame runs on a stopped OS thread) and `step`, `next`, `finish` and `until` are refused naming `gt`, and `gt` with no id clears it (`"cleared"`), as `continue`, `pause` and `detach` do; `gt-park <id>` holds a green thread that is not running, so the scheduler never runs it until `gt-resume <id>` lets it go (`{"event":"gt-park","id":<id>,"result":"held"}`, `{"event":"gt-resume","id":<id>,"result":"released"}`; a second hold answers `held` again), and every hold is let go before `detach`, a kill and the end of the session. A green-thread command it cannot do answers `"result":"refused"` with a `reason`: `no-such-thread`, `thread-is-running` (a hold), `not-held` (a release), `no-scheduler` or `unwritable`. A session started without `--trace` answers `trace` with `{"event":"error","message":"'trace' is refused: not-traced: ..."}`, and `--trace` of a program built without `--debugstream` is refused before the launch, naming `program-not-built-with-debugstream` and `maxon build --debugstream`, with exit 1. A line whose first word names no command answers `{"event":"error","message":"'<word>' is not a debugger command"}`, and one whose argument is not of the shape its command takes `{"event":"error","message":"'<word>' takes <the shape>, and was given '<argument>'"}` (`'<word>' takes no argument, ...` for a command that takes none, and for `break` the shape of a condition after `if`, and for an argument holding ` if ` how to name a file whose path holds it), running nothing. A `break` line splits at its last ` if `, as no condition holds one, so a target's path may. Each event's `file`, a frame's in a backtrace too, is the file's path from the program's root as its build recorded it (`sub/util.maxon`), its name for a program built from one file. The program's standard output and standard error are written as `{"event":"output","text":"<line>"}`, one event for each line the program wrote, in the order it wrote them (its error is a duplicate of its output, so the two are one stream), each in the answer of the first command that comes after it was written, ahead of that command's events: nothing is written between a `ready` and the next command, so the lines a running or detached program writes while the session waits for its next command come at the head of that command's answer (the program runs on meanwhile, and a stop or its end then is answered by the next command), and those it writes after the last command at the head of the events of the session's end; the line's end is not in the text, a byte that starts no well-formed UTF-8 sequence is written as U+FFFD, a line longer than 64 KiB is written in pieces, and no position is promised relative to a `stop`. The program's standard input is the null device, so a read of it sees the end of input. If reading the program's output fails the session writes `debug: reading the program's output failed: <reason>` to standard error, ends the program and exits 1. Nothing else is written to standard output. On a compiler that does not run on x64 Windows it is refused with `debug: a debug session runs on x64-windows only, and this compiler runs on <host target>` and exit 1, as is a file of tests (`.maxtest`) given as the executable, naming `maxon test <path>` |
| `maxon debug [--stop-timeout=<seconds>] [--trace] [--env=<NAME=VALUE>...] [--cwd=<dir>] <exe> [-- <args>...]` | debug it in a conversation, maxon's, with the batch form's `--env=` and `--cwd=`: the commands are read from standard input after maxon's prompt, `(maxon debug) `, a line of nothing but blanks skipped with no new prompt, and each is answered in maxon's text (see "Debug info" in COMPILER.md), `help` listing the commands; at the end of the input the program is let finish. The program's standard input, output and error are the debugger's own. It is refused as the batch form is |
| `maxon monitor [--filter=log\|mm\|sched\|all] <exe> [args...]` | run a program built with `--debugstream` under maxon's monitor: publish the debug stream's segment, print each event of the log family as `[+SSSS.mmm] <event>` and a summary on standard error, and exit with the program's code (see "The debug stream" in SUBSET.md) |
| `maxon cache [trim\|clear]` | say where the build cache is and how many files and bytes it holds; `trim` deletes what a trim would (the files unused for five days) whether one is due or not, `clear` every file the cache wrote, the projects' records of the compiler release that last built them among them (see "Build cache" in COMPILER.md and [Breaking changes since the last build](/docs/cli/project-structure/#breaking-changes-since-the-last-build)) |
| `maxon rewrite --keyword=old=new <path>...` | rename a keyword by token in the `.maxon` files and the Markdown code under the paths (see "Changing the language" in COMPILER.md) |
| `maxon rewrite --services <path>...` | write `service` for the `type` of each type that a `spawn` in the programs under the paths starts (see "Changing the language" in COMPILER.md) |
| `maxon rewrite --owners <path>...` | write the ends of the owners of services that the programs under the paths leave unended (see "Changing the language" in COMPILER.md) |
| `maxon rewrite --single-line-if [--check] <path>...` | write as a single-line if each block if that says the same in that form (see "The subset" in SUBSET.md); `--check` writes nothing, names the file and line of each one and exits 1 when there is one |
| `maxon ircount <file.ir> (op=NAME\|call=SYMBOL)...` | development only: print how many lines of an `--emit-ir` file are the operation NAME or a call of SYMBOL, as `op=bounds 3`; the counting of the corpus's IR expectations (see "Tests" in COMPILER.md) |
| `maxon qualify <dir>...` | write the module's path before each bare name of another module's declaration in the projects, their files of tests (`.maxtest`) among them, a project named by a file of tests being that file read with the source of the project it is in (see [Which project a path is in](/docs/cli/project-structure/#which-project-a-path-is-in)), of which only the file is changed (see "Changing the language" in COMPILER.md) |
| `maxon rename [--prelude=f,...] [--rules=file] <rule>... <program>...` | rename a built-in type or rewrite the calls of a built-in method by the declaration the checker resolved, never by text: `Array.append=push`, `Array.insert=insert({at}, value: {item})`, `Array.pop.unwrap=try {call} otherwise panic("empty")`, and a free function's whole call: `readFile().unwrap=try File.readText({path}) otherwise panic("unread")` (the rules are in `maxon-bin/driver/rename.maxon`); a program named by a file of tests (`.maxtest`) is that file read with the source of the project it is in (see [Which project a path is in](/docs/cli/project-structure/#which-project-a-path-is-in)), of which only the file is changed |
| `maxon dupescan [--json] [--min-tokens=N] [--similarity=P] [--include-generated] [--workers=N] <path>...` | report the duplicated and near-duplicated code of the `.maxon` and `.maxtest` files under the paths, for a person or an agent to fold into one (`maxon-bin/dupescan`); a file a generator writes, `*_gen.*` of any extension, is left out but with `--include-generated`, and naming one without it is refused (`E1909`), as is naming a file that is not `.maxon` or `.maxtest`. A place is one of three: a run of whole statements of one block in the body of one function, method or test (a callable), where a run that is a body's whole statement list takes in its declaration's header and `end`; a run of two or more consecutive whole callables of one file or of one type, with nothing but line ends and indents between them, so that a constant, a field, an alias or the end of a type ends it; or a whole callable of a family (below). Nothing else holds a place: not the top level, the fields of a type, the cases of an enum or a union, an interface or a constant's initializer. Two tokens are alike when they are of one kind and, where either is a name, written alike: the name a call calls (bare or after `.`), a label (of a call's argument or a record literal's field), or the case a pattern destructures (the case's name, or its member's after `.`, in a pattern that binds the case's payload, `found(id)`, which names the case as its constructor's call does); any other token (a local, a parameter, a member read, a type, a literal, or a pattern that binds nothing: an enum member, a case without payload or a literal) is alike by its kind alone. That holds per statement: a token's statement is the innermost whole statement holding it, a compound statement's header being a statement of its own, as each arm of a `match` is, whether it gives a value or acts with `then`, its part outside its blocks, and two statements whose names, in order, are not written alike are a changed pair, none of whose tokens is alike, as an inserted or a deleted statement's are. So a copy that renames values, changes literals, or inserts, deletes or changes statements still matches, a long copy with one statement or one arm that calls another function still matches, two matches whose arms compare other enum members or literals still match, and one whose aligned statements or arms call other functions, pass other labels or destructure other cases does not. A copy is found from its seeds: two statements of callables' bodies whose first 12 tokens (line ends and indents not counted) are alike, read on into their nested blocks and the statements after them but never past the end of their block, and written alike where those tokens hold a statement of a stretch of one shape (below). Seeds are chained across the statements a copy changed: every seed starts a chain, and each seed links to one next seed of the same two callables at most 40 tokens past the end of the statement it started, the one nearest its diagonal, ties going to the earlier; the chained regions are aligned token by token and cut into the runs of whole statements that each lie in one callable, and a pair of runs is a copy when its size is at least `--min-tokens` tokens (default 50, line ends and indents not counted) and at least `--similarity` percent of its tokens are alike (default 80). Two runs of one callable in two of its blocks (two branches, two arms of a `match`, the bodies of two sibling loops) are a pair as any other. Two runs of callables are a copy when a seed joins each callable to its counterpart, each callable's body is at least `--similarity` percent alike its counterpart's, the two runs, headers and `end`s included, are at least `--similarity` percent alike, and each run's size, its callables' bodies counted, is at least `--min-tokens`; so a callable whose body holds fewer than 12 tokens, which no seed reaches, is never in a run and ends one. A copy's size counts the statements that start alike, the statements between them within that gap, and the statements at its edges that are alike to their end. A repeating stretch is a run of sibling statements, holding at least two periods and taken at its least period, each of which has the shape of the statement a period after it (the kinds of its tokens, by the rule above), or is at least `--similarity` percent alike it as a whole statement where a seed joins the two or statements inside them, or where the two lie between two such pairs of that period within 40 tokens on each side (a list of table pushes, a run of `exchange`s); or it is a run of consecutive callables each of whose bodies is at least `--similarity` percent alike the body of the callable a period after it (a list of accessors). Whether statements form a stretch is decided in their block alone, so the same statements are a stretch, or not, wherever they are copied. A copy counts one period of a stretch, of statements or of callables, toward its size, unless its counterpart lies outside the stretch and writes it word for word alike, so that a list copied verbatim keeps its whole size; inside a stretch, the places are its whole periods from its first statement or callable on. A copy's unit is the callable each of its runs lies in, or for a run of callables the sequence that holds it. A copy that another copy of the same two units holds, each of its runs inside that copy's run in the same unit (in one unit, the earlier inside the earlier), is reported through that copy and set aside; every other copy is a group by itself, its two runs whole as its places. A site is a maximal set of those copies' runs in one unit that all share at least `--min-tokens` tokens (line ends and indents not counted), and in a sequence two whole callables; a copy joins two sites when it has a run in each and maps the part shared at one onto the part shared at the other by at least `--min-tokens` tokens on each side. A copy maps a part of one run onto the other run's tokens from the counterpart of the part's first token it pairs to that of its last, taken to whole lines, and in a sequence to whole callables. A group is also a set of three or more sites every two of which a copy joins, tried from each maximal such set: each member's place starts as the part its runs of the copies joining it to the other members share, and each of those copies then narrows the places of its two members to what it maps of each onto the other, until no place changes, so every two places of a group are mapped onto each other by a verified copy, and the copy that maps them is how alike they are (nothing aligns a group's places again). Such a set is reported when every place still reaches the size, as a copy's run must, and every two places are at least `--similarity` percent alike; one that is not is tried again without each of its members in turn, down to three, and a reported set whose sites another reported set holds is left out. A unit may hold several places of one group, and places in several groups. No copy is reported only in part: each run of every copy lies whole inside a distinct place of one reported group, but where a stretch counted one period leaves the copy's group under the size. Whole callables of fewer than `--min-tokens` tokens from header to `end`, each with a body (its statements, without the header and `end` lines) of at least 12 tokens, and written alike token for token by the rule above, are one family: one group, with one place for each callable; `--similarity` does not apply to it. Near-alike small callables, and variants that reach the saving only together, are not reported. Groups of the same places are one, and a group each of whose places lies in a different place of another group is left out (layout at a place's edges not counted), so a copy whose runs lie in two places of a larger group is reported through it; a place copied by two places that do not copy each other is in two groups. A group's size, its saving and each place's figures come from its places: the size is the first place's, counted as a copy's is against each other place, the least of those, and a family's is a whole callable's tokens, header to `end`. A group is reported when its saving, the size times one less than the count of its places, reaches `--min-tokens`, and groups are ranked by saving, then by path and line. Not reported: two places that differ in which functions they call, even when one selector parameter would fold them; a near-copy that edits the first 12 tokens of every statement it aligns, which nothing seeds; a copy that reaches the size only by counting a neighbouring statement that does not start alike; a repeat whose period's statements a copy reordered, which is not a stretch; and the statements of a copy before a statement nearer the diagonal than its own next one, out of order, since a seed links only to its nearest next seed: that copy is found from its next seed on. Each group names its places (`file:first-last` lines and the callable each is in), how alike each is to the first by the rule above and by text, the lines only it has (`only here`) and the lines of the first it has no counterpart of (`not here`), and the names and literals the places write differently, one row per set of texts, which are the parameters of the function that would replace them. A path is written with `/` between its parts on every host, and the files are scanned and listed in the order of those paths. A place's callable is read from the parse of its file, every branch of its directives included, and named by its name, a test as `test '<name>'`, and a method after the declaration that holds it and a `.`: a type, a service, an enum or a union by its name, and an extension as `extension <its target as written>` (`extension Array with X`); a place that is a run of callables is named `<first>..<last>` by its first and last callables. A syntax error abandons the declaration it is in, which then holds no place, and a file the parse cannot recover holds none. `--json` prints the same as one JSON document: `files`, `skipped`, and `groups`, each with `tokens`, `similarity`, `places` (`file`, `firstLine`, `lastLine`, `scope`, `similarity`, `textSimilarity`, `extraLines` and `missingLines` as `{first, last}` spans) and `substitutions` (an array of texts, one per place). A file that does not lex is reported as `skipped` and left out, and is an error when it was named on the command line. The scan runs on at most `--workers=N` threads at once, N from 1, by default one fewer than the processors the runtime runs on (`MAXON_MAX_PROCS`), at least 1; the report is the same at every count. Exit 0 when the scan ran, whatever it found; 1 when a path cannot be read or a file named on the command line does not lex; 2 when the command line is wrong |
| `maxon fmt [--check] <path>...` | put the `.maxon` and `.maxtest` files and the Maxon code blocks of the `.md` files under the paths in the one layout, leaving a spec case's blocks as written ("Documentation Examples" in SPECS.md); `--check` changes nothing and exits 1 listing the files that are not in it (see "Layout" in SUBSET.md and "Changing the language" in COMPILER.md). A directory is walked as "Ignoring directories" says; paths that overlap (`. sub`) format, list and count each file once. Each changed file is a line, `formatted  <path>` (`not formatted  <path>` with `--check`), a file under a directory that does not parse is `skipped  <error>`, and the last line counts the files formatted, those left alone because they do not parse and those skipped because they test the layout rules. Before anything is written, a path that cannot be read is refused with `E1904` and a file named that is not `.maxon`, `.maxtest` or `.md` with `E1909`; a named file that does not parse is reported on standard error. Exit 0; 1 for a refusal, a named file that does not parse, or a file `--check` found out of the layout; 2 with no path |
| `maxon fix [--check] [--choices] <path>...` | apply the change that each diagnostic names, round by round, until the program checks clean or what is left names none (`maxon-bin/driver/fix.maxon`). It makes a change only where it is the one change that keeps what the program means; where several changes differ in what the program does (a copy, where the program may mean one value that two names share), it makes none, and the diagnostic stands, its message naming each. `--choices` makes the change the diagnostic names there too: only a run over the spec files or the library passes it, never a person's `fix` or the converter's. A path is a `.maxon` file, a program of its own; a file of tests (`.maxtest`), checked as `test` compiles it, with the source of the project it is in (see [Which project a path is in](/docs/cli/project-structure/#which-project-a-path-is-in)), of which only the file of tests is changed; a project's directory, whose `.maxon` and `.maxtest` files are all fixed, and which needs no `main` when it holds a file of tests; or spec files, whose tests' maxon blocks are fixed (see "Tests" in COMPILER.md). `--check` changes nothing, names each file it would fix and exits 1 when there is one |
| `maxon interp <file\|dir> [--seed=N] [--frees] [--race]` | development only: run under the tracking interpreter, which runs frozen values, services and their messages, and reports a violation of the memory model; `--frees` lists the values freed, in order; `--race` runs the race oracle, which the test runner and `fuzz` always run |
| `maxon fuzz [--seed=N] [--count=N] [--schedules=N] [--keep=DIR] [--native] [--proofs] [--concurrent] [--services] [--dump]` | development only: write random programs, check them and run them under the interpreter (`maxon-bin/fuzz`), each staged in the library tier; `--native` also runs the executable of each that compiles and compares it with the interpreter; `--proofs` writes programs that aim at the range analysis's proofs instead; `--concurrent` programs of parallel loops, async lends and services, each under six schedules whose outputs must agree; `--services` runs the send graphs of up to four services under the interpreter's oracles of backpressure instead (see "Tests" in COMPILER.md) |
| `convert [--specs [--advance-source]] [--write] [--check] [--out=DIR] [--listing=FILE] [<path>...]` | the converter, a Maxon program of its own (`tools/convert/`, which neither the seed nor `maxon-bin/` builds: `maxon build tools/convert --output=bin\convert.exe` builds it, as the gate does once in each run that converts the library or the specs, and the gate's step "converter" checks it with `check tools/convert --tests` and "layout" holds it to `fmt`): convert existing Maxon `.maxon` source files to minimaxon syntax and layout, marking unsupported constructs with `// TODO` comments and warnings on stderr; `--check` writes nothing and prints each kind of warning with its count and files, most frequent first (run `maxon qualify` after converting a project of several modules); `--specs` converts maxon's spec files, which is how `specs/` is made. Formatting each converted snippet with the compiler's `fmt` is most of a conversion, so `--layout-cache=FILE --layout-key=KEY` keeps each snippet's layout in FILE and takes it from there while KEY is the one the file was written for, and `--layout-dir=DIR` has the compiler format the snippets from DIR, not from the directory of temporary files (on Windows reading files just written there took ten times as long); `gate specs` passes `bin\specs-layout.cache`, the digest of what `fmt` runs (`maxon-bin/syntax`, `ast`, `diag`, `table`, `maxon-bin/driver/fmt.maxon`, `runtime/`, `stdlib/`; a change to the checker is none of them) as the key, and `bin\specs-layout\` A source file's top-level declaration of a name that minimaxon has built in (the tables of the built-ins, from which `tools/gen/builtin` writes `tools/convert/builtins_gen.maxon`) is left out, with the comment above it, since the built-in is the declaration every other module uses; a spec test's program keeps one, as a program may declare such a name. Maxon's `WaitDeadlineMs` is written `Count` unless the file declares it (the library's Subprocess does, for its own `MxWaitDeadline`). The types of maxon's Subprocess that the compiler builds in too are declared by the library under the prefix `Mx` (`MxSubprocess`), and a spec test that runs a child through `Subprocess` names them so (see "Where it differs from Maxon" in DIFFERENCES.md). A capability word before a type argument (`Array with immutable Key`) is left out (see "Where it differs from Maxon" in DIFFERENCES.md). A block that is the first operand inside brackets (`let n = (try f() otherwise 'e' ... end 'e') as T`, `xs.push(match x 'm' ... end 'm')`) is bound on lines of its own before the line, since minimaxon reads no line break inside brackets. A spec test whose expected output names a line of its own program (`main.maxon:9`) keeps each blank line inside a body as an empty comment, which the layout keeps, so its lines stay where maxon's are. It lays out what it converts with the compiler's `fmt`: the gate's, `maxon-bin\.maxon\maxon.exe` in the repository, or the compiler the environment variable `MAXON_COMPILER` names A library file's cast of a raw buffer to the bare `__ManagedMemory` (maxon's `as isolated __ManagedMemory`) is left out, since the row's buffer is one already. |
| `bin\sample.exe [-threads] [-top N] [-focus TEXT,...] [-o FILE] <exe> [arg...]` | profile an executable that `build --emit-map` made: `tools/sampler/`, a Maxon program over the library's `Sampler` (`maxon build sample --output=bin\sample.exe` builds it), runs it, samples its main thread (with `-threads`, every thread that ran since its last look) every millisecond, walks its `rbp` frames in the stack the `Sampler` copied (64 KiB above the stack pointer), and prints the functions by self and by total samples, with the callers of the 15 top ones and of those whose symbol contains a `-focus` text, and the wall time; code outside the image (a Windows DLL) is charged to the function that called it, found by scanning the copied stack; the program's own output is written when it ends, and `sample` exits with its code. x64 Windows only: on Linux and macOS the `Sampler` captures threads too, but no frame walk or map is written for them, and the tool says so |
| `.\tools\gate.ps1 selfab [--base=REV] [--base-compiler=EXE] [--runs=N] [--full] [--note=TEXT]` | compare the self-build of two versions of the compiler: A (`--base`, a git revision, `HEAD` by default, checked out in a temporary worktree; or `--base-compiler`, a C1 made of its sources) and B (the working tree). Each is built as C1 by the seed in its own `.bootstrap/` (for the worktree of `--base`, a copy of the repository's seed when that revision pins the same seed release; one that pins another, or has no `tools/scripts/seed-tag`, is refused, and the error says to run that tree's `tools/scripts/fetch-seed.sh` or to pass `--base-compiler`), copied with its C1 into a temporary directory (so the checkout is never touched) with a build cache of its own and built once to warm that cache; then N times (11 by default), a comment line no earlier run wrote is added to the end of one source file of the leaf module `driver` or of the low module `diag`, and the rebuild of `maxon-bin/` is timed on both, interleaved with the order alternating. Every timed run executes a fresh copy of its compiler, made beside it before the clock starts (`FreshCopy` of `tools/gate/selftouch`): Windows keeps one placement of the code for each executable file, a bias of up to ~8% between two files that pairing cannot cancel. The tool prints, for each of the two modules, the medians, their ratio and the range of the ratio over the pairs of runs. `--full` times instead `<C1> build maxon-bin` with the cache off (`MAXON_RUN_CACHE_ROOT=off`), after one run of each that is not counted. It also prints the share of a build that `--timings` gives the `bodies` and `verify` stages (the check of function bodies), and the count in the IR that `--emit-ir` writes (after the optimizer) of the `bounds` operations and of the calls of `rt.panicEmptySlot` (counted for both versions by the working tree's `ircount`), the run-time tests that a compiler made by each version still holds; the failures that a `try xs.get(i)` takes to its handler are not among them. `--note`, with `--full`, also prints a row for `docs/self-compile-times.md`. It runs under the machine-wide lock, works on Windows, Linux and macOS, and is a command of the gate written in Maxon (`tools/gate/selfab`, `tools/gate/README.md`); `--base-compiler` is a path from the repository's root |

`build` and `test <module dir>` keep each module's code in the build cache and link the code of a module whose key did not
change from it (see "Build cache" in COMPILER.md); `MAXON_RUN_CACHE_ROOT=off` compiles without it, and `--verify-cache` (development only) compiles every module
and stops with an internal error at the first whose code or summary differs from the entry the cache holds under its key, or
whose checked state differs from the one under its checked key. The
compiler reads its command line as maxon's does (`maxon-bin/commandline`, one roster of the commands and one of the options, each option with the commands that take it): the first word that names a command is the command, and the options may stand anywhere; a lone `-` is a word, and what follows `--` and the word `execute` is a program's. Before anything runs, an option that only other commands take is refused with `error: <option> is taken only by <commands>; <command> does not take it` and the command's `Usage:` line, as is `--` given to a command that runs no program (one but `debug`, `execute`, `monitor` and `run`), then the first option no command takes with `error: unknown option: <option>` and the list of the commands on standard output, or the first option that takes a value and is given none (`--output=`) with `error: invalid option value: <option>`, then an empty word with `error: invalid argument: an empty word names nothing`; each exits 1, and 2 for `test`, whose 2 says that nothing ran. A word where the command stands that names none is `error: unknown command: <word>`, and options with no command are `error: no command given; <option> names an option rather than one`, each with the list and exit 1; no argument at all prints the version, maxon's early-preview warning and the list, and exits 0. The list ends with the way to `help`, and a command's own refusal of its words names its usage line and `help <command>`. As maxon's, every argument after the word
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
`build`, `run` and `test` write the debug info of the program they build beside its executable, as `<out>.mxdbg`, and leave the executable byte for byte the one a build without it makes; `--no-debug-info` writes none, as does `debug_info = false` in the project file (see "Debug info" in COMPILER.md).
`--emit-ir` writes the IR of every function beside the executable, the runtime's first and then the program's and the library's modules', as `<out>.ir`, in SSA form as instruction selection gets it, and `--emit-map` the map of its code,
as `<out>.map`: a line per function and routine the link kept, in address order, with its RVA and size in hexadecimal
and its symbol, which `tools/sampler/` reads. A profile of `maxon-bin/` is three commands:
`.\maxon-bin\.maxon\maxon.exe build sample --output=bin\sample.exe`, `.\maxon-bin\.maxon\maxon.exe build maxon-bin --output=bin\prof.exe --emit-map`, then `.\bin\sample.exe bin\prof.exe check maxon-bin`.
`--explain-inline` (on `build` and `run`, development only, after Go's `-gcflags=-m`) prints on standard error, once the
modules are optimized, a line for each function of the runtime's, the program's modules and the library's that the build compiles, in module
order, the runtime first, saying why leaf inlining makes it a leaf or leaves its calls standing, as it decided last (see "Leaf inlining" in
COMPILER.md): `<file>:<line>: <symbol>: <verdict>` (with no place for a function that has no declaration of its own, such as
a routine the compiler made), where the verdict is `leaf (hot H of B, cold C of 12)` (the sizes of its hot path and its cold
blocks and their budgets), `stays a call: hot H over B` or `stays a call: cold C over B` (a leaf's budget, or a body's past
which no copy is made), `calls <callee>` or `calls through <operation>` (it calls code of the program on its hot path),
`linked` (a link may replace it), `elevated` (it is above the baseline CPU level) or `a shape no copy may have`. A function
that is no leaf may still be copied where its call makes the copy cheap. The build uses no build cache, the runtime's included, so every module is
compiled and explained; `--emit-ir` likewise.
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
builds. `.\tools\gate.ps1 preempt [--runs=<n>]`, run by hand when the lowering of places, the register allocator or the
runtime's stop moved, builds the compiler with it and has that compiler build `maxon-bin/` n times (30 by default), uncached, three
at once, naming each build that fails; it is no step of the gate, a round taking minutes. `maxon corpus --behaviours
--fast-preemption` runs the programs that schedule behaviours under it. `--reverse-modules` (development only) runs the modules of each stage
in another order that still puts each after the modules it names: the modules that name nothing of each other in the
reverse of their usual order. The executable must be byte for byte the one a plain build makes, since nothing a module
makes depends on when it runs. `--verify-reads` (development only) names the task, in the internal error, that reads a type or
function entry its view of the project does not hold (each task of a module always runs in a view that holds only the
products of the stages it waited on, as the executor of services gives it); the output must be the same as without it
(`tools/gate.ps1 check` checks `maxon-bin` with it). `--update-positions` makes `test` rewrite the `at L:C` of an
`expect-error` whose code was reported at another place, and count the test as passed: each such directive takes the next error
of its code that no other directive has taken.


### The language server

`maxon lsp` speaks the Language Server Protocol over standard input and standard output: JSON-RPC messages with `Content-Length`
headers. It takes no option but the unlisted `--relayed`, which the server passes to the compiler it starts for a checkout (below),
and an editor starts it; the Claude Code plugin does too. The server answers from the compiler's checked state of the open texts,
never from tokens: its diagnostics are what `maxon check` prints for the same texts, and hover, definition, rename, completion and
semantic tokens read what the check resolved and typed.

**Lifecycle.** `initialize` returns the server's capabilities and its `serverInfo`: `name` is `maxon`, and `version` is the line
`maxon version` prints. It reads the workspace folders (`workspaceFolders`, or `rootUri` where none is named) and
`initializationOptions.trustedWorkspace` (a client that sends none is trusted). `initialized`, `textDocument/didSave` and any other
notification it has no handler for are accepted and ignored. `shutdown` answers `null`, and `exit` ends the process with code 0 after
a `shutdown` and 1 otherwise, as it does when standard input ends or a message cannot be framed (a `Content-Length` that is not a
run of digits, or a message past 64 MiB). A method that is not served is answered with error `-32601`. The capabilities are written
from the one roster of methods that also dispatches them: full text synchronisation, workspace folders (with change notifications),
`documentSymbolProvider`, `foldingRangeProvider`, `linkedEditingRangeProvider`, `definitionProvider`, `hoverProvider`,
`renameProvider`, `documentFormattingProvider`, `codeActionProvider` (kind `quickfix`), `semanticTokensProvider` (`full`, with the
legend below) and `completionProvider` (trigger character `.`).

**Documents.** Text synchronisation is full: every `textDocument/didChange` carries the whole document, and the last change of a
notification is its text. Positions are zero-based lines and UTF-16 characters. A document's uri may have any scheme: one that is
not a `file:` uri, an unsaved buffer included, is a program of its own, checked with the library. Every open buffer is read in place
of its file, so a name that only an unsaved buffer declares is seen by every other document of its project.

**A document's project.** The server holds one project for each root its open documents lie in, and checks it as a whole, once
for all of its open documents.

- A document is rooted at the nearest directory above it, stopping at the workspace folder that holds it, that is a library tier
  (the `runtime/` or `stdlib/` of a checkout of the compiler, which are read as `maxon check` reads them) or that holds a `.maxproj`
  file. A client that names no folder gets the climb to the volume root; a folder added or removed with
  `workspace/didChangeWorkspaceFolders` changes where the climb stops, and the projects held are checked again. The climb reads the
  directories through the session's record of the disk (below), once in each change or request for every open document, so a
  `.maxproj` made or removed above an open document places it again at the next change or request.
- A file, a folder and a project reached by two spellings (through a symbolic link or a junction) are one place, as they are to
  `maxon build`. A workspace folder opened under two spellings stays open until the last of them is removed, and a change of folders
  drops only the projects whose root lies in no folder still open. A project is held once for its root, under the spelling it was
  first reached by, which `maxon/listProjects` names. A document lies in a project when one of the directories above it, as its uri
  spells them, is the project's root, so a file below a link inside the project to a directory outside it belongs to the project
  under the link's name. Documents are known by their uri: an open buffer reaches the check whatever spelling it was opened under,
  the diagnostics of a file are published for every open document of it, each under its own uri, and an answer that names a file
  (a definition, a quick fix's edit) spells it as the asking document spells its project.
- A document that no such directory roots is a program of its own, as `maxon check <file>` reads it.
- A `.maxtest` file is checked in the project of its directory with the files of tests it names, as `maxon check --tests` reads it.
- A project file (`<name>.maxproj`) belongs to the project it describes: opening one on its own lists and loads that project (the
  first root its run names, or its directory where the workspace is untrusted, no target runs or the resolution names no root), and
  `maxon/listProjects` names that project, never the file. Its own diagnostics and requests come from the check of the file, its
  first target as the entry (see `check` above), so a project file with a `build` and no `main` is clean. A project file the disk
  does not hold (an unsaved buffer) is a program of its own and is not run.
- Where the `.maxproj` declares a target, the server runs the project file as `maxon test` does, each target in the order it is
  declared, beside the session, and the project is the one source root that the build describes, not the directory: every distinct
  root a target describes is a project, a document is in the first target's project, in declaration order, whose root holds it, and
  a document under the project file's directory that no target's root holds is a program of its own. A project file that declares no
  target leaves the project its directory.
- **The server runs a project file only in a trusted workspace.** `maxon/workspaceTrust` (`{ "trusted": true }`) changes the trust for
  the rest of the session and every open document is then placed and checked again. In an untrusted workspace the project is its
  directory, and a project file that would run a target carries one diagnostic of severity Information at the start of the file,
  with no code: `this project's source list applies once the workspace is trusted; until then the project is its directory`. It is
  published beside the diagnostics of the check of the file, never in place of them.
- **A project file carries the breaking changes since the compiler release that last built its project**, read from the
  project's record (see [Breaking changes since the last build](/docs/cli/project-structure/#breaking-changes-since-the-last-build)), each one diagnostic of
  severity Information at the start of the file, with no code: `This project was last built with maxon <release>. <version>:
  <change> Fix: <fix>`, newest first. A record that cannot be read or names no release is one error there instead, the sentence
  that refuses `build`. They are published in a trusted workspace and an untrusted one alike, since reading the record runs no
  project code, and the server never writes the record. The server holds the record's reading through the session's record of
  the disk, so the next change or request after a build rewrote the record publishes the project file again.

**While a project file runs.** The first run of a project file, and every run again after what it rested on moved (the project file,
every project file it delegates to, and each file its description declares in `inputs`, an absent one included, by its bytes: a
rewrite with the same bytes moves nothing), holds back every document under it: none is checked, and nothing is published from a
source list the build may no longer use. A request about such a document is answered from the previous resolution, or, on the first
run, waits for it. A file a run learns it rests on, which the run before it did not, is read only once the run ends: where it is
absent then, or was modified or created after the run began, the run may have read other bytes, and the project file runs again. `maxon/projectLoading` is sent for every run, first or again, and one pair brackets one load of a project: `loading: true`
when the run begins, `loading: false` when the first check of the project it describes ends, or when the project file settles where
that project was loaded already (a run again). The run and that first check are one bracket on one path, the project file's
directory. The project file's
own code is checked first, and no target runs while that check finds an error. A refused run publishes its refusal on the project
file, at the name of the target that was run, or at the start of the file where the whole file was refused, with no code and severity
Error, and the diagnostics of the documents it held are cleared; a refusal that has a code of the compiler (a project file that does
not lex, the runner's compile errors, `E2074` for a project file below another project's, `E1904` for one that cannot be read) is
published with it. A target that describes no build is a refusal. The program a target starts runs with its standard input none,
its standard output dropped and its standard error retained for the refusal, and it is ended when the session ends.

**Diagnostics** are published with `textDocument/publishDiagnostics` for every document of a project after its check, and cleared on
`didClose` and for a document that no project holds. Each has the error code (for example `E3005`) as `code`, `source: "maxon"`
and severity Error, and is placed at the place `maxon check` names, to the end of the token there; the untrusted-workspace note
above has severity Information and no code, and a refusal of a project file has none. A diagnostic that lies in a file no document
holds is published for that file, placed in the text the check read of it; a refusal in a file the check read no text of (a
project file below the project) is placed at the file's start with an empty range. A diagnostic of a directory is shown at the start
of each source below it, published for it when no document holds it. A diagnostic at a place where nothing is on disk (a link
whose target is gone, a link that leads back into itself) is shown at the start of every document of the project, as no document
can place it, and so is one of a source that cannot be read. The `version` of the publish is the document's last.

Checks run beside the session, one at a time for each project and side by side for different projects: a check that reads its
files or compiles holds up neither a request on another project nor that project's check. A change to a document
supersedes the check of its project that is running: that check stops, what it found is dropped, and the project is checked again from
the texts as they are. A check compiles again only the modules whose own text, or the text of a module they reach, changed, and
the diagnostics are the same as a fresh `maxon check` of the same texts would print. A change on disk, to a project's files, to a project file's inputs or to the
library's, a file added or removed among them, is noticed at the next change or request that reads it, with no notification needed:
the session keeps one record of what it has read of the disk (each directory's stamp and entries, each file's stamp and the digest of
its bytes, never its text), which every project's check shares, and uses a reading only after its stamp, read again within that
change or request, agrees; a file modified or created less than 2 s before it is read is read again at the next. Each check that covers a version sends one
`window/logMessage` (`type` 4), `maxon: project check <uri> version <version> <outcome>`, where `<outcome>` is `published` (the
version the check covers last, its diagnostics published), `unloadable` (a source of the project could not be read, or the walk
of the project refused its root, so no module of it was loaded; every document of the project shows why at its start) or
`abandoned` (an earlier version a later one's check covers).

**Quick fixes.** A diagnostic that names a fix has it offered by `textDocument/codeAction`: `initialize` advertises
`codeActionKinds` of `["quickfix"]`. The fix is the one `maxon fix` makes, computed with the diagnostic against the text the editor last
sent. A request is answered from the diagnostics of the document's check as of its current text, and each diagnostic whose
range touches the requested range, and has a fix, is one action: `kind` `quickfix`, a `title` of the code, what the fix changes and
the message, `diagnostics` holding the diagnostic, and `edit`, a `WorkspaceEdit` whose `changes` are keyed by uri (a fix may edit
another file of the project). The action is `isPreferred` where the fix is the only change that keeps what the program means, and a
fix that is one of several choices is never preferred and never part of the action below. Where the document has two or more fixes that
are each the only change, one more action, `Fix every problem of this file that has one repair`, applies them all in one edit; of two
edits that overlap, the first is taken. No `source.fixAll` kind is advertised.

**A buffer that does not parse.** A syntax error in a body refuses that body, and the check reads nothing of it; a declaration it
abandons is read as far as its name. Hover, definition and rename at a position inside either answer the protocol's empty answer
(`null`), never a guess from tokens, and everywhere else in the buffer they answer. The outline, the folds and the linked names are
read from a parse of the text that recovers, so they answer meanwhile, and a block whose `end '…'` label is not typed yet is left
out of the outline.

**Requests served:**

| Method | Result |
|--------|--------|
| `textDocument/hover` | Markdown: the declaration as written in a `maxon` code block, the `//` comment lines right above it, and what the declared state makes of it: a variable's type and the capability its holder has, a parameter's convention and what it asks of an argument, a type that cannot be dropped and the finalizers that end it, and, for a method, what a call does to its receiver. A name the compiler declares (a built-in type, method or field) is shown by the signature its tables give it; a built-in type's view (such as an array's `managed`) is shown as `name Type` with `View of` its owner. A keyword is described as one. |
| `textDocument/definition` | The declaration of the name under the cursor, in the same document, another file of the project or the standard library, as the check resolved it; a name the compiler declares itself, a view of a built-in type and a name the check read nothing of answer `null`. A member resolves on the type of its receiver, and a declaration the open file may not name (by its visibility) answers `null`. |
| `textDocument/completion` | After `.` or while a member name is being typed: the members of the receiver as the compiler types it, found by checking a copy of the buffer with the cursor's line read as `_ = receiver.__maxonComplete`, so `x.` offers its members although the buffer does not check. A value offers its fields and instance methods, a type's name its cases and static functions, a service handle its own calls, `clone` and the messages of its service, and each is offered only where the compiler lets the open file name it. A built-in type's views (`managed` of an array, `inner` of a promise) are offered only in a file of the library tiers. There is no completion of bare names. |
| `textDocument/formatting` | One edit replacing the whole document with `maxon fmt`'s layout, an empty list where it is formatted already and `null` where `fmt` refuses the text. The client's formatting options are not read. |
| `textDocument/documentSymbol` | The top-level declarations: functions, types, enums, unions, interfaces and extensions. |
| `textDocument/foldingRange` | Every block closed on a later line than it opens. |
| `textDocument/linkedEditingRange` | A block's opening name and its `end '…'` label, edited together. |
| `textDocument/rename` | Writes the new name over every name of the document that the check resolved to the declaration under the cursor, and over the end label that repeats a declaration's name; for the label of a statement, the label and the end label that closes it. Other files are not renamed. |
| `textDocument/codeAction` | The quick fixes above. |
| `textDocument/semanticTokens/full` | Tokens with the legend `keyword`, `type`, `struct`, `enum`, `interface`, `function`, `method`, `variable`, `parameter`, `modifier`, `enumMember`, `property`, `string`, `number`, `comment`, `operator`, `capability`, `label` and no modifiers. A name is classed by what the check bound it to, a block label (after `end` always, and after an opener once an `end` of that name closes it) is a `label`, a capability word qualifying a type is a `capability`, and a document the check did not read is coloured by its tokens alone. |

Hover, definition, rename, completion, semantic tokens and code actions are answered from the snapshot of the document's project as of the
document's current text, so a request waits for the check that runs; the outline, the folds, the linked names and the formatting never
wait.

**`maxon/generateIR`** is a request that is not advertised. It compiles a source text in memory for the host and returns its Target IR,
which the VS Code Compiler Explorer shows. Its params are `source` and `filename`, both required (otherwise `-32602`); the result is
`{ "ir": "…", "errors": [ { "message": "…", "line": 1, "column": 1 } ] }`, where `ir` is the text `maxon build --emit-ir` writes and is empty
when the compile fails, and `line` and `column` are 1-based. The compile runs outside the session, so later requests may be answered
before it; one still compiling when the session ends is answered `-32800` (request cancelled).

**`maxon/listProjects`** is a request that is not advertised and takes no params. It lists the projects of the open file documents,
one entry for each distinct root:
`{ "projects": [ { "rootPath": "/home/me/app", "isSingleFile": false, "fileCount": 12 } ] }`. `isSingleFile` is true where the
document is a program of its own, and then `rootPath` is that file and `fileCount` 1; otherwise `fileCount` is the number of source files
(no file of tests) the project's last check read below `rootPath`, and 0 for a project not held. A request waits for the first run of a
project file that holds a document.

**`maxon/projectLoading`** is a notification the server sends: `{ "rootPath": "…", "loading": true }` when a load of a project begins and
`loading: false` when it ends, one bracket for each load. The first check of a project that is a directory is one load, ended whether or
not a change superseded it. For a project a project file describes, the load is the project file's run and the first check of that
project together: `true` when the run begins, `false` when that check ends, or when the run settles where the project was loaded
already, and `rootPath` is the project file's directory even where a target describes a subdirectory. A program of its own is
announced no loading. `rootPath` is spelled as `maxon/listProjects` spells it.

**`maxon/compiler`** is a request that is not advertised and takes no params. It names the compiler that answers the session:
`{ "path": "/home/me/maxon/maxon-bin/.maxon/maxon", "checkout": "/home/me/maxon" }`. `path` is the absolute path of the executable
the session's commands run (`maxon test`, `maxon spec-test`), and `checkout` the absolute root of the checkout the session is routed
for (see below), or `null` where it is routed for none: a workspace the client states untrusted, or one with no checkout among its
folders. For a session the server passes to a checkout's compiler, `path` is that checkout's `maxon-bin/.maxon/maxon` and the server
answers the request itself, so it answers while no compiler is built there yet. A server that is its checkout's own build names itself
and the checkout, and any other session names the server itself and `null`. The session is routed once, by its `initialize`: a later
`maxon/workspaceTrust` changes neither who answers it nor what `maxon/compiler` answers.

**Serving a checkout.** When `initialize` names a workspace folder that is a checkout of the compiler (it holds `stdlib/`, `runtime/`
and `maxon-bin/`) and the workspace is trusted, any server other than that checkout's own build passes the session to it: it starts
`maxon-bin/.maxon/maxon lsp --relayed`, relays every message both ways and replays the session (`initialize`, `initialized`, the
workspace notifications and every open document at the version the client last sent) whenever the compiler there is replaced. After
`initialized` the server asks the client to watch that binary, with a `client/registerCapability` request for
`workspace/didChangeWatchedFiles` (a relative pattern where the client declares `relativePatternSupport`, an absolute one
otherwise). A client that does not declare dynamic registration of file watchers gets no hot reload, and is told so once, in a
`window/logMessage`. Each request still waiting when the compiler is replaced is answered with error `-32801` (ContentModified), and while
no compiler is built into the checkout every request but `maxon/compiler` is, and the server answers `initialize` itself. A compiler still open for writing
when the server starts it is awaited, not reported as unstartable: the binary is checked again on a pause that doubles from about 10 ms
to about 1 s, with no bound on the wait, and a wait of about 30 s is reported once in a `window/logMessage`. A compiler that cannot be
started is reported once, and started again when the binary's size or modification time changes. What the relayed compiler writes to
its standard error, up to a cap, is reported in a `window/logMessage` with the next message either side sends. Messages of the relay
itself start `maxon lsp: `.

### The MCP server

`maxon mcp` speaks the Model Context Protocol to an agent over standard input and standard output, or over MCP Streamable HTTP on
`127.0.0.1` (`--http`). An agent starts it (Claude Code does through the repository's `.mcp.json`, whose command is `maxon` with
the argument `mcp`, so that no session holds a checkout's compiler open). Its tools run the compiler's own commands and answer what
they print.

| Option | Meaning |
|---|---|
| `--http` | Serve MCP Streamable HTTP on `127.0.0.1` with a port chosen by the operating system. |
| `--http=<port>` | Serve MCP Streamable HTTP on `127.0.0.1:<port>` (`1` to `65535`). Loopback-only: host spellings, `0`, out-of-range ports and non-numbers are refused with exit 1. |
| `--idle-timeout=<seconds>` | Seconds an idle HTTP session lives before it is reaped (`1` to `86400`, default `300`). Refused without `--http`. |
| `--max-sessions=<n>` | Most live HTTP sessions at once (`1` to `4096`, default `8`). Refused without `--http`. |
| `--exit-on-stdin-eof` | End the HTTP server cleanly when standard input closes. Refused without `--http`. |

**Stdio framing.** Without `--http`, a message is one JSON object on one line, ended by a line feed, in both directions; a message
holds no line feed (JSON escapes one inside a string), and a blank line is ignored. A line over 64 MiB ends the session. What the
server writes to standard error is a line that starts `maxon mcp: `. The server exits 0 when standard input ends or when it
receives an `interrupt` or `terminate` signal, and 1 when a read of standard input fails or a line passes the cap.

**HTTP transport.** With `--http`, the server binds `127.0.0.1` only (exiting 1 naming `127.0.0.1:<port>` and the reason if binding
fails) and writes one flushed JSON line on standard output: `{"endpoint":"http://127.0.0.1:<port>/mcp"}`. Repeating an HTTP option
is refused by name with exit 1. Nothing else is ever written to standard output; diagnostic lines go to standard error starting
`maxon mcp: `. Request bodies are capped at 64 MiB; a body past the cap is refused `413` with an empty body by the HTTP connection
before the handler runs. Admitted requests are checked in order and the first failure decides, returning a JSON-RPC error with
`"id": null` and `Content-Type: application/json`:

- `Host` must be `127.0.0.1:<port>` or `localhost:<port>` (`403` otherwise); `Origin`, when present, must be `http://` plus one of
  those (`403` otherwise).
- A repeated `Host`, `Origin`, `Mcp-Session-Id` or `MCP-Protocol-Version` header is `400`.
- Any path other than `/mcp` is `404`. Any method other than `POST` or `DELETE` is `405` with `Allow: POST, DELETE` (there is no
  `GET` SSE stream).
- A `POST` whose `Content-Type` media type is not `application/json` (parameters such as `charset=utf-8` are allowed) is `415`.
- A `POST` body must be one JSON-RPC 2.0 object (`400` otherwise; batches are refused `400`). This runs before
  `MCP-Protocol-Version`, because `initialize` is exempt from the protocol-version check.
- On any request other than `initialize`, an `MCP-Protocol-Version` header other than `2025-11-25` is `400`; an absent header is
  served.

An `initialize` request with no `Mcp-Session-Id` mints a 32-character lowercase hex session id from cryptographic random bytes and
returns it in the `Mcp-Session-Id` response header (`429` past `--max-sessions`, `500` if system entropy is unavailable, `400` if
`initialize` carries a session id). An `initialize` notification returns `202` with no body and mints no session. Any other message
without a `Mcp-Session-Id` is `400`; an unknown or ended session id is `404`. `DELETE /mcp` ends a known session, the process
trees of its running calls and its debug session (`204`; `400` if missing, `404` if unknown).

A request's `POST` is held open until its call finishes and answered `200` `application/json`; notifications and client responses
get `202` with an empty body. A second request in the same session carrying a request `id` already in flight is refused `400`
(`"id": null`) while the running call continues (on stdio, a repeated in-flight `id` is accepted). Calls across all sessions run
concurrently. A dropped client connection does not cancel a call; `notifications/cancelled`, `DELETE`, or server shutdown ends the
call's process tree and closes its held `POST` unanswered. A session with an outstanding request is never idle (an open debug session is not an outstanding request); its idle timer
starts when its last outstanding request ends and reaps idle sessions on time without incoming traffic. Without
`--exit-on-stdin-eof`, closing standard input does not end the HTTP server.

**Lifecycle.** `initialize` answers protocol revision `2025-11-25` for any revision the client asks for, the capability `tools`
(`listChanged` is false), `serverInfo` (`name` is `maxon`, `version` is the compiler's version) and `instructions`: the
preamble of [Writing Maxon Code](/docs/best-practices/writing-maxon-code/), the text between its title and its first section. `notifications/initialized` is accepted and
ignored, `ping` answers an empty object, and any other method is answered with error `-32601`. When standard input ends, or when
the server receives an `interrupt` or `terminate` signal, it ends the process tree of every call still running and of every open debug session, answers none of
them, removes its scratch directory and exits 0. On Windows, a killed server's child processes end with it.

**Tools.** `tools/list` lists them, each with its input schema, and `tools/call` runs one. Every tool takes `timeoutSeconds`, a
whole number from 1 to 3600 (default 600; a `debug_*` tool's bounds one call, see "Debug sessions" below). A call whose arguments the tool does not take (an undeclared name, a value of
another kind, an empty text, a required argument that is absent) is answered, before anything runs, as an error result that
names the argument; a name that is no tool is error `-32602`.

| Tool | Runs | Arguments |
|---|---|---|
| `build` | `maxon build [<path>] [--output=<output>] [--target=<target>] [--emit-ir]` | `path` (a file or a project directory; the server's working directory when neither it nor `source` is given), `source`, `output`, `target`, `emitIr` (true or false) |
| `execute` | `maxon execute <path> [<arguments>...]` | `path` or `source` (one of them), `arguments` (a list of text, each handed to the program untouched) |
| `test` | `maxon test --json [<path>] [--filter=<pattern>]...` | `path` (a project directory or one `.maxtest` file; the working directory when absent), `filter` (a list of text, each passed as `--filter=<pattern>`) |
| `spec_test` | `maxon spec-test [<path>] --save-results=<scratch> [--filter=<pattern>]... [--only=<file.md>]... [--shard=<K/N>] [--network] [--interpret]` | `path` (a spec `.md` file or directory, choosing the compiler through checkout routing; when absent, the server's working directory chooses the compiler and `spec-test` runs the specs nearest that compiler), `filter` (list of text, each `--filter=`), `only` (list of text, each `--only=`), `shard` (`K/N`, validated by `spec-test`), `network` (true or false), `interpret` (true or false), `cases` (true or false, default false: include per-case `cases` in the answer) |
| `fmt` | `maxon fmt <path>` | `path` or `source` (one of them): formats the path in place, or answers the source formatted |
| `check` | `maxon check <path>` | `path` (required) |
| `dump_ir` | `maxon build <path> --emit-ir --output=<scratch>` | `path` (required): answers the IR the build wrote, and removes the build |
| `lookup_error_code` | no child: the server answers the description of a diagnostic from the table of the compiler's codes (`maxon-bin/diag/codes.tsv`) that is compiled into it | `code` (required): `E3014` or `3014` |
| `version` | `maxon version` | `path` (the compiler that answers for it is the one that runs; the working directory when absent) |
| `breaking_changes` | `maxon breaking-changes --json [<path>] [--since=<since>]` | `path` (a project directory or a file in it, whose record of the compiler release that last built it is read; the working directory when absent), `since` (a release, `X.Y.Z`, to list the changes since in place of the record's; no project is needed): answers the document as `report`, `{recordedVersion, compilerVersion, changes}` with each change `{version, change, fix}`, newest first, `recordedVersion` absent where the project has no record, and writes nothing |
| `debug_start` | opens the client's debug session: after a `maxon build` of `path` or `source`, a child `maxon debug --batch --commands=- --stop-timeout=<seconds> [--trace] [--env=<NAME=VALUE>...] <exe> -- <arguments>...` | exactly one of `executable` (a program built without `--no-debug-info`, its `.mxdbg` sidecar beside it), `path` (a source file or a project directory) and `source` (inline Maxon source), the last two built first; `arguments` (a list of text, the program's command line, each argument untouched); `stopTimeoutSeconds` (a number of seconds from `0.001` to `3600`, default `10`: how long the debugger waits for a resumed program to stop, past which the call answers `running`); `trace` (true or false: run the program with the debug stream on, `--trace`, for `debug_trace`; a `path` or `source` is built with `--debugstream`, and an `executable` must have been); `env` (an object whose values are text: variables the program starts with besides those the debugger inherits, each a `--env=NAME=VALUE` in the object's order; a name that is empty or holds `=` or a NUL byte is refused by the argument, as is `MAXON_DEBUGSTREAM`, which the debugger sets itself for a session that traces); `maxProcs` (a whole number from `1` to `2147483647`: the processors the program's runtime runs green threads on, `--env=MAXON_MAX_PROCS=<n>` after those of `env`, so that it wins over an `env` entry naming that variable; the server's own environment and the debugger's are left as they are) |
| `debug_break` | `break <target>`, or `break <target> if <condition>` | `target` (required): `file.maxon:LINE` (the file by its full path, compared as the host compares paths, case-insensitively on Windows, or by its path from the program's root or an end of that after a separator), a bare `LINE` of the file of `main`, a function's name or `*0x<offset>`; `condition`: `<path> <op> <literal>`, a local or a dotted path of fields from one, one of `==`, `!=`, `<`, `<=`, `>` and `>=`, and an integer (decimal, `0x` or `0b`, with an optional `-`), `true`, `false` or one character in single quotes. The breakpoint stops only at a hit where the condition holds; it is checked against the types when it is set (a `breakpoint` event with `action` `condition-unsupported` or `condition-invalid` and a `reason`), and a hit where its value cannot be read stops with `"condition":"unreadable"` in its `stop` event (see "Debug info" in COMPILER.md) |
| `debug_clear` | `clear <target>` | `target` (required): the target the breakpoint was set at |
| `debug_continue` | `continue` | none |
| `debug_step` | `step`, `next`, `finish` or `until [<target>]` | `kind` (`step`, `next`, `finish` or `until`; default `step`); `target` (for `until` alone: where to run to, as `debug_break` names it; without it `until` runs to a later line of the stopped function) |
| `debug_backtrace` | `backtrace` | none |
| `debug_locals` | `locals` | none |
| `debug_eval` | `print <expression>` | `expression` (required): a local's name or a dotted path of fields from one |
| `debug_pause` | `pause` | none |
| `debug_trace` | `trace [<lines>]` | `lines` (a whole number from 1 to 4096, default 20): the latest lines of the debug stream of a session started with `trace` |
| `debug_threads` | `threads` | none |
| `debug_gt` | `gt-backtrace [<id>]`, `gt [<id>]`, `gt-park <id>` or `gt-resume <id>` | `action` (required: `backtrace`, `select`, `park` or `resume`); `id` (a green thread's id as `debug_threads` lists it, a whole number from 1: required for `park` and `resume`; `backtrace` with none walks the selected thread, and `select` with none clears the selection) |
| `debug_stop` | closes the debugger's input | none |

**Which compiler runs.** The compiler of a call of any other tool is chosen from its `path`, made absolute against the server's working directory. The
first directory at or above it that is a checkout of the compiler (it holds `stdlib/`, `runtime/` and `maxon-bin/`) decides: the
compiler built into that checkout (`maxon-bin/.maxon/maxon`) runs the call, or the server itself when it is that compiler. A path in no
checkout is run by the server's own compiler. The call is answered with an error that says so when the checkout has no compiler
built into it yet, or when the compiler is still being written; the agent asks again once it is built. The choice is made for each call, so one
session serves a checkout whose compiler is rebuilt, and several checkouts. A `debug_start` chooses it from its `path` or its
`executable` (a `source` is run by the server's own compiler), and the debug session keeps that compiler until it ends.

**Calls.** Each call but `lookup_error_code`'s and the `debug_*` tools' is a child process `maxon <command>` that inherits the server's working directory and environment, and
calls run at once: the server reads the next message while a call runs, and a call is answered when its child ends, not in the
order the calls were made. A child that panics or crashes answers its output and exit code as any other exit does, and the
server goes on. A call whose child runs past `timeoutSeconds` has the child's whole process tree ended, and is answered as an
error. `notifications/cancelled` with the `requestId` of a call that is running ends its child's whole process tree and
answers nothing.

**Answers.** A tool's answer has `structuredContent` and, in its one text content block, the same JSON as text. `isError` is
true when the child's exit code is not 0, when its deadline ended it, when a product file it reads back is missing or not whole, or when the call was refused before a child ran; a `debug_*` answer is an error exactly when it holds an `error`. The
structured content holds:

| Field | Value |
|---|---|
| `tool` | the tool's name |
| `compiler` | the path of the compiler that ran the call (absent when the call was refused before one was chosen; a `debug_*` call refused with no session open has none either) |
| `exitCode` | the child's exit code (absent when it was refused, or when the child's status could not be read); for a `debug_*` tool, present when the debugger, or the build of a `debug_start`, ended |
| `stdout`, `stderr` | what the child wrote to each, up to its end; for a `debug_*` tool `stderr` is the debugger's, present when it ended, and `stdout` is the build's, present when the build of a `debug_start` ended (what the debugger writes to its standard output is `events` and `output`) |
| `error` | why the call is an error that no exit code explains: the argument or the compiler that refused it, a missing or incomplete product file, or `the call ran past its deadline of <n> ms, and its process tree was ended`; for a `debug_*` tool also the debugger's first `error` event of the call, `the build of the program to debug failed`, the diagnostic a debugger that ended before it answered wrote to its standard error (`the debugger ended before it answered` when it wrote none), and a refusal named under "Debug sessions" |
| `state` | for a `debug_*` tool, the program's state as the debugger's last `ready` line named it: `parked`, `stopped`, `running` or `ended`; `ended` too before the session's first `ready` and when no session is open |
| `events` | for a `debug_*` tool, the debugger's events of this call as the JSON objects it wrote, in order and without its `output` and `ready` events (`breakpoint`, `stop`, `backtrace`, `locals`, `value`, `trace`, `exit`, `crash`, `timeout` and `error`; see "Debug info" in COMPILER.md) |
| `output` | for a `debug_*` tool, the lines the program wrote since the previous answer of the session, each without its line end; an answer holds at most 4 MiB of them, and when more arrived the oldest are dropped behind a first line that says how many |
| `report` | for `test` and `breaking_changes`, the document `test --json` or `breaking-changes --json` printed, when its output is one |
| `passed`, `failed`, `skipped`, `manual`, `total` | for `spec_test`, when a whole results file was read, the count of each outcome (`P`, `F`, `U`, `M`) and total rows (all absent when no whole results file was read) |
| `failures` | for `spec_test`, when a whole results file was read, every failing case in run order as `{spec, test, message}` with `spec` the spec file name and `message` uncut |
| `cases` | for `spec_test` with `cases: true`, when a whole results file was read, every case in run order as `{spec, test, status}` (`passed`, `failed`, `skipped` or `manual`) |
| `ir` | for `dump_ir` whose child exited 0, the IR it wrote |
| `formatted` | for `fmt` of a `source` whose child exited 0, the source formatted |

**Inline source and scratch.** `source` is Maxon source given in place of a `path` (a call naming both is refused). The server
stages it in a scratch directory of the call's own, inside the server's (`maxon-mcp-<process id>` in the system's directory of
temporary files), runs the call on it with the server's own compiler, and removes the call's directory, with what the call
wrote there (a `build` of a `source` that names no `output` writes there too, as `dump_ir` always does, and `spec_test` writes its `--save-results=` file there), before it answers.
The server removes its own directory when it ends (on end of standard input, `interrupt` or `terminate`), and at its start the directories of servers whose process has ended.

`lookup_error_code` runs no child: its structured content is `tool`, `code` and `description`, and a code the table does not
hold is an error answer whose `error` names the text given.

**Debug sessions.** The `debug_*` tools drive one debug session for each client (an HTTP session, or the stdio connection), and
a client holds at most one. The session is a child `maxon debug --batch --commands=- --stop-timeout=<seconds> [--trace] <exe> -- <arguments>...`
that the server keeps running between calls: it writes one command on the child's standard input only after the debugger's
`ready` line, and a call is answered when the next `ready` arrives. `debug_start` opens the session, each other tool but
`debug_stop` sends one command, and `debug_stop` ends it. With a `path` or a `source`, `debug_start` first runs `maxon build`
on it as an ordinary call, which writes its debug info, into a scratch directory of the call's own, and starts the debugger on the program built
under the same call and the same deadline; a build that fails answers the `error` `the build of the program to debug failed`, with
the build's `exitCode`, `stdout` and `stderr`. With an `executable` the debugger starts at once. The scratch directory belongs to
the session and is removed once the debugger has exited. The program starts parked before its first line, and a launch is
answered with `state` `parked`. A debugger that ends before its first `ready` (an executable with no debug info, a file of tests
given as the executable) is answered as an error with `state` `ended`, the debugger's `exitCode` and its `stderr`, which holds its
refusal; no session remains.

**One call at a time.** A `debug_*` call made while another call of the session is in flight is refused at once, and the call in
flight goes on. `debug_stop` and `debug_start` are the exceptions: each ends the session's process tree at once, answers the call
in flight as an error whose `error` names which of them ended the session (its `state` is `ended`, and its `events` and `output`
are what had arrived), and then proceeds. A `debug_stop` or `debug_start` that arrives while a `debug_start` is still building
abandons the build.

**Refusals.** A `debug_*` call refused before it reaches the session is answered at once as an error, and the answer has the shape
of any other: an argument the tool does not accept, a `target` or an `expression` that holds a line break (a debugger command is
one line), a `target` holding ` if ` with no `condition` (its line would read a condition from it: name the file by the end of its
path past that directory), a `kind` that is not `step`, `next` or `finish`, a `debug_start` that names none or more than one of `executable`,
`path` and `source`, an `env` that is not an object of text or names a variable the program cannot be given, a `maxProcs` outside
`1` to `2147483647`, a call with no session open (its `error` names `debug_start`), and a call made while another is in flight.
Its `compiler` is the open session's (absent with none), its `state` is that of the session's last `ready` (`ended` with no
session, and before the session's first `ready`), its `events` and `output` are empty, and the session's output waiting for its
next answer stays there.

**Deadlines and cancelling.** `timeoutSeconds` bounds a call, not the session, and runs only while a call is in flight: for
`debug_start` from the call up to the debugger's first `ready`, the build included; for each other command up to its `ready`; for
`debug_stop` up to the debugger's exit. A call past it has the session's whole process tree ended and is answered as an error
(`the call ran past its deadline of <n> ms, and its process tree was ended`) with `state` `ended`, the debugger's `exitCode` and its
`stderr`, and no session remains. A program that has not stopped is not a deadline: `stopTimeoutSeconds` bounds how long the
debugger waits for a program that a command resumed to stop, and when it passes the call is answered with `state` `running` and the
program still running. `notifications/cancelled` with the `requestId` of a `debug_*` call ends the whole session's process tree and
answers nothing.

**Lifetime.** Over stdio a session lasts until `debug_stop`, a later `debug_start`, the end of standard input or the server's
end. Over HTTP it lasts until `debug_stop`, a later `debug_start`, `DELETE`, the client's expiry or the server's end: an open
debug session is not an outstanding request, so a client whose session has no call in flight is idle, expires on time without
traffic like any other idle client, and has its session's process tree ended.

**Replacing and stopping.** A `debug_start` over an open session closes the old debugger's input, which lets it end its program
and exit (its tree is ended when it has not exited five seconds after), and the old program's last output leads the new start's
`output`, also when the new start is refused; a refused start leaves no session. `debug_stop` closes the input likewise and is
answered when the debugger's output has ended and it has exited, with `state` `ended`, the program's remaining `output`, the
debugger's `exitCode` and its `stderr`. It is not an error, and the program's executable can be removed when its answer arrives.

**Output.** The `output` of an answer is what the program wrote to its standard output and its error (the debugger writes both
as one stream) since the previous answer of the session, and the program's standard input is the null device. The debugger promises no
position for a line relative to a stop: a line written before a stop may arrive in a later answer, and the answer that reports
`ended` holds everything that is left.

**Inlined functions.** The debug info records no parameters or locals of a function the build inlined (#434): at a stop inside
one, `debug_locals` answers the locals of the function it was inlined into, and `debug_eval` of a name of the inlined function answers
the error the debugger gives for a name it cannot find at that stop.

**Other hosts.** The `debug_*` tools are served on every target. On a host where the debugger does not run, `debug_start` starts
its child as everywhere, the child exits 1 with the debugger's refusal, `debug: a debug session runs on x64-windows only, and
this compiler runs on <host target>`, and the answer is an error whose `error` is that refusal, with `state` `ended`, `exitCode`
`1` and the refusal, with its line end, in `stderr`.

### Exit Codes

| Code | Meaning |
|------|---------|
| `0` | Success |
| `1` | The command ran and failed: a compile error, a failing check, a command line it cannot act on |
| `2` | A command that needs a path was given none (its usage line is printed); `check --verify-ir` without `--codegen`; for `maxon test`, a command line it refuses or a run that could not happen (`1` is a failed or empty selection); and, for `maxon breaking-changes`, a command line it refuses (`1` is a question it cannot answer) |

Some commands forward another process's exit code instead: `maxon execute` returns the program's, `maxon run` the task's,
a project file's program that exits non-zero without describing a build ends the command with its code, and `maxon upgrade`
returns the install script's.

A compiled program ends with its own `main`'s code, or with one of the runtime's:

| Code | Meaning |
|------|---------|
| `1` | A panic, and a bad `MAXON_HASH_SEED` or `MAXON_HASH_TIER` (below) |
| `2` | The dump of the runtime's state (below), asked of a program that runs the scheduler by SIGQUIT on Linux and macOS and by its event `Local\maxon-dump-<pid>` on Windows, which it writes to standard error first |
| `70` | A fatal error of the runtime: `fatal error: <reason>` on standard error |
| `99` | The leak check: a program built with `--count-allocations` (as `maxon test` and `maxon corpus` build every program) returned from `main` with a box, a behaviour or a green thread still live. `maxon test` reports it as `LEAKED` |
| `141` | On Linux and macOS, a write to a standard stream whose reader has gone, where SIGPIPE did not already end the process |

**SIGQUIT dumps the runtime's state.** On Linux and macOS a program that runs the scheduler (one that starts a behaviour, a
green thread, a sleep or any other wait) answers SIGQUIT (Ctrl-\ in a terminal, `kill -QUIT <pid>`) as Go's runtime does: within
about 10 ms its monitor writes what the scheduler holds to standard error and the program ends with exit code 2. The dump is
line by line, between a first line `maxon: SIGQUIT: runtime state` and a last line `maxon: SIGQUIT: end of runtime state`: who
holds the event queue's claim and when its waiter wakes, the counts of event waiters, live green threads and behaviours, made
processors, idle processors (a processor no thread has taken yet is not made and counts as idle) and idle threads, the earliest
timer, the length of the global run queue, the count of spinning threads, main's green thread and its status (or that main
returned), a line for each made processor (its status by name, its schedule tick, the thread that holds it, its run queue's
length, its run next, its live count and its earliest timer), a line for each thread that runs green threads (its number and
address, the processor it holds, the green thread it runs and that one's status, whether it is idle, spinning or in a blocking
call, and the green thread pinned to it), and a line for each event entry in use (its address, its kind, the state of its read
and of its write by name, whether it is closing and how many wait on it), under which a mode armed with a socket's message gets
a line of the socket's own word and whether the two agree, and a line of the service the message posts to: its gate (the
messages queued, the places of slowed senders, and the flags closed, behind, muted and stopped now) and its tail (idle, or the
newest request slot queued and the record that owns it). A word that holds none of the values a name stands for is written
`illegal 0x<word>`. The words are read without a lock, so a line is a
snapshot of a program that is still running. A program that watches `quit` ([`InterruptWatch`](/docs/stdlib/interrupts/#interruptwatch))
gets the signal instead, and the dump comes back when its last watch of `quit` is cancelled. A program started with SIGQUIT ignored
keeps it ignored, and a program that never runs the scheduler keeps the system's default, death by the signal (131 in a shell).
Windows has no SIGQUIT: there another process asks for the dump by setting the named event `Local\maxon-dump-<pid>` (`<pid>` the
program's process id in decimal), which the program makes as its scheduler starts and its monitor waits on beside its timer, and the
dump, the same lines, follows as on Linux and macOS. Ctrl-C and Ctrl-Break stay the console's interrupt, which a program may watch.
`maxon test`, `maxon corpus` and `maxon spec-test` ask a program for its dump when it outlives its deadline, and its `timed out`
report carries the dump in the program's standard error; the library's `Configuration.dumpGrace` does the same for any program
([STDLIB_REFERENCE](/docs/stdlib/io/#configuration)).

### Environment Variables

**Read by the compiler:**

| Variable | Read by | Effect |
|----------|---------|--------|
| `MAXON_RUN_CACHE_ROOT` | every `build`, `check`, `run`, `test`, `cache`, `breaking-changes` and `lsp` | The build cache, and each project's record of the compiler release that last built it, live under `<value>/maxon`. Consulted first; the value `off` turns the cache off, and no record is read or written. Of this variable and those below it, the first that is set and not empty names the cache's one root, which every command reads and writes; where the cache cannot be made there, the compiler works without it, and no later variable is taken: `build`, `run`, `test`, `selftest` and `lsp` then print one line on standard error as they start, `warning: the build cache is off: cannot make <directory> (from <variable>): <reason>`, and `maxon cache` refuses with the same words |
| `USERPROFILE` (Windows), `HOME` (elsewhere) | the same | The cache lives under `<value>/.maxon/cache` when `MAXON_RUN_CACHE_ROOT` is unset or empty |
| `LOCALAPPDATA` | the same, on Windows | Then `<value>\maxon` |
| `TEMP` (Windows), `TMPDIR` (elsewhere) | the same | Last resort for the cache, `<value>/maxon`; on Windows a `TEMP` that is unset or empty, and anywhere a value that is not a path, ends a command that needs the directory with an error that names the variable (exit 1); also the directory the compiler's own subdirectory of temporary files (the runner of a project file, `execute`'s executables, the test runners') is made in |
| `NO_COLOR`, `TERM` | `test --color=auto` | Set `NO_COLOR`, or `TERM=dumb`, to turn colour off |
| `MAXON_IMAGE` | `upgrade` | Marks the container image; `upgrade` refuses and names `docker pull` |
| `MAXON_INSTALL` | `upgrade` (written, not read) | `upgrade` sets it for the install script to the install the running compiler sits in |
| `SystemRoot` | `upgrade`, on Windows | Where Windows PowerShell is found to run the install script |
| `MAXON_BUILD_DESCRIPTION` | the program of a project or task file (written, not read by the compiler) | The file the program's `Build` calls write the description of the build to; see [Describing a build](/docs/cli/project-structure/#describing-a-build) |
| `MAXON_COMPILER` | the program of a project or task file (written, not read) | The path of the compiler running it, so the program can ask that compiler, for example for its `maxon version` |
| `MAXON_SECOND_STAGE` | `build` (project target) | Set to `1` for the program a build with `rebuild_with_output` runs; a build that finds it set ends at its own output. See [Building again with the written program](/docs/cli/project-structure/#building-again-with-the-written-program) |
| `MAXON_MAX_PROCS` | `test`, `spec-test` | Sets the worker count of the runner's own processes, and reaches each program it starts |
| `MAXON_TEST_SCRATCH`, `MAXON_TEST_PROJECT_SCRATCH` | `test` (written, not read) | Set for each test process to its two scratch directories, read through [`TestScratch`](/docs/stdlib/testing/#testscratch) |
| `MAXON_TEST_COMPILER` | `test` (written, not read) | Set for each test process to the executable of the `maxon` that runs the tests, read through [`TestCompiler`](/docs/stdlib/testing/#testcompiler): a test that starts the compiler starts the one under test |
| `MAXON_HASH_SEED`, `MAXON_HASH_TIER` | `interp` and the runners | The interpreter reads them as a compiled program does (below) |
| `MAXON_LSP_GATES` | `lsp`, once as the session starts | For the language server's tests: a directory of gate files, each holding its work until the file is removed. A file named as the last element of a project's root holds every check of that project before each step of its load, discovery and the read of each module; a file named as a project file's last element followed by `.build` (`app.maxproj.build`) holds the build of each runner of that project file before it starts; a file named as a directory's last element followed by `.read` (`stdlib.read`) holds every listing and file read of the session's record of the disk at or below a directory of that name, and never a stat. Unset or empty, nothing is held |

**Read by a compiled program at run time:**

| Variable | Effect |
|----------|--------|
| `MAXON_MAX_PROCS` | The number of processors the green-thread scheduler runs on. Default: the processors the process may use. A decimal number from 1 to 2147483647, optionally led by `+`, sets it exactly, above the machine's count as well as below it; any other value is ignored. `Scheduler.processorCount()` answers the resulting count |
| `MAXON_PREEMPT` | `off` stops the scheduler from preempting a green thread that holds a processor, for a deliberate, reproducible run. Unset, empty or `on` is normal preemption. Any other value aborts the program at start |
| `MAXON_HASH_TIER` | Read only by a program built with `--hash-env` (below). Forces the tier the seeded hash ([`Hasher`](/docs/stdlib/data/#hasher), [`KeyedHasher`](/docs/stdlib/data/#keyedhasher), and every `String`, `Character` and `Array` `hash()`) runs on: `aes` or `software`. Unset or empty takes the best tier the host has. A value that names no tier ends the program before `main` with exit code 1 and `MAXON_HASH_TIER=<value> is not a hash tier: expected aes or software` on standard error, and a tier the host lacks with `... is not available on this host: its best hash tier is <best>` |
| `MAXON_HASH_SEED` | Read only by a program built with `--hash-env` (below). Pins the process's hash seed, otherwise drawn from the operating system at startup, and the sequence of seeds [`HashSeed.random()`](/docs/stdlib/data/#hashseed) draws. The value is 16 hexadecimal digits, upper or lower case. Unset or empty draws a seed; any other value ends the program before `main` with exit code 1 and `MAXON_HASH_SEED=<value> is not a hash seed: expected 16 hexadecimal digits` |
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

- `maxon check-scriptlib`, and scriptlib (`.maxon` scripts that import the compiler's script library) (#423).
- The MCP server's `rebuild` (#419) and `run_scale_test` (#415) tools.
- The debugger on Linux and macOS (#408; `maxon debug` runs on x64 Windows; `--symbolize` and `--dump-info` work everywhere), and `dap-server` (#411).
- WebAssembly output (#425), the sanitizer (#424), and coverage (#412).
- `scale-test` and the scale-rows workflow (#415).
