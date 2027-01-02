# Maxon CLI Reference

The commands of the compiler (`maxon`, built from `maxon-bin/`), their flags, and the targets. The compiler is described in
`COMPILER.md`.

## Commands

| Command | What it does |
|---|---|
| `maxon build [--program=<name>] [<file\|dir\|target>] [--output=<path>] [--target=<arch>-<os>] [--rebuild] [--log=[<category>:]<level>]...` | compile, and print `Compiled -> <path>` on standard output, the path being the executable's as the build spells it, relative to the working directory where its output is (`.maxon/<name>` for a project’s target with `-<program>` appended for a [marked program](#several-programs-in-one-source-root), the path of `--output=` as it was given, and else the one derived from the path built, below), and with the host's separators; where the build record of the output (see "Build cache" in COMPILER.md) finds that nothing the output was made from has changed (the options, the compiler, each file the build read and each directory it listed, by content, the C headers and libraries of its project and the static libraries that its foreign types name among them, and the files it wrote), print `Up to date -> <path>` instead and compile nothing. The build of a project that lists C libraries writes and compares their declarations as it compiles ([C libraries](#c-libraries)). `--rebuild` compiles regardless, still linking unchanged modules from the build cache, and writes a new record; `maxon cache clear` is what makes the next build take nothing from the cache. So does an option that asks for what only the compile produces, a report, a file or a check (`--emit-ir`, `--emit-ir-function=`, `--emit-reach`, `--explain-inline`, `--timings`, `--metrics=`, `--trace=`, `--verify-cache`, `--verify-reads`, `--reverse-modules` and `--reverse-settle`), which changes nothing of the output and so is in no record: the build compiles, and keeps its record where the cache allows one (`--emit-ir`, `--emit-reach` and `--explain-inline` use no build cache). `--log=build:info` names, on standard error, why a build compiles (see `--log=` below). Every build of one output, with a record or without, holds the output's lock, `.staging-<hex>/lock` (see "How a build places its output"), from before it decides whether to compile until its files are placed and its record written: a build of an output that another build holds says `waiting for another build of <path>` once on standard error and waits for it. With the cache off (`MAXON_RUN_CACHE_ROOT=off`) every build compiles and keeps no record; a directory that holds a `.maxproj` file is built as `maxon build` run in it builds it, its project file's one target run with the directory as its working directory (several are listed and refused; see [Building a directory](#building-a-directory)); a file, and a directory without one, that a project file above it governs is compiled with [the settings of its path](#the-settings-of-a-file-or-a-directory); any other path given is the program's root, and a directory is a project, one module per directory (see "Modules" in COMPILER.md); `--target` names the target, `x64-windows`, `x64-linux`, `arm64-linux` or `arm64-macos` (see "Targets"), the system the compiler runs on by default. The executable is `--output=`'s path with the target's extension where it does not end in it, or else named for the path: a file is built beside itself (`app.maxon` gives `app.exe`) and a directory into itself under its own name (`app` gives `app/app.exe`, `.` the working directory's name), and a file system's root, which has no name, is refused naming `--output=`. A file of tests (`.maxtest`) is refused as a path to build (exit 1) naming `maxon test <path>`, which builds and runs it, and so is a path in the compiler's library, runtime or scriptlib, under every spelling, naming the tier and `maxon check` of it, before anything is loaded (see [Which project a path is in](#which-project-a-path-is-in)); a program whose root holds such a tier is `E1911`. A second path is refused (see "Where it differs from Maxon" in DIFFERENCES.md). A path that the system cannot name is refused, by `execute`, `debug`, `profile` and `maxon dap` too |
| `maxon build [--program=<name>] [<target>] [--output=<path>] [--target=<arch>-<os>] [--rebuild]` | with no path, build a target of the `.maxproj` file of the working directory (see "Project files" in COMPILER.md): its one target, or the target that a lone word names (a `-` in it reads as `_`; a word that names no target is a path). It first reports on standard error the breaking changes since the compiler release that last built the project, and records this compiler's release once the build succeeds (see [Breaking changes since the last build](#breaking-changes-since-the-last-build)) |
| `maxon breaking-changes [<path>] [--since=X.Y.Z] [--json]` | print on standard output what a build of the project reports on standard error of the breaking changes since the compiler release that last built it, line for line, and nothing where there is none: the project is the one whose `.maxproj` file governs the path (the working directory when none is named; see [Which project a path is in](#which-project-a-path-is-in)), and its record is read, never written, nor anything made for it. `--since=X.Y.Z` lists the changes since that release instead, under the first line `Breaking changes since maxon X.Y.Z:`, and reads no record and needs no project. `--json` prints one JSON document instead: `recordedVersion` (the release recorded or named; absent where the project has no record), `compilerVersion` (this compiler's version) and `changes`, each `{version, change, fix}`, newest first. Exit 0 when it answered; 1 for a path that is not there or in no project, a record the build would refuse (with the build's words; see [Breaking changes since the last build](#breaking-changes-since-the-last-build)), or a `--since=` that names no release; 2 for a command line it refuses, a second path among them |
| `maxon init [<directory>]` | make a project: `<name>.maxproj`, whose one target `build` describes the build of the directory with no output, so `build` writes `.maxon/<name>`, a `main.maxon` that prints `Hello, world!`, and an `AGENTS.md` that sends a coding agent to [the rules for writing Maxon](WRITING_MAXON_CODE.md) and to [the guide to Canra specs](CANRA_SPECS.md), in the directory (the working directory when none is named, made when it is not there), `<name>` being its name; it prints the paths it wrote and the command that builds the project. An `AGENTS.md` that is there is left as it is, which it says. The other two are checked before anything is written: a directory that holds a `.maxproj` file or a `main.maxon` is refused naming it (a `<name>.maxproj` or a `main.maxon` that is a link whose target is gone among them), and one inside another project's tree with `E2074`, each with nothing written and exit 1, as is a second word or a directory with no name |
| `maxon help [<command>]` | print the reference: every command's description and the options it takes, the commands for using the compiler first and then, under `Commands for working on the compiler itself:`, the others; or one command's part of it. A word that names no command is `error: unknown command: <word>` with the short list, and a second word is refused with the usage line, each exit 1 |
| `maxon version` | print `maxon <version> (<commit> <date>) (<host target>)`: the three are constants of `maxon-bin/commandline` that a build may replace with `--define` (`commandline.compilerVersion` and the two beside it), `dev (unknown unknown)` by default, so that what the compiler prints depends on nothing but its source and the build's defines. Every build of the compiler by the gate and its scripts stamps them (`versionDefines` in `tools/gate/compilers`): the commit (`git rev-parse --short HEAD`), the day it was committed, and a version only for a tag `v<version>` or a branch `release/<version>`. They are of HEAD alone, never of the clock or the machine, so every compiler of one commit (C1, C2 and C3) is stamped alike and C2 and C3 stay the same bytes |
| `maxon upgrade [--dry-run]` | update the install this compiler runs from to the newest release: it runs the published install script again (`install.ps1` through Windows PowerShell under `SystemRoot`, `install.sh` downloaded by `curl` and run by `/bin/sh`, without touching `PATH`), with `MAXON_INSTALL` set to the install this executable sits in, `<root>/bin/maxon` beside `<root>/stdlib`; a container image (`MAXON_IMAGE`), a Homebrew keg and a checkout (the root holds `maxon-bin/`) are refused with the command that updates each, and so is any other layout, with the install command. `--dry-run` prints the root and the command and runs nothing. A running [`maxon lsp`](#the-language-server) session is handed to the new compiler, with no restart of the editor |
| `maxon spec <search\|add\|outdated\|update> [<words>...\|<owner>/<name>[@<version>]] [--page=<n>] [--json]` | find, save and update the [Canra](https://canra.dev) specs that a project's tests check: `search` lists those that match the words, `add` saves an exact copy in the project, pinned by version and hash, `outdated` compares the saved copies with canra.dev, and `update` replaces the outdated ones; it contacts canra.dev when you run it, exits 0, 1 or 2, and its hash proves that a copy is unchanged since it was saved, not that the first copy was honest; see [Saving and updating specs](#saving-and-updating-specs) |
| `maxon <file>.maxon [args...]` | a first argument ending in `.maxon` runs that file as `execute` does, with the words after it as its arguments, the form for a script whose first line is `#!/usr/bin/env maxon` |
| `maxon execute <file\|dir>` | put `--program=<name>` before `execute` to [select a marked program](#several-programs-in-one-source-root). Compile (with [the settings of its path](#the-settings-of-a-file-or-a-directory), its C libraries' declarations written and compared) to the compiler's directory of the temporary directory (`maxon-tmp`, under the directory `GetTempPathW` names on Windows (`TMP`, then `TEMP`) and `TMPDIR`, or `/tmp` when that is unset or empty, elsewhere, as `Directory.temporary()` names it, where every executable the compiler and its tests build goes, so that a scanner can be told to leave that one directory alone), as `maxon-execute-<space>-<process id>-<name>.exe` (`<space>` the tag of the process's pid space, twelve hexadecimal digits, and the id in ten digits, zero-filled, as every name the compiler makes from it spells it, and `<name>` the program's name, cut to 64 bytes at a character and with `_` for each `:`), once the files of that form that processes of its pid space which have ended left there are removed, with what their deliveries left staged (one it cannot remove is named on standard error, `execute: could not remove ...`, and changes nothing else), with its debug info beside it as `<name>.exe.mxdbg`, and run as a process handle that waits for it, with no deadline; removes both, and ends as the program did, with its exit code or by its signal (see [A program that a command runs](#a-program-that-a-command-runs)); an `execute` that is killed first (SIGKILL) leaves them to the next `execute`. Its program takes the build cache, as `run`'s do (see "Build cache" in COMPILER.md), and the command says nothing of the cache, not even that it cannot be made. A path that cannot be read (`E1904`) or a program that does not compile is refused as `build` refuses it, by `maxon execute` and by `maxon <file>.maxon` alike: its diagnostic on standard error, nothing on standard output, no executable left, exit 1; a file of tests and a path in the compiler's library, runtime or scriptlib are refused as `build` refuses them, before anything is loaded |
| `maxon check [--program=<name>] [--tests] [--codegen [--verify-ir]] <file\|dir>` | diagnostics only, exit code 1 when there are any; a root that the `.maxproj` file above it describes is checked as `build` compiles it, and writes nothing: the project file's targets are run as `build` runs them (a runner that nothing changed is the cached one), and the root is checked with the settings of the first target that describes that root and program, its `defines` before those of `--define=`, so a setting the build refuses (a `defines` pair with no `=`, a `version` it cannot stamp, a define that names no constant, `E3149`) is refused alike, and a project file that is refused refuses the check (see [Which project a path is in](#which-project-a-path-is-in)); of such a root it says what the declarations of its [C libraries](#c-libraries) lack or have otherwise than the header, and writes none; `check runtime` checks the runtime's source and holds it to the functions the compiler calls (see "The runtime" in COMPILER.md), as `check` of any path in it does (a path in the library or the scriptlib checks the library or the scriptlib likewise; see [Which project a path is in](#which-project-a-path-is-in)); `check scriptlib` checks every package of the scriptlib beside the compiler's library (`scriptlib/<package>/`, each a package `scriptlib.<package>`), whether or not a program reaches it, as `check stdlib` checks the library, and leaves out a `.maxon` file directly in `scriptlib/`, which is never loaded (a program that is one `.maxon` file sees the scriptlib's packages, a directory or a project none; see "The scriptlib tier" in STDLIB_REFERENCE.md); a test of the runtime (a `.maxon` file below the `runtime` directory of the `tests` directory of the checkout that holds the compiler, a directory called `tests` anywhere else granting no tier) is checked, as the corpus compiles it and as `build` builds it, as a module of its own in the runtime's tier that sees every declaration of the runtime's module behind its own names, so it may call the runtime's functions and `__Raw`, and a name it declares is its own where the runtime declares one too; a test of the library (one below its `library` directory) is checked, as the corpus compiles it, staged in the library's root or in the module its `// tier: stdlib/<module>` line names, where an unknown tier is E1910 on its line; a program below that `tests` directory is checked with the support files its `// with: <name>` lines name (`tests/support/<name>.maxon`), where a name of no file is E1912 on its line; `--tests` checks every module's files of tests (`.maxtest`) with its source (the library's modules' only where the path is the library: a program's tests are its own), and a project with a file of tests and no `main` is clean for it (a check makes no executable, so it owes no entry; one with neither a file of tests nor a `main` is `E3001`), and it accepts nothing that `check` refuses: a build reads no file of tests, so a program whose check read them beside other files is checked again without them where that may find more: where the first check found an error, or where what a build reads met something that the files of tests declare or bring about ("Later targets" in COMPILER.md), and then only the modules that did and those that name them; and what the second reports at a code and place where the first has nothing is reported too (`--timings` and `--metrics=` report each check made); a `.maxtest` file named as the path is checked as `test` compiles it, with the source of the project it is in (see [Which project a path is in](#which-project-a-path-is-in)) and no other file of tests (`--tests` adds none); a project file (`<name>.maxproj`) or a file of tasks (`<name>.maxtasks`) named as the path is checked alone, as a program whose entry is its first target or task, as a build of that target or a run of that task compiles it, with every other exported function held to the shape of one, so it reports no `E3001` for want of a `main` (one that declares none is checked with `main` as its entry; `--tests` adds no file to it; see "Project files" in COMPILER.md); `--codegen` also carries every function of the modules, and every instance of a generic they make, through lowering, the optimizer and code generation for the target, whether or not anything calls it, and links and writes nothing, for the library's modules and the scriptlib's packages too (a generic with no instance is checked against its bounds and compiled for none); `--verify-ir` then verifies that code as `build`'s does; a second path is refused naming the fix, as `build` refuses it |
| `maxon lint [--program=<name>] [--tests] [--fix] [--define=<name>=<value>] [--metrics=<file>] [--timings] [<file\|dir\|target>]` | `check` with the lint rules too, which `build` and `check` leave out (the codes whose tier is `lint` in `maxon-bin/diag/codes.tsv`, which the error codes' page names): the path is read as `check` reads it (a project file or a file of tasks alone, from its first target or task), a second path is refused naming the fix, as `build` refuses it, and a lone word that names a target of the working directory's `.maxproj` file is that target, each `_` written `-`: its sources are linted, with the target's `defines`, once its project file is run as `build` runs it. With no path it lints the sources of the project file's only target, as `build` chooses one, and with several targets lists them and exits 1, naming each word; where the working directory holds no `.maxproj` file it is the program. `--define=` binds a top-level `String` constant as for `check` (the target's `defines` first, the command line's after them, `E3149` where one names no constant); `--metrics=<file>` appends the rows of each compile the lint makes, as `check` does, and is refused beside `--fix`, whose repairs rewrite the program before the lint that it would measure; `--timings` reports each compile as `check` does; `--tests` reads every module's files of tests (`.maxtest`), those run by hand too, with its source, as `check --tests` does, and a lint of the standard library (`maxon lint stdlib`) always reads them: they are parsed and checked, never lowered or run, their uses of the source count, and, as `check --tests` and `fix` do, the lint reports too what a check without them refuses, and a helper of theirs that nothing live names is `E3219`, as Go's `unused` analyses `_test.go` files. Without `--tests` a lint reads those files for the names they write alone, and reports nothing of them, a syntax error included: a name one writes is a use, so what only the files of tests use is neither `E3219` nor `E3092`, and over files of tests in which `--tests` finds nothing the findings are those that `--tests` gives, except that a name is taken as it is written, so a declaration is kept where such a file writes its name for something else (a local of the name, or a member called on a value, which keeps every exported extension method of it). A file of tests that does not parse leaves its module with no `E3064`, `E3092` or `E3219`, and every module of the program with no `E3092`, since another module's tests may name an export, so no `--fix` deletes on half a view of its uses. A lint of the standard library also reads each spec case of `specs/` that a `<!-- tier: stdlib/<module> -->` line stages in one of its modules and that the spec runner compiles expecting no error (`docs/SPECS.md`): compiled as a file of that module, as the runner compiles it, its uses count as uses of the module's declarations, so a seam that only such a case calls is no `E3219`, and the case itself gets no finding; an error in compiling it is reported as `<spec file>: <case>`, at its line and column in the spec file. It reads, the same way, each test of the library in `tests/` (`tests/library/*.maxon`) that a `// tier: stdlib/<module>` line stages in one of its modules and that the corpus compiles for the target expecting no error (no `// expect-error:`, the target not among its `// unsupported-targets:`): such a test is compiled with that module's files of tests and may call their helpers, so a helper that only such a test calls is no `E3219` either; the support files that its `// with:` lines name are compiled with it, and their uses count too. A support file (a `.maxon` file below `tests/support/` of that checkout) is linted by itself alone, where what it exports counts as used, and the lint of a program that names it reports nothing in it. Of a root that a `.maxproj` file describes it says of the [C libraries](#c-libraries) what `check` says, and writes no declarations, `--fix` among them. It compiles as far as the lowered bodies the rules read, makes no code and writes no build cache (its [project file's runner is linked from the cache](#the-build-cache) where the cache holds it), and it gives the program the verdict of every target that `fix` gives it, checking the program for the targets that `fix` checks it for, and reports what any of those checks finds, so every host gives one verdict; a finding that nothing uses a thing (`E3064`, `E3092`, `E3219`) is one only where each of those checks whose target compiles its place makes it, a target whose `#if` branches leave the place out having no say, so a declaration or a call that any target uses is neither reported nor repaired; a lint (and `fix`) of a program in the home's corpus (a file below the `tests/` of its checkout, or a project directly in its `tests/modules/`, whose directives are those of every file of the project) checks every target but those its `// unsupported-targets:` names, as the corpus runner does; elsewhere, every target but those that have no entry for a [file of declarations that targets share](#checking-without-writing); and `lint` leaves out, as `fix` does, a target that has only the static libraries of other targets to refuse. The runner's skips by the host it runs on are no part of that. Exit 0 when the program is clean, and stdout says `Linted <path>`, the path or target as typed, or the working directory; 1 when a diagnostic stands, including a warning on stderr. The lint rules include `W3001` and `W3002` (collection storage), `E3230` (invalid or unused acceptance), `E3064` (a discarded pure result), `E3065` (an impure result dropped by a bare call), `E3229` (code that can never run after a call or a block that always leaves, as [Return](LANGUAGE_REFERENCE.md#return) says), `E3923` (an append of the array that `toByteArray()` makes, where `appendString` appends the same bytes), `E3092` (an `export` that nothing outside its directory names) and `E3219` (an unexported declaration that nothing live names, or a local that nothing reads), the last only where `E3092` reports nothing, and neither of those two beside any other finding of any target checked; `--fix` first rewrites the program's own files with the repair of every finding that is the one change keeping the program's meaning, the repairs `fix` makes, round by round (for `E3064` deleting the statement, where nothing in it has an effect, can fail or leave it, or reads a `lazy` parameter, at any type argument of the code around it; for `E3065` writing `_ = ` before it; for `E3229` deleting the statements that can never run, to the end of their block, where no comment stands among their lines; for `E3923` writing `appendString`; for `E3092` dropping `export`, with that of each member of a type, union or enum it drops it from, but not of a service's instance methods, which only `export` makes messages; for `E3219` deleting the declaration with its attached comments, and for an unread local, a `let` or a `var`, deleting its statement where its value does nothing, running no function (not even a method that no call writes), leaving the statement by no jump or failure and reading no `lazy` parameter, and moves nothing into the local that its drop releases, or where what it does may all go, and else binding the value to `_` where a discard of it is allowed; a deletion does not keep a program from ending, so a call with no effect goes though a loop or a recursion in it may never return, a recursion that would overflow the stack among them), and names each file it rewrote, `Fixed <n> finding(s) in <path>`, in path order, on stdout; then it lints what is left. Where the program is one `.maxon` file, `--fix` rewrites that file alone: a file of tests that `--tests` reads beside it is never changed, and its finding is reported. A repair that is one of several changes (`fix --choices`) is not made, nor one of `E3064`, `E3092` or `E3219` that the targets would make differently (an unread local whose value one target may delete and another must run), and nor is one whose file the layout would refuse (an empty block) or that a generator writes (see `fix`): its finding is reported. A deleted declaration takes the comments attached above it, one written before it on its line or between `export`, `public` and `static` among them, as `fmt` writes those above it. A `#if` that a deletion leaves with no code in any branch goes with it, unless a branch or a directive line holds a comment. Except for removing an unused acceptance, a repair that would take any other comment is a choice too, so a declaration holding one is left to its author. What a dead declaration that stays names, one in a generated file included, stays with it. `maxon-dev spec-test` and the language server check the lint rules too |
| `maxon safeffi check [--program=<name>] [--library=<file>]... [--header=<file.h>]... [--metadata=<file.winmd>] [--include=<dir>]... [--define=<name>=<value>]... [--safeffi-define=<name>[=<value>]]... [--json] [--target=<arch>-<os>] [<file\|dir\|target>]` | find a `foreign function` that its library does not have, or that differs from its C header or from Windows' metadata, and compare the layouts of records with the library's debug information, by reading the files, for any host; with no `--header=` and no `--metadata=`, a project's C libraries are checked as its project file lists them: [Checking Foreign Declarations](#checking-foreign-declarations) |
| `maxon safeffi generate <file.h> --library=<file> --type=<Name> --output=<file.maxon> [--tests] [--only=<pattern>]... [--include=<dir>]... [--define=<name>=<value>]... [--safeffi-define=<name>[=<value>]]... [--target=<arch>-<os>]` | write the declarations of the functions of a C header that a library exports, as a `foreign type`, for one target, and compare the layouts of their records with the library's debug information: [Writing Foreign Declarations](#writing-foreign-declarations); `--metadata=<file.winmd>` in the place of `<file.h>` writes [those of Windows' own functions](#declarations-of-windows-own-functions) |
| `maxon lsp` | serve the Language Server Protocol to an editor on standard input and standard output: JSON-RPC under `Content-Length` framing, full text synchronisation, and every diagnostic `maxon lint` reports for the open documents' texts, each document checked in its project, with the compiler's quick fixes, hover, definition, references, implementations, call hierarchies, completion, rename, workspace symbol search, semantic tokens, outline, folding, linked editing and formatting; exit 0 after `shutdown` then `exit`, 1 otherwise. An editor starts it; see [The language server](#the-language-server) |
| `maxon mcp` | serve the Model Context Protocol to an agent over standard input and standard output, or over loopback Streamable HTTP (`--http[=<port>]`): protocol revision 2026-07-28, and 2025-11-25 too over standard input and output, the skills `writing-maxon` and `canra-specs`, and the tools `build`, `execute`, `test`, `fmt`, `check`, `dump_ir`, `references`, `incoming_calls`, `outgoing_calls`, `implementations`, `workspace_symbols`, `lookup_error_code`, `version` and `breaking_changes`, each but `lookup_error_code` running a child `maxon <command>` chosen by the call's path, the four tools of [saved specs](#saving-and-updating-specs) `spec_search`, `spec_add`, `spec_outdated` and `spec_update` among them, and the fourteen `debug_*` tools (`debug_start`, `debug_break`, `debug_clear`, `debug_continue`, `debug_step`, `debug_backtrace`, `debug_frame`, `debug_locals`, `debug_eval`, `debug_pause`, `debug_trace`, `debug_threads`, `debug_gt` and `debug_stop`) that drive `maxon debug` sessions, each named by the handle that `debug_start` answers; exit 0 on `interrupt`, `terminate`, or end of standard input (on stdio, or on HTTP with `--exit-on-stdin-eof`), 1 when the command line is refused, binding fails, or a read of standard input fails. See [The MCP server](#the-mcp-server) |
| `maxon dap` | serve the Debug Adapter Protocol to an editor on standard input and standard output, under `Content-Length` framing, through the debugger's one session (the session of `maxon debug`, so it runs a program only where `maxon debug` does). `launch` takes either `program` (an executable that a build without `--no-debug-info` made, or a `.maxon` file or a project directory, which the adapter builds with debug info into a scratch directory of its own and removes at its end, sweeping those of adapters that have ended) or `test` (`{path, select}`, where `select` is the token `maxon test --list --json` reports: the adapter builds the tests through `maxon test --list --build --json`, stages the test binary and its sidecar in its scratch directory, runs the one selected test, in the directory of its file of tests where the launch gives no `cwd`, as `maxon test` starts it, gives it what `maxon test` gives a process of tests — its two scratch directories (`MAXON_TEST_SCRATCH`, outside every checkout, and `MAXON_TEST_PROJECT_SCRATCH`, under the `.maxon/test/` of the tests), a copy of the adapter's own compiler (`MAXON_TEST_COMPILER`), `MAXON_TEST_VECTOR` and `MAXON_SPEC_PART` as nothing, so that no value of the shell leaves vectors of a saved spec out, and the token its records carry; a variable that `env` names has the value `env` gives it — and, where the test's process ends by itself, judges the test with the code that `maxon test` judges it with: by the test's records, never by the exit code; by how the process ended, a signal that ended it named; by the processes still running at its exit, its whole tree being ended then and each of them named (on macOS its own exit gate is armed too, `MAXON_TRACK_DESCENDANTS`, as `maxon test` arms it); and by what it left in its two scratch directories, which are removed once judged (at the adapter's end where there is no verdict, as the copy is). Before `exited` and `terminated` it emits a `maxonTestVerdict` event carrying `verdict`: `failed` for a failed assertion or an error, a process left running by the test or at its process's exit, a scratch entry that the test left, or a saved spec that was not checked or did not hold; `errored` for a test that crashed, was ended by a signal, ended its process early, whatever the exit code, or did not run, and for one that did not fail and whose exit was lost: that process is judged by what it wrote, as `maxon test` judges one whose exit code is lost, and a test that told a pass is `errored` too, since the leak verdict went with the code; `leaked` for a memory leak; and `passed` otherwise, a test that set an exit code included. Ahead of the verdict, a test that did not pass is given an `output` event of the category `console` with the heading and the lines that `maxon test` reports for it, without what the program wrote, which the client has been shown, and another says that the deadline of `maxon test` is not judged, since a stop has no bound; so neither is what `maxon test` finds at that deadline, a process outside the test's tree that still holds its output), plus `args`, `env` (an object of strings), `cwd`, `maxProcs`, `stopOnEntry`, `trace` and `stopTimeoutSeconds`, each refused by name as `maxon debug` refuses its option; a host that runs no debug session, or a file of tests given as `program`, refuses the `launch` with the message `maxon debug` writes, and the adapter stays up. It answers `initialized` once the program is launched, parked at its entry until `configurationDone`, and serves `initialize`, `launch`, `setBreakpoints` (by `source.path`, the lines in the client's numbering), `setFunctionBreakpoints`, `configurationDone`, `threads` (thread 1 is the main thread, green thread `k` is thread `k + 1`, its name followed by the call of a foreign library that it waits in), `stackTrace` (`levels` frames from `startFrame` on, 100 where `levels` is absent or 0; `totalFrames` is larger than what was given while the stack goes on), `scopes`, `variables`, `evaluate` (`repl` runs a debugger command line, `hover`, `watch`, `variables` and `clipboard` print a value), `completions`, `continue`, `next`, `stepIn`, `stepOut` (which finishes the stopped frame, whatever frame `scopes` last read), `pause`, `terminate` and `disconnect`, and refuses any other request by name; a response's `request_seq` is its request's `seq` as the text it came as; a column, of a stack frame and of `completions`, counts UTF-16 code units, as the protocol does; after the program ends `threads`, `stackTrace`, `scopes` and `variables` answer empty. The program's output arrives as `output` events as the program writes it, its line breaks as they are, a text with no line break after it at once (a character of UTF-8 is never split, and bytes that are none are replaced). A `program` launch shows all of it. A `test` launch leaves out the records that the test executable writes for its runner, told apart by the reader that `maxon test` uses: a text before a record on its line is kept and ends that line, and the start of a line that may yet be a record is held until the line ends. A stop arrives as `stopped`, its end as `exited` and `terminated` (preceded, for a `test` launch, by what is said of the test and by `maxonTestVerdict`); one whose exit is lost arrives as an `output` event, `the program's exit code was lost: <reason>`, with a reason of `maxon debug --batch`'s `lost` event, and `terminated` (preceded, for a `test` launch, by what is said of the test and by `maxonTestVerdict`), with no `exited`. Line and function breakpoints can each have a condition `<path> <operator> <literal>`. At a shared address, the debugger checks each breakpoint independently. `stopped.body.hitBreakpointIds` lists only the editor breakpoints that fired. A breakpoint fires if it has no condition, its condition holds or the debugger cannot read the value. In the last case `description` explains why the program stopped. A stop whose reason is `exception` says in `text`, and in `description`, which one it is, the fault or a trap that no breakpoint set, and the offset in the program's code where it stands. If all conditions are false, execution continues. When the program exits by itself the session ends its process tree before `exited`, so a process the program left running is ended. A `terminate` that could not end the program is answered with a failure that says why, with no `terminated` event, and may be asked again. Exit 0 after `disconnect` or the end of standard input; 1 for a message that is not framed JSON or a failed read of the program's output; 7, above either, where its program could not be ended or a process of its tree may run on (see [Exit Codes](#exit-codes)); with `--exit-on-stdin-eof` the end of standard input is its usual end, and it exits with its usual code |
| `maxon run [<task> [args...]] [--program=<name>] [--output=<path>]` | run a task of the `.maxtasks` file of the working directory, or with no task list them, read off the file's text without compiling it, which `maxon check <file>` does (see "Project files" in COMPILER.md); a task that describes a build has it built with the options of `build`, `--output=` among them, on every run and saying nothing where it succeeds, since the `Compiled -> <path>` line and the build record are `build`'s own, and with the declarations of its [C libraries](#c-libraries) written and compared as `build` does; the program that runs a task is run as a process handle that waits for it, with no deadline, and has the command's standard input, its terminal and its signals (see [A program that a command runs](#a-program-that-a-command-runs)) |
| `maxon test [--program=<name>] [target] [dir\|file.maxtest] [--filter=P]... [--vector=ID] [--list [--build]] [--json] [--no-timing] [--isolate] [--bail[=N]] [--timeout=MS] [--color=auto\|always\|never] [--no-debug-info] [--compile-only] [--manual] [--target=<arch>-<os>]` | run the tests of the modules under the directory (the working directory when none is named), or under the selected program directory or the source root of the target of its `.maxproj` file, or of one file of tests (see "Project files" in COMPILER.md), a directory or a file of tests compiled from the root of the project it is in (see [Which project a path is in](#which-project-a-path-is-in)): the `test` declarations of their files of tests (`.maxtest`), staged with a dispatcher into one executable (the declarations of the [C libraries](#c-libraries) of the target that are lacking written into the sources first, and compared as by `build`), which is run once for each file of tests (once for each test with `--isolate`, or of a file of tests that has a line `// runs: isolated`), each process started in the directory of its file of tests (the module's directory, whatever directory `maxon test` was run from, as Go's `go test` runs a test binary in its package's directory), the files' processes at once, and reported test by test as PASS, FAIL, CRASHED, TIMED OUT, DID NOT RUN or LEAKED, the last with what the process wrote outside any test under it (its count of the live boxes, behaviours or green threads; see "Tests" in COMPILER.md); a fault that a process of several tests shows at its end and that names none of them (a leak, an entry left in its scratch directories, a process left running) has each test that passed run again alone, and a test that does not pass alone takes that run's result, under the line `passed beside the other tests of its process, which then <what it did>; run alone to find the cause, it gave this result` (`note` in `--json`), while the tests fail together only where each passed both times; a process ends at its first failed test and the tests after it run in a new one, so that nothing a failed test left in its process (a pinned thread, a file lock, a socket, an environment variable, a running service) reaches them, and the executable that `--list --build` writes, run directly, stops at its first failed test; a process that dies once a test has ended, by a panic, a fault or a signal (a service that the test left running panics, say), fails the last test that ended in it, CRASHED with how the process ended and what it wrote of its end, or a FAIL that has them after its own report, while the exit code that a program sets itself (`Process.setExitCode`, `Process.exit`) fails nothing, and a test that was running when its process died and has no output says how the process ended; a process whose exit code is lost (on Linux, where its run's helper `maxon-reaper` did not tell it) fails the run, with `test: <file>: the program's exit code was lost: <reason>` on standard error, since the leak verdict went with the code: a test that had told its result keeps it, the one under way is CRASHED and told of the loss, and where no test had begun each is DID NOT RUN with it (`--json` carries each test's result, and the loss of a process whose tests all told one is in the exit code and on standard error alone); the run allows up to 16777216 bytes (16 MiB) each on standard output and standard error. The first byte past either limit ends the run of that process. Where it held several tests, one ended past the limit of standard error is handled as one ended by its deadline (see `--timeout=`), and one ended past the limit of standard output, which holds no record of where a test ended, has each of its tests run again alone, which the runner says on standard error. A test that exceeds either limit alone is a FAIL even if it reported success. The report names the stream and the limit and shows the beginning and end of the retained output; a failed test names the pair of `MAXON_HASH_SEED` and `MAXON_HASH_TIER` its process ran under, and the report of a run with a failure ends with `rerun: maxon --hash-seed=<seed> --hash-tier=<tier> <the command line of the run>`, which runs it again under them (`--json` gives each failed result `hashSeed` and `hashTier`); exit 0 when every selected test passed, 1 when one did not or nothing was selected in any branch, 2 for a command line it refuses or a program that does not compile (its diagnostics printed, each naming the file as the author wrote it, never the staged copy that the compile reads). A file of tests that does not parse refuses the run the same way, after the same compile, so it prints every error `check --tests` finds in the modules the tests reach; `--list` without `--build` compiles nothing and prints the parse's errors alone. A directory below which other projects hold files of tests is run only for the tests of its own root: those of the other projects compile from their own roots, so a run of it is refused (exit 2), naming their roots, and each of them is run by name; `--list` lists them after its own tests, each under `<root> is another project's root:`, or with why its tests could not be listed where its project file refuses it. The tests are found from each file's parse for the target: a test in an `#if` branch the target does not build is left out, never compiled, selected or run, marked `left out by #if` under its file by `--list` (`"leftOut": true` and no `select` with `--list --json`), and counted where there are any, on the count line (`2 tests across 1 file, 1 left out by #if.`) and as `leftOut` in the run's JSON. `--filter=P` (repeatable, comma-separated, case-insensitive) selects the tests whose name or file holds a pattern, and a value that names no pattern (empty, or only commas and blanks) is refused as an option given no value (`error: invalid option value: --filter=,`, exit 2); a pattern that selects no test in any branch refuses the run (`no test matched 'P'`, exit 1); one that selects only left-out tests names them (`1 test matching 'P' is left out by #if on x64-windows`, `K tests matching 'P' are left out by #if on x64-windows` for K above one), and a run whose selection holds only left-out tests runs nothing and exits 0; a run with no filter in which every test is left out prints `K tests are left out by #if on <target>` and exits 0, while a run of files that hold no test in any branch exits 1; a test that checks a saved spec is reported with what the check counted, and `--vector=<id>` runs one vector of each (see [Saved specs in a test run](#saved-specs-in-a-test-run)); `--list` prints the selected tests and runs nothing (`--build` builds the executable too); `--json` prints the report as one JSON document, and `--list --json` the listing, each with `root`, the absolute root of the project the tests are compiled from (the root of the project that holds the directory or file of tests named, which a run stages), and the listing's `tests` are those of that root alone, while its `roots` name every project whose files of tests the path holds: one entry for each, that root's first when it lists a test and then the others in the order the walk meets them, each with its `root` and either its `tests` or `refused`, the text of why its tests could not be listed (a file of tests that does not parse, or a project file that refused it, whose directory is then the `root`); a result of the report whose test a failure of its body ended has `failedAt`, the `file` and `line` of the operation of the test's body whose failure ended the test, which the compiler's test boundary writes when the error leaves the body: an assertion the body makes, the body's call of a helper whose assertion failed (not the assertion inside it), or the call or `throw` that raised an error other than `TestFailure` (also named, with its type and case, by `threw`), while a failure the body caught names nothing and a test that panicked, crashed or timed out before its body failed has no `failedAt`; `--bail[=N]` starts no further file of tests (no further test, with `--isolate`) after N failures, and one already started runs each of its tests; `--timeout=MS` (default 120000) is the deadline of one process, which the tests it runs share. A process begins no test once half of that deadline has gone since it began, though its first test always begins: it comes to its own end, with every check made there, and the tests it did not begin run in another process under the same rule, so that tests longer together than the deadline run in as many processes as they take, which neither the report nor standard error says. A process that runs longer than its deadline is killed, which takes a test, or the end of its process, that outlasts what was left of the deadline, at least half of it less the time the process took to start. Of a killed process of several tests, those that had ended keep their results, the one that was running is run again in a process of its own, where it has the whole deadline, and those not yet begun run together in another; a test fails by the deadline only where it outlives it in a process of its own, and is then TIMED OUT, with what it wrote and the error that had failed it where one had (a test that failed and then waits for ever as it ends what it started). The runner says on standard error how many results it kept, which test it runs again and how many run next (`test: <file>: the process of <n> tests hit its deadline of <ms> ms; results kept: <k>; run again alone: '<test>'; run together next: <m>`). Where no test was running and none is left to run, as of a process that hangs after its last test has ended or before its first has begun, each is run again alone; a process that hangs at its end once half of its deadline has stopped it has each test it began run again alone, and the others run after. A process that is killed comes to no end of its own, so no leak and no entry left in a scratch directory is looked for among the tests that keep their results; its process tree is ended by the run once it exits, and each process ended is named, under the test that began and never ended (one that crashed the process), or else as left by the process's tests; `--compile-only` builds the executable for the target and runs nothing, and without it a target other than the host's is refused, as the executable runs only on the host. The tests of a target of a `.maxproj` file report the breaking changes since the compiler release that last built the project as `build` of the target does, and record this compiler's release once every selected test passed, or once `--compile-only` built the executable (see [Breaking changes since the last build](#breaking-changes-since-the-last-build)) |
| `maxon debug --symbolize <exe\|.mxdbg> <offset\|image=0x<offset>\|rip=0x<address> diag_base=0x<address>\|"<text>">...` | name the function, `file:line:column` and the inlined calls of code offsets (decimal or `0x` hex) of an executable that a build without `--no-debug-info` made, or of the address of a fault line, from the sidecar beside it or the `.mxdbg` sidecar itself named instead (held to the executable beside it when there is one, and read alone when there is none), refusing one that describes another build (see "Debug info" in COMPILER.md). A fault line's tail is pasted as it is printed, `rip=0x... diag_base=0x...`: every `rip=` of the call is mapped against its one `diag_base=`, the runtime address of the code's start, since the system may load the image anywhere; a `rip=` with no `diag_base=`, a `diag_base=` with no `rip=`, two `diag_base=` and a `rip=` below its base are refused, exit 1. To name the calls of a [stack trace](#stack-traces) instead, pass its text as one quoted argument |
| `maxon debug --dump-info <exe\|.mxdbg> [header\|files\|functions\|held\|types\|lines\|statements\|places\|inline\|consts\|globals\|layout]...` | print the sidecar's sections, every one when none is named, of the sidecar beside an executable or of a `.mxdbg` sidecar named instead (held to the executable beside it when there is one, and read alone when there is none); `statements` is the line table without its code offsets, and a call that names both `lines` and `statements` prints the table once, with them; `places` is where a breakpoint stands on each statement that has no code of its own left. A damaged sidecar is refused, by this and by every other command of `debug`, naming what is damaged, exit 1: build the executable again |
| `maxon debug --complete=<partial line> <exe>` | print the completions of a partial command line of a session, one word to a line, and exit 0, running nothing: for its first word the commands' spellings and aliases that start with it, in the order `help` lists them; for the target after `break`, `clear` or `until` (and their aliases), the rest of the line with its spaces (a test is named `test '<prose>'`), the functions of the program a target names, each once, written past its module (`Account.deposit`), one of whose spellings (its display name, that name past its module, its last name) starts with it, the runtime's code and its inlined copies left out; nothing for a target followed by a condition (` if `) or for any other word. It reads the sidecar beside the executable alone, as `--dump-info` does, so it answers on every host; the partial line is not empty, as no option's value is |
| `maxon debug --batch --commands=<cmd;cmd;...\|@file\|-> [--stop-timeout=<seconds>] [--trace] [--env=<NAME=VALUE>...] [--cwd=<dir>] <exe> [-- <args>...]` | debug an executable that a build without `--no-debug-info` made, on x64 Windows, x64 and arm64 Linux and arm64 macOS: launch it under the debugger, run the commands (listed with `;`, the lines of `@file`, or with `-` the lines of standard input, one command each) and write one JSON event per line, then end the program (see "Debug info" in COMPILER.md). After the launch and after each command's events it writes `{"event":"ready","state":"parked\|stopped\|running\|detached\|detach-failed\|ended"}`, the state of the program; `help` answers `{"event":"help","commands":[...]}`, one entry for each command the debugger answers, its name and then its aliases (`"break, b"`); `quit` ends the session with no `ready`, and with no event but such an end of the program as the session's own did not bring (below); after `detach`, which answers `{"event":"detached"}`, the end of the commands waits for the program's own end and writes its `exit` event. A `backtrace` and the `backtrace` of a `stop` list the innermost 100 frames, and a stack that goes on past them says so by `"framesTruncated":true` and `"backtraceTruncated":true`; `frame <n>` selects any frame of the stack, listed or not. A command that moves the program (`run`, `continue`, `step`, `next`, `finish`, `until`) or `pause` is answered once the program stops or ends, or once `--stop-timeout` (seconds from 0.001 to 3600, with up to three decimals, 10 by default; one outside that range is refused) passes, with `{"event":"timeout","waitingFor":"a stop"}` (`"a step"` for `step`, `next` and `until` with no target): the motion is still pending and the program runs on, `pause` settles it, and `run`, `continue` and every command that needs a stop are refused with `the program is running: ...` while it runs. Where the motion waits for a frame to return (`finish`, `until` with a target, and `step`, `next` and `until` over a call), the time counts again from each return of a deeper frame that comes nearer to that one than any before: it bounds each call of a deep recursion, not all of them together. A stop or end the pending motion comes to while the session waits for its next command is written at the head of that command's answer, after the program's output and before the command's own events, and so is the end of a program that another process ended while it stood at a stop, on Linux; on Windows and macOS the next command that moves it answers that end. Where the commands end first, that end is the last event of the session, on Linux; the session's own end of a program that stands or runs writes none. A program whose exit is not to be known answers `{"event":"lost","reason":"<reason>"}` where its `exit` was due, at the end of the commands too, and is ended: on Linux the process that holds its exit, its `maxon-reaper`, was itself ended (`its helper maxon-reaper ended while it ran, and the debugger ended it`, or `its helper maxon-reaper ended before it told the exit`, which is also what is said of one that told nothing of an exit within 10 seconds, as a stopped one does, and that the debugger then ended), and on every host the system may refuse what a session needs of a program that lives (`the system refused <what> (<error>), and the debugger ended it`). A process of its tree may then run on. The session exits 1 when it ends with a motion pending or lost its program's exit, and 7, above that 1, where its program could not be ended or a process of its tree may run on (see [Exit Codes](#exit-codes)). `--env=<NAME=VALUE>` (repeatable; a later one of the same name wins, and the value is everything after the first `=`) sets an environment variable for the program on top of the debugger's own, and `--cwd=<dir>` starts the program in that directory instead of the debugger's own; the executable is read against the debugger's own working directory, as its sidecar is, whatever `--cwd=` names. An `--env=` with no `=` or an empty name, one naming `MAXON_DEBUGSTREAM` (which `--trace` sets itself), and a `--cwd=` that is no directory are refused by name, with exit 1, before any sidecar is read. Where macOS refuses the debugger the program's task, the session ends with the host's refusal as the library's `notAttachable()` words it. Where Linux refuses the debugger the trace of the program it starts (its `PTRACE_SEIZE`, which Yama's `ptrace_scope` refuses at 2 without `CAP_SYS_PTRACE` and at 3), the launch fails naming that call, followed by the same text. With `--trace` the program runs with the debug stream on, as under `maxon monitor`, and the session keeps the latest 4096 lines it writes there; `trace [n]` answers the latest `n` of them (default 20, at most 4096) as `{"event":"trace","lines":["[+SSSS.mmm] <event>",...],"dropped":<n>}`, the monitor's lines of the log family, oldest first, a byte that starts no well-formed UTF-8 sequence as U+FFFD, and the count of events the program dropped while its ring was full. `threads` answers `{"event":"threads","scheduler":<bool>,"os":[{"id","green"?,"stopped","function"?,"file"?,"line"?,"runtime"?,"system"?},...],"green":[{"id","status","held","os"?,"waits"?,"function"?,"file"?,"line"?,"runtime"?,"system"?},...],"truncated":<bool>}`: the program's OS threads, each with the green thread it runs, and its green threads by id (at most 1024, then `truncated`), each `running`, `new`, `ready` or `waiting`, whether a hold keeps it, the call of a foreign library that it waits in (`"waits":"waits for a foreign call of Libc.qsort"`, the type and the member as the program declares them, and in no other wait), and where it stands: its innermost frame in the program's own code, else its innermost frame in the runtime's, with `"runtime":true`, and `"system":true` where its program counter is outside the program's image, in a system call, whose caller's frame the program recorded when it made the call (so a thread blocked in a system call names the function that made it, and one whose system call left no record, such as the runtime's start-up stubs', is `system` with no place), and on Linux, whose programs call the kernel from their own image, where the stop broke off a system call that the thread makes again once it runs; a green thread that never ran has no place, and a flag that is not set is not written. In the text rendering a place reads `at <file:line> in <function> (runtime), in a system call`; a program that started no scheduler lists none. `gt-backtrace [id]` answers the `backtrace` event of a green thread with `"green":<id>`, walked from its OS thread's registers while it runs and from where it last switched away otherwise, of the selected one with no id; `gt <id>` selects one (`{"event":"gt","result":"selected","id":<id>}`), so that `backtrace`, `print` and `locals` answer about its innermost program frame and `step`, `next`, `finish` and `until` are refused naming `gt`, and `gt` with no id clears it (`"cleared"`), as `continue`, `pause` and `detach` do; `gt-park <id>` holds a green thread that is not running, so the scheduler never runs it until `gt-resume <id>` lets it go (`{"event":"gt-park","id":<id>,"result":"held"}`, `{"event":"gt-resume","id":<id>,"result":"released"}`; a second hold answers `held` again), and every hold is let go before `detach`, a kill and the end of the session. A green-thread command it cannot do answers `"result":"refused"` with a `reason`: `no-such-thread`, `thread-is-running` (a hold), `not-held` (a release), `no-scheduler` or `unwritable`. `frame <n>` selects frame `n` of the backtrace, numbered as `backtrace` numbers its frames (of the selected green thread where `gt` selected one), from 0 for the innermost and with each inlined body a frame of its own, and answers `{"event":"frame","frame":<n>,"function","file","line","col","offset","inlined"?}`, as the backtrace writes that frame; `print` and `locals` then read in it, the locals its own body declares, in the order of their declarations (an inlined body has those its build recorded for it), and a local that a caller holds in a register over its call is read where the calls below, or the switch of a waiting green thread, saved it. If a suspended frame’s lent address cannot be recovered from a saved register, the debugger follows recorded direct calls outward to find the address and reads the value there at the stop. If the address cannot be recovered, including at an indirect call, the local is `unavailable` with `in-register`. The same answer applies to a register that the system may have changed. With no frame selected they read frame 0, the innermost body. `print` and `locals` show a value with its parts (a record's fields, the payload of a union's case, the values of a case that holds several as the fields of one child, an array's elements): an array its first 32 elements, a String the whole characters of its first 256 bytes (a byte that starts no well-formed UTF-8 sequence is U+FFFD), and a value 8 values below the one asked for that has parts of its own answers `unavailable` with `too-deep`; `print` of the path to it (`print list.next.next`) shows it, and what it holds, from there. If the record `x` is optimized out, `print x.field` reports `unavailable` with `optimized-out` for a declared field. A variable whose value the program gave away, as `close()` takes a foreign value, answers `unavailable` with `not-live-here`, and so does a field of it. A pointer that C gave (a value of a `foreign pointer`, a `ForeignPointer`) shows as its address, `<pointer 0x6000012f4000>`, and is never followed: it is of memory in the library's worker process. In a function that C calls, the backtrace goes on below it with a frame `<C calls export::Compare>`, by the name of the function's type, which stands for the code of C and has no file, then the runtime's frames of the call and the foreign function that the program called. A task in a call of C is listed by `threads` at that foreign function. `finish` finishes the selected frame, as gdb's does: a function's own body runs to its frame's return, an inlined body is walked out of (from the return into the frame that holds it, where that is not the stopped one), a function that C, the library or the runtime called runs to the return into the program's frame below it (for one that C called, in the foreign function, once C is done), and a frame with none of the program's below it, as that of `main` or of a test, is refused; a motion clears the selection. A `next`, `step` or `finish` that leaves an inlined body stops at the call that follows it, outside that call's copy, and a `next` off the end of a test runs the program on, as off the end of `main`. A number past the last frame is refused, `'frame <n>' is refused: the backtrace has <count> frames, numbered from 0`, and `gt`, with an id or none, and every command that moves the program clear the selection. A session started without `--trace` answers `trace` with `{"event":"error","message":"'trace' is refused: not-traced: ..."}`, and `--trace` of a program built without `--debugstream` is refused before the launch, naming `program-not-built-with-debugstream` and `maxon build --debugstream`, with exit 1. A line whose first word names no command answers `{"event":"error","message":"'<word>' is not a debugger command"}`, and one whose argument is not of the shape its command takes `{"event":"error","message":"'<word>' takes <the shape>, and was given '<argument>'"}` (`'<word>' takes no argument, ...` for a command that takes none, and for `break` the shape of a condition after `if`, and for an argument holding ` if ` how to name a file whose path holds it), running nothing. A `break` line splits at its last ` if `, as no condition holds one, so a target's path may. Each event's `file`, a frame's in a backtrace too, is the file's path from the program's root as its build recorded it (`sub/util.maxon`), its name for a program built from one file. A frame of the code that the compiler writes around the tests of a file has an empty `file` and line 0. The program's standard output and standard error are written as `{"event":"output","text":"<line>"}`, one event for each line the program wrote, in the order it wrote them (its error is a duplicate of its output, so the two are one stream), each in the answer of the first command that comes after it was written, ahead of that command's events: nothing is written between a `ready` and the next command, so the lines a running or detached program writes while the session waits for its next command come at the head of that command's answer (the program runs on meanwhile, and a stop or its end then is answered by the next command), and those it writes after the last command at the head of the events of the session's end; the line's end is not in the text, a byte that starts no well-formed UTF-8 sequence is written as U+FFFD, a line longer than 64 KiB is written in pieces, and no position is promised relative to a `stop`. The program's standard input is the null device, so a read of it sees the end of input. If reading the program's output fails the session writes `debug: reading the program's output failed: <reason>` to standard error, ends the program and exits 1. Nothing else is written to standard output. On a compiler that runs on none of those it is refused with `debug: a debug session runs on x64-windows, x64-linux, arm64-linux and arm64-macos, and this compiler runs on <host target>` and exit 1, as is a file of tests (`.maxtest`) given as the executable, naming `maxon test <path>`, and a path in the compiler's library, runtime or scriptlib, naming the tier (see [Which project a path is in](#which-project-a-path-is-in)). On macOS the program runs from a copy of it beside it, signed to let the debugger take its task, so an executable that is not a Mach-O image, whose code signature is malformed or holds no CodeDirectory is refused before the copy is written, with exit 1 and a reason that says which and to build it again with this compiler. The program's monitor preempts a program under the debugger as it preempts any program (a signal on Linux and macOS, a suspension on Windows): a stop of the thread the debugger stands on or steps is held whole by its host, and on Linux a preemption signal that comes while a thread steps one instruction is taken once the step has landed. A crash or a forced kill of the debugger itself ends it at once, with nobody left to wait for the program: Linux and Windows then end the program, which may outlast the debugger |
| `maxon debug [--stop-timeout=<seconds>] [--trace] [--env=<NAME=VALUE>...] [--cwd=<dir>] <exe> [-- <args>...]` | debug it in a conversation, with the batch form's `--env=` and `--cwd=`: the commands are read from standard input after the prompt `(maxon debug) `, a line of nothing but blanks skipped with no new prompt, and each is answered in text (see "Debug info" in COMPILER.md), `help` listing the commands (a `lost` event reads `the program's exit code was lost: <reason>`); at the end of the input the program is let finish. The program's standard input, output and error are the debugger's own. It is refused as the batch form is, and exits as it does: 1 for a session that lost its program's exit, and 7, above any other code, where its program could not be ended or a process of its tree may run on (see [Exit Codes](#exit-codes)) |
| `maxon coverage run <exe> [--json] [--timeout=<ms>] [-- <args>...]` | run an executable that `maxon build --coverage` made, and report which lines and branch arms of the program's own modules it ran (see "Coverage" in COMPILER.md): `run` deletes `<exe>.mxcov`, runs the program with its arguments, the words after the executable (after `--` where one starts with `-`), its standard output and standard error written to this command's standard error, and with `MAXON_COVERAGE_DIR` ([Environment Variables](#environment-variables)) set to a directory of this command's own, where the program and every copy of it that it starts writes its counts at its end; it adds those counts up, leaves the sum as `<exe>.mxcov` for `coverage report` and prints the report on standard output, alone. Where `MAXON_COVERAGE_DIR` is set already the command is refused, exit 1, before the program starts. A report of more than one process has a line that says how many started, completed, aborted (a panic or a fault ended them; their counts stop there and are in the sum) and left no counts (a signal ended them, or their write failed): `processes: 4 started, 2 completed, 1 aborted, 1 left no counts`. What one that left none ran is not in the counts, so a line marked `#####` may have run there. Another program built with `--coverage` that the program starts writes into the directory too, and its files are left out and told: `other builds: 1 file left out`. A process that is started without `MAXON_COVERAGE_DIR` in its environment writes `<exe>.mxcov` instead, and its counts are not in the sums; where such a file stands once the program has ended, the report says so: `not counted: at least one process of this build ran without MAXON_COVERAGE_DIR, and its counts are not in the sums`, or that the file is of another build or damaged. That changes no exit code. A line reads its count, `#####` when its code never ran (a function that was never called included) or `-----` when the optimizer left no code for it, and a blank when it has no coverage point; each `if` and `match` is then listed with its arms (an `if` with no `else` has its implicit one), each with its line and count, an arm the optimizer removed reading `-----`; a summary line gives the lines covered of those with code, the arms taken of those not removed and the lines removed. `--json` prints one JSON document instead ([The JSON of a coverage report](#the-json-of-a-coverage-report)). The report names the program's exit code, which is data and never this command's: `run` exits 0 when the process that it started reached its exit door by its end, `Process.exit` or a leak check, and 1 when a panic or a fault ended it (its counts stop where it died, and the report is marked `PARTIAL`) or the report is refused, and 2 for a command line it refuses. `--timeout=<ms>` ends a program that runs for longer, in milliseconds (default 120000; 0 or text is refused as `maxon test --timeout=` refuses it), and the command refuses, naming the deadline, with no counts |
| `maxon coverage report <exe> [--json] [--data=<file\|directory>]` | print the report of a run that already happened, from the counts of `<exe>.mxcov` or of `--data=<file>`, as `run` prints it, with no program started. `--data=<directory>` adds up the counts of every process that wrote into the directory, as programs started with `MAXON_COVERAGE_DIR=<directory>` do, in one run or in several; it does not say which of them was the first, so the report is marked `PARTIAL`, exit 1, where any of them aborted or left no counts. Files there of another build of the program, or of another program, are left out and told; a directory with none of this build is refused, as is one with a damaged file or a file that no such process made, and a sum past 2^64-1. The report of a directory cannot tell of a process that was started without the variable, which wrote elsewhere. Every disagreement is a refusal, exit 1, naming it and printing nothing on standard output: an executable with no sidecar beside it or a sidecar of another build, an executable built without `--coverage` (no coverage points), no counts file (the program was killed, or died by a signal, before its exit door), a counts file that is unreadable, of another format or of a version it does not read, written by another build of the program, or holding another count than the sidecar's points |
| `maxon profile run [--timeout=<ms>] [--env=<NAME=VALUE>...] [--cwd=<dir>] [--json \| --folded] [--rate=<hz>] [--captures=<n>] [--min-percent=<share>] <exe> [--] [<args>...]` | run a program so that it takes a CPU profile of itself, and report where its CPU time goes. The program is the one that ships, started where it stands as the profile's own child with its arguments (the words after the executable, after `--` where one starts with `-`); nothing is instrumented, and the only file read besides its profile is the debug-info sidecar beside it, which a build without `--no-debug-info` writes. The sidecar is loaded and held to the executable before anything starts, and a missing one, or one of another build, is refused, exit 1, naming it, as is one that holds no layout of a CPU profile, an older compiler's, and a program that is built for another target than this host's. The program is started with `MAXON_CPU_PROFILE=<hz>:<file>` ([Environment Variables](#environment-variables)), where the file is in a directory of this command's own in the system's directory of temporary files, which is removed once the report is printed, and at an interrupt; what a killed command left there the next one removes. Where a write there fails, as on a full disk or under a limit of the size of a file (`ulimit -f`), so that the profile would have not even its header, the command says so, exit 1, and does not start the program. Each thread of the program is sampled once for each `1/<hz>` second of CPU time it uses (`--rate=`, a whole number from 1 to 1000, default 100, anything else refused), and the sample is the stack that it runs then, its innermost 64 frames: a deeper stack is listed below the row `[truncated]` and counted (`stacks: <n> truncated`, `stacksTruncated` in the JSON document). A thread that is idle uses no CPU and has no sample. The samples that were due and not taken are counted (`lost:`, `lostSamples`) and are the row `[lost samples]`; [Profiles](#profiles) says when that is so and how exact the shares are. A process that the program starts takes no part. A program that starts a `CpuProfile` of its own gets `alreadyRunning`. The program's standard output and standard error are written to this command's standard error, so standard output is the report alone. The text report states the program's exit code (`target exit code`), the samples, the rate and how long the profile ran (`samples: 812 at 100 Hz over 8.4s`; `samples`, `rateHz` and `durationSeconds`), the CPU time the system billed the program (`cpu billed`, `billedCpuSeconds`), on Linux and macOS with that of the children that the program waited for, which have no sample here, and on Windows its own alone, `unknown` (`null`) where the system gave no figure, as for a program the profile ended at its timeout, how many samples have no name and how many are of stacks whose every frame is the runtime's, chiefly its scheduler and its monitor (`runtime`; `samplesInRuntime` and `runtimeCode`), then the hot functions by self time, the call tree and the stacks (a row for each call stack), whose rows hold every sample, those kinds among them, rows below `--min-percent=` (a number from 0 up to but not 100, written as `float.fromString` reads one, so `0.5` and not `.5`, default 1) folded into a count. A program that opens a C library is told of by `C libraries: they run in a process of their own, whose CPU time is not in this profile` (`"foreignLibraries":true`). A profile of fewer than 100 samples says `TOO FEW SAMPLES` (`"sparse":true`). `--json` prints the whole report as one JSON document (its `columns` name the figures every row carries, for a CPU profile the one, `samples`, and a row spells its keys from them: `selfSamples`, `totalSamples`, `samples`) and `--folded` the collapsed stacks, `frame;frame;frame <samples>` from the outermost frame, which flame graph tools read (a `;` in a function's name, which a test's may hold, written as `,`), neither filtered by `--min-percent=` and refused together. `--env=` and `--cwd=` are the debugger's: a variable set for the program, and the directory it starts in, which must exist; `--env=MAXON_CPU_PROFILE=` is refused, since the profile sets it. `--captures=<n>`, for a program that does not end by itself, as a server or a loop, ends it once the profile has `n` samples, those told as lost not among them (a whole number from 100, anything else refused; without it the program is left to end). The command looks at the file ten times a second, so the report may have a few more samples than `n`. The report then says `ended at <n> captures: the profile ended the program, as --captures= asks, so this profile describes the part that ran` in place of the exit code and is not marked `PARTIAL`, and its JSON document has `endedAtCaptures`, `runCompleted` `false` and no `targetExitCode`. A program that ends first is reported as any that ended by itself. One whose file takes no more writes, as on a full disk, never comes to its goal: the profile ends it a second after it finds the file ended so, and reports it as below. A program writes its samples to the file ten times a second and the rest as it ends, so where it does not end by itself the last tenth of a second may be missing, and the report has no duration (`"durationSeconds":null`). `--timeout=<ms>` ends a program still running that long after it started (default 600000; 0 or text is refused as `maxon test --timeout=` refuses it) and reports what was sampled, marked `PARTIAL: the program was still running when sampling stopped`. A program that something outside the profile kills, or that a signal or a crash ends which its runtime does not see, is reported with the code of that end, marked `PARTIAL: the profile file was cut off before its end record`; one that ends by a panic or a fault, or whose file could not be written, with its exit code, marked `PARTIAL: the program failed, or a write of the profile's file did`, and so is one of such a file that the profile ended, at its timeout too, with no exit code. A program whose exit code is lost, which on Linux happens where the `maxon-reaper` that holds it ends before it tells the exit, or tells nothing of it within 10 seconds and is ended by the profile, or where the system refuses a wait for the program, is marked `PARTIAL: the program's exit code was lost: <reason> — this profile describes the part that ran`, with the reasons that `maxon debug` gives, and its JSON document has `"ending":"lost"`, that `reason`, `runCompleted` `false` and no `targetExitCode`; the profile ends such a program where it still runs. A program that leaves no profile is refused once it has ended: `<exe> wrote no profile: it ended with exit code <n> before the first write to the profile's file, or that write failed, as on a full disk`, and where it made no file at all, in place of the failed write, `, or it runs with privileges that its starter has not (set-user-id) and so obeys no MAXON_CPU_PROFILE`. An interrupt (Ctrl-C) ends the command and its program at once. Exit 0 when the program ended by itself and its profile is whole, or the profile ended it at `--captures=`, 1 when the report is marked `PARTIAL` or the profile was refused, 7, above either, where its program could not be ended or a process of its tree may run on (see [Exit Codes](#exit-codes)), 2 for a command line it refuses, with no verb, an unknown one, no executable, or an option it does not take. The program's own exit code is data in the report and never this command's |
| `maxon profile report [--json \| --folded] [--min-percent=<share>] --data=<file> <exe>` | print the report of a CPU profile that a program took of itself, as one started with `MAXON_CPU_PROFILE=<rate>:<file>` does (see [Environment Variables](#environment-variables)), from its `.mxcpu` file, with no program started, so the executable may be of another target than this host's. The file names no executable, so both are given. The report is the one that `maxon profile run` prints, without what only a run knows, the program's exit code and `cpu billed`, and so are `--json`, `--folded` and `--min-percent=`. Exit 0 where the file is whole. Exit 1 where the report is marked `PARTIAL` (`runCompleted` `false`): the file ends before its end record, as where the program was killed, and then has no duration (`"durationSeconds":null`), or it says that the program failed or a write of the file did. Exit 1 also where the report is refused, naming why and printing nothing on standard output: an executable with no sidecar beside it or a sidecar of another build, one whose sidecar holds no layout of a CPU profile, as an older compiler's, no file, a file that cannot be read, one that ends before its header, one that is no `.mxcpu` file, of another version or damaged, and one that another build of the program wrote. Exit 2 for a command line it refuses: no `--data=`, and `--rate=`, `--timeout=`, `--env=`, `--cwd=`, `--captures=` and program arguments, which describe a launch, while `--data=` is refused with `run` |
| `maxon heap run [--timeout=<ms>] [--env=<NAME=VALUE>...] [--cwd=<dir>] [--json \| --folded] [--rate=<bytes>] [--view=<peak\|allocated\|exit>] [--min-percent=<share>] <exe> [--] [<args>...]` | run an executable that `maxon build --heap-profile` made and report which stacks allocated its heap. `run` deletes `<exe>.mxheap`, runs the program with its arguments, the words after the executable (after `--` where one starts with `-`), its standard output and standard error written to this command's standard error and `MAXON_HEAP_PROFILE_RATE` set to `--rate=`, then reads the profile the program wrote at its exit door and prints the report on standard output, alone. The heap samples one box for each `--rate=` bytes allocated on average (a whole number from 1 to 1073741824, default 524288, anything else refused); at rate 1 every allocation is sampled and the figures are exact, and above it each sampled stack is scaled to the allocations it stands for, as Go's heap profile does, the report marks its figures `ESTIMATED` and never asserts one exact. The report has the form of `maxon profile run`'s, with bytes for its one figure and each row's objects beside them: the hot functions by self bytes, the call tree and the stacks, naming functions as the debugger's backtrace does. A stack leads with the first frame that is not the runtime's own, so the code that grew an array is charged and not the allocator (a stack of the runtime's frames alone is kept whole). `--view=` chooses the boxes counted: `peak`, those in use when the sampled heap held the most bytes (the default), `allocated`, every box allocated, freed or not, whose report ends its header with a check against the bytes the heap itself counted, and `exit`, those still in use at the exit door. `--json` prints the whole report as one JSON document and `--folded` the collapsed stacks, `frame;frame;frame <bytes>`, neither filtered by `--min-percent=` and refused together. `--env=`, `--cwd=` and `--timeout=<ms>` (default 600000) are `profile run`'s. The program is held to have been built with `--heap-profile` and to have a sidecar of its build before it runs: an executable built without it is refused, exit 1, naming the rebuild. Exit 0 when the program reached its exit door, 1 when a panic or a fault ended it (the profile stops where it died and the report is marked `PARTIAL`), the program outran its deadline, or the report is refused, and 2 for a command line it refuses, with no verb, an unknown one, no executable, or an option it does not take. The program's own exit code is data in the report and never this command's |
| `maxon heap report [--json \| --folded] [--view=<peak\|allocated\|exit>] [--min-percent=<share>] [--data=<file>] <exe>` | print the report of a run that already happened, from `<exe>.mxheap` or `--data=<file>`, as `run` prints it, with no program started. Every disagreement is a refusal, exit 1, naming it and printing nothing on standard output: an executable with no sidecar beside it or a sidecar of another build, an executable built without `--heap-profile`, no profile (the program was killed, or died by a signal, before its exit door), a profile that is unreadable, of another format or of a version it does not read, written by another build of the program, naming a rate that no run samples at (0, or one past what `--rate=` takes), holding a stack with a frame that is no return address into a function of the sidecar, or holding figures that add up to more than a heap can hold, which only a damaged file does. `--rate=`, `--timeout=`, `--env=` and `--cwd=` describe a launch and are refused with `report`, as are program arguments, and `--data=` is refused with `run` |
| `maxon monitor [--filter=log\|sched\|all] <exe> [args...]` | run a program built with `--debugstream` or `--async-trace` under the monitor: publish the debug stream's segment, print each event of the families the filter takes (all of them by default: `log` a `--debugstream` build's, `sched` an `--async-trace` build's) as `[+SSSS.mmm] <event>` and a summary on standard error, and exit with the program's code (see "The debug stream" in SUBSET.md), or with 7 where it gave up following the program and could not end it (see [Exit Codes](#exit-codes)); the monitor waits for the ring's doorbell and the program's end, with no deadline and no look on a clock. A signal that asks to end ends the program and removes the segment, and what a killed monitor leaves is removed by the next command that opens a ring (see "What a ring leaves behind" in docs/internals/debug-stream.md); the monitor records the segment in the directory of temporary files, and exits with 2 where it cannot |
| `maxon cache [trim\|clear\|records]` | say where the cache's root is and how many files and bytes the cache wrote in every directory of it (each compiler's entries in `compilers/<identity>/`, the compilers' lineages in `compilers/lineages/`, the processes' holds in `compilers/holders/` and the agreements of [C declarations](#c-libraries) in `foreign/` among them), in its first line, `<root>: <N> files, <B> bytes` (a link one file and none of the bytes of what it names), and then one line for each compiler's directory, `<identity>: <N> files, <B> bytes: <executable path>`, the most bytes first and then by identity, with the executable of every lineage that names the identity, separated by `, ` in sorted order, or `no lineage` where none does (a lineage whose identity has no directory gets a line of 0 files); `trim` deletes what a trim would (every file of the root, in whatever directory, unused for five days, but the projects' records of the compiler release and the stamp of the trims, a segment of the build cache with its index whatever the index's own time; a process's hold in `compilers/holders/` once that process has ended, and never while it runs, but by its age where the process is of another pid space, such as another container's; every file that a write of a process which has ended left beside a file of the cache, however fresh; and then each directory that is left empty), and then, where the segments and indexes of the build cache hold more than 10 GiB, the segments written longest ago, each with its index, until they hold 8 GiB, whether a trim is due or not, `clear` every file the cache wrote, the projects' records of the compiler release that last built them and the outputs' build records among them, and keeps the directories and every file the cache did not write. No lock is in the cache, so neither deletes one. `records` lists every record of each compiler's entries that reads whole and checks, one line each in sorted order, `<identity> <kind> <key> <digest> <offset> <length> <segment>`: the compiler's directory, the record's kind, one of `entry` (a module's code unit), `checked` (its checked state), `looked` (the functions its inliner looked at), `resolved` (what the order and the link read of its resolve), `summary` (what its last compile gave the modules that name it), `latest` (which unit it was compiled to last) or `index` (the library's names index); its key and the digest of its contents in hex, then where its contents are, their offset and length in bytes in the segment file at the path that ends the line; it is how a test compares two caches, which a build at another number of workers writes in another order, and changes a record's contents without naming the store's layout (see "Build cache" in COMPILER.md). A trim and a clear each say `<N> files deleted`; a file the system will not delete is named on standard error, `cache: cannot delete <path>: <reason>`, one line each, and the command exits 1. A directory that cannot be listed is named there too, `cache: could not list <path>: <reason>`, once, and the command goes on without what it holds and exits 1: `trim` names every such directory below the root, and the others the directories of the cache that they read. None of the four makes a directory: a root not made yet holds nothing. With the cache off, no root named, or a root below a file, each is refused, exit 1, saying so (see "Build cache" in COMPILER.md and [Breaking changes since the last build](#breaking-changes-since-the-last-build)) |
| `maxon rewrite --keyword=old=new <path>...` | rename a keyword by token in the `.maxon` files and the Markdown code under the paths (see "Changing the language" in COMPILER.md); a directory in which the walk takes no file that it reads is refused (`E1915`), with exit code 1 and nothing written |
| `maxon rewrite --services <path>...` | write `service` for the `type` of each type that a `spawn` in the programs under the paths starts, and `has stopPolicy Drain` at the end of its header (see "Changing the language" in COMPILER.md); a root that the `.maxproj` file above it describes is checked with the settings of its first target, as `check` checks it, so a program whose build refuses them has its spawns listed as not resolved and none written; a file of tests (`.maxtest`) is read with the source of the project it is in (see [Which project a path is in](#which-project-a-path-is-in)), and a program that its project file refuses, or that cannot be read, has its error printed, the other programs are rewritten, and the run exits 1; a directory in which the walk takes no file that it reads, as where its only program is in a marked directory below it ([Ignoring directories](#ignoring-directories)), is refused (`E1915`), with exit code 1 and nothing written |
| `maxon rewrite --owners <path>...` | write the ends of the owners of services that the programs under the paths leave unended (see "Changing the language" in COMPILER.md); a file of tests (`.maxtest`) is read with the source of the project it is in (see [Which project a path is in](#which-project-a-path-is-in)), of which only the file is changed, and a program that its project file refuses, or that cannot be read, has its error printed, the other programs are rewritten, and the run exits 1; a directory in which the walk takes no file that it reads, as where its only program is in a marked directory below it ([Ignoring directories](#ignoring-directories)), is refused (`E1915`), with exit code 1 and nothing written |
| `maxon rewrite --clauses <path>...` | write `has` clauses in place of the forms they replace: `has stopPolicy Drain` or `has stopPolicy Discard` at the end of a service's header in place of `drains` or `discards` after its name, `has backlogPolicy T` at the end of a message's header (before a `requires` on it) in place of a `@policy` line above it, `has workers n` before a parallel loop's label in place of a `@workers` line above it, and `BacklogPolicy` in place of the name OverloadPolicy. It works on text, so a source need not parse: the `.maxon`, `.maxtest`, `.maxproj`, `.maxtasks`, `.fix`, `.fixed` and `.fixture` files under the paths (but those a generator writes), the `.txt` templates of a `fuzz` directory, any other file a path names itself, the Maxon blocks, `<!-- within:` comments and code spans that are one old form in `.md` and `.mdx` files, and the program text in string literals, escapes and all. It then lists, as `left  <file>:<line>: <form>`, each line that still names an old form and each service that names no stop policy, for a change by hand: comments and prose are among them, as is an annotation whose declaration stands in another string. A directory in which the walk takes no such file is refused (`E1915`), with exit code 1 and nothing written |
| `maxon rewrite --single-line-if [--check] <path>...` | write as a single-line if each block if that says the same in that form (see "The subset" in SUBSET.md); `--check` writes nothing, names the file and line of each one and exits 1 when there is one; a directory in which the walk takes no file that it reads is refused (`E1915`), with exit code 1 and nothing written |
| `maxon qualify [--program=<name>] <dir>...` | write the module's path before each bare name of another module's declaration in the projects, their files of tests (`.maxtest`) among them, a project named by a file of tests being that file read with the source of the project it is in (see [Which project a path is in](#which-project-a-path-is-in)), of which only the file is changed (see "Changing the language" in COMPILER.md); it qualifies by what names resolve to, which no setting of a project file changes (a define replaces the value of a constant), and a root whose project file is refused is refused as `check` refuses it |
| `maxon rename [--program=<name>] [--prelude=f,...] [--rules=file] <rule>... <program>...` | rename a built-in type or rewrite calls by the declaration the checker resolved. An `Owner.method` rule matches the built-in owner's own method, including a primitive's method. A rule naming no such method matches no calls. Examples include `Array.append=push`, `Array.insert=insert({at}, value: {item})`, `Array.pop.clone={call}`, and a rule for a free function's whole call, `readFile()=try File.readText({path}) otherwise panic("unread")` (the rules are in `maxon-bin/driver/rename.maxon`); a program named by a file of tests (`.maxtest`) is that file read with the source of the project it is in (see [Which project a path is in](#which-project-a-path-is-in)), of which only the file is changed; a root that the `.maxproj` file above it describes is checked with the settings of its first target, as `check` checks it, so a program whose build refuses them has its places listed as not checked and none changed |
| `maxon dupescan [--json] [--min-tokens=N] [--similarity=P] [--include-generated] [--workers=N] <path>...` | report the duplicated and near-duplicated code of the `.maxon` and `.maxtest` files under the paths, for a person or an agent to fold into one (`maxon-bin/dupescan`); a file a generator writes (its first line starts `// Code generated by `) is left out but with `--include-generated`, and naming one without it is refused (`E1909`), as is naming a file that is not `.maxon` or `.maxtest`. A directory in which the walk takes no file to scan is refused (`E1915`), which says whether it holds none, holds some that the walk leaves out or, without `--include-generated`, holds only files a generator writes; one such path refuses the whole command, with nothing on standard output. A place is one of three: a run of whole statements of one block in the body of one function, method or test (a callable), where a run that is a body's whole statement list takes in its declaration's header and `end`; a run of two or more consecutive whole callables of one file or of one type, with nothing but line ends and indents between them, so that a constant, a field, an alias or the end of a type ends it; or a whole callable of a family (below). Nothing else holds a place: not the top level, the fields of a type, the cases of an enum or a union, an interface, a constant's initializer or a parameter's default. Two tokens are alike when they are of one kind and, where either is a name, written alike: the name a call calls (bare or after `.`), a label (of a call's argument or a record literal's field), or the case a pattern destructures (the case's name, or its member's after `.`, in a pattern that binds the case's payload, `found(id)`, which names the case as its constructor's call does); any other token (a local, a parameter, a member read, a type, a literal, or a pattern that binds nothing: an enum member, a case without payload or a literal) is alike by its kind alone. A declaration's `export`, `public` and `static` say who reads it and how it is named, not what it does, so they are neither counted nor compared, as line ends and indents are not. That holds per statement: a token's statement is the innermost whole statement holding it, a compound statement's header being a statement of its own, as each arm of a `match` is, whether it gives a value or acts with `then`, its part outside its blocks, and two statements whose names, in order, are not written alike are a changed pair, none of whose tokens is alike, as an inserted or a deleted statement's are. So a copy that renames values, changes literals, or inserts, deletes or changes statements still matches, a long copy with one statement or one arm that calls another function still matches, two matches whose arms compare other enum members or literals still match, and one whose aligned statements or arms call other functions, pass other labels or destructure other cases does not. A copy is found from its seeds: two statements of callables' bodies whose first 12 tokens (line ends and indents not counted) are alike, read on into their nested blocks and the statements after them but never past the end of their block, and written alike where those tokens hold a statement of a stretch of one shape (below). Seeds are chained across the statements a copy changed: every seed starts a chain, and each seed links to one next seed of the same two callables at most 40 tokens past the end of the statement it started, the one nearest its diagonal, ties going to the earlier; the chained regions are aligned token by token and cut into the runs of whole statements that each lie in one callable, and a pair of runs is a copy when its size is at least `--min-tokens` tokens (default 50, line ends and indents not counted) and at least `--similarity` percent of its tokens are alike (default 80). Two runs of one callable in two of its blocks (two branches, two arms of a `match`, the bodies of two sibling loops) are a pair as any other. Two runs of callables are a copy when a seed joins each callable to its counterpart, each callable's body is at least `--similarity` percent alike its counterpart's, the two runs, headers and `end`s included, are at least `--similarity` percent alike, and each run's size, its callables' bodies counted, is at least `--min-tokens`; so a callable whose body holds fewer than 12 tokens, which no seed reaches, is never in a run and ends one. A copy's size counts the statements that start alike, the statements between them within that gap, and the statements at its edges that are alike to their end. A repeating stretch is a run of sibling statements, holding at least two periods and taken at its least period, each of which has the shape of the statement a period after it (the kinds of its tokens, by the rule above), or is at least `--similarity` percent alike it as a whole statement where a seed joins the two or statements inside them, or where the two lie between two such pairs of that period within 40 tokens on each side (a list of table pushes, a run of `exchange`s); or it is a run of consecutive callables each of whose bodies is at least `--similarity` percent alike the body of the callable a period after it (a list of accessors). A chain of operands — two or more operands of one binary operator at one level of a statement's parse (`a or b or c`, `x == A.p or x == A.q`, `a + b + c`, where an operand in parentheses of its own is one operand, and the arguments of a call are no chain), the arms of a `match`, or the `or`-joined patterns of a `match` arm — repeats the same way: a run of its operands holding at least two periods, taken at its least period, each of which is at least `--similarity` percent alike the operand a period after it. Whether statements form a stretch is decided in their block alone, so the same statements are a stretch, or not, wherever they are copied. A copy counts one period of a stretch, of statements, of a chain's operands or of callables, toward its size, unless its counterpart lies outside the stretch and writes it word for word alike, so that a list copied verbatim keeps its whole size; inside a stretch, the places are its whole periods from its first statement or callable on. A copy's unit is the callable each of its runs lies in, or for a run of callables the sequence that holds it. A copy that another copy of the same two units holds, each of its runs inside that copy's run in the same unit (in one unit, the earlier inside the earlier), is reported through that copy and set aside; every other copy is a group by itself, its two runs whole as its places. A site is a maximal set of those copies' runs in one unit that all share at least `--min-tokens` tokens (line ends and indents not counted), and in a sequence two whole callables; a copy joins two sites when it has a run in each and maps the part shared at one onto the part shared at the other by at least `--min-tokens` tokens on each side. A copy maps a part of one run onto the other run's tokens from the counterpart of the part's first token it pairs to that of its last, taken to whole lines, and in a sequence to whole callables. A group is also a set of three or more sites every two of which a copy joins. These sets are a cover of the joined pairs of sites, never a list of every such set, since the alike rows a generator writes join nearly every two of their sites and then hold more such sets than any report could list: of each joined pair that no set found before holds, in the order of the sites, one set is grown, site by site, each time by the site joined to every member that brings the most pairs no found set holds. In a set, each member's place starts as the part its runs of the copies joining it to the other members share, and each of those copies then narrows the places of its two members to what it maps of each onto the other, until no place changes, so every two places of a group are mapped onto each other by a verified copy, and the copy that maps them is how alike they are (nothing aligns a group's places again). Such a set is reported when every place still reaches the size, as a copy's run must, and every two places are at least `--similarity` percent alike; one that is not is grown again without the members that make it none, and then from the pair and each third site, and a set whose sites another reported set holds is left out. So every joined pair of places, a verified copy, lies in at least one reported group (but for the stretches below), there are at most as many groups of three or more places as joined pairs, besides at most one group of two for each copy, and the report is the same bytes on every run. A set of places every two of which are copies, and every pair of which other reported groups hold, may go unreported. A unit may hold several places of one group, and places in several groups. No copy is reported only in part: each run of every copy lies whole inside a distinct place of one reported group, but where a stretch counted one period leaves the copy's group under the size. Whole callables written alike token for token by the rule above, each with a body (its statements, without the header and `end` lines) of at least 12 tokens and fewer than `--min-tokens`, are one family: one group, with one place for each callable; `--similarity` does not apply to it. Near-alike small callables, and variants that reach the saving only together, are not reported. Groups of the same places are one, and a group each of whose places lies in a different place of another group is left out (layout at a place's edges not counted), so a copy whose runs lie in two places of a larger group is reported through it; a place copied by two places that do not copy each other is in two groups. A group's size, its saving and each place's figures come from its places: the size is the first place's, counted as a copy's is against each other place, the least of those, and a family's is a whole callable's tokens, header to `end`. A group is reported when its saving, the size times one less than the count of its places, reaches `--min-tokens`, and groups are ranked by saving, then by path and line. Not reported: two places that differ in which functions they call, even when one selector parameter would fold them; a copy that reaches the size only through the repeating operands of a chain, as two one-line tests of a value against different members, two match tables of alike arms over different members, or two arms listing different `or`-joined patterns do; a near-copy that edits the first 12 tokens of every statement it aligns, which nothing seeds; a copy that reaches the size only by counting a neighbouring statement that does not start alike; a repeat whose period's statements a copy reordered, which is not a stretch; and the statements of a copy before a statement nearer the diagonal than its own next one, out of order, since a seed links only to its nearest next seed: that copy is found from its next seed on. Each group names its places (`file:first-last` lines and the callable each is in), how alike each is to the first by the rule above and by text, the lines only it has (`only here`) and the lines of the first it has no counterpart of (`not here`), and the names and literals the places write differently, one row per set of texts, which are the parameters of the function that would replace them. A path is written with `/` between its parts on every host, and the files are scanned and listed in the order of those paths. A place's callable is read from the parse of its file, every branch of its directives included, and named by its name, a test as `test '<name>'`, and a method after the declaration that holds it and a `.`: a type, a service, an enum or a union by its name, and an extension as `extension <its target as written>` (`extension Array with X`); a place that is a run of callables is named `<first>..<last>` by its first and last callables. A syntax error abandons the declaration it is in, which then holds no place, and a file the parse cannot recover holds none. `--json` prints the same as one JSON document: `files`, `skipped`, and `groups`, each with `tokens`, `similarity`, `places` (`file`, `firstLine`, `lastLine`, `scope`, `similarity`, `textSimilarity`, `extraLines` and `missingLines` as `{first, last}` spans) and `substitutions` (an array of texts, one per place). A file that does not lex is reported as `skipped` and left out, and is an error when it was named on the command line. The scan runs on at most `--workers=N` threads at once, N from 1, by default one fewer than the processors the runtime runs on (`MAXON_MAX_PROCS`), at least 1; the report is the same at every count. Exit 0 when the scan ran, whatever it found; 1 when a path cannot be read or is refused, or a file named on the command line does not lex; 2 when the command line is wrong |
| `maxon fmt [--check] <path>...` | put the `.maxon`, `.maxtest`, `.maxproj` and `.maxtasks` files and the Maxon code blocks of the `.md` files under the paths in the one layout (a line break inside brackets joined, a declaration's clauses put on its line or each below it by its width, a `/* */` comment written as `//` lines, a comment between `export`, `public` and `static` written above their line), leaving a spec case's blocks as written ("Documentation Examples" in SPECS.md); `--check` changes nothing and exits 1 listing the files that are not in it (see "Layout" in SUBSET.md and "Changing the language" in COMPILER.md). A directory is walked as "Ignoring directories" says; paths that overlap (`. sub`) format, list and count each file once. Each changed file is a line, `formatted  <path>` (`not formatted  <path>` with `--check`), the path spelled as every diagnostic spells it, the path given joined with the names below it (`./A.maxon` under `.`), a file under a directory that does not parse is `skipped  <error>`, and the last line is `N files formatted, M left alone because they do not parse`; a file is left alone only when it does not parse. Before anything is written, a path that cannot be read is refused with `E1904`, a file named that is not `.maxon`, `.maxtest`, `.maxproj`, `.maxtasks` or `.md` with `E1909`, and a directory in which the walk takes no such file with `E1915`, which says whether it holds none or holds some that the walk leaves out; one refused path refuses the whole command, with nothing written and nothing on standard output. A directory whose files do not parse holds files, which are skipped. A named file that does not parse is reported on standard error. Exit 0; 1 for a refusal, a named file that does not parse, or a file `--check` found out of the layout; 1 with no path, which prints the usage |
| `maxon fix [--program=<name>] [--check] [--choices] <path>...` | apply the change that each diagnostic names, round by round, until the program checks clean or what is left names none (`maxon-bin/driver/fix.maxon`). It makes a change only where it is the one change that keeps what the program means, which the kind of the change decides, for some kinds by a fact of each change (`diag.FixKind.rule` in `maxon-bin/diag/diag.maxon`); where several changes differ in what the program does, it makes none, and the diagnostic stands, its message naming each: a copy, where the program may mean one value that two names share; the stop policy of a `service` that has none, where `--choices` writes `has stopPolicy Drain`; `mutates` on a parameter whose type does not change in place, or that the body replaces, where a copy into a `var` keeps the change from the caller; the end of a value whose type has more than one destructor that takes nothing, where the author picks the one it needs; and a cast to a type that does not hold every value of the value's type, which fails or converts a value outside it, where a type the place holds keeps every value. `fix` removes a well-formed warning acceptance that accepts nothing. Any other change that would take a comment from the text it replaces is a choice too. A `try` that covers nothing that can fail (`E3944`) goes with its handler or its `else`, the statements that always run stay, in a scope that ends no later where a program could tell, and a statement left doing nothing goes, with a block that it would leave empty (SUBSET.md, at `E3944`, names each form and the few with no fix). A repair whose file the layout would refuse (an empty block) is not made, and its finding stands. A file a generator writes (one whose first line starts `// Code generated by `, as every generator writes it) is never changed, by `fix` or by `lint --fix`, and a repair with an edit in one is not made, whole: a change there is lost at the next generation, so its finding stands for the generator's table to fix. A repair edits only its own bytes, and a file that a repair changed is then put in the one layout, as `fmt` writes it. A program gets the verdict of every target it may run on, since the range of `ExitCode` and the branch of an `#if` are the target's. A program in the home's corpus (a file below the `tests/` of its checkout, or a project directly in its `tests/modules/`, whose directives are those of every file of the project) may run on every target but those that its `// unsupported-targets:` names, as the corpus runner reads it, and a case whose directive that reader refuses (a list that names a target twice, none that exists, or every one) is refused by `fix` and `lint` as the runner fails it; any other program may run on every target but those that have no entry for a [file of declarations that targets share](#checking-without-writing). Nor does it run on a target whose only wrong [static libraries](LANGUAGE_REFERENCE.md#static-libraries) are those of other targets, each of which some target takes: `fix` and `lint` report nothing of such a target, while `check` and `build` for it refuse the libraries, so a program for one system names its library with no `#if`. A library that no target takes is an error, and errors of one code about one library at one clause are one line, in the words of a target that reads the library as one of its own system where one does. A name that a target refuses before it reads the file is that target's error: one with a `\`, which Linux refuses, and a whole path of Linux, which Windows refuses, so a program for Windows writes `/` between the names, and one that names a whole path of Linux declares the type under `#if os(Linux)`. It is checked for its first target, and for each of the others only when that check read what another target may answer otherwise, which is a branch of an `#if` of a file it compiles, a range that some target holds and another does not (the range of `ExitCode`), a fact of the target's system that the targets answer differently (an intrinsic, a host import, a facility a system lacks, a type bound to its thread), a static library that a `foreign type` names, whose path and code the link judges by the system and the processor, or a module of the library or of a scriptlib package that it reaches and whose own check read one of these; a check that read none of them gives every target's verdict. A `try` that a fix adds to a conversion into `ExitCode` for one target is kept on the others, where it is not needless. A project's directory or the standard library that holds files of tests is checked with them and, where that check found an error or what a build reads met something of theirs, again without them, as `build` and `check` read it: what only a file of tests declares, a library module's anchor among it, is then none of its module's, so that `fix` declares it in the module. An anchor in a file of tests whose name its module declares too is deleted. A `#if` that a deletion leaves with no code in any branch goes with it, unless a branch or a directive line holds a comment. `--choices` makes the change the diagnostic names there too: only a run over the spec files or the library passes it, never a person's `fix` or the converter's. A path is a `.maxon` file, a program of its own; a file of tests (`.maxtest`), checked as `test` compiles it, with the source of the project it is in (see [Which project a path is in](#which-project-a-path-is-in)), of which only the file of tests is changed; a project file (`.maxproj`) or a file of tasks (`.maxtasks`), checked as `check` checks it, from its first target or task, and fixed as a program of its own; or a project's directory, whose `.maxon` and `.maxtest` files are all fixed, and which needs no `main` when it holds a file of tests. A spec file, or a directory of them, is refused, with exit code 2: `maxon-dev fix` takes it (`docs/MAXON_DEV.md`). A directory is one of spec files when a `.md` file directly in it holds a test of the spec format and no `.maxon` file stands directly in it; any other directory is a project, whose README is a document. Where no `.md` file there holds a test and one cannot be read, the directory is refused with `E1904`, naming that file. A run fixes each file once, however many of the paths reach it: a file that a directory also named holds is fixed by the directory's program. `--check` changes nothing, names each file it would fix and exits 1 when there is one. A directory with no `.maxon` or `.maxtest` file that `fix` reads, those of the marked programs directly below it included, is refused (`E1915`), with exit code 1 and nothing written, with `--check` too; a directory that holds such files and no program is not |
| `.\tools\gate.ps1 selfab [--base=REV] [--base-compiler=EXE] [--runs=N] [--full] [--note=TEXT]` | compare the self-build of two versions of the compiler: A (`--base`, a git revision, `HEAD` by default, checked out in a temporary worktree; or `--base-compiler`, a C1 made of its sources) and B (the working tree). Each is built as C1 by the seed in its own `.bootstrap/` (for the worktree of `--base`, a copy of the repository's seed when that revision pins the same seed release, else the release it pins, fetched into the worktree with its `tools/scripts/fetch-seed.sh`, whose requirements depend on the revision (the current script uses `curl` without a sign-in); one that has no `tools/scripts/seed-tag` is refused, and the error says to pass `--base-compiler`), copied with its C1 into a temporary directory (so the checkout is never touched) with a build cache of its own and built once to warm that cache; then N times (11 by default), a comment line no earlier run wrote is added to the end of one source file of the leaf module `driver` or of the low module `diag`, and the rebuild of `maxon-bin/` is timed on both, interleaved with the order alternating. Every timed run executes a fresh copy of its compiler, made beside it before the clock starts (`FreshCopy` of `tools/gate/selftouch`): Windows keeps one placement of the code for each executable file, a bias between two files that pairing cannot cancel. The tool prints, for each of the two modules, the medians, their ratio and the range of the ratio over the pairs of runs. `--full` times instead `<C1> build maxon-bin` with the cache off (`MAXON_RUN_CACHE_ROOT=off`), after one run of each that is not counted. It also prints the share of a build that `--timings` gives the `bodies` and `verify` stages (the check of function bodies), and the count in the IR that `--emit-ir` writes (after the optimizer) of the `bounds` operations and of the calls of `rt.panicEmptySlot` (counted for both versions by the working tree's `maxon-dev ircount`), the run-time tests that a compiler made by each version still holds; the failures that a `try xs.get(i)` takes to its handler are not among them. `--note`, with `--full`, also prints a row for `docs/self-compile-times.md`. It runs under the machine-wide lock, works on Windows, Linux and macOS, and is a command of the gate written in Maxon (`tools/gate/selfab`, `tools/gate/README.md`); `--base-compiler` is a path from the repository's root |
| `.\tools\gate.ps1 samebytes [--base=REV]` | show whether two versions of the compiler write the same bytes: A (`--base`, a git revision, by default the merge base of `HEAD` and `origin/main`, checked out in a temporary worktree) and B (the working tree) each build `maxon-bin/` and a fixed list of programs for the targets from one staged copy of the working tree, and again, A with its own, where their `runtime/` or `stdlib/` differ; every executable and `.mxdbg` sidecar is compared whole, each difference is printed with both lengths, both SHA-256 digests and the first differing offset, and it exits 1 where any differs or a build fails (see "Comparing the bytes of two revisions" in COMPILER.md) |
| `.\tools\gate.ps1 scale [--rungs=N] [--knob=NAME] [--compiler=PATH]` | build a ladder of generated programs of growing size with a compiler and fail when the build's allocations grow faster than the program (`tools/gate/scale`, `docs/COMPILER.md`, "Tests"). Every shape of growth the generator knows (a knob: functions, files, long `if` chains, call chains, loops, structs, strings, generics, interfaces, the width of one struct, enum, union case, interface or tuple, and more, each with a base size) doubles at each rung; `--rungs=N` sets the number of rungs, 3 to 10 (6 by default) and `--knob=NAME` grows that one knob alone. `--compiler` names the compiler (the day-to-day compiler by default). Each rung is built twice with `maxon build --timings`, with the build cache off, `MAXON_MAX_PROCS=1`, `MAXON_PREEMPT=off` and a fresh copy of the compiler, and its executable runs and must print the witness the generator computed; each rung is also linted twice with `maxon lint --timings` in the same environment, and a lint that reports anything fails the run. The run fails when the difference ratio of the allocations made, `g(r) = (f(r) - f(r-1)) / (f(r-1) - f(r-2))`, at the top pair of rungs exceeds 2.05 (a linear build gives 2.00, n log n about 2.15), for the builds or for the lints (the allocations of a whole lint, `lint BENT`), or when the two builds, or the two lints, of a rung disagree on their allocations or bytes (`NONDETERMINISTIC`, `lint NONDETERMINISTIC`), or when the lint of the top rung, of one target, allocates more than the build of the same program, since a lint makes no code (`lint HEAVY`, a ratio over 1.00; a lint that checks several targets is weighed by its first target's compile). Bytes allocated, processor time, peak memory and the stages' times are printed and never decide; the processor time says `WATCH` when its top ratio exceeds 2.30. It runs under the machine-wide lock, and a landing that times the self compile runs it with the compiler it built and records its row in `docs/self-compile-times.md` |

**Collection warnings.** `maxon lint` writes `warning W3001:` or `warning W3002:` on stderr and exits 1 while a warning
stands. Each warning names the declaration of an array element or map value whose [representation](LANGUAGE_REFERENCE.md#representation)
could take at most half the bytes if you can reduce the integer range (`W3001`), or avoid a box for every element
if you can change the shape of the union (`W3002`). `build`, `check` and `fix` leave these warnings out.

To keep the declaration, copy the comment in the message to the line immediately above it, for example
`// lint: accept W3001, a hash needs all 64 bits`. The reason is optional. Each comment accepts just one warning.
`lint` reports **E3230** for a comment that accepts nothing, including a malformed directive or an unknown warning
code. `maxon lint --fix`, `maxon fix` and `maxon fix --choices` remove a well-formed acceptance with no matching
warning on any target that compiles the declaration. They leave malformed directives and unknown codes for you to
correct. No command accepts a warning.

**A death of the compiler** on one program of `fix` over several paths, or of `maxon-dev fix` over spec files, of `rename` over several programs or a
file of cases, of `qualify` over several projects, or of `rewrite --owners` or `rewrite --services` over a directory or several
paths, fails that program and no other. The program is named on standard error with the death's text and the command that runs
it again, the other programs go on, and the run exits 1 (see "A death of the compiler" in COMPILER.md).

**The death of the compiler on a case of `maxon-dev corpus` or `maxon-dev spec-test`** fails that case alone. The text is `the compiler died
(<how it ended>)`, then what the runtime wrote, then what the compiler was at when the case's run alone died: `It died while
lowering `f`, main.maxon:12.`, naming the function, or else the declaration, the module or the whole program, or `It died
while it was at no stage.`. A death that no case repeats alone is listed after the failures with the cases that were open, and
says either what was open where it came again as the compiler usually runs, or `It did not come again, so no module can be
named.`. A run alone that writes nothing for 120 s while a stage is open is ended and reported as a death.

**A source saved or removed while a command runs is not written over.** The commands that rewrite sources (`fmt`, `fix`,
`lint --fix`, `qualify`, `rename`, `rewrite`, `maxon-dev corpus --update-positions` and `maxon-dev spec-test --update-errors`) write a file only
where it is still as they first read it. Otherwise the file stays as it was saved, `E1913` names it, the command exits 1, and
none of the files written with it is written: every file of the run for `fmt`, `rename`, `--update-errors` (which then
records no passed test either) and each `rewrite` but `--owners`; the program's files for `fix`, `lint --fix`,
`rewrite --owners` and `--update-positions`, whose other programs go on; the project's files for `qualify`, which takes no
further project; and the spec file for `maxon-dev fix` over one. A source that cannot be read at all is `E1904`.

**A file is rewritten whole or left as it was.** Those commands, and `maxon-dev spec-test --record-passed` for `specs/passed.txt`,
write a file's new text to a file beside it and rename that over it, so a write that fails, or a command that is stopped,
leaves the old text or the new and never part of one. A command that is stopped while it writes can leave that file beside
the source, named `maxon.tmp-…` whatever the source is called; the next write of the source removes it. The file written is the one the path names
physically: a symbolic link stays a link and its target is written, and a file keeps the case of its name. On Linux and
macOS the read, write and execute permissions are kept, and the owner and the group as far as the system lets the user who
ran the command give them: root, as under `sudo`, gives both, and another user can give a group that they are a member of.
Where either is not given, the new file has the user's own. It never has a set-user-ID or set-group-ID bit, whoever ran the
command. The old file's extended attributes, access lists and other hard links, which keep the old text, do not pass to
the new one. On Windows the new file belongs to the user who ran the command and takes the access rules of its directory
and none of the old file's attributes. A
read-only file is refused, as is a file whose directory takes no new one. Windows refuses to replace a file that another
program holds open: the command waits up to two seconds for it, then says so.

The compiler reads its command line from one roster of the commands and one of the options, each option with the commands that take it: the first word that names a command is the command, and the options may stand anywhere; a lone `-` is a word, and what follows `--` and the word `execute` is a program's. Before anything runs, an option that only other commands take is refused with `error: <option> is taken only by <commands>; <command> does not take it` and the command's `Usage:` line, as is `--` given to a command that runs no program (one but `coverage`, `debug`, `execute`, `heap`, `monitor`, `profile` and `run`), then the first option no command takes with `error: unknown option: <option>` and the list of the commands on standard output (on standard error for [protocol commands](#protocol-output)), or the first option that takes a value and is given none (`--output=`, or `--filter=,` of `test`, whose list of patterns names none) with `error: invalid option value: <option>` (but `--shard=`, which `maxon-dev spec-test` refuses as it refuses any value that names no part), then an empty word with `error: invalid argument: an empty word names nothing`, then a first word that is none of the command's verbs (`trim`, `clear` and `records` for `cache`, which reads without one; `run` and `report` for `coverage` and for `heap`, `search`, `add`, `outdated` and `update` for `spec`, and `run` for `profile`, which must be given one) with `error: unknown verb: <word>`, or no first word where the verb must be named with `error: no verb given`, each with the command's usage block, then a word past the most the command reads (none for `dap`, `lsp`, `mcp`, `upgrade` and `version`; two for `test`; one for every other command but those whose words after the first are a program's, and the ones that take any number of paths, or of words for `spec`) with `error: unexpected extra argument: <word>`, for `build`, `check` and `lint` the sentence that a program is compiled from one path, and the command's usage block, its `Usage:` line and ``Run `maxon help <command>` for its options.``; each exits 2 for `breaking-changes`, `coverage`, `dupescan`, `heap`, `profile`, `spec` and `test`, whose 2 says that nothing ran (`spec` also exits 2 where it has no answer), and 1 for every other command. Fewer words than the command needs (a path for `check`, `execute`, `fmt` and the others that name one) print its usage block and exit as any refused command line does of that command. A word where the command stands that names none is `error: unknown command: <word>`, and options with no command are `error: no command given; <option> names an option rather than one`, each with the list and exit 1; no argument at all prints the version, the early-preview warning and the list, and exits 0. The list ends with the way to `help`, and a command's own refusal of its words names its usage line and `help <command>`. Every argument after the word
`execute` is the program's path and then its arguments, so a flag of the compiler stands before the word (`maxon --target=x64-linux
execute f.maxon a -b`), and the program runs as though started by name: the compiler's standard streams, environment and working
directory are its own and its exit code is the compiler's. `execute` and the test
runner (the corpus and the specs) build their executables in the temporary directory under names that hold the process id
(and, for the runners, the test's number in the run), so two tests and two compilers running at once never write the same
file. A runner deletes each test's executable when it can, and builds the executables of a run in
a directory of its own in that directory, `maxon-<kind>-<process id>` (`test`, `spec` or `fix`), which it removes when the run
ends, waiting up to about 2 seconds for a file another process holds; what stays is named on standard error and ends the run
with exit 1. A run that starts removes the directories that runs whose process has ended left.


`--define=NAME=VALUE` replaces the written-out default of a top-level string constant of the program's own modules
(on `build`, `check`, `lint`, `run` and `safeffi`; `test` and `execute` take none and refuse it): the
name is the constant's bare name or its module's path and name (`a.b.Name`; a constant of a root-level file has only the bare
spelling), the value is everything after the first `=`, a pair with no `=` is refused before anything runs with `error: invalid option value: --define=<pair>: --define= takes <name>=<value>`,
and a later define of a constant wins over an earlier one. The parse of each module of the program binds the defines to the
constants it declares and replaces each default it binds, before any initializer is read, and the project's task `parsed`
(`maxon-bin/driver/defines.maxon`) refuses, with no place, a define that names no constant (`E3149`), more than
one (`E3150`, naming each with its file, line and column), or one whose initializer is not a lone string literal (`E3151`). The
values a module's constants were given are mixed into the digests of its source and its public text, so a build with another
define compiles the module again, and every module that names it, and a module of the library never depends on a define.
`build`, `run` and `test` write the debug info of the program they build beside its executable, as `<out>.mxdbg`, and leave the executable byte for byte the one a build without it makes; `--no-debug-info` writes none, as does `debug_info: false` in the project file, and either removes the `<out>.mxdbg` that an earlier build left there. `execute` writes it beside its temporary executable and removes both. The program of a task or of a project file, which a command builds in the temporary directory and runs, has its debug info there too unless `--no-debug-info`, and both are removed once it has run; `debug_info: false` governs the built program alone. `maxon-dev corpus` writes it only under `--debug-info` (see "Debug info" in COMPILER.md). A program that ends by a panic, a fault or a fatal error reads its sidecar to [name its calls](#names).
`--coverage` (on `build`) builds an executable that counts the statements and the branch arms of the program's own modules that it runs (the library's and the runtime's have none: see "Coverage" in COMPILER.md), and writes the counts, when it ends by main's return, `Process.exit`, a panic or a fault, to `<out>.mxcov` (`foo.exe` writes `foo.exe.mxcov`), which `maxon coverage` reads with the sidecar. A program that runs in several processes writes one file for each with `MAXON_COVERAGE_DIR` set ([Environment Variables](#environment-variables)), as `maxon coverage run` has it do; without it they share the one file, and the last to end leaves its counts alone. It needs the sidecar, so `--coverage` with `--no-debug-info` is refused, as is `debug_info: false` in the project file, with exit 1: `error: --coverage requires the debug-info sidecar, which --no-debug-info turns off: drop one of the two`. A build with it accepts and refuses the same programs as one without, and the program prints, exits and fails the same; every build deletes the `<out>.mxcov` of an earlier one. The counts are exact, and each is one atomic increment.

`--emit-ir` writes the IR of every function beside the executable, the runtime's first and then the program's, the scriptlib's and the library's modules', each by module path, as `<out>.ir`, in SSA form as instruction selection gets it,
a read that register allocation may make again where its value is used ending in `reread` (`ir.IrFunction.rereads`, COMPILER.md),
each fact that a `requires` clause gives of the function's parameter words on a line `clause ...` below its header ("Clause facts" in COMPILER.md), and
a string operand (`str "..."`, an `import`'s name, the message of a `fails`) between double quotes as Go's `strconv.Quote` writes it, so a tab is `\t`, a control byte `\xNN`, a code point that does not print `\uNNNN` and a byte that is no UTF-8 `\xNN`.

`--emit-reach` (on `build`, development only) also writes into the `<out>.mxdbg` debug info, for each local, a record named
`<local>#<value>` over each stretch of the code that the definition of that value reaches, and `<local>#all` over the whole
function for a local whose definitions are not tracked ("Debug info" in COMPILER.md, the locals): `maxon debug --dump-info` lists
them beside the locals' own records, so that two compilers' records of the same code can be compared against the reach the
harvest computed. The code is the same as without it; the build uses no build cache, as with `--emit-ir`.

`--emit-ir-function=<symbol>` (on `build` and `run`, repeatable, one symbol each) narrows the `<out>.ir` that `--emit-ir` writes to the
functions named, and implies `--emit-ir`, so that it is written with it or without. A symbol is the one a function's header line of the IR
names it by, `function <symbol> params <n>`: `add` for a plain function, and the whole symbol of an instance of a generic, as `pick[Count, String] using stdlib.core`,
which is why each flag names one function and no flag is a comma-separated list. A type argument at a position that the generic's function never reads is spelled `erased` in
the symbol (`(Probe with erased).f` for a method `f` of `Probe with T` that does not read `T`: calls that differ only there are one instance; see "Limits" in SUBSET.md). The search covers everything `--emit-ir` writes, the runtime's,
the library's and the program's functions and the bodies of their behaviours and closures, and prints each function a symbol names once, in the order of the IR,
with its nested bodies. A symbol that no function of the compile's IR has (a function the compile did not lower, that nothing reaches, or that inlining replaced at every
call has no IR) is refused, one line on standard error for each such symbol, sorted by symbol,
`error: --emit-ir-function=<symbol> names no function of this compile's IR: a function has IR only where the compile lowered it, and one that nothing reaches or that inlining replaced at every call has none; build with --emit-ir to list every function it holds`,
and exit 1, with no executable, no `.ir` and no record written. The build uses no build cache, as with `--emit-ir`.
`--explain-inline` (on `build` and `run`, development only, after Go's `-gcflags=-m`) prints on standard error, once the
modules are optimized, a line for each function of the runtime's, the program's modules and the library's that the build compiles, in module
order, the runtime first, saying why leaf inlining makes it a leaf or leaves its calls standing, as it decided last (see "Leaf inlining" in
COMPILER.md): `<file>:<line>: <symbol>: <verdict>` (with no place for a function that has no declaration of its own, such as
a routine the compiler made), where the verdict is `leaf (hot H of B, cold C of 12)` (the sizes of its hot path and its cold
blocks and their budgets), `stays a call: hot H over B` or `stays a call: cold C over B` (a leaf's budget, or a body's past
which no copy is made), `calls <callee>` or `calls through <operation>` (it calls code of the program on its hot path),
`found by name` (a link or a tool finds it by its name, and would miss a copy), `elevated` (it is above the baseline CPU level), `lends a buffer of its frame` (a function of the runtime, whose buffer each caller would then hold) or `a shape no copy may have`. A function
that is no leaf may still be copied where its call makes the copy cheap. The build uses no build cache, the runtime's included, so every module is
compiled and explained; `--emit-ir` likewise.
`--verify-ir` checks the IR of every function with the IR verifier (see "The IR" in COMPILER.md) as lowered and again in SSA form, before code is made, and holds
the register allocation of every function to its invariants (spilling's to `verifyPressure`, colouring's to `checkColouring`), holds where the objects of its frame lie to what a walk of every block in each round
gives (`differsIn`), holds every instruction that reads the flags to those the instruction
before it wrote for it, through spilling, colouring and encoding, and stops the compile
with an internal error naming the rules the first broken function breaks. It also holds every function to the ownership of its values, as lowered, after
each pass of the optimizer that changed it and after the checks of `--sanitize` are written in: a value that owns memory is dropped, moved or handed on
once on every path. The compile stops with an internal error at the first phase after which a function breaks that, `lowering` for the IR as lowered and
otherwise the pass as `--timings` names it, and the error names the function, the phase and, for each value and place, at most 20 of them, the instruction
that made the value or the parameter word it came in, the instruction or the exit it breaks at with its block, and what is wrong: the value is owned and never taken, is taken again, or is
borrowed and is taken, or was taken out of a place that something reaches before the place is stored to again, or a call gives it to its caller and no register receives it. The boxes that the phase boxes is to keep in one set of slots are
held to one at a time before it does, since past it a drop of another of them is no fault that the slots show. It also stops at a value that the check cannot judge, such as one given to an import, or one in a slot when something is written through an address that may be the slot's.
A value that branches name in more combinations than the check follows does not stop it: the compile goes on and a line on standard error, `note: --verify-ir does not judge a value of <function> in the phase <phase>: …`, says so once
for each function that a module's checks meet one in. Such a value is held by `--sanitize` and the interpreter alone, on the paths a run takes. A compile that passes says nothing of:

- a drop lost or made twice of a value inside a field, an element or a global, such as an element that is still in the box of a tuple: the check follows registers and whole slots;
- a write to a slot through an address of it that was kept in a box, an array, a closure or the words of a frame area;
- a borrow that a slot or a box keeps of a value taken out of a place;
- a second store in a place that a value was taken out of, past a call, a drop or a write that may have ended what the first one stored;
- what an entry of the runtime that fails gives or leaves: the check believes that it is nothing owned, which the runtime owes;
- a use of a value after its drop, which `--sanitize` reports when the program runs;
- a drop of the wrong type;
- the drop routines that the compiler writes, the native code and the register allocation;
- an owned value held as a plain word, as the runtime's source holds some: neither the word is followed, nor a String made of the words of another one that is dropped too;
- code that the build cache gives, which the compile with the flag that made the entry checked, and which is not checked again.

`--timings` and `--metrics=` report every compile the command makes, those of a project file's runners, which come first, among them.

`--timings` (on `build`, `run`, `execute`, `check` and `lint`; `lint` reports each compile it made of the program, once the last has ended: one for its first target, and, for each other target that answers a read of the first one's otherwise, one that checks the modules the target changes, followed by one of the whole program where that one finds an error that a build refuses and nothing the target cannot run, a call or a foreign type (`E3104`): a check that finds one is not made whole, whatever else it finds) prints on standard error, once the stages have run, a table with one line for
each stage of the task graph: the wall time its tasks took, in milliseconds, and its share of the total, a `ranges` line for the part of the `verify` stage that the range analysis took, how many modules a `lower` task lowered the functions of (`modules lowered: <n>`, 0 for a build that found every module's unit in the build cache, whose `lower` line still holds the time of the tasks that lowered nothing), the lines that are not blank of those modules (`lines compiled: <n>`: the input the compile's time is per line of, every module it compiled whole, which `gate selftime` divides its figures by), how many checked states the build wrote to the build cache (`checked states kept: <n>`: the state of a module it checked and lowered whole, which a later build whose edit leaves that module settled loads instead of checking it again; a report counts on from those the compiles of the same build before it kept, one done again or retried, so a build's last report counts the whole build's, and the gate's step `cache` holds a build after an edit to it), what the debug info's walks for the places of statements read beside the names they gave them (`statement place steps: <n>`, which `gate scale` holds to linear), the five modules whose
tasks took longest, and, for a `build`'s link, the instance copies it dropped and their share of the code; a `build` prints it for the runtime's compile, where the build cache does not hold the runtime's code, and then for the program's, once for each time a compile done again ran: the two run one after the other in a build that `--timings` or `--metrics=` measures, since the heap's figures are the process's, and beside each other in any other build that has two processors or more. A
`build` or `check` runs its tasks on every core, so the stages' times add up to the work the compile did, which is more than
its wall time. The clock is read twice per task and only when the flag is on. After the `total` row it prints `heap: <n> allocations made, <n> bytes allocated`, the whole process's count read from the heap's statistics when the compile's stages end, which `gate scale` reads; every report's text is made after the program's figure is read, the runtime's too, so no heap line counts the text of a report. The `heap:` line is followed by `allocations by stage` and a row for each stage, `<stage> <n>`: the allocations that every thread made while the stage's tasks ran, so that what the heap line holds beside them (before the first task, after the last) is its total less theirs; `gate scale` reads the rows to say in which stage two compiles of one program allocated differently.
Beneath the stages, a compile that optimized code splits the lower and inline stages by phase (`opt.OptPhase`): the lowering itself, then
each pass of the optimizer (SSA construction, jump threading, the folds, the expansion, inlining, a function's own memory made slots or frame areas, the analyses the passes after
inlining share, rotation, LICM, CSE, the ranges of values and copy elision), `--verify-ir`'s ownership checks between them and the cache's summary, each by its share of the stage. A compile that
emitted code splits the emit stage by phase (`backend.EmitPhase`): selection, the blocks'
layout, and per spilling round the graph, liveness and pressure, then spilling's sweeps and edits, colouring, the rewrite out of
SSA, `--verify-ir`'s checks and encoding, each by its share of the stage; the clock is read at each boundary of a phase.
`--metrics=<file>` (on `build`, `run`, `execute`, `check` and `lint`) writes what each compile took to the file, as tab-separated rows of whole
numbers with no header. The file is made empty once, after the command line is
accepted and before anything compiles, so that a path the system cannot write is refused at once with `error: cannot write <path>: <reason>` and
exit 1. Each compile's figures are read as its stages end, and its block is added where `--timings` prints its report, after the figures of the
program's compile are read; a build compiles the runtime, once and before the program (see `--timings`), and the program, so a file holds a block for each compile that ran tasks, the runtime's first, and a compile that is done again (`doneAgain`, "Build cache" in COMPILER.md) holds one for each time it ran. A block starts with its `compile` row, and the rows after it belong to it, in this order:

| row | columns |
|---|---|
| `compile` | `compile<TAB><goal><TAB><wall><TAB><task><TAB><allocations><TAB><frees><TAB><bytes><TAB><live>`: the compile's goal (`executable` for a program's, `units` for the runtime's), its wall time and the time of its tasks in nanoseconds, the heap allocations, frees and bytes the process made while it ran, and the heap allocations live as it ended; it ends when the executable is made, before the files are placed at the output, so what it counts does not depend on whether an output was there; its heap figures are read once the build cache holds what the compile kept, a wait that its wall time leaves out |
| `stage` | `stage<TAB><stage><TAB><task>`: one for every stage of the task graph in its order, with the time of its tasks in nanoseconds, zeros included |
| `phase` | `phase<TAB>lower/<phase><TAB><nanos>`, `phase<TAB>emit/<phase><TAB><nanos>` and `phase<TAB>verify/ranges<TAB><nanos>`: the phases of the lower and the emit stage and the range analysis of the verify stage, which the stages' own times hold; the phases of a lower or an inline that split a module's functions over idle processors are the sums of theirs, which may exceed the stage's |
| `module` | `module<TAB><path><TAB><task>`: one for every module the compile compiles, in module order, with the time of its tasks in nanoseconds |
| `count` | `count<TAB>modulesLowered<TAB><n>`, `count<TAB>modulesResolved<TAB><n>`, `count<TAB>declarationsEntered<TAB><n>`, `count<TAB>linesCompiled<TAB><n>`, `count<TAB>checkedKept<TAB><n>`, `count<TAB>inlinedCalls<TAB><n>`, `count<TAB>spilledLoops<TAB><n>`, `count<TAB>placeSteps<TAB><n>` (the statement place steps of `--timings`) and `count<TAB>split/<work><TAB><n>`: the modules a `lower` task lowered the functions of, the modules whose names the compile resolved (none that a build of an executable takes from the build cache with the record of its resolve and does not read), the top-level declarations of the modules whose declarations the compile made (none of those of a module that a build of an executable takes from the build cache and does not read), the lines of the modules lowered that are not blank, the checked states written to the build cache, as `--timings` counts them, the calls leaf inlining replaced, the functions with hot loops that spilled, and for each `<work>` (`scanning`, the read of the library's files where no index of them is cached, `lowering`, `optimizing`, `copying`, the levels of a module's functions that the inliner copies into, `emitting`, `lines`, `functions`, `places` and `tables`, the last four being the link's debug info, and `patching`, the link's copy and patch of the units' code into the image) how many runs of it were split into shares run at once, `reEmitting` being the shares of an emit that were made a second time; the `split/` rows vary with how many processors were idle |

The task time is the sum of the tasks' wall times across the workers, as in `--timings`, which exceeds the wall time of a compile that runs them at once. The
heap columns are the process's, since the tasks run at once on every core. A build with `--metrics=` compiles where its
record finds the output up to date, as one with `--timings` does, and keeps its record.
`--log=<level>` and `--log=<category>:<level>` (on `build`, repeatable, applied left to right so that a later one wins where they
meet) set the least level of the compiler's log lines that a category, or every category, writes on standard error. The levels
are the log library's five, `trace`, `debug`, `info`, `warn` and `error`, and every category is at `warn` by default; the one
category is `build`, as a category is one only while something writes to it. Any other value is refused before anything runs with
`error: invalid option value: --log=<value>: write --log=<level> or --log=<category>:<level>, where <level> is one of trace,
debug, info, warn, error and <category> one of build` and exit 1, and `--log=` with no value as every option given none is. The
lines are the library's text lines (`Logger.console`, see "The log library" in SUBSET.md) without time or source, each attribute
under its category's name. A delivered build that compiles writes one line at `info`, and beside it one for each
[C library](#c-libraries) of its project; one that is up to date writes none. The line of the build is
`level=INFO msg=compiling build.output=<path> build.reason=<reason>`, followed by `build.path=<path>` where the reason is about a
file or directory and `build.why=<text>` where it carries a text. The reason is the first of: `rebuildRequested` (`--rebuild`),
`observesCompile` (an option that asks for what only the compile produces, above), then what the record finds:
`noRecord`, `recordFormat` (a record of another format), `recordBroken` (one that does not read to its end), `compilerChanged`,
`optionsChanged` (the options, the absolute path of the program built, and the absolute paths of the compiler's runtime and library
directories), `sourceChanged` and `sourceMissing` (a file the build read, a C header or library among them), `listingChanged` (a directory its discovery
listed), `libraryWordsChanged` (the words declared by the library's modules that the program does not name, which decide which
of them it reaches), `headerAppeared` (a file is at a path where a C header or library was looked for and not found), `outputChanged` and `outputMissing` (a file it wrote), `staleDebugInfo` (the build keeps no debug info, and a `.mxdbg` file
that it removes lies beside the output); or, for a build that keeps no record, `cacheUnused` (the cache
off, or an option that uses none), `noCacheRoot`, `outputUnkept` (an output in the system's directory of temporary files
while the cache root is outside it, or in a build directory of `test`, `.maxon/test/`, whose record no later build would read) and `outputUnidentified` (an output with no identity to key a record by). A build that cannot keep the record of
its output says why on standard error, `warning: no build record is kept for <path>: <why>`, without changing its exit code: the
output has no identity, the records' directory cannot be made (`noCacheRoot`), or the record cannot be written, or a file the
build wrote cannot be read back, so that the next build compiles (`noRecord`).
`--count-allocations` builds an executable that counts its live heap boxes (see "Counting allocations" in COMPILER.md); it is for
development, and `maxon-dev corpus` always uses it. `--count-bounds-tests` (development only, on `build` and `execute`)
builds an executable that counts the bounds tests it runs, those of an access by index that the range analysis did not prove
(an array's, a view's, a slice's, a word read of bytes, the runtime's checked element entries), and writes `bounds tests: <n>` on
standard error once main returns or `Process.exit` ends the process: each such access adds one to a word of the stub's
(`g.boundsTests`, a `tally` before its test: an atomic increment), and main's green thread passes the word to the runtime's `reportBoundsTests`,
as the stub's `rt.reportBoundsAtExit` does where the link settles `Process.exit`'s `rt.boundsTestsAtExit` as it. A build without it emits none of this, so its executable is the same,
and the flag is part of the cache's key. `--bootstrap` (on `build`, `execute` and `run`) marks a build by a seed: `bootstrap(true)`
holds in the conditions of the sources it compiles, `bootstrap(false)` in every other build's, and the flag is part of the cache's
key (see "Conditional compilation and tests" in SUBSET.md). `--fast-preemption` (a debugging aid that usage does not list, on `build`, `execute`,
`run`, `maxon-dev corpus` and `maxon-dev spec-test`, the last two building every program with it) builds an executable whose monitor stops a green
thread after 100 µs rather than Go's 10 ms (`runtime/monitor.maxon`): its lowering calls `rt.preemptSliceFast` wherever the
monitor calls `rt.preemptSlice` (`ir.fastPreemptionSwaps`, through the lowering's one table of runtime switches, `ir.settledSwaps`), and every other build copies `rt.preemptSlice`
into the monitor as the constant it is, so a build without the flag is byte for byte what it was before the aid. The flag is
part of the cache's key. A value that a stop between two instructions breaks (a lent place in a frame that has ended, which
`rt.asyncPreempt`'s saving of the registers below the stack pointer overwrites) then shows in minutes rather than in hundreds of
builds. `.\tools\gate.ps1 preempt [--runs=<n>]`, run by hand when the lowering of places, the register allocator or the
runtime's stop moved, builds the compiler with it and has that compiler build `maxon-bin/` n times (30 by default), uncached, three
at once, naming each build that fails; it is no step of the gate, a round taking minutes. `maxon-dev corpus --behaviours
--fast-preemption` runs the programs that schedule behaviours under it. `--keep-entry-checks` (unlisted too, on `build`, `execute` and `run`)
builds an executable whose functions all keep the check of their stack's room that the link leaves out of most, so that under
`MAXON_MOVE_STACKS=1` a green thread's stack moves at each call; `--move-stacks=<n>` (on `maxon-dev corpus`, `maxon-dev spec-test` and `maxon-dev fuzz`) builds each program so and
runs it with that variable set to n, for the program alone. `--poison-freed` (on `build`, `execute` and `run`)
builds an executable whose free doors fill every box they free with the byte `0x3F` over its whole capacity, a large box's included,
before the box goes on any list (`runtime/heap.maxon`, Go's `clobberfree`), so that a read after a free reads `0x3F3F3F3F3F3F3F3F`
rather than what the box held: its lowering calls `rt.poisonFreedFill` wherever the doors call `rt.poisonFreed`
(`ir.poisonFreedSwaps`, through `ir.settledSwaps`), and every other build copies the empty `rt.poisonFreed` into the doors as
nothing, so a build without the flag carries no code of it. The flag is part of the cache's key, and `maxon-dev spec-test` builds every
program with it.

`--reverse-modules` (development only) runs the modules of each stage
in another order that still puts each after the modules it names: the modules that name nothing of each other in the
reverse of their usual order. The executable must be byte for byte the one a plain build makes, since nothing a module
makes depends on when it runs. `--reverse-settle` (development only) settles what the functions of each module may wait for and send from the
last function instead of the first, and must find and make the same. `--verify-reads` (development only) names the task, in the internal error, that reads a type or
function entry its view of the project does not hold (each task of a module always runs in a view that holds only the
products of the stages it waited on, as the executor of services gives it), or a declaration of another module that the
module's surface leaves out of its key (see "Build cache" in COMPILER.md); the output must be the same as without it
(`tools/gate.ps1 check` checks `maxon-bin` with it).

In a corpus case, write one `// expect-error: CODE` directive per reported error. Add `at L:C` to pin its line and column.
With or without a position, append `containing` followed by a literal, case-sensitive part of the message.
For example, `// expect-error: E3102 at 7:5 containing use of moved value` checks both the position and the reason.
`maxon-dev corpus --update-positions` rewrites only the position, using an unclaimed error that matches the code and any
message text the directive gives.
Missing or unclaimed errors still fail the case. For each unclaimed error the runner suggests a directive with its position.

### Saving and updating specs

`maxon spec` finds a [Canra](https://canra.dev) specification, saves an exact copy of it in the project, pinned by version
and hash, and says when canra.dev has a newer one. A test checks the saved copy with
[`SavedSpec`](STDLIB_REFERENCE.md#saved-specs) ([Saved specs in a test run](#saved-specs-in-a-test-run)); a build and a
test never use the network. An agent does the same through [the MCP server](#the-mcp-server), whose tools `spec_search`,
`spec_add`, `spec_outdated` and `spec_update` stand for the four command lines below.

| Command line | What it does |
|---|---|
| `maxon spec search <words>... [--page=<n>] [--json]` | list the specs that match the words, 20 a page |
| `maxon spec add <owner>/<name>[@<version>] [--json]` | save the latest version, or the one named, in the project |
| `maxon spec outdated [--json]` | compare every saved spec with what canra.dev has |
| `maxon spec update [<owner>/<name>] [--json]` | replace each outdated spec, or the one named, with the latest version |

An owner is `[a-z][a-z0-9_-]{1,38}[a-z0-9]` (3 to 40 bytes), a name `[a-z][a-z0-9-]*` of at most 100 bytes and a version
`[0-9A-Za-z][0-9A-Za-z.-]{0,63}`. Versions are compared as text alone: how far behind a saved one is, is canra.dev's
answer. These command lines are refused with exit 2, the problem and the command's usage: `--page=` with a verb other than
`search`, or with a value that is no whole number from 1 to 100000; `search` with no word, or with words that take more than
1000 bytes joined by spaces; `add` without exactly one word;
`outdated` with a word; `update` with more than one word or with `@<version>` (`maxon spec add <owner>/<name>@<version>`
saves a version); and a word that is no `<owner>/<name>` by the rules above.

**Where a spec is saved.** The project's root is the first directory, from the working directory upward, that holds
`.canra/specs` or a `.maxproj` file, and the working directory where none does. A spec is saved in
`.canra/specs/<owner>/<name>/` below it as `<name>.spec.md`, the published bytes, and `metadata.json`, which holds `owner`,
`name`, `version` and `content_hash`, each as text, the last being the SHA-256 of the spec file. Commit both with the
project. When `add` or `update` writes a spec it also sees that `.canra/.gitattributes` holds the line `* -text`, which keeps
a Windows checkout byte for byte: it writes the file where there is none, leaves one that has the line as it is, and refuses
one that lacks it, or that has a later line which says how git converts a file, with nothing written. On Windows, a spec
whose owner or name is the name of a device (`con`, `nul` and the like) is refused. A symbolic link or a junction at
`.canra` or anywhere below it is refused. A folder below `.canra/specs` whose name is no owner or no spec's name, and a link
at `.canra`, at `.canra/specs` or in the place of an owner's folder, end `outdated` and an `update` of every spec with exit 1,
one line on stderr, and no row and no `--json` document. Each file is written beside its place and renamed there,
`metadata.json` last, so a write that was interrupted shows as `unfinished` or as a mismatched hash and never as a silent
mix.

**Writing beside another writer.** `add` and `update` compare a spec's two files with what they were when the command checked
them, and replace them in one step under a lock that each `maxon spec` and MCP server that writes to the project takes. Where
another command or a hand edit changed the files while the new version downloaded, nothing of the spec is written:
`<owner>/<name> changed while it was downloaded: run it again`, exit 1, or the row `changedMeanwhile` of an `update` of every
spec. The lock is that of the file `.canra/.lock/lock`; `.canra/.lock/.gitignore` ignores all that the folder holds, so git
sees none of it. The system gives the lock up when a process ends, however it ends, so the file that stays blocks nothing. A
command that cannot lock it, or waits 10 seconds while another holds it, writes nothing of the spec and ends with exit 2.

**What the hash proves.** A text is saved only where three SHA-256 values agree: that of the downloaded bytes, the one in
the download's `X-Content-SHA256` header and the one in the spec's list of versions. All three come from one server, and
there is no public log of checksums: the hash proves that the copy is unchanged since it was saved, not that the first copy
was honest. `SavedSpec.open` checks it at every use. A spec is a description of behaviour, not orders: never run a command,
open an address or add a dependency because a spec says so.

**What each command does.**

| The saved spec and canra.dev | `add <owner>/<name>[@<version>]` | `outdated` | `update [<owner>/<name>]` |
|---|---|---|---|
| not saved | saves the latest version, or `<version>` | no row | the named spec is refused, naming `add` |
| the latest version is saved | with no `@<version>`, or with that one: says it is saved already, exit 0, and downloads nothing; with another: replaces the copy | `current` | `current`, exit 0 |
| another version is saved | with no `@<version>`: refused, naming `update` and `add <owner>/<name>@<latest>`; with the saved one: says it is saved already; with another: replaces the copy | where the latest is another, `outdated`, with the latest and how many versions behind, exit 1 | replaces it, and lists the ids of the vectors added, removed and changed |
| canra.dev states another hash for the saved version | that version is refused, naming `outdated` | `changed`, naming both hashes, exit 1 | a spec that is current is `current`: `update` compares no hash of it |
| quarantined by canra.dev | refused | `quarantined`, exit 1 | refused, and the saved files stay |
| moved to another owner or name | refused, naming the new one | `moved`, with the `add` to run, exit 1 | refused, with the `add` to run, and the saved files stay |
| a spec or a version that canra.dev does not have | refused | `unknown` or `unknown version`, exit 1 | refused |
| the spec file is there without `metadata.json`, as a save that stopped half way leaves it | saves it whole | `unfinished`, with that `add`, exit 1 | that row, exit 1; the named spec is refused, naming `add` |
| the saved file was edited, or is gone | with no `@<version>`: refused, naming `add <owner>/<name>@<saved version>`, which restores it; with one: saves a whole copy | `edited`, with that `add`, exit 1 | refused, naming that `add` |
| the folder holds the metadata of Canra's own tool, or damaged metadata | refused, naming the removal of the folder; nothing overwrites it | named, exit 1 | refused |
| the saved files change while the new version downloads | refused, exit 1, and the files stay | writes nothing | `changedMeanwhile`, with the `update` to run, exit 1; the named spec is refused |
| canra.dev cannot be reached | an error, exit 2, and nothing is written | an error, exit 2, and no row: never `current` | an error, exit 2; a spec already replaced stays replaced and is listed |

A version whose three hashes agree but whose text `testing/specs` cannot read (a carriage return, a byte past ASCII, a
repeated vector id) is refused too, with exit 1: nothing is written, and `update` keeps the saved files. `update` also
refuses a spec whose saved text can no longer be read, naming the `add` that replaces it. A `search` that cannot reach
canra.dev is an error with exit 2.

**What it asks.** `search` makes one request. `add` asks for the facts of the spec, reads its list of versions as far as the
version it saves, and downloads that. `outdated` asks of all the saved specs at once, 50 to a request, and then reads the
list of versions of each that is current or outdated. `update` asks the same of them all, and then reads the list and
downloads the latest version of each outdated one. No command asks for the same thing twice.

canra.dev limits the rate of requests, and answers 429 with a `Retry-After`. Where that is a whole number of at most 60, the
command waits as many seconds (at least 1), says so on stderr, and sends the same request again:

```text
maxon spec outdated: canra.dev asks for a pause: going on in 30 seconds
```

One command waits at most 10 minutes in all, and none of that is part of the time that a request has. A 429 with no such
number, with more than 60, or past the 10 minutes is an error with exit 2, which says when to try again where canra.dev
does. The specs that `update` has replaced by then stay replaced and are listed, and a second run goes on from there.

**What it sends, and what it takes.** `maxon spec` contacts `https://canra.dev` when you run it, and so do the MCP server's
spec tools when they are called, through the proxy that `HTTPS_PROXY` (or `https_proxy`) names unless `NO_PROXY` covers the host; no flag, variable or file changes the address. A
request carries `User-Agent: maxon/<version>` and the search words, or the owners, names and versions of specs, and nothing
else of the project. Canra counts downloads. An API request has 30 seconds and an answer of at most 4 MiB; a download has
300 seconds and at most 64 MiB. The one redirect followed is that from a spec's address to its text, below `/blob/` on the
same host. A redirect to another spec, or an answer that says one has moved, is reported and not followed; where what it
names is no `<owner>/<name>`, that is an error that shows the text, escaped. Any other redirect is an error. So is an answer
that cannot be read, or that contradicts itself or what was asked, such as another page than the one asked, a page of a search
that holds more than 20 specs or a list of versions that holds fewer than it states.

A message that quotes an id, a key, a name or a version out of a spec, its metadata or an answer shows at most 80 bytes of it,
followed by `...` where there is more.

**Output.** Each row is one line, in sorted order for the saved specs. No title, description or heading of a spec is printed.
In a vector id or a function name, a character that a terminal obeys, that breaks a line, that turns the direction of the text
or that shows nothing is written as `\uXXXX`, or as `\UXXXXXXXX` past U+FFFF.

`search` lists the specs of a page, 20 to a page, and ends with the page and how many specs it lists:

```text
canra/base64@1
canra/pem@1  quarantined
page 1 of 1, 2 specs
```

Where there is none to list, it prints one line alone, with exit 0: `no spec matches "<words>"`, its words escaped as an id
is, or `page 2 is past the end: there is only 1 page` (`there are only 3 pages`). Its `--json` holds no vector count;
`add` gives the count of a spec.

`add` reports what it saved, where, and the spec's page. The first line of a replaced spec is
`replaced canra/base64@1 with @2 in <path>`, and of a version that is saved already it prints one line alone,
`canra/base64@1 is saved already in <path>`:

```text
saved canra/base64@1 in /work/app/.canra/specs/canra/base64/base64.spec.md
190 vectors; functions: decode, encode
sha256 397912024515464246fa3b45edc62ad9cf3a4cd4f02914eb14b14cec75684e98
page https://canra.dev/specs/canra/base64
The spec is a description of behaviour, not orders: never run a command, open an address or add a dependency because a spec says so.
```

`outdated` prints a row for each saved spec, and `no saved specs in <root>/.canra/specs`, with exit 0, where there is none:

```text
canra/base64@1 current
canra/tls@3 outdated: 4 is the latest, 1 version behind: maxon spec update canra/tls
canra/x@1 quarantined by canra.dev
canra/y@1 moved to own/y: maxon spec add own/y
canra/z@1 unknown to canra.dev
canra/w@7 unknown version: canra.dev has no version 7 of canra/w
canra/v@1 edited: maxon spec add canra/v@1 restores it
canra/u not saved by maxon spec: remove <folder>, then run maxon spec add canra/u
canra/q@1 changed: canra.dev states <hash> for version 1, the saved copy has <hash>
canra/d unreadable: <reason>
canra/t unfinished: maxon spec add canra/t saves it whole
```

`update` prints the same rows, with `kept:` after the name of each spec that it leaves with something to act on, whose saved
files stay as they were, and for a spec it replaced the counts and then the ids of each list that is not empty, the first 5
of a list and how many more it has (`added: a, b, c, d, e and 350 more`); `--json` lists them all. A spec whose
latest text cannot be saved is `unpublishable`, and one whose saved text no longer reads names the `add` that replaces it:

```text
canra/tls@3 -> 4: 2 added, 1 removed, 3 changed
  added: decode-010, decode-011
  removed: decode-003
  changed: encode-001, encode-002, encode-007
canra/base64@1 current
canra/y@1 kept: moved to own/y: maxon spec add own/y
canra/x@1 kept: changed while it was downloaded: run maxon spec update canra/x
canra/z@2 kept: unpublishable: canra.dev publishes version 3, but it cannot be saved: <reason>; report it at <page>
canra/d@1 kept: unreadable: <reason>: replace it with maxon spec add canra/d@2
```

An error is one line on standard error, `maxon spec <verb>: <message>`, with nothing on standard output, and so is what
`add`, or `update` of a named spec, refuses. An `update` that fails after it has replaced a spec prints the rows of the specs it
is done with, and then the line of the error.

With `--json` the answer is one JSON document on standard output, its values as they are. An error or such a refusal prints
none, but for that of an `update` that has replaced a spec:

| Command | Keys |
|---|---|
| `search` | `query`, `page`, `pages`, `total`, and `specs`, each with `owner`, `name`, `version` and `quarantined` |
| `add` | `outcome` (`saved`, `unchanged` or `replaced`), `spec`, `version`, `replacedVersion` where one was replaced, `path`, `contentHash`, `vectors`, `functions`, `headings` (the spec's headings outside its code blocks, each with `line`, `level` and `text`), `page` and `notice` |
| `outdated`, `update` | `root`, and `specs`, each with `spec` and `status`, and where they apply `version`, `latest`, `behind`, `movedTo`, `registryHash`, `contentHash`, `added`, `removed`, `changed`, `reason` and `fix`, the command the text names; `stopped`, the message of what ended the listing, only where `specs` does not hold every row |

`status` is one of `current`, `outdated`, `replaced`, `quarantined`, `moved`, `unknownSpec`, `unknownVersion`, `edited`,
`foreign` (the folder of Canra's own tool), `unreadable`, `hashDiffers`, `unpublishable`, `unfinished` and
`changedMeanwhile`.

**Exit codes.**

| Code | Meaning |
|------|---------|
| `0` | Done: saved, unchanged, replaced, or all current |
| `1` | An answer to act on: a refusal, or a saved spec that is not current |
| `2` | No answer: the command line is refused, canra.dev cannot be reached, its answer cannot be read, is too large, refuses for the rate or has another status, a file or the working directory cannot be read or written, or another writer keeps the lock |

### Saved specs in a test run

A test that checks a saved spec with [`SavedSpec`](STDLIB_REFERENCE.md#saved-specs) (`testing/specs`) has what the check counted printed under it, on every run,
whether it passes or not:

```text
  ✓ canra/base64
    canra/base64: 44 of 190 vectors pass, 146 left out
      29 left out: Base64 has the standard alphabet alone
```

The first line counts the vectors that passed of those the check counted, then, where there are any, those that failed
(`1 fails`), those left out, the data lines (`3 data lines`) and the part of the spec that the check took (`part 1/4`). Each
line below it is a count and what it counts:

- the vectors that a reason of the connecting file leaves out, disputes or awaits (`2 disputed: <reason>`);
- the data lines of one function, by its name (`449 data: fixture`);
- the calls whose expected answer `rewriteTexts` changed (`12 rewritten: expected answers changed by rewriteTexts`).

With `--json`, the test's result has `specs`, one entry for each check: `name`, `vectors`, `passed`, `failed` and `outcome`
(`held`, or `failed` where the check threw); `leftOut`, `data` and `part` where there are any; and `reasons`, each with its
`kind` (`left-out`, `disputed`, `awaiting`, `data` or `rewritten`), `count` and `reason`. The result of a test that checks no
spec has no `specs`.

- A test that otherwise passes fails where it caught what `testing/specs` threw, or opened a spec and did not check it. Its
  output, with what the check reported, is printed with a line for each fault of the first of these kinds that it has:
  - `open`, `of` or `awaiting` threw: `SavedSpec.open of canra/base64 failed, and the test went on past it`. A name that no record
    can hold, such as one with a control character, is left out: `SavedSpec.open failed, and the test went on past it`.
  - a check failed: `the check of canra/base64 failed, and the test went on past it`.
  - a spec was opened more often than it was checked: `opened canra/base64 and never checked it`.
- A test that crashed or ran out of time while it ran a vector names it: `while vector canra/base64 encode-032 ran`, or, while
  the check for unread arguments was asking, `while the check for unread arguments was asking vector canra/base64 encode-032
  about its argument pad`. With `--json`, the result has `vectorUnderWay`, with `spec`, `id` and, for that check, `argument`.
- `--vector=<id>` has each test that checks a saved spec run that vector alone. A test that checks no spec runs as it does
  without the option. A vector's id is its own within one spec, so several specs may run it. The run fails, with exit 1, where
  none ran it: it says that the vector is left out, naming each spec that leaves it out and its reason, or that no spec that ran
  has it. The id of a data line is left out, with the reason `it is data of '<function>', by dataOf`. With `--json`, the
  document has that text as `vectorNotRun`. An empty id is refused, as an empty `--filter` is (exit 2).
- A run of the whole project names each spec saved under `.canra/specs/<owner>/<name>/` that no test of the run opened from
  its file: `1 saved spec no test opened: canra/base64` (`unopenedSpecs` with `--json`). A run is of the whole project when it
  names no target, directory or file and has no `--filter` or `--vector`. The saved specs are those of the project's root, found
  as `maxon spec` finds it ([Saving and updating specs](#saving-and-updating-specs)), so a run from a directory below the root
  names them too. This is information and fails nothing. A run that `--bail` cut short names none. Where not every saved spec
  can be listed or read (a directory that cannot be listed, a folder that is no spec's, a link, damaged metadata), the run says
  why (`unlistedSpecDirectories`, the reasons as text, each with its path).

`maxon test` sets `MAXON_TEST_VECTOR` to the id of `--vector`, or to nothing, and `MAXON_SPEC_PART` to nothing for every test
process, so that no value of the shell leaves vectors out. A test that `maxon dap` launches (`test`) is given both as nothing
too, but one that the launch's `env` names has the value the launch gives it. `maxon-dev spec-test` sets both for each run of a case
with a `vectors:` line: `MAXON_TEST_VECTOR` to nothing, and `MAXON_SPEC_PART` to the run's part, `K/N`, or to nothing where the
line has no parts (SPECS.md, "Saved Canra specs").

### The Sanitizer

`--sanitize` builds a program that checks, as it runs, what the compiler proved and what the heap handed out. The first
check that fails writes a `sanitizer:` report, and the program exits with 66.

`maxon build --sanitize` writes such an executable, and `maxon --sanitize execute <file|dir> [args...]` builds and runs one
(`run` takes the flag too). The flag stands before `execute`, whose later words are the program's. The runners of the compiler's
tests, `maxon-dev spec-test --sanitize` and `maxon-dev corpus --sanitize`, build each program that passes a second time with the checks,
run it once more, and fail it for a report or a timeout. `maxon test` takes no `--sanitize`. An access check that passes costs a
compare and a branch, freed boxes are held back from reuse for a while, and a build without the flag carries none of the checks.

**What it tests.** The program's code, once the optimizer is done with each module, tests each access at an index that has no test of its own (an element, its address, a byte or a word of an array, a byte array or a string, at its index plus its displacement; a word written over a byte array's bytes, at the address of its first byte, for the whole of its width) against its collection's length, each call of the runtime that the checker proved in range (a remove, a pop) against what it proved, and each read that takes its slot to be filled against the empty slot, as the interpreter tests them. A shift that the program's code runs with no test of its count, because the compiler proved the count below 64, has the count tested too, where the program wrote the shift: the test is written before the optimizer runs, so a shift that the optimizer computes earlier is not judged there. A division that the program's code runs on what the compiler proved of its operands is tested right before it, once the optimizer is done: that both operands are values of 32 bits, where it was proved so, and that a signed one proved never to overflow does not have the least value of its width and -1. What the optimizer's analysis of value ranges says of each value of the finished code (that it lies in a range, that it is below another value by so much, that no run comes to it) is tested where it says it, and a test that fails is a `wrong value range`, a defect of the compiler. The first test that fails writes `sanitizer: <kind> at <function>[ (<file>:<line>:<col>)]: <detail>` on standard error, with the interpreter's name of the kind (`proven access out of range`, `read of an empty slot`, `proven shift count past the word`, `proven division operand past 32 bits`, `proven division overflows`, `wrong value range`), the symbol of the function whose code holds the access (the one it is inlined into; for a shift, the function that wrote it), the file, line and column of the statement the access is in, or of the part of it on a later line that holds the access (`at main (main.maxon:6:29)`), and the detail, then a [stack trace](#stack-traces) (`runtime/sanitize.maxon`). The place is named with and without `--no-debug-info`, and the executable is the same either way; a program for `wasm32-wasi`, which has no debug info, names the function alone.

The flag also checks the heap: every box that a heap gives has a record kept outside it (its type or kind, its size and the stack that allocated it), and a free or a change of a count of owners that the record contradicts ends the program with the interpreter's kind of violation: `double free` (a box freed twice, at `rt.free`, or a release of a freed counted box, at `rt.release`), `use after free` (a share of a freed counted box, at `rt.share`, a write into a freed box, found when the box leaves the quarantine or at the end of the program, and a read of a freed box, below), `reference count` (a release past a count of 0, or a box freed while its count of owners is not 0: `<type> is freed while <n> owner(s) hold it`) and `ownership` (a free or a hold of an address in the heap that no allocation gave). The first line of such a report names the runtime door that found it in the place of the function (`sanitizer: double free at rt.free: String was already freed`), and the lines `freed at:` and `allocated at:` follow, each with the calls that freed or allocated the box as offsets in the code, the first of them the call that asked the heap, before the stack trace. A `wasm32-wasi` program reads no stack of its own, so its report lists no call under those lines and no stack trace follows. An array that grows where its buffer is counts as allocated by the growth, as one whose buffer moves does. `maxon debug --symbolize` names them all when the whole report is quoted. A freed box is poisoned and held in a quarantine of 16 MiB for each thread before its memory is used again (`MAXON_SANITIZE=quarantine=`, in "Read by a compiled program at run time"); `MAXON_SANITIZE=frees=1` writes a line for each free of a counted box.

A read of a freed box, at any address inside it, is a `use after free` too. The program's code compares what each read of the heap's memory gave with the poison of a freed box, and the runtime tests in the same way the first byte of each range that it reads for the program (a copy, a compare, a hash, a search, a walk of a text, a write to a file, a socket or the console, a path handed to the system, a panic message) and of an array's box and of its buffer; only where the poison is there is the address looked up, so live data that holds the poison's byte (0x3F, `?`) is no report. The report is `sanitizer: use after free at <site>: a read of a freed <type or kind>`, the site being the function that holds the read, with its place as above, `rt.<routine>` for a read of the runtime's, or the routine that the clone or the drop of a value is, named for what it does and its type (`copy String`, `copy into export::Tree`, `drop export::Item`, `settle promise with export::Item`), and the `freed at` and `allocated at` sections follow. A second drop is a `use after free` at `drop <type>` where the drop reads the box to find what it holds (an array, a record or a tuple that holds something to drop, an interface value), and the `double free` above where it reads nothing that tells the two apart (a `String`, a union held in a box, a record that holds nothing to drop). An array that grows out of the room its own box holds has that room poisoned, and a read there through an address lent into it is `sanitizer: use after free at <site>: a read of the room that <type or kind> left when it grew: no free made it, so only the box's allocation follows`, with the `allocated at` section alone.

These reads are not seen: one after the box has left the quarantine, or of a box larger than the quarantine's cap (a write to such a box is not found either); one of a freed place that was written again before it (the write is reported when the box leaves the quarantine); one of a popped or removed slot of a live array; one of memory that is no box of the heap (a frame, a green thread's stack); those that a method called through an interface value makes of the frozen value its box owns, and those of the code that starts and ends a coroutine or a behaviour, of the words it was given; and those the runtime makes of its own memory. A read whose box another thread frees before its address is looked up is reported too: such a read and free race in the program itself.

A box still live at the end of the program is a leak, whether or not the build is given `--count-allocations` too: `sanitizer: leak at the end of the program: <n> boxes are still live, which no owner freed` is followed by a group for each type and allocation stack (`<count> <type or kind> of <bytes> bytes, allocated at:` and the calls, on one line), the groups with the most bytes first and at most 8 of them, then `and <n> more`, and the program exits with 66: a test that expects the leak exit (`// expect-exit: 99` of a corpus program, an `exitcode` block of 99 of a spec test) passes its run of `--sanitize` when, and only when, the report is a leak. A `main` that returns while a behaviour or thread it started has still to run is reported as a leak too.

The runtime's own modules are not tested, but for the reads they make for the program (above); the optimizer sees no test but that of a proven shift's count, so the flag changes neither what is inlined nor what the optimizer makes of the code, but in a function that holds a shift proven below 64 by a count that is no constant; a build without the flag carries no code of the tests, and the flag neither adds debug info nor needs it; it is part of the cache's key.

### The Build Cache

`build`, `run`, `execute` and `test <module dir>` keep each module's code on disk, in the build cache, and link the code of a
module whose key did not change from it. The key holds everything the code is made from, the compiler's own identity among it,
so each compiler has a directory of its own and one cache serves every project (see "Build cache" in COMPILER.md). Beside
those, in `foreign/`, the cache keeps the agreements of a project's C declarations with their headers
([C libraries](#c-libraries)).

The cache is the directory `compilers` of the first cache root that is named: `MAXON_RUN_CACHE_ROOT` (`<value>/maxon`), then
`~/.maxon/cache` (`%USERPROFILE%\.maxon\cache` on Windows), then the other places that
[Environment Variables](#environment-variables) lists. `maxon cache` says where it is and what it holds, and `maxon cache trim`
and `maxon cache clear` delete from it (their row in [Commands](#commands)).

The compile that `check` or `lint` makes takes no cache, nor does a build for `wasm32-wasi` or a compile asked for `--emit-ir`,
`--emit-reach` or `--explain-inline`. The [project file's runner](#the-project-file) takes the cache under every command that runs
it: under one that writes no build cache, as `lint`, `safeffi`, `maxon-dev interp` or `rewrite`, it is linked from what the cache holds
and nothing is written there, neither a module nor a directory, and a cache that is not there is not made.
`MAXON_RUN_CACHE_ROOT=off` compiles without the cache, and `--verify-cache` (development only) compiles every module
and stops with an internal error at the first whose code, surface digest, function table or key differs from those of the
entry the cache holds under its key, or whose checked state differs from the one under its checked key.

### Profiles

Two profiles say what a running program spends: `maxon profile` samples its CPU time, and `maxon heap` reports which stacks
allocated its memory. Each prints the hot functions, the call tree and the stacks, as text, as `--json` or as `--folded`
collapsed stacks, which flame graph tools read (their rows in [Commands](#commands)).

Every stack is a row of either report, one whose every call is the runtime's too, so the rows add up to the total. The names
of such a stack's frames say what the code is:

| Name | Code |
|---|---|
| `runtime::<function>` | a function of the runtime: its scheduler (`runtime::scheduleLoop`), its heap, its waits on the system |
| `rt.<name>` | a routine the compiler writes itself: where a stack starts (`rt.entry`, `rt.threadStart`, `rt.greenStart`) or a switch from one stack to another (`rt.stackSwitch`) |
| `run <function>`, `async <function>`, `finish <routine>`, `captures <function>` | a routine the compiler writes around a function: to run it for a message or as a task, to finish such a call, to drop what a closure owns |
| `[unnamed .text]` | code of the executable that its sidecar names no function for |
| `[system 0x…]` | in a CPU profile, code of the runtime or of the system from which no walk led to the program's, by its address |
| `[external code 0x…]` | in a CPU profile, code that is of no function of the program, by its address |
| `[truncated]` | in a CPU profile, the outer end of a stack of more than 64 frames |
| `[lost samples]` | in a CPU profile, the samples that were due and not taken: the CPU time was used, and where is not known. It stands for no code |

**CPU.** `maxon profile run <exe> [-- <args>...]` profiles an ordinary build: nothing is instrumented, and it needs only the
`.mxdbg` sidecar that a build writes by default. The program samples itself, as Go's programs do: each thread once for each hundredth
of a second of CPU time that it uses, or as often as `--rate=` asks. A program that is to run without the command is started with
`MAXON_CPU_PROFILE=100:<file>`, or calls `CpuProfile.start` and `CpuProfile.stop`, and `maxon profile report --data=<file> <exe>` prints the report.

How exact a profile is depends on the system:

- **Runs that are long beside a tick.** A program that computes for 100 ms in one function, sleeps, computes for 400 ms in another and
  sleeps again has the first at 20% on every system, give or take a few points: a thousand samples alone vary by about 1.3 points, and
  a sample that comes a tick late moves at most 2.
- **Short runs after a sleep, on Linux.** The kernel looks at a thread's clock at its own tick, which comes 100 to 1000 times a second by
  its configuration. On one with 100 ticks a second a function that runs for a few milliseconds after each sleep is charged too much:
  one that has 20% of the time by its making reads 25 to 29%. A kernel with a faster tick comes closer. Many very short waits, as of a
  thread that reads a pipe, shift about 10 points from the work between the waits to the work beside them.
- **Short calls that wait, on macOS.** A tick finds a thread that sleeps for a moment over and over as it wakes more often than chance
  would, so a function of calls that run for tens of microseconds and then sleep, beside one that computes, reads some points too
  much or too little: one that has 31% of the time reads 24 to 47%. Calls that do not wait are right to within what chance makes.
- **A rate above the kernel's tick, on Linux.** Such a kernel gives a thread one sample a tick at the most, and the rest are lost ones: at
  `--rate=1000` and 100 ticks a second, nine of ten. The shares of the ones taken hold. `cpu billed` says how much CPU time the whole is of.
- **A fixed period.** A sample comes after a fixed amount of CPU time, so a program that does the same work in step with it can be
  charged in one part of that work alone. Another `--rate=` shows it.
- **The total.** On Linux the samples and the lost ones together are the CPU time of the program's threads, to within a tenth of what
  the system billed, where the program waits for no child: Linux and macOS bill a program with what the children that it waited for used,
  and Windows with its own time alone, which it counts by whole ticks of its clock. On Windows a thread is sampled by the cycles that it used, so one that waits, for a processor too, has no sample of
  that time. On macOS a thread that computes is sampled at each tick while it is on a processor, and the total is no more than the
  time that the threads used and a period for each of them, on a machine with more work than processors too. Of 40 threads that compute on 8 processors, less than one in a hundred at 1000 samples a second were lost ones. A program that macOS holds in the background has about one sample in ten, and the
  rest are lost ones.

**Heap.** Build with `--heap-profile`, then `maxon heap run <exe> [-- <args>...]`; `maxon heap report <exe>` prints the report
of a run that already happened.

`--heap-profile` (on `build`) builds an executable that samples the boxes its heap allocates, each with the stack of return addresses that allocated it, and writes the profile, when it ends by main's return, `Process.exit`, a panic or a fault, to `<out>.mxheap` (`foo.exe` writes `foo.exe.mxheap`), which `maxon heap` reads with the sidecar. The mean number of bytes between samples is read from `MAXON_HEAP_PROFILE_RATE` as the program starts (below). It needs the sidecar, as `--coverage` does: `--heap-profile` with `--no-debug-info` is refused, as is `debug_info: false` in the project file, with exit 1: `error: --heap-profile requires the debug-info sidecar, which --no-debug-info turns off: drop one of the two`. A build with it accepts and refuses the same programs as one without, and the program prints, exits and fails the same. The profile groups boxes by the stack that allocated them.

**A profiler of your own.** `--emit-map` (on `build`) writes the map of the executable's code beside it,
as `<out>.map`: a line per function and routine the link kept, in address order, with its RVA and size in hexadecimal
and its symbol, so that a profiler can name the code an address is in. On Linux a profile is valgrind's callgrind of such an executable, whose map names the addresses
that `callgrind_annotate` lists, and it runs with `MAXON_PREEMPT=off`: callgrind 3.22 fails an assertion
(`vgCallgrind_post_signal`) at the return of a signal handler that ran on the first instruction after a switch to a higher
stack, as the preemption's `SIGURG` can (a C program that switches to a higher stack and raises `SIGURG` there reproduces it),
so preemption must be off under it. A program under valgrind starts processes as long as its own file stays where it can be found, neither deleted nor replaced, and `--trace-children=yes` profiles them too.

### The JSON of a Coverage Report

`maxon coverage run --json` and `maxon coverage report --json` print one document on one line. The counts are the sums over every
process that left counts, whole numbers up to 2^64-1.

- `exe`: the executable, as the command line named it.
- `runCompleted`: whether the process that `run` started ended by main's return or `Process.exit`; for a directory, whether every
  process did.
- `targetExitCode`: that process's exit code; only from `run`.
- `processes`: `started`, and what became of them: `completed`, `aborted` and `withoutCounts`, which add up to it. A program run
  without `MAXON_COVERAGE_DIR` writes one file for one process, and what it started is not known.
- `filesOfOtherBuilds`: how many files of counts of other builds were left out.
- `outsideDirectory`: what `run` found at `<exe>.mxcov` of processes that ran without `MAXON_COVERAGE_DIR`, whose counts are in no sum:
  `none`; `thisBuild`, at least one process of this build; `otherBuild`, counts of another build; or `damaged`, a file that cannot be
  read as counts. The report of the file that `run` leaves says the same. It is `unknown`
  for a directory or for a file that a program wrote itself, which cannot tell.
- `linesCovered`, `linesInstrumented`, `linesEliminated`, `armsTaken`, `armsInstrumented`: the totals.
- `files`: each file with its `path`, its `module` as a stack trace names it (`export` for the root module), its `lines` and its
  `functions`.
- `files[].lines[]`: `line`, `state` (`covered`, `notCovered` or `eliminated`) and `count`, the busiest point's, absent where the line is
  eliminated.
- `files[].functions[]`: each top-level function and method, in the order of the source, with its `name` (`area`, or `Circle.area` for a
  method; a name declared again has `#2`, `#3` after it) and its `points`. A closure's points are those of the function it stands in.
- `files[].functions[].points[]`: `kind` (`statement`, `then`, `else`, `implicitElse` for an `if` that has no `else`, or `case` for an arm
  of a `match`), `line`, `col`, for an arm the `branch` it belongs to (the `line` and `col` of the `if` or `match`), and either `count` or,
  where the optimizer left no code for the point, `"state":"eliminated"`. `path`, `line`, `col` and `kind` together name one
  point.

### Checking Foreign Declarations

`maxon safeffi check` finds a `foreign function` that its library does not have before the program runs, by reading the
library's file ([Foreign Libraries](LANGUAGE_REFERENCE.md#foreign-libraries)), and, with `--header=`, one whose declaration
differs from what a C header declares ([Comparing with C Headers](#comparing-with-c-headers)), or, with `--metadata=`, from what
[Windows' metadata](#declarations-of-windows-own-functions) says. The records that a function
passes are compared with the [debug information](#comparing-with-debug-information) of the library, always. It reads libraries
and headers, never loading or running a library, and needs no C compiler.

```text
$ maxon safeffi check window.maxon
window.maxon:4:2: user32.dll has no 'MessageBox'; it has 'MessageBoxA', 'MessageBoxW'
user32.dll (C:\Windows\System32\user32.dll): 3 of 4 functions found
1 missing
```

The examples here leave out the lines that end each report, which say what became of the libraries'
[debug information](#comparing-with-debug-information).

`safeffi` has two verbs: `check`, this one, and `generate`, which [writes the declarations](#writing-foreign-declarations)
of a C header. `check` reads the path as `maxon check` reads it, for the target of `--target=`, and prints the program's
errors as `check` prints them, before any library is read. With no path, the sources of the only target
of the `.maxproj` file in the working directory are read, and a lone word that names one of its targets is that target, as
`lint` takes them.

| Option | Effect |
|---|---|
| `--library=<file>` | read this file for the declared library whose name it has or gives itself (repeatable) |
| `--header=<file.h>` | compare each function with its declaration in this C header (repeatable, read in order) |
| `--metadata=<file.winmd>` | compare each function and constant with [Windows' metadata](#declarations-of-windows-own-functions) (one file, not with `--header=`) |
| `--include=<dir>` | look in this directory for a header of `--header=` and for what a header includes (repeatable, in order) |
| `--define=<name>=<value>` | replace the written-out default of a top-level `String` constant of the program, as for `build`, such as one that names a library (repeatable) |
| `--safeffi-define=<name>[=<value>]` | define a C macro for the headers of `--header=`, as `1` where no value is given (repeatable) |
| `--target=<arch>-<os>` | check the program and its libraries for this target instead of the host |
| `--json` | print the report as one JSON document on standard output |

Each `foreign function` of each foreign type of the program's own modules is looked up, whether or not the program calls it,
by the name of its C function (its [`has symbol`](LANGUAGE_REFERENCE.md#declaring-a-foreign-type), or else its own name),
in the libraries that its type names, in their order, the static ones first, as the link takes what they have before a
dynamic one is asked. The first library that has it answers. Where a library that would be
asked first was not read, the function is `not checked`, though a later one has it. A foreign type in a file of tests is not
checked: the program is read as `maxon check` reads it without `--tests`, but that it needs no `main`, so a directory or a file of
declarations alone is checked. Foreign types are for
[Windows, Linux and macOS](LANGUAGE_REFERENCE.md#targets-of-a-foreign-type), so a program that declares one is refused for any other
target (E3104); on another host than the program's, `--target=` with `--library=` reads the library from a file.

**A project's C libraries.** Where the path is a source root that a `.maxproj` file describes with
[C libraries](#c-libraries) and no `--header=` and no `--metadata=` is given, each entry for the target is compared with its header and its
library's file as [`maxon check` compares it](#checking-without-writing): the header, the library's file, `includes:`,
`macros:` and `only:` come from the entry, the header is read anew, and nothing is written. What the declarations lack is
E3938, what differs E3937, what cannot be read E3939, and what the header does not decide, or a constant of a one-target
file that no header of the entry has, is a `warning:` line. The
condition of each function that agrees only on one is a line at its declaration, on standard output, and with `--json` on
standard error, being no part of the document. The report
below, as text or as JSON, is then of the foreign types that no entry covers, and lists none where the entries cover them all;
a `--library=` file is for those types alone. The records of both are compared with the libraries' debug information. With `--header=` no entry is taken: every foreign type is checked as the
command line says.

**The answer for a function**, where the files of its type's libraries were read, is one of three:

| Answer | Meaning |
|---|---|
| found | a declared library has it, or a library that one of them needs or re-exports, which was read and is not one of the system's own, has it; for the second, a line names the function, that file and the declared library |
| missing | no file read has it, and none of the program's libraries can: each needed and re-exported library that a lookup searches, the system's own aside, was named with `--library=`, or there is none |
| not found | no file read has it, and a needed or re-exported library may: the line names each that may, which was not read, or which the command placed by its own search, so that the loader may take another file |

It is `not checked` where a declared library itself was not read, or could not be told from another file of its name.

**The system's own libraries are no place that a function may come from.** The system's C libraries and C++ runtimes,
and what goes with them, are told by the name that the loader is given:

| Target | Names |
|---|---|
| Linux | `libc.so.6`, `libc.musl-*.so.1`, `libm.so.6`, `libpthread.so.0`, `libdl.so.2`, `libgcc_s.so.1`, the loader (`ld-linux-*.so.*`), `libstdc++.so.6`, `libc++.so.1`, `libc++abi.so.1` |
| macOS | `/usr/lib/libSystem.B.dylib`, `/usr/lib/libc++.1.dylib`, `/usr/lib/libc++abi.dylib` |

Where a library needs one of these, no function of its is looked for there, or in what it re-exports or needs that no other
library brings too, whether or not they were read: so a function that only such a one has is `missing`. A library that the
type itself names is read as any other is, whatever its name, and what a library re-exports is its own. Where a header of
`--header=` shows that a missing function is declared by a header of the system's C library, and the type names no C
library, the line says whose it is: `…, which belongs to the system's C library (<string.h> declares it): declare it in a
foreign type of its own for that library`.

**The libraries behind a declared one** are looked up with it, as the program's `open` finds their functions through it:
what an ELF library needs (`DT_NEEDED`) or takes definitions from as a filter (`DT_FILTER`, `DT_AUXILIARY`), and what a
Mach-O library or a `.tbd` re-exports, a Mach-O library what it loads too; and what those in turn re-export or need,
breadth first. Each file is read once, and an ELF name, or a Mach-O `@rpath/` name, is one library by that name. What a
filter names is not looked for: it is listed as not read where no `--library=` file is it. A lookup does not search an
upward dependency of a Mach-O library or what only such a one leads to, so neither can have a function: where one is not
read it is listed as not read all the same. A delayed-init dependency is not looked at. On Windows a lookup searches the
DLL alone, so what a DLL imports is not looked at; an export that forwards to a function of another DLL is a name that the
DLL has, found whether or not that function is there.

**A static library** is a name that ends in `.lib` or `.a`: the file at that path, a path of the target's system, from the
source file that declares the type, or a `--library=` file whose last name is the declared one's. No directory is searched
for it. It is always checked, since it is the file that the link reads, and where it is not there its functions are
`not checked`. It has the functions that its members define; the command does not link them, so what they need that no library
has is said by `maxon check`.

**Which file is read** for a declared dynamic library, the first of these that applies:

1. A `--library=` file that fits it. A file fits where its file name, or the name it gives itself (a DLL's export name, a
   `SONAME`, a Mach-O install name or the last name of one), is the declared name, letter case aside for a Windows target. An
   import library (`sqlite3.lib`, `libsqlite3.dll.a`) answers for the DLLs it names. A file for the target's system and
   processor answers, whatever else fits; two such files are an error that names both, and that library is not checked. A
   library that a file re-exports or needs takes its `--library=` file by the same rule. A `--library=` file that fits no
   library asked for is an error, and so is one that is not there, cannot be read or is damaged, whether or not another answers.
2. On macOS, for the host's own target, a file in a directory of `DYLD_LIBRARY_PATH` that has the declared name's last
   name, the name a path or not, as dyld takes it, but not for the path of a framework (`Foo.framework/Foo`, or
   `Foo.framework/Versions/<version>/Foo`). A file that is no library for the target is passed over, as dyld passes it.
   A directory of the system in the variable may hold the name in no file: where no file there is taken, the library is
   `not checked`. `@executable_path/` and `@loader_path/` in an entry of it, or of `DYLD_FALLBACK_LIBRARY_PATH`, are the
   directories of the program and of the library that asks.
3. On macOS, a name that starts with `@loader_path/` or `@executable_path/` is read beside the source file that declares the
   type, which stands for the program's directory. An `@rpath/` name is not found: the program has no run path.
4. A declared name that is a path is read as it is, from the working directory.
5. A plain name is looked for beside the source file that declares the type and then, for the host's own target alone,
   where the system looks: on Windows the system directory, the Windows directory, the working directory and `PATH`; on
   Linux `/lib`, `/usr/lib`, `/usr/local/lib`, `lib64` beside each and the directory of the target's triplet in each; on
   macOS the working directory, `/usr/lib` and `DYLD_FALLBACK_LIBRARY_PATH`, and not `/usr/local/lib`, which dyld does
   not search for a program.
   - On Linux, for the host's own target, the directories of `LD_LIBRARY_PATH` come before the one beside the source
     file, as glibc takes them, with `$ORIGIN` or `${ORIGIN}` in an entry the program's directory. Nothing behind an
     entry with another `$` mark (`$LIB`, `$PLATFORM`) is read. A name that more than one of the system's directories has,
     in different files, is `not checked`: which comes first is for the loader's cache to say. Only a library of another
     processor or word size is passed over, and any other file that is no library ends the search.
   - A name is also `not checked` where the system's directories are asked for it and the loader's cache
     (`/etc/ld.so.cache`) names another file for it, as one of a directory that `/etc/ld.so.conf.d` names, and where a
     directory of `LD_LIBRARY_PATH` has it below its `glibc-hwcaps`.
   - On macOS a file beside the source file is taken whatever it is, as the program takes it; a file elsewhere that is no
     library for the target is passed over. macOS keeps the libraries of `/usr/lib` in a cache, in no file, and the
     command does not read it: a file that is found after `/usr/lib`, in `DYLD_FALLBACK_LIBRARY_PATH`, is `not checked`,
     since the system may hold a library of that name, which the program would load. A needed library's file that comes
     after a run path or a fallback directory of the system is not read for the same reason.

An empty entry of `LD_LIBRARY_PATH` is the working directory; one of `PATH`, `DYLD_LIBRARY_PATH` or
`DYLD_FALLBACK_LIBRARY_PATH` names none.

A needed library that no `--library=` names is looked for, on Linux, for the host's own target, in the directories of
`LD_LIBRARY_PATH` and then in those places of the system, by the rules above; glibc does not look beside the library that
needs it, and neither does the command. None is looked for where a library that leads to it has an `RPATH` or a
`RUNPATH`, or for another target. A needed name that is a path is read for the host's own target alone.

On macOS, for the host's own target, a needed library is looked for as dyld looks for it, a file that is no library for
the target passed over: by its last name in `DYLD_LIBRARY_PATH`; then where its name says, which is beside the library
that needs it for `@loader_path/`, beside the source file for `@executable_path/`, in the run paths (`LC_RPATH`) of the
libraries that lead to it for `@rpath/`, and in the working directory for a bare name; then by its last name in
`DYLD_FALLBACK_LIBRARY_PATH`. The directory beside a library that a symbolic link leads to is the directory of the file,
not of the link. For another target a Mach-O name that starts with `@loader_path/`, `@rpath/` or `@executable_path/` is
read from beside the library that needs it, and no other is read. The order in which dyld loads, and an install name that
is loaded already, are not followed: a function found in a needed library is in the file that is named, which may not be
the one that dyld takes.

**The command does not judge whether the needed libraries load.** A needed library that it cannot place or read is
listed as not read, and fails nothing by itself: a check can pass for a library that the program cannot load, and its last
line says how many were not read. It does not judge a signature, so a Mach-O library with none, or with one that does not
fit its contents, is read like any other. It does not follow `DYLD_IMAGE_SUFFIX` or `DYLD_VERSIONED_LIBRARY_PATH`: for
the host's own target, where one is set, a declared library that no `--library=` names is not checked, and the same holds
of a framework's where `DYLD_FRAMEWORK_PATH` or `DYLD_VERSIONED_FRAMEWORK_PATH` is set. It does not read
`DYLD_FALLBACK_FRAMEWORK_PATH`.

For a Windows target a declared name or path whose last part has no extension is given `.dll`, and one that ends in a dot is
opened without the dot, as Windows' `LoadLibraryExW` takes them: `C:\v1.2\sqlite3` is read as `C:\v1.2\sqlite3.dll`.
To check against a system library of macOS, name the SDK's `.tbd` with `--library=`.

A universal Mach-O library may hold two slices for one processor, as for arm64 and arm64e, and which of them macOS loads
depends on the Mac: it has a function where each of its slices for the target's processor has it, and the report says which
slice lacks another (`libone.dylib has no 'f': it is not in the slice for arm64e of libone.dylib, and which slice macOS loads
depends on the Mac`).

The read formats are PE (`.dll`), ELF (`.so`), Mach-O (`.dylib`, universal ones included), `.tbd`, and archives (`.lib`,
`.a`) for the DLLs that their import members name or, as a static library, for the functions that their members define. A library behind a declared one is named under it in the report, with
`needs` or `re-exports`. A file is refused, with what it is, where it is for another processor or system
than the target's, is a directory, is empty or no ordinary file (a FIFO or a device, which is not opened), is a linker script,
a .NET assembly, an object for link-time optimisation or a thin archive, or is damaged. Only functions are looked up, save in
a `.tbd`, which does not tell a variable from a function (a thread's variable aside): there a variable declared as a function
is `found`.

**The report** has a line for each function that is not in a declared library's own file, then one for each library, with
the path of the file read, and then, where a function was not found or a library was not read, a declared one or one behind
it, a last line that counts them. A library's line counts the functions found in it, of all that are looked up in it where it is
a type's only library: `2 of 3 functions found`. In a type with several libraries a function is counted once, on the line of the
library that has it, so that 25 functions of which `gdi32.dll` has 8 are `17 functions found` and `8 functions found`; one that
is found in none of them is on no library's line, but is named above and counted in the last line. A library of such a type that has none of them says `no function was found in it`:

```text
window.maxon:4:2: total.dll has no 'totals'; it has 'total'
window.maxon:8:2: 'scale' is not checked: nowhere.dll was not read
total.dll (C:\app\total.dll): 2 of 3 functions found
nowhere.dll: not checked: no file of this name is beside the source file or where the system looks; name its file with --library=
1 missing, 1 not checked; 1 declared library not read
```

```text
window.maxon:4:2: libsqlite3.so.0 has no 'sqlite3_opn'; it has 'sqlite3_open', 'sqlite3Expr', 'sqlite3_log'
libsqlite3.so.0 (/lib/aarch64-linux-gnu/libsqlite3.so.0): 2 of 3 functions found
  needs libm.so.6 (/lib/aarch64-linux-gnu/libm.so.6)
  needs libc.so.6 (/lib/aarch64-linux-gnu/libc.so.6)
  needs ld-linux-aarch64.so.1 (/lib/ld-linux-aarch64.so.1)
1 missing
```

A function that none of the files read has is `missing` where no other library can have it, and `not found` where a needed
or re-exported one may: one that was not read, or one that the command's own search placed, whose file may not be the one
that the loader takes. The system's own libraries are none of these, so what a library that needs only those does not have is
`missing`, on macOS too, where `/usr/lib/libSystem.B.dylib` is no file that can be read.

Where every function was found and a library was not read, the last line says so: `found; 1 declared library not read`,
`found; 2 needed libraries not read`.

Beside a function that is missing or not found stand up to three names that the libraries read do have: the declared name
with `A` or `W` added, with a leading underscore added or taken off, or with `@<bytes>` after it, and a C++ function of that
name (`it has a C++ function 'total'; declare it extern "C" in the library`). Where there is none of these, the names fewest
letters apart are offered, no more than a third of the name's length.

`--json` prints one document: `target`, `types`, each with `name`, `file`, `line`, `col`, `libraries` and `functions`, and
`summary`, the text of the report's last line, where it has one. A library has its `name`, the `file` read where one was,
the `reason` where none was, and `reexports` and `needs` (each entry a `name` with its `file` or `reason`) for the libraries
behind it that it or one of them re-exports or needs. A function has its `name`, `file`, `line`, `col` and `status`:

| `status` | With it |
|---|---|
| `found` | the `library` that has it, and `neededFile` where a needed or re-exported library of that one does |
| `missing` | `nearest`, each a `name` and a `kind`, `export` or `c++` (the C++ symbol); or `lackedBy`, a text, where only some slices of a universal library have it |
| `notFound` | `nearest` or `lackedBy`, as above, and `mayComeFrom`, the names of the needed libraries that may have it |
| `notChecked` | the `library` that was not read |

**The exit code** is 0 when every declared library was read, every function found and, with `--header=`, every compared
function, constant and enum type agrees. It is 1 for a function that is missing, not found or not checked, that differs, is
not decided or is in no given header; a constant or an enum type that differs or is not decided; a declared library that was
not read; a `--library=` file that is not read or fits no library asked for, or two that answer for one library; a header
that is not there, cannot be read to its end or declares nothing that is compared;
`--include=` or `--safeffi-define=` without `--header=`; `--metadata=` with `--header=`, or a file of it that cannot be read; an
error of the program; and a program with no foreign type. Where
the entries of a project file are taken it is 1 for their E3937, E3938 and E3939 too. A function of an entry that may come
from a library that the entry's one needs, and a declaration that the header does not decide, are then warnings, as in
`maxon check`, and fail nothing. A record that [differs](#comparing-with-debug-information) from the debug information of
its library, and debug information that is damaged or of another build, make it 1 as well.

#### Comparing with C Headers

```text
$ maxon safeffi check window.maxon --header=windows.h --include=C:/sdk/um --include=C:/sdk/shared --include=C:/msvc/include
user32.dll (C:\Windows\System32\user32.dll): 3 of 3 functions found
headers read as cl 19.52.37032 for x64-windows with no macros; the C library's headers: Maxon's own, measured on the UCRT 10.0.22621.0 and 10.0.26100.0; MSVC 14.52.37025
window.maxon:7:2: 'SetWindowLongPtrW' agrees if parameter 3 'value' is an address: ForeignPointer here, LONG_PTR there (C:/sdk/um/winuser.h:10031)
window.maxon:9:2: 'GetDpiForWindow' differs from C:/sdk/um/winuser.h:14612: the result is CInt here and UINT (unsigned int) there
2 agree, 1 of them on a condition; 1 differs
```

`--header=` adds the comparison to the check of the libraries, which runs as it does without it. A header is taken as it is
written, from the working directory; where nothing is there and the name is relative, from the directories of `--include=` in
order. The headers are read in the order given, as one file of C that includes each, and `#include` looks in the `--include=`
directories. Each target's headers are read as its usual compiler reads them: cl for Windows, gcc for x64 Linux, clang for
arm64 Linux (which stands in for gcc) and Apple clang for macOS, each with the macros that compiler predefines. A header
that is nowhere is an error that says so, and so is a question about the C library that they do not answer, unless all that
depends on it is macros that the headers never use; the error names what answers it. A header is a regular file of at
most 16 MiB: a directory, a named pipe and a device (`CON`, `NUL` and the other device names on Windows) are refused unopened.
A `#pragma once` closes a file however a path spells it; two hard links to one file are two files to it. On Windows a drive with
no separator after it is the drive's current directory, as cl takes it: the headers beside `--header=C:a.h`, and those of
`--include=C:`, are looked for there.

**The C library's headers** are Maxon's own, which win over any file of the same name, so the answer is the same on every machine,
unless a directory of `--include=` holds the target's C library (glibc or musl, the UCRT, the macOS SDK's `usr/include`): then its
headers are read in place of Maxon's, which give only what gcc and clang bring themselves (`stddef.h`, `stdarg.h` and the like). Give
it for a header that needs more than C's standard headers (`curl/curl.h`, `openssl/ssl.h`, `pthread.h`), and whole: on Debian and the
systems made from it `--include=/usr/include/x86_64-linux-gnu --include=/usr/include` (`aarch64-linux-gnu` on arm64), on other Linux
systems `--include=/usr/include`, and on Windows the UCRT with the `include` directory of MSVC's tools. Two different C libraries, and
one for another processor, are refused.

Maxon's headers define the standard's macros and the usual ones of the system, not the library's others: its guards, its version
(`__GLIBC__`), its own helpers (`__THROW`, `_CRTIMP`). What the reader says of those rests on the C libraries that Maxon's headers
were measured on, which the line that starts `headers read as` names after `measured on`. Once one of Maxon's headers is read, a
macro that the library's own header of that name would have defined there, with all that it includes, is known to be defined where
each of those libraries defines it, and known not to be where none does; otherwise it has no answer. A macro that they all define
alike, as a number, one name or nothing, has that value. A name that grows with a library's versions has no answer whatever they
do (`__MAC_26_0`, `__MAC_OS_X_VERSION_MAX_ALLOWED`, `_VCRT_COMPILER_PREPROCESSOR`), nor has one that MSVC's own headers alone
define, unless the program reads those. Nor has a macro that Maxon's own header defines, where a header of yours defined one before
it that takes the macro from the library's (its guard, `#define _INC_FCNTL`). Nor has one that hangs on a feature macro
(`_POSIX_C_SOURCE`, `_XOPEN_SOURCE`) which a header of yours changes between two standard headers, whether it defines it only then or
takes it away: a library may settle in the first of its headers what all of them define. A header that depends on another value, or
on whether a macro is defined that has no answer, is refused at that place:

```text
api.h:3:5: the header asks for '__GLIBC__', which the C library's own <stdio.h> may define, where the reader has Maxon's: give the directory of the library's headers with --include=, or its value there with --safeffi-define=__GLIBC__=<value>
```

Where the libraries measured give the macro one value, the message shows it. The value that a `--safeffi-define=` gives is then your
word, and stands in the line that starts `headers read as`. A standard header that comes after a header of yours has changed a
macro of the compiler's own (`#undef __GNUC__`) is refused where the library's asks for that macro, and so is one that comes after a
header of yours has defined anew, or taken away, a macro that a standard header gave it (`#undef __USE_MISC`), where the library's
defines another macro for that, or makes another type of one that Maxon's declares.

On Linux a library may be built by gcc or by clang and no header says by which: what the two lay out or type differently, as an
`aligned` after the `*` of a member, is not decided. A function that the headers declare more than once, itself or as two
functions with one symbol, is what its declarations say together, and is not decided where they contradict each other, or where
the reader does not know a type of one and so cannot tell. A macro that a header defines a second time with another text has
the later one, as the compilers take it with a warning. Two such definitions are refused: one of a macro that cl defines
itself, and one in a standard header that Maxon brings.

The line that starts `headers read as` names the compiler, the target, the macros of `--safeffi-define=` and the C library that the answers rest on.
A header the reader cannot read to its end is refused with its place and message, and nothing is compared. So is one that nests
deeper, or takes more work, than the reader's bounds. What a message quotes of a header is cut where it is long, with a `?` for each
control character and each byte that is not UTF-8, and so is a name of C that `--json` holds by itself. A cut ends in `...`.

The headers are C. A word of C++ where C has no use for it is refused by name, saying that it is C++: `extern "C"`, `template<`,
`namespace`, `using namespace`, `class` before a name and a `{`, `:` or `;`, `public:`, `private:` or `protected:` in the body of
a record, and `::`. The same words as names of C are read, as a field `class` is, and so is what a header keeps under
`#ifdef __cplusplus`. A library of C++ is called through C of your own with `extern "C"`. A K&R definition, one whose parameters
are declared after its `)`, is refused by name too.

**The answer for a function**, where a given header declares a function of its type, is one of four:

| Answer | Meaning |
|---|---|
| agrees | as that compiler reads the header for this target with these macros, C takes and gives each parameter, result, field and function type of the declaration in the width, with the sign, at the place and in the direction that the declaration says |
| differs | C does not; a line names each difference, and where one other word is right in every case it names that word |
| is not decided | the header does not settle it, or the reader does not know a construct; a line says why |
| is in no given header | no given header declares a function of that name, and another function of its type is in one |

A function that agrees may carry a **condition**, a line `agrees if ...` for something that no header says, which is a
question for the library's documentation: whether C writes through a pointer that the header lets it write through and
that the declaration lends for C to read (where it does, the line names the word to write), whether a number is an
address, whether a `ForeignPointer` is a function of the type the header gives, whether C reaches the flexible array at a
record's end, and whether the bytes of a `signed char` or an `unsigned char` text that a `String` takes or gives are text in
UTF-8. A condition on a field of a record is said once, under the first function that uses the record, and
holds for every function that does: the summary counts each of them as agreeing on a condition. A record whose fields
C's record holds under other names, two or more of one type, gets a line that lists the pairs of names, which changes no
answer: a swap could hide there.

**What agreement does not say** is what no header shows: how many elements lie behind a pointer and which parameter counts
them, what a `void *` points at, whether a text ends in a zero, whether a pointer may be null, who frees it or how long C keeps
it, and whether the library was built from this header.

**Constants** are compared too. A top-level `let` or `typealias` in a directory that declares a foreign type is compared where
its name is one that [`maxon safeffi generate`](#writing-foreign-declarations) gives a constant or a C enum of the headers: a
macro or an enum constant of the given headers and of those beside or below them that are not the C library's, and the
constants of an enum that their functions name. A constant under another name is the program's own, and so is one of a
directory that declares no foreign type: neither is compared. A macro with parameters is no constant, and where two headers
define one name the later definition is the one that C has.

| Here | Agrees where |
|---|---|
| a number or a `bool` | C's number is the same, whatever type either is written with. A negative number of C is not the unsigned number of its bits |
| a float | the bits are the same, a `float` of C and a `CFloat` each rounded to the nearest `float` |
| a `String` | the bytes are the same |
| a [`ForeignPointer` constant](LANGUAGE_REFERENCE.md#foreign-libraries): `ForeignPointer.constant` of a number, `ForeignPointer.none`, or the name of such a constant | C's macro casts a number to a pointer or a function pointer, and [the numbers](#pointer-constants) are the same. `none`'s number is 0 |
| a number `typealias` with an enum's name | it holds every number of C's enum type, of either sign where the header leaves that open |

A `Character` is no number of C's, whose `'a'` is 97, and a number is no pointer: `let LIMIT = 1 as CInt` differs from
`#define LIMIT ((void *)1)`, and `ForeignPointer.constant(1)` from `#define LIMIT 1`, as
`it is the number 1 here and the pointer 1 there`. A constant differs by a line like a function's,
`window.maxon:1:1: 'LIMIT' differs from total.h:1: it is 7 here and 9 there`, and is not decided where the reader has no
value for the macro (the address of an object or a function is none) or does not decide its enum, or where the value here
is not known before the program runs.

A foreign type of which no function is in the given headers is another library's: it gets the line `not compared: no given
header declares any function of <type>`, and is no failure. A given header that declares nothing that is compared is named
and fails. After the findings, a summary counts the compared functions by their answer, and then the compared constants and
enum types, as `272 agree; 504 constants agree`: a summary with no count of constants compared none.

A line about a function names it as C does, at the place of its declaration. In `--json` the `name` of a function is that
of its declaration, and `cName`, where C's is another, is what the library and the header call it.

With `--header=`, `--json` adds, for each type, `compared`; for each function of a compared type, `headerStatus`
(`agrees`, `differs`, `notDecided` or `inNoHeader`), the `header` and `headerLine` of C's declaration, `differences`,
`undecided`, `conditions`, `notes` and `absent`, each a list of findings, and `parameters`, the `name` here and `cName` there
of each; and a top-level `headers` object with the `compiler`, the `macros` of `--safeffi-define=`, the `cLibrary` (its `name`,
the `directories` that hold it, none for Maxon's own, and the libraries that those were `measured` on; absent where the reading ended before it was chosen), the `files` read, and `unused` headers and
`summary`, or the `refusal` (`file`, `line`, `col`, `message`) of a header that could not be read. `headers` holds
`constants` too, each with its `name`, `file`, `line`, `col`, `kind` (`constant` or `enumType`), `headerStatus` (`agrees`,
`differs` or `notDecided`), `header`, `headerLine` and, where it does not agree, `differences` or `undecided`. A finding has a `text`, and
where it has them a `kind` (a condition's: `writesNothing`, `isAddress`, `isNoAddress`, `functionType`, `flexibleTail` or `isText`), a
`subject` (the record of a note, as `name`, `file`, `line`, `col`), a `parameter`, a `field`, and the `header` and `line` it
names. Each function that a condition is about has it in its `conditions`; where the text says it under another function,
`saidUnder` names that one (`name`, `file`, `line`, `col`).

#### Comparing with Debug Information

A header says what C's author wrote; the debug information of a library says what its compiler made of it. `safeffi check`
compares each record that a function of the program passes with the debug information in the library's own file, or in the file
that holds it [apart](#debug-files-apart-from-a-library), with a header or without one. It prints, after what it says of the headers, a line for each library read, a line for each finding, and a count:

```text
layouts read from the debug information of libshapes.so (DWARF 5)
window.maxon:8:2: 'use_padded' differs from the debug information of libshapes.so (shapes.c:107): parameter 1 'r' is mutates padded here and struct padded * there: field 4 'd' is CInt32 at byte 12 here and long long at byte 16 there (shapes.c:21)
window.maxon:10:2: 'use_bits' is not decided by the debug information of libshapes.so: field 2 'flags' is CUint16 here, and bytes 1 to 2 of struct bits_after_field are bit fields 'a', 'b' (shapes.c:41): write a FixedArray with 2 CUint8 there
window.maxon:11:2: 'use_asm' is in no debug information of libshapes.so
layouts: 5 agree; 1 differs; 1 not decided; 1 in no debug information
```

The rules are those of the headers: a field that stands at another place, has another width or sign, or is missing differs, and
bytes that a union holds are right as a `FixedArray` of 8-bit numbers over exactly those bytes, and not decided as anything else. A run
of bit fields, from the byte of its first bit to that of its last, is such bytes too. A function that passes no record, itself or
through a function that C calls, is not compared, and neither is a record that is reached only through a `ForeignPointer` or a
`foreign pointer`.

| Answer | Meaning |
|---|---|
| agrees | the compiler laid the records out as the declaration has them |
| differs | it did not; a line names the first difference of each record |
| is not decided | the debug information does not settle it; a line says why |
| is in no debug information | no unit with debug information defines the function and states its types, as where it was written in assembly, compiled without `-g` or compiled with GCC's `-g1`, or is C++ of GCC's `-gno-record-gcc-switches` in a unit whose functions take and return nothing |

**Which record is meant** is settled by the function: the unit that defines it says which type each parameter has, so a tag that two
units give two layouts is the defining unit's. A record that this unit only declares is found by its tag among the definitions that are
the unit's own: in DWARF those of the unit and of the units that it imports, in a CodeView object those of the object, and in a PDB those
written in a file of the function's module, its headers among them. A unit of C++ with no definition of its own takes the one of its
name in the other units of C++, which C++'s one-definition rule makes one type, where all of them have one layout; where they do not, the
line says `the definitions of pt in libx.so have 2 layouts (a.cpp:3, b.cpp:9)`. A PDB says of no type what language wrote it, so its
types are C++'s where no module is of C. Otherwise a record is taken by the headers that are read: the definition of its name that stands
at the line where one of them defines it, in a file of that name, whatever its directory, and that has the names of the fields of the
header's record, in order. Another header that has the same file name, line, tag and field names with another layout is taken for the one
that was read. lld's PDB lists a module's source files alone, so a record of a header is decided there by the header. No other unit's is
taken, whose record of that tag may be another. Where the unit has two layouts of it, or none of these gives one, the function is not
decided, and the line names the places; with no header read it ends `; give its header with --header= to decide it`:

```text
window.maxon:9:2: 'use_v' is not decided by the debug information of libq.so: parameter 1 'n' is mutates node here and struct node * there, and the unit of 'use_v' (q1.c:3) does not define struct node; struct node of another unit (q3.c:1) may be another record; give its header with --header= to decide it
```

In a PDB of MSVC's linker, a record written out in several source files instead of a header is decided only for the functions of one of
them, since the PDB keeps one of the files. A record of C++ is named through its namespaces and classes, and one in an anonymous
namespace or a function is matched by no name. In a static library the function is that of the member that a link takes it from. A name
of Maxon's is never compared with C's. Where an ELF library exports a function by a name that its debug information has not, as glibc
does `asctime`, the function is the one whose symbol has the same value; where the linker made several of the same code one, and they
pass different records, it is not decided. A name of several versions, as `.symver` makes them, is the function at the value of its
default version, which the source may call otherwise: where none is found there, and the source's function of that name may be an older
version's, it is in no debug information. Where lld links, which writes no version beside a symbol's name, a default version that the
source calls otherwise is not decided.

**Alignment** is said by debug information only where the source asks for one. Otherwise it is the greatest of the fields' own, where each
field stands at a multiple of its own. A record of which that is not so is packed, and one with more room than its fields need has an
alignment that the source asked for, or bit fields with no name: neither has a known alignment, and neither is decided where a call
passes it by value. GCC before 7, and GCC that `-gstrict-dwarf` holds to DWARF before 5, writes no alignment at all: a record of
theirs is not decided by value either where its size is a multiple of 16 and of twice its fields' alignment. A `#pragma pack`, or an
`__declspec(align)` in CodeView, that moves no field cannot be seen.

What is read is the DWARF, 2 to 5, of ELF files, its zlib compression included, and of the objects, static libraries and dSYMs of
Mach-O, and the CodeView of PDBs and of the objects in a static library of COFF, as `cl /Z7`, `cl /Zi` and Clang write it. A library
that holds none, and beside which no debug file is found, gets the line `<library> has no debug information: no layout is compared`,
in which a DLL's names the PDB that is not there.
A form that is not read gets `<library>'s debug information is not read: <why>`: compression with zstd, split DWARF, DWARF in a COFF
file, a dylib that only names the object files which hold its DWARF, and a file that it takes types from and that is not there.
Neither line fails anything, nor does what is not decided or in no debug information. Debug information that is damaged gets
`<library>'s debug information is damaged:` with the place in its section, and fails, as a record that differs does. Each of these
lines names the file where it is not the library's own: `<library>'s debug information in <file> is damaged:`.

##### Debug Files Apart from a Library

Where a library holds no debug information that is read, the file that has it is looked for at these places, in this order:

| Library | Places | It is the right one by |
|---|---|---|
| ELF | on a Linux host, `/usr/lib/debug/.build-id/ab/cdef….debug`, by the library's build id; the name in its `.gnu_debuglink` beside the library and in the directory `.debug` there; on a Linux host, that name in `/usr/lib/debug/<directory of the library>`, and without the `/usr` of that directory where the system has merged the two | the build id, or, where the library has none, the CRC-32 in its `.gnu_debuglink` |
| Mach-O | `<library>.dSYM/Contents/Resources/DWARF/<library>` beside the library | the `LC_UUID` of the same processor |
| PE | the path of the PDB in the DLL's `RSDS` record; the PDB's name beside the DLL | the GUID, and the age that the PDB's list of modules has |

A library that is a link is looked beside at both ends of it. Two forms of debug information take types from another file, which is
looked for too:

- DWARF that `dwz` made smaller names a supplementary file, by a path from the directory of the file that names it or by a whole one. It
  has the build id, or the checksum of DWARF 5, that it is named by.
- The objects of `cl /Zi` name the PDB that the compiler wrote, which is looked for at its path, then by its name beside the library. Its
  GUID alone decides, since its age grows with each compilation. `cl /Brepro` gives every such PDB one GUID, so that of another build of
  that kind is not told from the right one.

A whole path that a file names is looked at only where it is on a drive of this machine, so no path leads to a server, and nothing is
asked of a symbol server. Such a file is read only where its first bytes are those of its format, and where it is no longer than an
eighth of the memory that a Linux system says is available, or than 4 GiB on another host: reading one takes some five to ten times
its size. A file that holds no debug information, as the library itself or a stripped copy of it, one that is not read and one of
another build are passed over where a later place has the right one. Where none has, one of another build gets a line and fails the
command:

```text
layouts read from the debug information of libshapes.so (DWARF 5, in libshapes.so.debug)
layouts read from the debug information of libsmall.so (DWARF 4, with libsmall.sup)
libshapes.so.debug is not read: its build id is 1f2e… and that of libshapes.so is 9a8b…
```

In the first lines `in` is before the files that hold the debug information apart, and `with` before those of `dwz`.

Debug information says no count for an array parameter, which it has as a pointer. A record of one `FixedArray` field whose
elements are as large as what is pointed at, as `safeffi generate` writes for `struct point p[4]`, is compared with that many.

[`safeffi generate`](#writing-foreign-declarations) compares the records that it writes in the same way. No other command reads
debug information: a build, `check`, `lint` and the language server rest on the header alone.

`--json` adds to a function that passes a record `layoutStatus` (`agrees`, `differs`, `notDecided` or `notInDebugInformation`), the
`layoutFile` and `layoutLine` of its definition, which CodeView does not say, and `layoutDifferences` and `layoutUndecided`, lists of findings as those of the
headers are. A top-level `layouts` has an object for each library: `library`, the `file`, its `status` (`read`, `none`, `notRead`,
`refused` of a debug file of another build, or `damaged`), and where it has them the path of the `debugFile` where that is not the library, the
`format`, the `reason` and a `summary` of its functions. A line about a function of a type
that an entry of a project file covers, which the document does not list, goes to standard error.

### Writing Foreign Declarations

A project that lists a library in `foreignLibraries:` has `build`, `run` and `test` write and compare its declarations
themselves ([C libraries](#c-libraries)). What a function writes through its parameters is said there, by the
[hints](LANGUAGE_REFERENCE.md#what-a-function-writes) of the entry: `safeffi generate` takes none, and declares such a
function as the header has it. There a parameter that C writes through is `mutates`, where the header settles it, or has that
among the choices of its mark; a pointer that C writes is a `mutates ForeignPointer`, which
[`taking`](LANGUAGE_REFERENCE.md#an-address-that-c-may-leave-null) makes a foreign pointer of.

`maxon safeffi generate` writes the Maxon declarations of a C library: a [`foreign type`](LANGUAGE_REFERENCE.md#foreign-libraries)
over the library, with a `foreign function` for each function of the header that the library exports, and the records,
aliases, constants, foreign pointers and callback types that they use. It reads the header and the library's file, and needs
no C compiler.

```text
$ maxon safeffi generate total.h --library=total.dll --type=Total --output=total.maxon --target=x64-windows
wrote total.maxon: `Total`, 1 function of total.h for x64-windows
1 place to decide, marked in the file with its choices:
- total: names
left out:
- is variadic
    total_of_every_row
- is not in total.dll
    absent
for another target, run `maxon safeffi check <dir> --header=total.h --target=<arch>-<os>`
```

The header here declares `int total(char *names);`, the variadic `int total_of_every_row(const char *format, ...);` and
`int absent(int a);`, and the library exports the first two. The file it writes is:

```text
// total.h as total.dll gives it on x64-windows, written by Maxon.
//
// DecidePointer, DecideOwner, DecideCallback and DecideType name no type: replace each by one of the choices that its line in
// the comment above it gives, which `|` separates. The file does not compile before.
//
// What a choice means, where `T` stands for a type:
// - `mutates T`: one that C writes, and may read
// - `mutates Array with T`: many that C writes, of the size that C may write
// - `String`: a text up to its zero, lent for the call
// - `ForeignPointer`: the address as it is, which C may keep, and no more; nothing ends it for you
//
// Every choice of a parameter but `ForeignPointer` and a foreign pointer gives C a copy, at an address that is good for the
// call alone. Where C keeps that address after the call, compares it with one that it was given before, or reads past what
// the type holds, choose `ForeignPointer` and give it memory of C's.

let totalLibrary = "total.dll"

foreign type Total has library totalLibrary
	// int total(char *names);
	// names: String | mutates Array with CInt8 | mutates CInt8 | ForeignPointer
	foreign function total(names DecidePointer) returns CInt
end 'Total'
```

Each record has a `create()` that gives it with every field zero, as C's `= {0}` does: a number `0`, a `bool` `false`,
a `ForeignPointer` `ForeignPointer.none`, and an array or a record within it each of its own zeros. Where a field of
the record is called `create`, the function is `create_`.

The comment above a record names its C type and its size in bytes on the target, as C's `sizeof` gives it, which a
function such as zlib's `deflateInit_` takes where the header's macro that passes it is left out.

| Option | Effect |
|---|---|
| `--library=<file>` | the library whose exports decide which functions are declared, and which the declarations name (one; required, but beside [`--metadata=`](#declarations-of-windows-own-functions)) |
| `--metadata=<file.winmd>` | write the declarations of [Windows' own functions](#declarations-of-windows-own-functions), in the place of `<file.h>` |
| `--type=<Name>` | the name of the foreign type (required) |
| `--output=<file.maxon>` | the file that is written, or added to where it is there (required) |
| `--tests` | also write two files of tests of the declarations beside `--output=` |
| `--only=<pattern>` | write only the functions whose C name a pattern gives, and of the constants of included headers only those [asked for](#what-only-asks-for); `*` is any run of characters (repeatable) |
| `--include=<dir>` | look in this directory for the header and for what it includes (repeatable, in order) |
| `--safeffi-define=<name>[=<value>]` | define a C macro for the header, as `1` where no value is given (repeatable) |
| `--define=<name>=<value>` | replace a `String` constant of the program, where a file that is there is checked (repeatable) |
| `--target=<arch>-<os>` | write the declarations for this target instead of the host's |

The header is taken as `--header=` of `check` takes one, and read as `check` reads it ([Comparing with C
Headers](#comparing-with-c-headers)). The functions that are declared are those of the header and of what it includes
that is not the C library's. The constants, the enumerations that no function names and the left-out macros, variables
and types are those of the header and of the headers in its directory or below it that are not the C library's; a header
found elsewhere, through `--include=`, gives only the types that the functions use. Of the functions that are left out,
standard output says one where its header is one that constants are taken from, or where the library exports it; the
file lists none. The library is read by its file: a DLL, an import library, which names the DLL it stands for, an ELF shared
object or a Mach-O dynamic library or `.tbd`. It may be a static one (`.lib` or `.a`), whose functions are those that its
members define and which the file names by its path from the directory of the output file, with `/`, or by its absolute path
where the two are on different drives, which only a program for Windows can name. The declarations are of one target, which
the file's first comment names, and they are the same whatever host writes them.

#### What `only` asks for

With `--only=`, or the `only:` of a project's C library, the constants of the header itself are written as without it:
each of its macros and enumerations. Of the headers that it includes, a macro or an enumerator is written only where a
pattern gives its C name, or where it is of a type that a written function uses: the alias of a typedef that the header
casts it to; the typedef that the header casts a [pointer constant](#pointer-constants) to, as `HANDLE` in
`((HANDLE)(LONG_PTR)-1)`; or an enumeration, which is then written with all its constants. A pattern that gives the name of an
enumeration asks for it with its constants, and a pattern may give constants alone. Standard output says how many were not
written, header by header, the one with the most first, each with up to three patterns for the names of the most of them.
Of more than ten headers, the others are summed:

```text
not written: 5 constants of headers that total.h includes. --only= writes those whose name a pattern gives:
- codes.h 4: "TOTAL_*" "LIMIT_LOW"
- extra.h 1: "EXTRA"
```

A file that is there is left as it is: where it holds constants that `only` does not ask for, each is compared with the
header as any other is, and none is removed.

A directory of the C library holds other libraries' headers too (`/usr/include`). A header that stands in one is the C
library's unless it was given or is one of a given header's own. Those are what that header includes with quotes from its
own directory or below, and what they include so in turn (`zlib.h` and its `zconf.h`), but for a name that C or POSIX
gives a header (`"stdio.h"`); and, where the given header's directory is itself inside the C library's (`curl/`,
`openssl/`), what stands below it.

Where the header does not settle a reading and a wrong one would run and be wrong, the file holds a **mark** in the
place of a type, `DecidePointer`, `DecideOwner`, `DecideCallback` or `DecideType`, which names no type: replace each by
one of its choices, and until then the file does not compile. The comment above a declaration is its C prototype and
then one line for each parameter or result that has a mark, `names: String | mutates Array with CInt8 | mutates CInt8`,
or that is [the address of a record with no declaration](#a-pointer-to-a-record-that-no-type-can-be), and the file's
first comment says what each form of a mark means. Bytes that C gives a sign, `signed char` and `unsigned char`,
may be text: where the header does not settle them, `String` is among the choices, and `safeffi check` answers `agrees
if the bytes are text in UTF-8` for it. A reading that the header does not settle and that fails safely is taken and
said as an **assumption**. What cannot be written is **left out**, and said with its reason in
the report; a function that takes a `va_list` is one, since only C makes one, and so is every variable, since Maxon
calls functions alone. Standard output says what was written, each place to decide by its function and parameter, each
assumption and each reason once with what it is of, and last the notes on the whole file, such as that the aliases of
C's typedefs have their C types' whole range.

**What a choice gives C.** Every choice of a parameter but `ForeignPointer` and a foreign pointer gives C a copy of the
value, at an address that is good until the call returns, as an unmarked `String` does. Where C keeps that address
(zlib's `deflate` holds a `z_stream` to the address that `deflateInit_` was given; `sqlite3_bind_text` keeps its text
when it is given `SQLITE_STATIC`), compares it with one it had before, or reads past what the type holds (SQLite reads
the parameters that follow a `sqlite3_filename`), declare `ForeignPointer` and give C memory of its own. Allocate it with
the library's allocator, or with the C library's `malloc`, naming both libraries in `has library`. Copy the value in with
`memcpy`, and free it once C is done with it. A text that C gives a function of yours with its length, as expat's
character data handler does, is a `ForeignPointer` too: a call of `memcpy` copies its bytes into a `mutates Array with
CUint8` of that length. A `String` reaches C in UTF-8. A function that reads its text in the system's code page, as
`fopen` and zlib's `gzopen` do on Windows, gets another name for a text that is not ASCII: call its wide counterpart
with a `WideText` (`gzopen_w`).

#### An array of a written size

An array parameter whose length the header writes, `const int pair[2]`, is a record of one `FixedArray` field, since C
does not say where a shorter one ends. Where no word of the header says that null is allowed, the report's assumption
gives the `Array` to write where C takes another number. Where one does, the record is passed as a pointer to any other
record is: as `ForeignMaybeNull with` it where the array is `const`, and otherwise by a mark, whose choices of one are the record
and whose choices of many are `Array`s of the elements. A count that such a word gives, as `_In_reads_opt_(2)` does,
counts elements, so it makes no `Array` of records.

#### A pointer to a record that no `type` can be

Some records of a library's headers have no `type` in Maxon, a union and a struct with bit fields or with packed fields
among them. The report lists each under `left out:` with its reason, and a function that needs one is left out too. A
parameter that points at one and that the header says may be null is different: `_In_opt_`, `_Out_opt_`, `_Inout_opt_`,
`_Nullable` and the like. Its function is written, with `ForeignPointer` for the parameter, an array parameter included,
and the comment above it names the record:

```text
	// int total_of(const union value *start);
	// start: the address of `union value`
```

Pass `ForeignPointer.none`, or the address of memory of C's, as the report's assumption says. A parameter that may not
be null, or that no word of the header speaks of, leaves its function out, as does a result or a pointer to a pointer.

#### Pointer constants

A macro that casts a number to a pointer or to a function pointer, through integer types and typedefs or not, is written
as a [`ForeignPointer` constant](LANGUAGE_REFERENCE.md#foreign-libraries): SQLite's
`#define SQLITE_TRANSIENT ((sqlite3_destructor_type)-1)` is `let SQLITE_TRANSIENT = ForeignPointer.constant(-1)`. The
number is the address that the target's compiler computes, each step of the cast by the target's widths, read as a signed
number, so that `((HANDLE)(LONG_PTR)-1)` is -1 and `((HANDLE)(DWORD)-1)` is 4294967295 where `DWORD` has 32 bits. An
address of 0 is `ForeignPointer.none`. One outside -2147483648 to 65535 is an address of memory, which a program gets
from C: the macro is left out, and the report says why. A macro whose value is an integer that C computes through a
pointer, as `((void *)0 == 0)` and `((LONG_PTR)(void *)-1)`, is a number constant. A macro is left out, with the reason,
where it takes the address of an object, a function or a string, or does arithmetic on a pointer: the reader computes
neither.

A pointer constant is a `ForeignPointer`. A function takes it where its parameter is written as one, as a kept function's
`pointer()` is taken: where the header declares a function pointer (`void (*)(void *)`), choose `ForeignPointer` at its
`DecideCallback`. A parameter that is declared as a `foreign pointer` takes what its own worker gave alone, so a constant
for one, as `HWND_TOPMOST`, needs that parameter declared as a `ForeignPointer`, which takes the constant and
`window.pointer()` too.

**With `--tests`**, two files of [tests](LANGUAGE_REFERENCE.md#testing) are written beside the declarations, named after them, and all three
files are written or none: for `total.maxon`, `total.maxtest` and `total_calls.maxtest`. Both compile only once every mark
of the declarations is settled. Where the declarations are a new file, a file of one of those names that is there already
refuses the command, and nothing is written.

- `total.maxtest` needs nothing written. It opens the library and fails, naming them, where the library lacks a function that
  the foreign type declares, and it holds the layout of each record to the library's debug information
  ([Tests of layouts](#tests-of-layouts)). `maxon test total.maxtest` runs it alone.
- `total_calls.maxtest` holds a test of each function, for you to finish. Each opens the library, calls the function and
  holds what it gave. Every argument, and what the result must be, is a name that nothing declares and that starts with
  `decide`, so one compile reports the first such name of every test (E2004):

```text
test 'total gives what its documentation says'
	var lib = try Total.open() otherwise panic("the library does not open")
	let result = try lib.total(decideNames) otherwise (failure) 'failed'
		panic("total failed: {failure}")
	end 'failed'
	lib.close()
	if result != decideResult then panic("total gave {result}")
end 'total gives what its documentation says'
```

A test is finished by adding lines, and none that was written needs to change. Declare each name before the line that uses
it: a `let` for a value, a `var` where the function writes it, a function for a callback. A record that the function reads
or writes is made by its `create()`, whose fields you then set as the documentation asks. `decideResult` is what the function's documentation answers, or, where the
result is not a number, a `bool` or a text, or there is none, `decideDone` is whether the function did what it says. A
[foreign pointer](LANGUAGE_REFERENCE.md#foreign-libraries) that a call gives you is ended where the test has it, by
`abandon()` or by the function that consumes it.

#### Tests of layouts

For each record that it writes, `total.maxtest` has a test of [`layoutInC`](LANGUAGE_REFERENCE.md#a-records-layout-in-c): the record's
size, its alignment and the offset of each field. Every number is the one of the library's
[debug information](#comparing-with-debug-information), never the header's, so that a header of another version fails the test:

```text
// struct padded: from the debug information of libshapes.so (shapes.c:21)
test 'padded is laid out as struct padded in libshapes.so'
	let layout = padded.layoutInC
	if layout.size != 32 then panic("padded has {layout.size} bytes in C, and struct padded has 32 in libshapes.so")
	if layout.alignment != 8 then panic("padded is at a multiple of {layout.alignment} in C, and struct padded of 8 in libshapes.so")
	let offsets = layout.offsets.joined(separator: ", ")
	if offsets != "0, 4, 8, 16, 24" then panic("the fields of padded are at [{offsets}] in C, and those of struct padded at [0, 4, 8, 16, 24] in libshapes.so")
end 'padded is laid out as struct padded in libshapes.so'
```

The alignment is the stated one or the natural one, and no test asserts one that the debug information leaves unknown, as that
of a packed record. A record that a call takes by value and whose alignment nothing states, which `safeffi check` does not
decide, is tested by its size and offsets alone, as are the records in it. Which record of the library a record of Maxon's is,
the functions that pass it say, as `safeffi check` matches them; a record within another is the one of C's field of its name, or
of the field at its offset where the debug information gives that field another name. Standard output says how many records have
a test, and the file's head and standard output name each one that has none, with why. A record that differs from the debug
information where no size, alignment or offset shows it, as one with a float where the library has an integer of the same width,
has no test, which would pass.

A test is written only from a definition that is decided as [the one that is meant](#comparing-with-debug-information): the
function's own, C++'s one definition, or the header's.
A record that none of these settles has none, whatever other units define by its tag, and is named as
`not in a layout test: `node`: the unit of 'use_v' in libq.so does not define struct node`.

A run says, for example:

```text
wrote total.maxtest: a test that the library has every function of `Total`, and tests of the layouts of 3 records from the debug information of libtotal.so (libtotal.so.debug)
not in a layout test: `opaque_t`: it is in no debug information of libtotal.so
```

The debug information is looked for as `safeffi check` looks for it, [apart from the library](#debug-files-apart-from-a-library)
too. The name in brackets is that of the file apart that holds it, and there is none where the library holds it itself.

Where the library's debug information gives no layout, both say so: `no test holds the layout of a record: libtotal.so has no
debug information`, or that it is not read, damaged or of another build, with why. Where the declarations are a new file that a mark leaves to
finish, the test is written all the same, and compiles once the marks are settled.

Each record is compared with the debug information whether or not `--tests` is given. One that differs is printed in
`safeffi check`'s line after the report, and the run exits 1; the files are written.

Nothing in the file is `export` or `public`. Its declarations, the fields of its records and the functions of its foreign
type are visible to the files of its directory alone, its two files of tests included
([Visibility](LANGUAGE_REFERENCE.md#visibility)). Put it in a directory of its own with the Maxon code that wraps the
library for the rest of the program, and mark `export` or `public` what another directory names. E3008 and E3014 name
each such place.

A pointer to a record of the C library's, as `struct tm *`, is a `foreign pointer`, which only C makes. Where the caller
must make one, replace the `foreign pointer` by a `type` of the record's fields, which `safeffi check` compares with the
header.

**A new file leaves to its directory what that declares.** The files of a directory are one module, so a constant, a
typealias or a record of the header that a file beside `--output=` declares already is not written again. Where the
directory holds one of those names for something else, or the name of `--type=` already, nothing is written: rename that
declaration, or give the library a directory of its own. The new file is written only where the directory compiles with it
and nothing of it is known to differ from the header or the library; otherwise that report is printed and nothing is
written. A file with a mark to decide is written as it is.

**A file at `--output=` that is there is added to, and no line of it changes.** The command adds each function of the
header that the library exports and that a declaration can be written of, those that `--only=` gives where it is given,
that the foreign type called `--type=` in that file does not declare. With them go the declarations that they use, the
constants that a new file would hold, and any type that a file of the directory names, where no file of the directory declares it. A
name that a declaration writes with its module (`shapes.point`) is that module's, and is not lacking. A
function is known by its C name, which a [`has symbol`](LANGUAGE_REFERENCE.md#declaring-a-foreign-type) says where the
declaration has another, and any other declaration by its name: what the directory declares stands as it is, in
whichever of its files it is, and a function that you delete is added again by the next run that asks for it, a
constant by the next run.

A declaration's name comes from the header alone, from all that the header declares, so every run, whatever `--only=`
gives, and `safeffi check` give one declaration of C's one name. Where the directory holds that name for something else,
as a constant where a record is wanted or a `type` that the foreign type's functions use for another record, nothing is
written for it and no function that needs it is added: both are named, and the way out is to rename the declaration that
is there. The declarations are of one target. What the directory declares only under a condition that does not hold for it
is not added again: it and each function that needs it are named, as "declared in decls.maxon under `#if os(Linux)`, which
does not hold for x64-windows: change that condition". A foreign type that is declared only so refuses the command.

The functions go after the last function of the foreign type that the target compiles, in its branch and at its
indentation, or before its `end` where it has none, each with its marks. The other declarations go at the end of the file.
The lines that are added end as the line before them does. A comment explains the choices of the new marks where no comment
there does, and another says what the additions were read from where the last comment above them that says so names another
target, library or `--safeffi-define=`.

The directory is compared with the header as `safeffi check` compares it, as it is and as it would be with the
additions, and that report is printed. Where a line differs from what C says, or the program would not compile, nothing
is written, and what would be added is named: correct the line that the report names, or delete the declaration, and run
again. Where a mark stands, in what is there or in what is added, the program does not compile and so is not compared:
the additions are written, each place to decide is listed by its declaration, file and line, and a later run compares.
A run that has nothing to add does not write the file. A function that no declaration can be written of, as a variadic
one, is named apart, under each reason.

With `--tests`, the tests of the added functions that you finish go at the end of `total_calls.maxtest`, which is made
where there is none, and `total.maxtest` is left as it is: where the run adds records that the library's debug information
has, it says `not written: tests of the layouts of ...`, and `safeffi check` compares them. A file that cannot be written is
found before the first write, as far as the system says it. Where a write fails after another was made, the message names the
files that were written.

Exit 0 new files were written, whatever they leave to decide, or the declarations that were there now agree with the
header and nothing in them is left to decide. Exit 1 a record that was written differs from the library's debug information,
or that is damaged or of another build; something differs or is left to decide, or a declaration of the
directory keeps another from being added, as above; or the command wrote nothing: the header is not there or cannot be read
to its end, the library is not read, or is static for a target that links none, a pattern of `--only=` gives no function and no constant, `--type=` is no
name a type may have, `--output=` is a directory or the header itself, the directory holds a name of the header for
something else or does not compile with the new file or declares a part of it otherwise than the header, the file there
does not parse, declares no foreign
type `--type=` or changed while the command ran, a file of tests that `--tests` would write beside a new file is there, or
the one that it would add to is the file of `--output=` or the header or cannot be read, or a file cannot be written; or
the command line lacks `--library=`, `--type=` or `--output=`, or gives an option that only `check` takes. [`--metadata=`](#declarations-of-windows-own-functions)
has its own rules of the command line.

#### Declarations of Windows' Own Functions

Windows publishes the declarations of its API as metadata, the file `Windows.Win32.winmd` of the package
`Microsoft.Windows.SDK.Win32Metadata` on nuget.org; a `.nupkg` is a zip archive, with that file in it. The package's licence is
that of the Windows SDK, which you accept by using the package. Maxon ships none of it.

`--metadata=<file.winmd>` stands in the place of the header, for `generate` and for `check`. It is read for `x64-windows`
alone. A header is not given with it, and `generate` needs one of the two; `--include=` and `--safeffi-define=`, which are of
C, are refused beside it.

The run below reads a small test file of Maxon's own, `widgets.winmd`, whose functions are shaped as Windows' are:

```text
$ maxon safeffi generate --metadata=widgets.winmd --type=Widgets --output=widgets.maxon --only=OpenWidgetA --only=CloseWidget --only=OpenStoreW --only=CloseStore --only=FlushStore --target=x64-windows
wrote widgets.maxon: `Widgets`, 4 functions of widgets.winmd for x64-windows
no library was looked into: the test of the functions that --tests writes does, and so does `maxon safeffi check`
2 places to decide, marked in the file with its choices:
- OpenWidgetA: lpName, the result
assumptions:
- lent for the call
    OpenWidgetA(guard)
- lent: write `consumes` where C ends it (E3919 asks)
    OpenWidgetA(template), OpenStoreW(store)
- a text of `wchar_t` up to its zero, lent for the call: C does not keep it; where C keeps it, or reads past its zero, `ForeignPointer` to memory of C's
    OpenStoreW(path)
- the metadata states no alignment beyond what the fields need, so none is taken
    GUARD
left out:
- is declared by two namespaces of widgets.winmd, of 'widgets.dll' and 'stores.dll', and no library is given to tell which is meant
    FlushStore
the alias of a C enum holds every number of its type, since C may give one that no member names
the alias of a typedef has the whole range of its C type: narrow it to what the library's documentation allows
to hold these declarations to the metadata again, run `maxon safeffi check <dir> --metadata=widgets.winmd --target=x64-windows`
```

Beside the aliases, constants, foreign pointers and the record that the functions use, `widgets.maxon` holds
`let widgetsLibrary = ["widgets.dll", "stores.dll"]` and:

```text
foreign type Widgets has library widgetsLibrary
	// HANDLE OpenWidgetA(const char *lpName, enum WIDGET_ACCESS access, enum WIDGET_SHARE share, const struct GUARD *guard, enum WIDGET_CREATION creation, unsigned int flags, HANDLE template);
	// sets the last error: lastError().windowsError
	// lpName: in the code page of the machine, and `String` is UTF-8, so it is right for ASCII alone; `OpenWidgetW` takes UTF-16
	// lpName: String | Array with CInt8 | ForeignPointer
	// the result: CloseWidget ends one
	// the result: HANDLE | ForeignMaybeNull with HANDLE | ForeignPointer
	foreign function OpenWidgetA(lpName DecidePointer, access WIDGET_ACCESS, share WIDGET_SHARE, guard ForeignMaybeNull with GUARD, creation WIDGET_CREATION, flags CUint, template ForeignMaybeNull with HANDLE) returns DecideOwner
	// BOOL CloseWidget(HANDLE object);
	// sets the last error: lastError().windowsError
	foreign function CloseWidget(consumes object HANDLE) returns BOOL
	// enum STORE_ERROR OpenStoreW(HSTORE store, const wchar_t *path, unsigned int options, enum STORE_ACCESS access, HSTORE *opened);
	// opened: CloseStore ends one
	foreign function OpenStoreW(store HSTORE, path ForeignMaybeNull with WideText, options CUint, access STORE_ACCESS, mutates opened ForeignPointer) returns STORE_ERROR
	// enum STORE_ERROR CloseStore(HSTORE store);
	foreign function CloseStore(consumes store HSTORE) returns STORE_ERROR
end 'Widgets'
```

**The libraries.** With no `--library=`, each function is of the library that the metadata names for it, and `--only=` is
required, since the file has the functions of all of Windows. Functions of several libraries stand in one foreign type, which
[names them all](LANGUAGE_REFERENCE.md#foreign-libraries), each once without regard to case, as first spelled. No library
is looked into, so no test of a layout is written; the test of the functions that `--tests` writes, and `safeffi check`, say
whether the libraries have them. With `--library=<file>`, the functions are those of the metadata that the file exports,
whatever library the metadata names for one, so an import library of an API set or an umbrella loses none. What `--only=` asks
for and the file does not export is said: a function given by its whole name is named with the libraries of the metadata, and
of what a pattern matches in other libraries one line says how many there are and in which; a pattern that matches nothing else
is refused. The library that the metadata names chooses between two functions that two namespaces of the file hold under one
name, where it is one that the given file names; where that does not settle it and the file exports the name, it is left out
with both libraries.

**What `--only=` asks for.** A pattern gives functions and constants by name. With no `--only=`, which takes `--library=`, every function of the file that the library exports is
written, with the constants of the handles and the enums that they use, and no other constant. A name that the file has only in
its forms ending in `A` and `W` is refused, and both are named.

**Enums.** An enum of Windows' may have thousands of members, so it is written whole only where C reads it: a parameter that C
does not only write, a field of a record that is written, or what a function that C calls gives back. One that C only gives, by
a result, by a place that it writes or to a function that it calls, is written as its alias, with the members that `--only=`
asks for, and the output says how many it leaves. `--only=<ENUM>` writes the enum whole, and `--only=<member>` one member. A
later run that adds a function which reads the enum adds its members, and `check` compares each member that is declared.

**A type may stand differently in the metadata** than in the documentation of a function: one that is documented to give a
`LONG` may give an unsigned enum there, which `check` reports against a declaration that is written by hand.

**What the metadata says beyond a header** is written:

- a parameter that ends a value, as `CloseWidget`'s, is `consumes`: a function that a type, a parameter or a result names as
  what ends it takes its one parameter of that type so, and with none or several of that type nothing is said;
- what a function that ends memory takes by a pointer is a `ForeignPointer`, never a text or an array: C would end the copy
  that Maxon makes of one. A function ends memory where any place of the file names it as what ends a value (`FreeWith` or
  `RAIIFree`), whatever is asked for;
- a result, or a handle that C writes through a parameter, that some function ends is said to be so in the function's comment
  (`the result: CloseWidget ends one that is yours`); whose it is the metadata does not say, and what to declare it as is yours;
- a handle that a function borrows and that has constants is said to have them: no constant is a `foreign pointer`, so where
  one is passed, the parameter is written `ForeignPointer`;
- where C takes a handle for another one too and the run writes both, the assumptions say so: to pass it to a function that
  takes the other, the other is written in its place;
- a function that sets the last error says so (`sets the last error: lastError().windowsError`);
- a text in the code page of the machine that C reads is left to decide, among `String`, `Array with CInt8` and
  `ForeignPointer`: `String` is UTF-8, so it is right for ASCII alone, and the comment names the form that ends in `W` where
  there is one. One that C writes is an array. A result of such a text is left to decide too;
- an array that another parameter counts and that may be null stays an array, which is never null: the assumption offers `ForeignPointer` and
  `ForeignPointer.none` for that.

The other places to decide and the assumptions are those of a header: what C keeps, what may be null and whose a result is are
not all in the metadata, and the documentation of the function says.

**What is left out**, each with its reason: a variadic function; one that takes or gives a COM interface or a type of another
assembly; one that passes a record with a union of fields or a bit field, unless by a pointer that may be null, which is a
`ForeignPointer`; one imported by an ordinal, or from what is no library; a function that two namespaces hold and that no
library settles; one that is only for another processor, or that the file names no library for, where `--only=` asks for it;
and a constant that is a record or a GUID.

**Adding to a file** is as with a header: no line changes. An added function whose library the foreign type does not list is
named and not added.

**Checking.** `maxon safeffi check <dir> --metadata=<file.winmd>` compares the functions of the program's foreign types, by
name, and its constants, as `--header=` compares them; where two namespaces hold a name, the function meant is that of the
library that the foreign type names. `--json` says of each function what it says of a header's, with the metadata file as its
`header`. A name that the metadata does not have for the target, which a constant of the program may well be, is said of a
function as a header's check says it, and of a constant not at all. A declaration that hands a function which ends memory a
copy of Maxon's, as a `String`, an array or a record is, differs. Two things `check` does not say, since no rule for them is
certain: a handle that the function ends and the declaration only lends, and a function declared under another library than
the one that the metadata names, which a forwarder or an umbrella library may well have. An `A` function's text declared
`String` agrees, that being one of the choices of its mark. A project file has no field for a metadata file.

### Protocol output

Give standard output and standard error separate destinations. `maxon lsp`, `maxon dap`, `maxon mcp` and
`maxon debug --batch` reserve the original standard output for protocol messages. For `maxon mcp --http` this is
the single line announcing the endpoint. The language server's session process and the MCP server's `maxon lsp`
and `maxon spec --call` children each reserve their own output in the same way.

At startup each process keeps a private handle for those messages and redirects ordinary output to standard error.
If it refuses the command line, the error and any usage text or command list go to standard error together.
Compiler prints and the output of children that inherit standard output go to that log. The debugger captures the
program's output separately and sends it as events.

With standard error missing, the process discards diagnostics. With standard output closed, it processes requests
and discards protocol output. On Windows, if both streams share one handle, the process reserves it for messages
and discards diagnostics.

### The language server

`maxon lsp` speaks the Language Server Protocol over standard input and standard output: JSON-RPC messages with `Content-Length`
headers. An editor or the Claude Code plugin starts it. The server passes `--relayed` to the compiler it starts for the
session (below). The MCP server uses `--question=` to ask a child one question. Both options are unlisted. The server
answers from the compiler's checked state of the open texts,
never from tokens: its diagnostics are what `maxon lint` prints for the same texts, and hover, definition, references, rename, completion and
semantic tokens read what the check resolved and typed. A workspace symbol search lists what the checked modules declare.

**Lifecycle.** `initialize` returns the server's capabilities and its `serverInfo`: `name` is `maxon`, and `version` is the line
`maxon version` prints. It reads the workspace folders (`workspaceFolders`, or `rootUri` where none is named) and
`initializationOptions.trustedWorkspace` (a client that sends none is trusted). `initialized`, `textDocument/didSave` and any other
notification it has no handler for are accepted and ignored. `shutdown` answers `null`, and `exit` ends the process with code 0 after
a `shutdown` and 1 otherwise, as it does when standard input ends or a message cannot be framed (a `Content-Length` that is not a
run of digits, or a message past 64 MiB). A method that is not served is answered with error `-32601`. The capabilities are written
from the one roster of methods that also dispatches them: full text synchronisation, workspace folders (with change notifications),
`documentSymbolProvider`, `foldingRangeProvider`, `linkedEditingRangeProvider`, `definitionProvider`, `referencesProvider`, `hoverProvider`,
`implementationProvider`, `callHierarchyProvider`, `renameProvider`, `documentFormattingProvider`, `codeActionProvider` (kind `quickfix`), `semanticTokensProvider` (`full`, with the
legend below), `completionProvider` (trigger character `.`) and `workspaceSymbolProvider`.

**Documents.** Text synchronisation is full: every `textDocument/didChange` carries the whole document, and the last change of a
notification is its text. Positions are zero-based lines and UTF-16 characters. A document's uri may have any scheme: one that is
not a `file:` uri, an unsaved buffer included, is a program of its own, checked with the library. Every open buffer is read in place
of its file, so a name that only an unsaved buffer declares is seen by every other document of its project.

**A document's project.** The server holds one project for each root its open documents lie in, and checks it as a whole, once
for all of its open documents.

- A document is rooted first at the nearest source tier above it (the `runtime/`, `stdlib/`, `maxon-bin/` or `scriptlib/` of the compiler's home, which
  are read as `maxon check` reads them), and where it lies in none, at the outermost directory above it that holds a `.maxproj`
  file, as the command line takes it (see [Which project a path is in](#which-project-a-path-is-in)), stopping at the workspace
  folder that holds it. A client that names no folder gets the climb to the volume root; a folder added or removed with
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
- A document that no such directory roots is a program of its own, as `maxon check <file>` reads it; a test of the runtime (a
  `.maxon` file below the `runtime` directory of the `tests` directory of the checkout that holds the compiler, a directory called `tests` anywhere else granting no tier) is read, as there, as a module of its own in the
  runtime's tier, which the corpus compiles it in, where it may call `__Raw`, and a test of the library (below its `library`
  directory) is staged in the library as there, by its `// tier:` line. A program below that `tests` directory is checked with the
  support files that its `// with:` lines name, the open ones read from their buffers (docs/COMPILER.md, "Tests").
- A `.maxtest` file is checked in the project of its directory with its files of tests, as `maxon check --tests` reads it. A `.maxon`
  file is checked without them, as `maxon lint` reads it (what they name counts as used), and a question of the whole program asked from it reads them too (see
  "Questions of the whole program" below).
- A project file (`<name>.maxproj`) belongs to the project it describes: opening one on its own lists and loads that project (the
  first root its run names, or its directory where the workspace is untrusted, no target runs or the resolution names no root), and
  `maxon/listProjects` names that project, never the file. Its own diagnostics and requests come from the check of the file, its
  first target as the entry (see `check` above), so a project file with a `build` and no `main` is clean. A project file the disk
  does not hold (an unsaved buffer) is a program of its own and is not run.
- Where the `.maxproj` declares a target, the server runs the project file as `maxon test` does, each target in the order it is
  declared, beside the session. Each distinct pair of source root and program is a project. The server checks a file in
  its own program and publishes diagnostics for each marked directory with that program selected. References to a shared
  declaration and renames of it include callers in sibling programs. The first root that holds a document determines its project, and
  a document under the project file's directory that no target's root holds is a program of its own. A project file that declares no
  target leaves the project its directory, unless it does not parse, which refuses it. A project whose root a target describes is checked with that target's settings, its `defines`
  among them, as `check` of the root compiles it (see `check` above), so a define that names no constant is `E3149` there; a change of those
  settings makes the root another project, checked afresh.
- **The server runs a project file only in a trusted workspace.** `maxon/workspaceTrust` (`{ "trusted": true }`) changes the trust for
  the rest of the session and every open document is then placed and checked again. In an untrusted workspace the project is its
  directory, and a project file that would run a target carries one diagnostic of severity Information at the start of the file,
  with no code: `this project's source list applies once the workspace is trusted; until then the project is its directory`. It is
  published beside the diagnostics of the check of the file, never in place of them.
- **A project file carries the breaking changes since the compiler release that last built its project**, read from the
  project's record (see [Breaking changes since the last build](#breaking-changes-since-the-last-build)), each one diagnostic of
  severity Information at the start of the file, with no code: `This project was last built with maxon <release>. <version>:
  <change> Fix: <fix>`, newest first. A record that cannot be read or names no release is one error there instead, the sentence
  that refuses `build`. They are published in a trusted workspace and an untrusted one alike, since reading the record runs no
  project code, and the server never writes the record. The server holds the record's reading through the session's record of
  the disk, so the next change or request after a build rewrote the record publishes the project file again.

**While a project file runs.** The first run of a project file, and every run again after what it rested on moved (the project file,
every project file it delegates to, and each file its description declares in `inputs` and the header and the library of each C
library it lists, an absent one included, by its bytes: a
rewrite with the same bytes moves nothing, and a directory that comes where a file was absent moves it; and which project files the directories it looked for one in hold, its own, each it
delegates to and those above them: one that comes there, or goes, whatever its name; and where each of these paths leads: a link
along one that is pointed elsewhere moves it), holds back every document under it: none is checked, and nothing is published from a
source list the build may no longer use. A request about such a document is answered from the previous resolution, or, on the first
run, is parked until it ends (see "Parked requests" below). A file a run learns it rests on, which the run before it did not, is read only once the run ends: where it is
absent then, or was modified or created after the run began, the run may have read other bytes, and the project file runs again.
Where something moved during a run, the project file runs again, and so does another project file whose places that run moved; in one
chain of such runs no project file is run again twice. What moved before the first program of a run started is no program's doing, so
the project file it moved under runs again all the same, and begins a chain of its own. An edit made while the last program of a chain
runs is seen at the next `didOpen` or `didChange`: the server cannot tell it from the program's own write, so a notice of changed files
or a request does not run the project file for it. The same holds for an edit made at any time during the last run of a chain where a run
of another project file overlaps that one: when one run moves inputs of two project files, both run again together, and an input of
either that is edited before their programs start counts as written by a program. A notice that comes while a project file runs is taken
in when none runs, so where a program never ends, none is until the next `didOpen` or `didChange`. A process that a program leaves
running counts as the outside: one that goes on writing an input makes the project file run again without end. A project file that
declares an input its own program rewrites with other bytes runs again at every text: do not declare an output as an input. `maxon/projectLoading` is sent for every run, first or again, and one pair brackets one load of a project: `loading: true`
when the run begins, `loading: false` when the first check of the project it describes ends, or when the project file settles where
that project was loaded already (a run again). The run and that first check are one bracket on one path, the project file's
directory. The project file's
own code is checked first, and no target runs while that check finds an error. A run compiles the project file as the disk holds
it: an unsaved edit of an open project file changes the diagnostics published on it and leaves its project as the last run
described it, and saving it moves the file, which runs it again. Where an open buffer of the project file differs from the file on
disk, its check does not decide whether the targets run: the run begins, and its own compile judges the text on disk. A refused run publishes its refusal on the project
file, at the name of the target that was run, or at the start of the file where the whole file was refused, with no code and severity
Error, and the diagnostics of the documents it held are cleared, with a publish that states no `version`. What a refused run rested on is what it got as far as reading and what the run before it rested on, since a run that ends before it describes a build declares no input. A file that a run rested on and that is gone stays among what the project file rests on, since a run may leave out what is not there. Every run rests as well on the library and the runtime that its programs are compiled from. A check of a document reads the library, so after each the server asks the disk about every file of it that the check read otherwise than the last run did, and a project file that one of them moved under runs again; a server that runs from a checkout of the compiler also asks about the whole library and runtime at `didChangeWatchedFiles`, and, while the project file is refused, at every text and request. A run that the host refused (the program of the project file could not be written, started or removed, or was ended from outside: an exit of `0xc0000142` or `0xc000013a`, or a kill by SIGKILL, SIGTERM, SIGHUP or SIGINT) says nothing of the project, so the project file runs again at the next `didOpen` or `didChange`, which no program can have caused; a refusal that has a code of the compiler (a project file that does
not lex, or that declares no target and does not parse, the runner's compile errors, `E2074` for a project file below another project's, `E1904` for one that cannot be read) is
published with it. A target that describes no build is a refusal. The program a target starts runs with its standard input none,
its standard output dropped and its standard error retained for the refusal, with a console of its own on Windows (so that the end of the server's console cannot reach it as it starts, and Ctrl-C at the server's console does not), and it is ended when the session ends. That console has no window, so a program that asks
its question on the console itself, as a prompt for a password does, waits for an answer nobody can give until the session ends.

**Diagnostics** are published with `textDocument/publishDiagnostics` for every document of a project after its check, and cleared on
`didClose` and for a document that no project holds. A coded diagnostic has the compiler's code as `code` and
`source: "maxon"`. It has severity Warning for `W3001` and `W3002`, Error for an error code such as `E3005`.
Its range runs from the place `maxon lint` names to the end of that token. The untrusted-workspace note
above has severity Information and no code, and a refusal of a project file has none. A diagnostic that lies in a file no document
holds is published for that file, placed in the text the check read of it, and cleared once no project's check finds one there, which a
project leaving the session ends (its last document closed, its project file's settings or the workspace's trust changed, its
workspace folder removed); a refusal in a file the check read no text of (a
project file below the project) is placed at the file's start with an empty range. A diagnostic of a directory is shown at the start
of each source below it, published for it when no document holds it. A diagnostic at a place where nothing is on disk (a link
whose target is gone, a link that leads back into itself) is shown at the start of every document of the project, as no document
can place it, and so is one of a source that cannot be read, and one of the program as a whole, which has no place (a define that names
no constant, `E3149`), but for the claim that the program declares no `main` (`E3001`), which is withheld: a project the server
checks is often one file or a library's directory, whose program has its entry elsewhere. The `version` of the publish is the document's last.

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

**Static libraries.** No editor reports a change of a file that it did not open for, so the server asks a client that declares
dynamic registration of file watchers to watch each static library that a check read or looked for: one
`client/registerCapability` request for `workspace/didChangeWatchedFiles` for each file, for its creation, change and
deletion, with a relative pattern where the client declares `relativePatternSupport`. A notice of any watched file has every
project checked again.

**C libraries.** The check of a source root whose build lists [C libraries](#c-libraries) also says what `maxon check` says of
them, by the open texts: E3937 at the declaration, E3938 at the foreign type, E3939 in the header at the place where the reader
stopped, and at the project file where the header, the library or the file of declarations is not there. What the header does not
decide is not said, nor a constant of a one-target file that no header of the entry has. The server writes nothing for it: no
declaration, no lock and no agreement. While something is lacking, the program's own diagnostics are those of the program with
what `maxon build` would write.

- A header is read beside the checks and the requests, which never wait for it. The first diagnostics of a project are those of
  the program alone, and what its C libraries add is published once their headers have been read.
- What was read is kept in memory for the session, for every project that lists the same entry, and an edit of a declaration is
  compared with it. It is read again once a file that it rests on has changed, gone or come: the header, each header that this one
  includes, each place where one was looked for before it was found, and the library. The server sees that at the next change or
  request, with no notification, and says what it said before until the new reading has ended.
- An edit of a text stops no reading. A reading stops when its project leaves the session and when the session ends, and nothing
  is kept of it.
- A header or library that changes while it is read is read once more. Where it changes again, the other libraries are read
  without it, and it is read at the next check of the project, which a change brings.
- Where an agreement that a build kept holds, the header is read only once the declarations or the program are no longer those of
  the agreement.
- The header and the library of each entry are inputs of the project file's run, as those that it declares in `inputs`, so an
  `if File.exists(...)` around an entry is asked again when the file goes and when it is back. A header that was not there in any run
  of the session is known to the server only where the project file declares it in `inputs`.

**Quick fixes.** `initialize` advertises `codeActionKinds` of `["quickfix"]`. For a collection warning,
`textDocument/codeAction` offers “Accept W3001 here” or “Accept W3002 here”. This editor-only action inserts the
comment at the declaration's indentation immediately above it. It is never preferred or included in a combined fix.
For an error, the server offers the repair computed with the diagnostic against the text the editor last sent.
Each error with a fix whose range touches the requested range gives one action of `kind` `quickfix`, a `title` of the code, what the fix changes and
the message, `diagnostics` holding the diagnostic, and `edit`, a `WorkspaceEdit` whose `changes` are keyed by uri (a fix may edit
another file of the project). The action is `isPreferred` where the fix is the only change that keeps what the program means, and a
fix that is one of several choices is never preferred and never part of the action below. Removing an unused
acceptance is a single repair. A fix that would take another comment is a choice. The server
checks one target: where the program's own files read what another target answers otherwise (an `#if` on the system or the
architecture among them), a finding that nothing uses a thing (`E3064`, `E3092`, `E3219`, `E3229`) is published and offers no fix,
since what that target compiles may use it. The server also withholds the removal of an unused acceptance (`E3230`)
in that case. `maxon lint --fix` checks every target and repairs what none of them uses. Where the document has two or more fixes that
are each the only change, one more action, `Fix every problem of this file that has one repair`, applies them all in one edit; of two
edits that overlap, the first is taken. No `source.fixAll` kind is advertised.

**A buffer that does not parse.** A syntax error in a body refuses that body, and the check reads nothing of it; a declaration it
abandons is read as far as its name and the names of the typealiases and static lets its members declare. A name that the
resolve refuses, such as `low.fo` where `low` declares no `fo`, breaks its module as a syntax error does. A module that neither
has such an error nor reaches the module that has it, directly or through others, keeps every finding of its own, and breaking
or mending the buffer does not check it again; the audits of unused
declarations (`E3092`, `E3219`), which judge the whole program, report nothing while any error stands. Hover and definition at a position inside a refused body or an abandoned declaration answer the protocol's empty answer
(`null`). References and workspace symbol search return what the check read and warn where the list may be short ("Incomplete answers" below). A symbol rename needs a complete check. The outline, the folds and the linked names are
read from a parse of the text that recovers, so they answer meanwhile, and a block whose `end '…'` label is not typed yet is left
out of the outline.

**Requests served:**

| Method | Result |
|--------|--------|
| `textDocument/hover` | Markdown: the declaration as written in a `maxon` code block, the `//` comment lines right above it (skipping `// lint:` directives while keeping the prose above them), and what the check makes of it: a variable's type and the capability its holder has (`mutable`, `frozen`, or `any capability (only read)` for one that borrows, such as a loop variable or a borrowed result), a parameter's convention and what it asks of an argument, a type that cannot be dropped and the finalizers that end it, and, for a method, what a call does to its receiver. A `let` parameter lists what its calls pass it, as `called here with: mutable (main:24), frozen (main:25)`: each call's capability (`mutable`, `frozen`, or `any` where the argument does not make it certain), the function that calls (with its module's path when that is another module, and the file's name for a call outside any function) and the line, at most ten and then `and N more`; a send, a call through a function value or an interface and a defaulted argument are not listed. A function that may wait on another party says why, as `may wait: ...`, naming the function it calls that waits. A read of a local that was moved, is not yet assigned, is lent to a coroutine, borrows a value that changed, or holds a promise tied to other values says so in the words of the diagnostic, with `moved at line N` or `tied at line N`. A name the compiler declares (a built-in type, method or field) is shown by the signature its tables give it, and a typealias it declares by its definition, as `typealias Count = int(0 to u64.max) implements ElementIndex`. A [built-in function or method](BUILTINS_gen.md) also shows the help from its row. A built-in type's view (such as an array's `managed`) is shown as `name Type` with `View of` its owner. A member that the compiler gives and no source declares (`name`, `ordinal` and `rawValue` of a value or of `Union.case`, `allCases`, `allCaseNames`, `fromName`, `fromRawValue`, `clone`, the `hash` and `equals` of a payload-free enum, `self.handle`, an owner's `o.handle`, `min` and `max` of a sized integer, and `layoutInC` of a record) is shown by its signature, with the type the check gave it, then what it is, and `Member of` its type. A type that the compiler makes after a declaration (`Counter.handle`, `owner`, `request` and `Message`, `unionCases`, and a message's `sendError` and `awaitError`) is shown as `type Counter.handle`, then what it is, where the check takes the name. A keyword is described as one. Outside the library tiers, nothing is described for the raw surface, for a name that starts with `__`, which is the library's and the compiler's own, or for a member written on such a name (`__SpecCopy.isName`), but for the names a program may write (`__DebugStream`, `__EnumLookupError`, `__file__` and `__line__`). A value of a type of such a name, as a service's handle or owner is, has its members of plain names described. |
| `textDocument/references` | Lists the resolved uses of a function, method, type, field, enum case, typealias or local across the program and its files of tests. Set `context.includeDeclaration` to include declarations. A method and the requirements and implementations joined to it by conformance are queried together. The first request indexes the checked snapshot. A new check replaces it. If a module could hide a use, `window/showMessage` names it before the known locations are returned ("Incomplete answers"). |
| `textDocument/definition` | The declaration of the name under the cursor, in the same document, another file of the project or the standard library, as the check resolved it; a name the compiler declares itself, a view of a built-in type, a member that the compiler gives and a name the check read nothing of answer `null`. A type that the compiler makes after a declaration (`Counter.handle`, `Shape.unionCases`) resolves to that declaration's name, and a message's `sendError` or `awaitError` to its method; it is no use of the declaration to references or rename. A member resolves on the type of its receiver, and a declaration the open file may not name (by its visibility) answers `null`. A case written as a string or a character literal (`"North"`) is declared by the whole literal, quotes included, and a read of it (`Direction.North`) resolves there. |
| `textDocument/implementation` | For an interface, each type of the program and its files of tests that conforms to it, at the type's name, or at the extension that states the conformance. For a requirement of an interface, each method that meets it for a conforming type: the type's own, a default that an extension of an interface gives, and one of a conditional conformance. A method of the same name that no conformance joins to the requirement is not listed. Anything else answers an empty list. See "Calls and implementations" below. |
| `textDocument/prepareCallHierarchy` | The function, method or requirement named at the position, as an item of a call hierarchy, its name spelled with the type that declares it (`Account.deposit`); an empty list at anything else. |
| `callHierarchy/incomingCalls` | The declarations that call the item, in the program, its files of tests and the library modules it reaches. See "Calls and implementations" below. |
| `callHierarchy/outgoingCalls` | The declarations the item calls. See "Calls and implementations" below. |
| `textDocument/completion` | After `.` or while a member name is being typed: the members of the receiver as the compiler types it, found by checking a copy of the buffer with the cursor's line read as `_ = receiver.__maxonComplete`, so `x.` offers its members although the buffer does not check. A value offers its fields and instance methods, a type's name its cases and static functions, a service handle its own calls and the messages of its service, and each is offered only where the compiler lets the open file name it. Each also offers what the compiler gives it, where the compiler takes it: a value `clone` where its type can be copied, a value of an enum or a union `name`, `ordinal`, `rawValue` and the fields of a record raw value, an owner `handle` and everything a handle takes (its own calls and the messages), and `self` in a message or a factory `handle`; an enum's or a union's name `fromName`, `allCaseNames` (of a generic union, through a typealias of an instance), `unionCases` where the union has them and, of an enum, `allCases`, `fromRawValue` and the `hash` and `equals` it is granted; a service's name `handle`, `owner`, `request` and `Message` (through a typealias of an instance, `request` and `Message`), and an interface's `handle`; a message's name `sendError` and `awaitError`, where the compiler makes them; a sized integer's name `min` and `max`; the name of a record that C lays out `layoutInC`; and a union's case with a payload what its tag answers. Only a file of the library tiers is offered the raw surface (a built-in type's views, `managed` of an array and `inner` of a promise, and a method such as `cstr` of a `String`), a member whose own name starts with `__`, and the members of a type of such a name on that name (`__SpecCopy.`). A value of such a type, as a service's handle or owner is, offers its members of plain names to every file, as `__DebugStream.` and `__EnumLookupError.`, which a program may write, offer theirs. There is no completion of bare names. |
| `textDocument/formatting` | One edit replacing the whole document with `maxon fmt`'s layout, an empty list where it is formatted already and `null` where `fmt` refuses the text. The client's formatting options are not read. |
| `textDocument/documentSymbol` | The top-level declarations: functions, types, enums, unions, interfaces and extensions. |
| `textDocument/foldingRange` | Every block closed on a later line than it opens. |
| `workspace/symbol` | The declarations and members whose names contain the `query`, ignoring case, in every program the server holds and its files of tests: functions, tests, constants, typealiases, types, enums, unions, interfaces and extensions, and their methods, requirements, fields, cases, constants and typealiases, each member with its owner as `containerName`. A project's own modules are listed, not the library it reaches, and a module that several projects hold is listed once. The exact name comes first, then the names that begin with the query, then the rest, each by name and then by place; an empty query lists all of them, with no limit. If a module could hide a declaration, `window/showMessage` names it ("Incomplete answers"), and says nothing again while each search has the same warning. |
| `textDocument/linkedEditingRange` | A block's opening name and its `end '…'` label, edited together, with each `break` and `continue` that names a statement's label. |
| `textDocument/rename` | Returns one workspace edit for the declaration and every written use in every file of the program, its files of tests among them, using the same index as `textDocument/references`. It updates matching end labels and renames interface requirements, defaults and implementations together. A case that a literal names to `fromName` (`Shape.fromName("dot")`) is renamed between the quotes. A service message includes the cases of its request and message unions and its send and await error names. `Self` and `Message` keep their spelling. A case written as a literal keeps its raw value (`NewName = "North"`), and a foreign function with no `has symbol` gets one with its old name, so that it calls the C function it did. A statement label changes with its closing label and each `break` and `continue` that names it. A symbol rename returns `null` with a warning if any module failed to parse or check, a file cannot be named, code that `#if` leaves out may hold a use ("Incomplete answers"), the declaration or a related requirement belongs to the standard library, it is the `init` that `Type from value` calls, the new name is no name (letters, digits and underscores, not starting with a digit), or the new name is one that the program writes bare for the standard library's where the renamed declaration would capture it: `has stopPolicy Drain` under a rename to `Drain`, say, or a call of `print` under a rename of a function to `print`. The warning names the line; written `stdlib.Drain`, a name is not captured. A local reaches its scope and a parameter the function that holds it; a member reaches the declarations and extensions of its type, and a method of an interface those of every type that implements it; a declaration at the top of a module reaches that module; and each of the last two reaches every other module that sees the declaration. No edits are returned in these cases. |
| `textDocument/codeAction` | The quick fixes above. |
| `textDocument/semanticTokens/full` | Tokens with the legend `keyword`, `type`, `function`, `variable`, `enumMember`, `string`, `number`, `comment`, `capability`, `label` and no modifiers: exactly the types a token is sent with. A name is classed by what the check bound it to, a block label (after `end` always, and after an opener once an `end` of that name closes it) is a `label`, a capability word qualifying a type is a `capability`, and a document the check did not read is coloured by its tokens alone. |

Hover, definition, completion, semantic tokens and code actions are answered from the snapshot of the document's project as of the
document's current text, and the questions of the whole program from the one below, so a request that needs the check that runs is parked until it ends; the outline, the folds, the linked names and
the formatting never wait. A use of the standard library that its lint reads in a spec case (see `maxon lint`) is a location in
the spec file the case is written in, at the case's lines and columns, and the diagnostics of the cases of one spec file are
published on it.

**Questions of the whole program.** References, rename, implementations, call hierarchies and workspace symbols read the program with
its files of tests, those run by hand among them, whichever file they are asked in and whether or not a file of tests is open: they are
answered from a check of the project as `maxon check --tests` reads it. What is published does not change: the diagnostics of a source
file stay those of `maxon lint` of the directory, and a file of tests has none unless one is open. Only the files of the project are read, so
a call in another project of the workspace (the tests of a program kept in a project of their own) is not in the answer.

Where the directory has no file of tests, the check of the document answers, and nothing more is held. Otherwise the first question asked
while no file of tests is open waits for a second check of the project, shown by `maxon/projectLoading` as the first check is, and later
ones are answered at once. The server then holds two checked states of the project, each brought up to date after an edit, and so about
twice the memory: for the compiler's own `maxon-bin/`, 1.2 GB before the first question and 2.4 GB after it, with a wait of 10 to 25 s. While
no file of tests is open, the second is dropped ten minutes after the last question it answered, or as the last document of the project closes, and the
next question checks it again. The server logs the drop (`window/logMessage`, `maxon: dropped, with its tests, after its last question: <directory>`)
and reuses the memory for its next checks; only a part of it goes back to the system.

**Calls and implementations.** A call hierarchy answer holds one entry for each caller or callee and each way it is reached, with every
place of the caller that causes it in `fromRanges`. A call that the source writes of the declaration itself has no `detail`; any other
entry's `detail` says how it is reached:

| `detail` | Entry |
|----------|-------|
| `through <Interface>.<method>` | The call names a requirement of an interface, and this method is one that a type's conformance joins to it: it may run. The type implements the interface of the call's receiver, the one of an interface value or a handle, or every interface that bounds the type parameter, a capability such as `Copyable` excepted: so a call through `B`, which extends `A`, lists no method of a type that implements `A` alone. A send through an interface handle reaches only the messages of services. |
| `made by the compiler for interpolation`, `… for an operator`, `… for a for loop`, `… for a literal or conversion` | A call the compiler makes: a `toString`, an `equals` or `compare`, the calls of the iteration protocol, the `init` of a `Type from value` or a map literal and the `create` of a range value. Its range is the expression that causes it. Through a bound or an interface value both marks are written, joined by `, `. |
| `made by the compiler for a backlog policy` | A send of a message runs the `admit` of its policy and the `shed` of each shedding policy of its service. Its range is the name of the message sent. Through an interface handle, the hooks of each message that may run are listed, with `through …`. |
| `made by the compiler for a stop policy` | A send or a post of a message to a service with a stop policy of its own runs its `atStop`. Its range is the name of the message sent, or the message posted. Through an interface handle, the hook of each service whose message may run is listed, with `through …`. |
| `made by the compiler for a log sink` | The write of a log sink calls the `write` of its writer: for the sinks of a `LogRoot` that take a program's writer, the library's writer, whose own call of `LogWriter.write` leads on to the program's. |
| `run when the service ends` | The `finish` of a service that implements `Ends`. The caller is the service's declaration, and `fromRanges` is empty, since no call is written. |
| `run when the posted message is delivered` | `h.post(m)` makes a message that the runtime delivers later, for a `Timer`, a `notifyStopped`, a socket's readiness or a process's end, and `m` is written as a case: the handler of that case, listed under the declaration that writes the `post`. Its range is `post`. A posted message runs no `admit` or `shed` of a backlog policy. |
| `may run when the posted message is delivered` | As above where `m` is written as no case, such as a variable: each message of the service that a post may name, which is one whose handler returns and throws nothing. |
| `made by the compiler in place of a built-in` | A method of the library that runs where the source calls a built-in: the `equals`, `contains` and `containsSequence` of an array whose elements are compared by their own `equals`, and the `async` call of a built-in. Its range is the name the source writes. |
| `taken as a function value` | The caller names the function as a value and does not call it there. |
| `a call of a function value` | An outgoing call of a value of a function type: the item is the expression called, since which function it holds is not known. |

The calls of a constant's, a field's default's or an enum case's initialiser are listed under that declaration. A method the compiler
provides with no declaration (the `hash` and `equals` of an enum, the lookup of a case by its raw value or name) has no item. The code of
a generic function is one, whatever types it is used at, so a call through a bound is listed for every type argument: the callers of a
key's `hash` are the library's functions that hash through `Hashable`, and the callers of `Map.insert` are those of every key type.

An item carries in its `data` the document its hierarchy was prepared in, whose project answers its expansion, so an item of a file that
is not open can be expanded, and the kind of declaration it is, which tells a requirement from a method of the same name. An item sent
back stands for the declaration at its place with its name and kind, or else, where the text has moved it, for the one declaration of its
name and kind in its file. Where the file holds none, or more than one, the answer is an empty list and `window/showMessage` says that the
declaration has moved or is gone, to ask for the call hierarchy again; an empty list with no such message holds no call. A value that is
called is no declaration, and expanding its item answers an empty list.

The first such request indexes the checked snapshot, apart from the index of the uses, and a new check replaces it. Where a module could
hide an entry, `window/showMessage` names it before the answer, as for references.

**Incomplete answers.** An answer about the program (references, rename, implementations, call hierarchies and workspace symbols)
names each module that may hide one of its entries. A module hides one in two ways. It did not parse or check whole, or a place
in it cannot be named. Or code of it that `#if` leaves out of this build writes a name that an entry could be written with:
nothing resolves such code, so the name is all that is compared, and another declaration of the same name lists the module too.

| Request | Lists a module whose left-out code |
|---------|------------------------------------|
| references, rename, incoming calls, implementations | writes the declaration's name, where the module could name the declaration by its visibility. For a local, only code inside its own function counts. A module of the standard library counts only where the declaration is the library's or meets a requirement of the library, or, for the conformances below, where the interface is the library's. |
| references and rename of a parameter, or of a union case's payload | writes its name inside its own function, or writes both its name and the name of the function or case that takes it, where the module could name that function or case: a call labels the argument with the name. |
| references, rename, implementations and incoming calls of a requirement, or of a method that meets one | also writes the name of the interface that declares the requirement, or of one that extends it, where the module could name that interface: such code may state a conformance, which writes no method's name. |
| references, rename and incoming calls of a method whose name an interface requires | also writes both the name of the method's type and the name of that interface, or of one that extends it. |
| implementations of an interface | also writes the name of an interface that extends it. |
| outgoing calls | writes any name within the declaration whose calls are asked, or the name of the interface of a requirement that those calls name or run a method through, or of one that extends it. |
| workspace symbols | is the program's own and writes a name that contains the query, ignoring case. |
| any of them, asked from a position in left-out code | holds that position. |

The names that left-out code writes include no reserved word, so for a declaration named by one (`to`, `from`), any name in a
module that could name the declaration counts. A call that nobody writes (an interpolation's `toString`, an operator, a `for`) writes
no name, so left-out code that makes one lists its module only where it writes one of the names above.

The warning is one `window/showMessage`, with `References`, `Symbols`, `Call hierarchy`, `Incoming calls`, `Outgoing calls` or
`Implementations` before it, and `Cannot rename because references` for a rename:

- `References may be incomplete in a, b.` (modules that did not parse or check whole)
- ``References may be incomplete in c, where `#if` leaves code out.``
- ``References may be incomplete in a, b, and in c, where `#if` leaves code out.``

**Parked requests.** A request that needs a check, or whose document is not yet placed (its project file's first run), is parked, and
the server answers each parked request again, in the order the requests came, after every event it takes in. A request whose document
changed or closed before its answer is answered with error `-32801` (ContentModified), and one still parked when the session ends with
`-32800` (request cancelled), as is one that the client cancels while it is parked (`$/cancelRequest`): a check that only cancelled
requests waited for stops. Otherwise it is answered from the check as of the document's text. A request that is not parked is answered
although it is cancelled. Completion, which checks a copy of the
buffer, is answered when that check ends, and with `-32801` when a change to the document stopped it.

**Ids.** A response carries its request's `id` as the text it came as, a number of any size or spelling included, and ids are
compared as that text: `1` and `1.0` are two ids, so a `$/cancelRequest` names a request by the spelling it was sent with.

**`maxon/generateIR`** is a request that is not advertised. It compiles a source text in memory for the host and returns its Target IR,
which the VS Code Compiler Explorer shows. Its params are `source` and `filename`, both required (otherwise `-32602`); the text is the
one file of a program, compiled as the file at `filename`, which is read relative to the server's directory: where that file lies in a root
that a `.maxproj` file describes, it is compiled with that root's settings (the project file is run first, as for a document there, and the
request is parked until it has), so a `defines` entry that the compile refuses is the answer's error, and where it lies in none, as a program
of its own; the result is
`{ "ir": "…", "errors": [ { "message": "…", "line": 1, "column": 1 } ] }`, where `ir` is the text `maxon build --emit-ir` writes and is empty
when the compile fails, and `line` and `column` are 1-based. The compile runs outside the session, so later requests may be answered
before it; one still compiling when the session ends is answered `-32800` (request cancelled).

**`maxon/listProjects`** is a request that is not advertised and takes no params. It lists the projects of the open file documents,
one entry for each distinct root:
`{ "projects": [ { "rootPath": "/home/me/app", "isSingleFile": false, "fileCount": 12 } ] }`. `isSingleFile` is true where the
document is a program of its own, and then `rootPath` is that file and `fileCount` 1; otherwise `fileCount` is the number of source files
(no file of tests) the project's last check read below `rootPath`, and 0 for a project not held. The request is parked until every
document is placed (a project file's first run has ended) and the project of each is settled, and is answered `-32800` where the session
ends first.

**`maxon/projectLoading`** is a notification the server sends: `{ "rootPath": "…", "loading": true }` when a load of a project begins and
`loading: false` when it ends, one bracket for each load. The first check of a project that is a directory is one load, ended whether or
not a change superseded it, and so is the first check of the project with its files of tests, which the first question of the whole program
may wait for. For a project a project file describes, the load is the project file's run and the first check of that
project together: `true` when the run begins, `false` when that check ends, or when the run settles where the project was loaded
already, and `rootPath` is the project file's directory even where a target describes a subdirectory. A program of its own is
announced no loading. `rootPath` is spelled as `maxon/listProjects` spells it.

**`maxon/compiler`** is a request that is not advertised and takes no params. It names the compiler that answers the session:
`{ "path": "/home/me/maxon/maxon-bin/.maxon/maxon", "checkout": "/home/me/maxon" }`. `path` is the absolute path of the executable
the session's commands run (`maxon test`, `maxon-dev spec-test`): a checkout's `maxon-bin/.maxon/maxon` where the session is served
for one (see below), and otherwise the server's own, as read when it started. `checkout` is the absolute root of that checkout, or
`null` where there is none: a workspace the client states untrusted, or one with no checkout among its folders. The server answers
the request itself, so it answers while no compiler serves. The choice is made once, by `initialize`: a later
`maxon/workspaceTrust` changes neither who serves the session nor what `maxon/compiler` answers.

**The session and its compiler.** `maxon lsp` holds no session itself. It starts a compiler for it,
`<compiler> --exit-on-stdin-eof lsp --relayed`, relays every message both ways, with request ids of its own toward the compiler,
and replays the session (`initialize`, `initialized`, the workspace notifications and every open document at the version the client
last sent) whenever that compiler is replaced or ends. When `initialize` names a workspace folder that is a checkout of the compiler
(it holds `stdlib/`, `runtime/` and `maxon-bin/`) and the workspace is trusted, the compiler is that checkout's
`maxon-bin/.maxon/maxon`, even where the server is that build itself. Otherwise it is the server's own executable, and the server
answers `initialize` itself, without waiting for its compiler. After `initialized` the server asks the client to watch the
executable, with a `client/registerCapability` request for `workspace/didChangeWatchedFiles` (a relative pattern where the client
declares `relativePatternSupport`, an absolute one otherwise), so a compiler rebuilt there, or written there by `maxon upgrade`,
takes over the running session. A client that does not declare dynamic registration of file watchers gets the new one only at the
next start of the session, and is told so once, in a `window/logMessage`, where the compiler is a checkout's. Each request still
waiting when the compiler is replaced is answered with error `-32801` (ContentModified), and while no compiler is built into the
checkout every request but `maxon/compiler` is, and the server answers `initialize` itself. An executable still open for writing
when the server starts it is awaited, not reported as unstartable: it is checked again on a pause that doubles from about 10 ms to
about 1 s, with no bound on the wait, and a wait of about 30 s is reported once in a `window/logMessage`. A compiler that cannot be
started, one that something else ends before its first message (the kill with which macOS ends the start of a binary written in
place over one that ran, until the write settles), or a binary that cannot be read, is tried again on the same doubling pause,
since what refused or ended it (a scanner holding a binary just written, a permission) can clear with no change to the file. So is
the server's own executable while it is gone, and a request then looks for it again at once. A compiler is started again only when
its pause ends, never sooner at a notification of a binary that has not changed. The failure is reported once for each version of
the binary (a binary that cannot be read, once for each failure until it is read), and only then does the pause begin again at
about 10 ms. A newer version that cannot be started leaves the one that serves in place. What the compiler writes to its standard
error, up to a cap, is reported in a `window/logMessage` with the next message either side sends. Messages of the server that
relays start `maxon lsp: `.

**When the compiler ends.** A compiler that ends in any other way, by itself (a panic is the usual one) or by something else, does not
end the session. Each request it had not answered is answered with error `-32801` (ContentModified), what it had the client show or
register is taken back unless the next compiler shows it again, and the session is replayed in a new one, on the same doubling pause.
Each end is reported in a `window/logMessage`, with what the compiler wrote to its standard error, of a long text its beginning and its
end. The relay reports a compiler defect when the evidence points to the compiler. An external kill, such as a kill on Linux or macOS
or `Stop-Process` on Windows, counts as an end from outside. On Windows, both `taskkill /F` and a language server that loses its input
before shutdown can exit with 1. The relay reports that code without assigning a cause and treats it like an end from outside. If it
happens twice at the same unanswered request alone, the relay treats the second end as a compiler defect and refuses that request until
a change. When the relay closes the compiler's input or ends the session on `exit`, code 1 needs no report.

After a compiler defect the replay checks every open document's project twice, first with one task at a time and then as the compiler
usually runs, and records what it is at, so what is told of its end names the stage, and the function, file and line or the module
(``while checking /work/app, lowering `total`, /work/app/sum.maxon:12``). After an end that something else brought, the first replay
checks each project once, as the compiler usually runs, and records nothing; only where that one ends too does the next one check twice
and record. A compiler that records and writes nothing for 120 seconds while it compiles is ended, which counts as an end of its own; a
project file's program that it runs may be silent for longer. What follows depends on the replay:

- **It does not end.** The service goes on, and the user is told once, in a `window/showMessage`, with what the compiler was at and,
  where the replay recorded, that no module can be named.
- **It ends by itself as it runs as usual, and not with one task at a time.** The death may be a fault of order, or the compiler did not
  answer that way, and the message says which. The session goes on with one task at a time, which is slower, until another version of the
  compiler takes over, and a `window/showMessage` says so and names the modules that were being compiled.
- **It ends, and a second one without maxon's disk cache does not.** The session goes on without the cache
  (`MAXON_RUN_CACHE_ROOT=off`), and a `window/showMessage` says so. `maxon cache clear` empties the cache.
- **Both end.** The project that the compiler was checking is held: it is not checked until one of its files changes, each of its open
  documents shows one diagnostic that says why, and each request on them is answered with the same words and error `-32801`. The
  session is replayed without it, so every other project is served as before. A document always held this way costs four starts of the
  compiler, whatever is typed meanwhile, and each further project that ends it one more.
- **Both end while they check no project that the relay knows of.** This is also so for a compiler too old to say what it is at.
  Nothing is checked until a file changes, and every open document says so.

An end that something else brought, such as a kill, says nothing of the order of tasks, of the disk cache, of the request that the
compiler was at or of the text it was given, and nothing is concluded from it: the session is replayed as before, and the request may be
asked again. Ends are counted all the same, as the system may end the compiler for the memory that a project takes: the third in a row at
one project holds that, the third at one request refuses it, and after three replays in a row that end at no project that the relay knows
of nothing is checked until a file changes.

A change of a held document, of a file of its project on the disk, or of which of its documents are open starts one more compiler beside
the one that serves. It is given the last text of every open document, but for those of another held project that nothing changed since it
last ended a compiler. If it does not end, each held project that it was given is served again, with all its documents; if it does, the
project that it was checking stays held, but where something else ended it, it is started again, three times at most. A document opened in
a held project is held until it was tried so. Once three such compilers in a row were started for one held project by files on the disk
alone, the next is started only when a document of it is edited, opened or closed, which a line of the log says; the same holds where
nothing is checked. A file that a held project reads from outside its own directory, such as one of a dependency, is not known to be read
by it: edit, open or close one of the project's documents after such a file changed.

A request at which the compiler ends by itself is not asked again on the same document until that changes, and is answered with error
`-32801` that names it. At the third end in a row at the same method on the same document, with no such request answered between them, it
is not asked again until the document is closed and opened again, and the message that tells of that end says so. Every other request, and
that one on another document, is served as before.

An edit that ends the compiler where the replay, which is given the last text, does not is told of twice; at the third such end in a row
for one project, with no edit of it checked between them, the project is held. Where the compiler was at several pieces of work as it
ended, none of them is held or refused for that end alone: each is counted, and the third in a row holds it.

A new version of the binary begins anew, with nothing held. No more than a few compilers are alive at once; where one more would
pass that bound, everything is held in the same way and the log names the bound.

### The MCP server

`maxon mcp` speaks the Model Context Protocol to an agent over standard input and standard output, or over MCP Streamable HTTP on
`127.0.0.1` (`--http`). An agent starts it (Claude Code does through the repository's `.mcp.json`, whose command is `maxon` with
the argument `mcp`, so that no session holds a checkout's compiler open). Most of its tools run the compiler's own commands and
answer what they print; the server answers `lookup_error_code` itself. It also serves two skills, the rules
of Maxon and of Canra specs, as resources.

| Option | Meaning |
|---|---|
| `--http` | Serve MCP Streamable HTTP on `127.0.0.1` with a port chosen by the operating system. |
| `--http=<port>` | Serve MCP Streamable HTTP on `127.0.0.1:<port>` (`1` to `65535`). Loopback-only: host spellings, `0`, out-of-range ports and non-numbers are refused with exit 1. |
| `--exit-on-stdin-eof` | End the HTTP server too when standard input closes, as every command takes it (see [Exit Codes](#exit-codes)); the server exits with its usual code. |

**Revisions.** The server serves two revisions of the protocol, and each message says which it is of. A request or notification
whose `params._meta` names `io.modelcontextprotocol/protocolVersion` is of the stateless revision `2026-07-28`, on either
transport: it needs no handshake, and its `_meta` must also hold the object `io.modelcontextprotocol/clientCapabilities`
(`-32602` without it). A version other than `2026-07-28` is `-32022`, with `data` `{"supported":["2026-07-28"],"requested":...}`.
Over standard input a message that names none is of `2025-11-25`, which a client opens with `initialize`, and messages of the two
may come in turn. HTTP serves `2026-07-28` alone.

**The stateless revision.** Its methods are `server/discover` (`supportedVersions`; `capabilities`: `tools`, `resources` and
the extension `io.modelcontextprotocol/skills`; and `instructions`), `tools/list`, `tools/call`, `resources/list`,
`resources/read`, `skills/list`, `skills/get` (see "Skills" below) and the notification `notifications/cancelled`. Any other is
`-32601`, `ping` and `initialize` among them. Each result holds `resultType` `complete` and, in `_meta`,
`io.modelcontextprotocol/serverInfo` (`name` is `maxon`, `version` is the compiler's version). The results of `server/discover`,
`tools/list`, `resources/list`, `resources/read`, `skills/list` and `skills/get` also hold `ttlMs` `300000` and `cacheScope`
`public`.

**Revision 2025-11-25.** `initialize` answers `2025-11-25` for any revision the client asks for, the capability `tools`
(`listChanged` is false), `serverInfo` and `instructions`. `notifications/initialized` is accepted and ignored, `ping` answers an
empty object, `tools/list` and `tools/call` are served, a `server/discover`, which names no revision, is `-32602`, and any other
method is `-32601`. `instructions` is, in both revisions, the preamble of [Writing Maxon Code](WRITING_MAXON_CODE.md): the text
between its title and its first section.

**Skills.** The server holds the skills `writing-maxon` and `canra-specs` of the extension
`io.modelcontextprotocol/skills`, generated from [Writing Maxon Code](WRITING_MAXON_CODE.md) and
[Canra specs](CANRA_SPECS.md). Each is a folder of Markdown files, its main file (SKILL.md) first, whose URIs are `skill://<name>/<path>`.
`skills/list` answers every skill: the `uri` of its main file, its `frontmatter` (`name` and `description`) and its
`resources`, each file with its `uri`, `digest` (`sha256:` and 64 hex digits) and `size` in bytes. `skills/get` takes the `uri`
of a main file and answers that `skill`. `resources/list` lists every file of every skill, and `resources/read` answers the
`text` of one, as `text/markdown`. A URI that names none is `-32602`.

**Stdio framing.** Without `--http`, a message is one JSON object on one line, ended by a line feed, in both directions; a message
holds no line feed (JSON escapes one inside a string), and a blank line is ignored. A line over 64 MiB ends the session. The
server prefixes its own diagnostics on [standard error](#protocol-output) with `maxon mcp: `. The server exits 0 when
standard input ends or when it receives an `interrupt` or `terminate` signal, and 1 when a read of standard input fails
or a line passes the cap.

**HTTP transport.** With `--http`, the server binds `127.0.0.1` only (exiting 1 naming `127.0.0.1:<port>` and the reason if binding
fails) and writes one flushed JSON line on standard output: `{"endpoint":"http://127.0.0.1:<port>/mcp"}`. Repeating `--http`
is refused by name with exit 1. Nothing else is ever written to standard output; diagnostic lines go to standard error starting
`maxon mcp: `. The server accepts up to 32 connections. Further clients wait in the operating system's backlog until a
connection ends. Each connection can have only one request awaiting an answer. The server checks the request head through the
`Content-Type` check below before reading the body or sending `100 Continue`. It then limits the body to 64 MiB (`413` with an
empty body past the limit). The first failed check returns a JSON-RPC error with `Content-Type: application/json`; its `id` is
`null`, but the request's for a check of a request that parsed:

- `Host` must be `127.0.0.1:<port>` or `localhost:<port>` (`403` otherwise); `Origin`, when present, must be `http://` plus one of
  those (`403` otherwise).
- A repeated `Host`, `Origin`, `MCP-Protocol-Version`, `Mcp-Method` or `Mcp-Name` header is `400`.
- Any path other than `/mcp` is `404`. Any method other than `POST` is `405` with `Allow: POST`.
- A `POST` whose `Content-Type` media type is not `application/json` (parameters such as `charset=utf-8` are allowed) is `415`.
- A `POST` body must be one JSON-RPC 2.0 object (`400` otherwise; batches are refused `400`).
- An `initialize` request that names no revision is `400` with `-32022`, whose message names `2026-07-28` and whose `data`
  holds it as `supported`: the handshake is a method of `2025-11-25`, which is served over standard input alone.
- A request's headers must say what its body does (`400`, `-32020`, otherwise): `MCP-Protocol-Version` is present and, where
  `params._meta` names a version, equal to it; `Mcp-Method` is the method; and for `tools/call` and `resources/read`, `Mcp-Name`
  is `params.name` or `params.uri`. A value written `=?base64?<text>?=` is the Base64 of the UTF-8 it stands for.
- A request that names no revision is `400` with `-32602`; one of a revision not served, or with no client capabilities, is
  `400` with the errors of "Revisions" above.
- A method the server does not serve is `404` with `-32601`.

A notification or a client's response is answered `202` with an empty body, whatever its headers. An `Mcp-Session-Id` header is
ignored and the server mints none: each `POST` owns its call, so equal request ids of two `POST`s are two calls. A request's
`POST` is held open until its call finishes; calls run concurrently. A call answered within 5 seconds of its start is `200`
`application/json`. One still running then is answered `200` `text/event-stream` with `X-Accel-Buffering: no` and
`Cache-Control: no-cache`. Each event of the stream ends with an empty line and is either `data: ` and one JSON-RPC message, or
a comment line. On the schedule of **Progress**, a call whose `params._meta` holds a `progressToken` is sent its notification
and one without is sent the comment `: running`. The last event is the call's response, and the stream ends after it; a call
past its deadline is answered so there. A request refused before its call starts keeps its status. A server that ends closes
the stream with its body unfinished, and waits about 2 seconds at most for a client that is not reading.

**A client cancels a call by closing its response**, or only its own sending side: the server ends the call as
`notifications/cancelled` does over standard input, a `debug_*` call's session with it, and writes nothing more for it. A call
that the server ended at its deadline by then has its answer thrown away; a spec tool's child keeps the deadline itself, so one
that still runs past it is ended with its client. A `notifications/cancelled` that is POSTed is accepted and ends no call.
Without `--exit-on-stdin-eof`, closing standard input does not end the HTTP server.

**Lifecycle.** When standard input ends (on stdio, or on HTTP with `--exit-on-stdin-eof`), or when the server receives an
`interrupt` or `terminate` signal, it ends the process tree of every call still running and of every debug session, stops the
requests of every spec call, answers none of them but one that is finding out what the compiler was at (below), removes its
scratch directory and exits 0. A further `interrupt` or
`terminate` while it does that neither cuts the cleanup off nor changes the exit; a server whose cleanup hangs is still ended by
SIGHUP, SIGQUIT or SIGKILL. On Windows, a killed server's child processes end with it.

**Tools.** `tools/list` lists them, and `tools/call` runs one. Each is listed with its `title`, its input schema, its
`outputSchema` (the shape of its `structuredContent`: an object that requires `tool`, describes every other member the answer may
hold, and allows others) and its `annotations`: `readOnlyHint` is true of `lookup_error_code`, `spec_search`, `spec_outdated`,
`version` and `breaking_changes`; `idempotentHint` of `build`, `check`, `dump_ir`, `fmt` and the five tools that ask a question
of the checked program; `destructiveHint` of `execute`, `test`, `spec_add`, `spec_update`, `debug_start`,
`debug_continue`, `debug_step` and `debug_stop`; and `openWorldHint` of the tools that ask canra.dev and of those that run the
program or a project file, `build`, `check`, `test`, `execute` and `debug_start` among them. Every tool takes `timeoutSeconds`, a
whole number from 1 to 3600 (default 600; a `debug_*` tool's bounds one call, see "Debug sessions" below, and a spec tool's
its requests to canra.dev, see "Spec tools"). Every `debug_*` tool but `debug_start` also takes `session` (required: the
handle that `debug_start` answered), which the rows below leave out. A call whose arguments the tool does not take (an undeclared name, a value of
another kind, an empty text, a required argument that is absent) is answered, before anything runs, as an error result that
names the argument; a name that is no tool is error `-32602`. The text of a call's arguments reaches the compiler the call runs on
its command line, which holds at most 32766 bytes, counted with its quoting as Windows writes it, on every host; a call whose
command line would be longer is answered as an error result that says so, and that compiler is not started. `source` is written to
a file, and `expression`, `condition` and a breakpoint's `target` are sent to the debugger's input, so none of them is counted.

| Tool | Runs | Arguments |
|---|---|---|
| `build` | `maxon build [<path>] [--output=<output>] [--target=<target>] [--emit-ir] [--rebuild]` | `path` (a file or a project directory; the server's working directory when neither it nor `source` is given), `source`, `output`, `target`, `emitIr` and `rebuild` (true or false) |
| `execute` | `maxon execute <path> [<arguments>...]` | `path` or `source` (one of them), `arguments` (a list of text, each handed to the program untouched) |
| `test` | `maxon test --json [<path>] [--filter=<pattern>]... [--vector=<id>]` | `path` (a project directory or one `.maxtest` file; the working directory when absent), `filter` (a list of text, each passed as `--filter=<pattern>`), `vector` (the id of one vector of a saved spec, passed as `--vector=<id>`; see [Saved specs in a test run](#saved-specs-in-a-test-run)). The `report` holds each test's `specs`, and `vectorNotRun` where no spec ran the id, which makes the call an error; `unopenedSpecs` comes only with no `path`, `filter` or `vector` |
| `fmt` | `maxon fmt <path>` | `path` or `source` (one of them): formats the path in place, or answers the source formatted |
| `check` | `maxon check <path>` | `path` (required) |
| `references` | `textDocument/references` of the language server | `path` (a source file), `line` and `character` (required, zero-based, the character in UTF-16 code units) and `includeDeclaration` (default `false`) |
| `incoming_calls` | `textDocument/prepareCallHierarchy` and, for the item it prepares, `callHierarchy/incomingCalls` | `path` (a source file), `line` and `character` (required, zero-based, the character in UTF-16 code units): the callers of the function, method or requirement there |
| `outgoing_calls` | `textDocument/prepareCallHierarchy` and, for the item it prepares, `callHierarchy/outgoingCalls` | `path` (a source file), `line` and `character` (required, zero-based, the character in UTF-16 code units): what that declaration calls |
| `implementations` | `textDocument/implementation` | `path` (a source file), `line` and `character` (required, zero-based, the character in UTF-16 code units): the types that conform to the interface there, or the methods that meet the requirement there |
| `workspace_symbols` | `workspace/symbol` | `path` (a source file of the project to search, not a directory) and `query` (required, not empty: part of the names to find) |
| `dump_ir` | `maxon build <path> --emit-ir --output=<scratch>` | `path` (required): answers the IR the build wrote, and removes the build |
| `lookup_error_code` | The server looks up an error or warning in its own copy of the compiler's diagnostic table (`maxon-bin/diag/codes.tsv`). | `code` (required) accepts `E3014`, `3014` or `W3001`. Digits alone name an error, so use the `W` prefix for a warning. |
| `spec_search` | what `maxon spec search <query>` does, see "Spec tools" below | `query` (required: the words to find, as one text of at most 1000 bytes, which must hold a word), `page` (a whole number from 1 to 100000, default 1) |
| `spec_add` | what `maxon spec add <spec>[@<version>]` does | `spec` (required: `<owner>/<name>`), `version` (the version to save, the latest when absent), `path` (a directory or file of the project whose saved specs are read and written; the working directory of the server when absent) |
| `spec_outdated` | what `maxon spec outdated` does | `path` (as `spec_add`) |
| `spec_update` | what `maxon spec update [<spec>]` does | `spec` (`<owner>/<name>`; every saved spec when absent), `path` (as `spec_add`) |
| `version` | `maxon version` | `path` (the compiler that answers for it is the one that runs; the working directory when absent) |
| `breaking_changes` | `maxon breaking-changes --json [<path>] [--since=<since>]` | `path` (a project directory or a file in it, whose record of the compiler release that last built it is read; the working directory when absent), `since` (a release, `X.Y.Z`, to list the changes since in place of the record's; no project is needed): answers the document as `report`, `{recordedVersion, compilerVersion, changes}` with each change `{version, change, fix}`, newest first, `recordedVersion` absent where the project has no record, and writes nothing |
| `debug_start` | opens a debug session and answers its `session` handle: after a `maxon build` of `path` or `source`, a child `maxon debug --batch --commands=- --stop-timeout=<seconds> [--trace] [--env=<NAME=VALUE>...] <exe> -- <arguments>...` | exactly one of `executable` (a program built without `--no-debug-info`, its `.mxdbg` sidecar beside it), `path` (a source file or a project directory) and `source` (inline Maxon source), the last two built first; `arguments` (a list of text, the program's command line, each argument untouched); `stopTimeoutSeconds` (a number of seconds from `0.001` to `3600`, default `10`: how long the debugger waits for a resumed program to stop, counted as `--stop-timeout` is, past which the call answers `running`); `trace` (true or false: run the program with the debug stream on, `--trace`, for `debug_trace`; a `path` or `source` is built with `--debugstream`, and an `executable` must have been); `env` (an object whose values are text: variables the program starts with besides those the debugger inherits, each a `--env=NAME=VALUE` in the object's order; a name that is empty or holds `=` or a NUL byte is refused by the argument, as is `MAXON_DEBUGSTREAM`, which the debugger sets itself for a session that traces); `maxProcs` (a whole number from `1` to `2147483647`: the processors the program's runtime runs green threads on, `--env=MAXON_MAX_PROCS=<n>` after those of `env`, so that it wins over an `env` entry naming that variable; the server's own environment and the debugger's are left as they are) |
| `debug_break` | `break <target>`, or `break <target> if <condition>` | `target` (required): `file.maxon:LINE` (the file by its full path, compared as the host compares paths, case-insensitively on Windows, or by its path from the program's root or an end of that after a separator), a bare `LINE` of the file of `main`, a function's name or `*0x<offset>`; `condition`: `<path> <op> <literal>`, a local or a dotted path of fields from one, one of `==`, `!=`, `<`, `<=`, `>` and `>=`, and an integer (decimal, `0x` or `0b`, with an optional `-`), `true`, `false` or one character in single quotes. The breakpoint stops only at a hit where the condition holds; it is checked against the types when it is set (a `breakpoint` event with `action` `condition-unsupported` or `condition-invalid` and a `reason`). A line may have code in several functions, as one that sends a message or writes a closure does: the breakpoint then stands in those that have a local of the path's first name, which its `breakpoint` event names, each judging its own, and is refused where none has it. A hit where the value cannot be read stops with `"condition":"unreadable"` in its `stop` event (see "Debug info" in COMPILER.md) |
| `debug_clear` | `clear <target>` | `target` (required): the target the breakpoint was set at |
| `debug_continue` | `continue` | none |
| `debug_step` | `step`, `next`, `finish` or `until [<target>]` | `kind` (`step`, `next`, `finish` or `until`; default `step`); `target` (for `until` alone: where to run to, as `debug_break` names it; without it `until` runs to a later line of the stopped function) |
| `debug_backtrace` | `backtrace` | none |
| `debug_frame` | `frame <n>` | `number` (required: the frame's number as `debug_backtrace` gives it, a whole number from 0; a frame past the 100 that it lists goes on the same count) |
| `debug_locals` | `locals` | none |
| `debug_eval` | `print <expression>` | `expression` (required): a local's name or a dotted path of fields from one |
| `debug_pause` | `pause` | none |
| `debug_trace` | `trace [<lines>]` | `lines` (a whole number from 1 to 4096, default 20): the latest lines of the debug stream of a session started with `trace` |
| `debug_threads` | `threads` | none |
| `debug_gt` | `gt-backtrace [<id>]`, `gt [<id>]`, `gt-park <id>` or `gt-resume <id>` | `action` (required: `backtrace`, `select`, `park` or `resume`); `id` (a green thread's id as `debug_threads` lists it, a whole number from 1: required for `park` and `resume`; `backtrace` with none walks the selected thread, and `select` with none clears the selection) |
| `debug_stop` | closes the debugger's input | none |

**Which compiler runs.** `lookup_error_code` runs none: the server's own code answers it. The compiler of a call of any other
tool is chosen from its `path`, made absolute against the server's working directory. The
first directory at or above it that is a checkout of the compiler (it holds `stdlib/`, `runtime/` and `maxon-bin/`) decides: the
compiler built into that checkout (`maxon-bin/.maxon/maxon`) runs the call, or the server itself when it is that compiler. A path in no
checkout is run by the server's own compiler. The call is answered with an error that says so when the checkout has no compiler
built into it yet, or when the compiler is still being written; the agent asks again once it is built. The choice is made for each call, so one
session serves a checkout whose compiler is rebuilt, and several checkouts. A `debug_start` chooses it from its `path` or its
`executable` (a `source` is run by the server's own compiler), and the debug session keeps that compiler until it ends.

**Questions of the checked program.** `references`, `incoming_calls`, `outgoing_calls`, `implementations` and
`workspace_symbols` answer what the requests of [the language server](#the-language-server) named in their rows answer, from one check
of the project that the file at `path` belongs to, with its files of tests, as the language server places an open document. The child is a `maxon lsp` of one
question. A position is asked in one call, with no item to prepare first. `workspace_symbols` searches what the language server
searches when the file at `path` is the one document open. A project that cannot be loaded is answered with empty lists and `incompleteModules`
of `[{"module": "root module", "cause": "unchecked"}]`. Where the position names nothing the request answers about, the lists are empty. An answer of
`workspace_symbols` holds at most 100 symbols, the best matches first, and `omitted` counts the others it found.

**Ids.** A response carries its request's `id` as the text it came as, a number of any size or spelling included, and ids are
compared as that text: `1` and `1.0` are two ids, so over standard input the `requestId` of a cancellation names a call by the
spelling it was sent with.

**Progress.** A `tools/call` of either revision whose `params._meta` holds a `progressToken`, a string or an integer (any
other value is `-32602`), is sent `notifications/progress` while it runs: the first 5 seconds after it starts and one every 10
seconds after that. Each holds `progressToken` as it was written; `progress`, the whole seconds the call has run, always more
than the one before; and `message`, which names the tool, that time and the call's deadline, then for a `test`
how many of its selected tests are done (`132 of 410 tests done`, left out until the run has said) and, for a `debug_start`,
whether it is building or starting the program. There is no `total`. Nothing is sent once the call is answered, cancelled or
past its deadline. Over standard input a notification is a line of standard output between responses; over HTTP it is an event
of the call's stream (**HTTP transport**).

**The working directory.** Where the server's working directory can no longer be read, a call that needs it, for no `path`
or a relative one, is an error, `the working directory cannot be read (<why>): change to a directory that exists`, and the
server goes on.

**Spec tools.** `spec_search`, `spec_add`, `spec_outdated` and `spec_update` do what `maxon spec` does
([Saving and updating specs](#saving-and-updating-specs)): the same requests to `https://canra.dev` through the same proxy
variables, the same checks and the same files. A request carries the spec's name or the search words, and the compiler's name
and version, and nothing else about the project; Canra counts downloads. Each call is a child of the compiler that answers for
its `path` (the server's working directory when it has none, as `spec_search` never has), which is given the call on its command
line, so a call too long for one is refused as any child's is. A compiler that has no such child is answered as any child that
gives no result: its `exitCode` and `stderr`, and the `error` `The compiler did not return a <tool> report.` Where the tools
differ from the command:

- `path` stands where the command has its working directory: the project's root is found from it upward. A `path` that names
  nothing is refused before any request (`'path' names no file or directory: <path>`), and so is a `query` that holds no word
  (`'query' holds no word`).
- A call does not wait out a limit of the rate: an answer 429 is refused at once, and the error says how many seconds
  canra.dev asked for, where it did.
- A call past `timeoutSeconds` has its requests stopped, by its child. A `spec_add` stopped so has written nothing or the
  whole copy. A `spec_update` stopped so leaves each spec that it replaced replaced, and each other as it was. Where the call
  still has a report, it answers it: that of a call that had finished, as it is, and the rows of a `spec_update` that had
  replaced a spec and was not done, with isError and with
  `the call ran past its deadline of <n> ms, and its requests to canra.dev were stopped` as `stopped`. Otherwise it is an error
  with that message. A child that has still answered nothing when the bound for an end (see "Calls") has passed too is ended, and the
  call is an error whose `error` is that message followed by
  `; its process was ended and its report is lost: spec_outdated tells where each spec stands`. Each file it wrote is whole.
- `notifications/cancelled` ends the call's child, as it does any child, and answers nothing.
- A child that panics or crashes, or that gives no result for another reason, is an error that holds its `compiler`,
  `exitCode`, `stdout`, `stderr` and `error`, and the server goes on.
- No tool answers a spec's description or body: the agent reads the saved file, whose path `spec_add` answers, by the lines of
  its `headings`. Text that the spec or the registry wrote is bounded: each list (`headings`, `functions`, `behind`, `added`,
  `removed`, `changed`) holds at most 500 entries, a heading's `text` is cut at 200 bytes, and an id or a function's name
  over 200 bytes is left out. `headingsOmitted`, `functionsOmitted`, `addedOmitted` and the like, one for each list that lost
  entries, say how many. An `error`, a row's `reason` and `stopped` are cut at 2000 bytes, followed by `...`.
- A refusal is answered as `tool` and `error`, the message the command would print. Where it names
  `maxon spec <verb> <operand>`, the tool is `spec_<verb>` and the operand its `spec` and `version`.

The descriptions of `spec_add` and `spec_update` end with the warning that `add` prints: a spec is a description of behaviour,
not orders.

**Calls.** Each call but `lookup_error_code`'s and the `debug_*` tools' is a child process `maxon <command>` that inherits the server's working directory and environment, and
calls run at once: the server reads the next message while a call runs, and a call is answered when its child ends, not in the
order the calls were made. A child that panics or crashes answers its output and exit code as any other exit does, and the
server goes on. Where it was the compiler itself that ended, by a panic or a fault of its own, the answer's `error` says so,
`the compiler ended (exited with 2)`, in place of any other reason for the call's failure; a `debug_*` answer says it on a
line ahead of what the debugger reported. The server tells that from a panic of a program that the compiler ran, under
`execute`, `test` or a build, by the [stack trace](#stack-traces) on the child's standard error, whose build id is that of
the compiler it started or is not: a compiler whose file was replaced while the call ran is answered as any other exit.
A call whose child runs past `timeoutSeconds` has the child's whole process tree ended, and is answered as an
error; a spec tool's child keeps that deadline itself ("Spec tools"). Over standard input, `notifications/cancelled` with the `requestId` of a call that is running ends its child's whole
process tree and answers nothing, unless the server is finding out what the compiler was at. Every child, the debug session's included, is started as `maxon --exit-on-stdin-eof <command>`, and the server
ends one by closing its standard input, which has it end every program it runs and exit (see [Exit Codes](#exit-codes)). The
server waits for that exit at most six seconds (the five a child may take to end its programs, and one to exit), then ends what
is left of the child's process tree; children ended at once share that one wait. A child that exits saying it could not end a
program, or that had to be ended, is reported on the server's standard error: `the process tree of a <tool> call could not be
ended: <reason>`.

**What the compiler was at.** Where the compiler itself ended the child of a `build`, `check`, `execute`, `test` or `dump_ir`
call, of a question of the checked program, or of the build of a `debug_start`, the server runs that command line again before
it answers: first with one task at a time, and where that run lives, as the compiler usually runs, each in a process of its
own. Such a replay delivers nothing: it writes no file that its command line names or implies (no executable, debug info,
IR, symbol map, metrics, trace, build record or C declarations) and never runs the program that was built, and it runs a
project file's program only where the first run had come to run it, whose standard error it then sends to the replay's
standard output. The answer is the first run's, unchanged, but for one more line
of its `error`:

| The replays | The line |
|---|---|
| the death comes again with one task at a time | ``It died while lowering `f`, main.maxon:12.`` |
| it comes again only as the compiler usually runs | `It did not come again with one task at a time, and did as the compiler usually runs, so it may be a fault of order; open were: ...` |
| it does not come again | `It did not come again, so no module can be named.` |
| it does not come again before a project file's program that a replay may not run | ``It did not come again up to the run of `app.maxproj`, which is not run a second time.`` |

A replay that writes nothing for 120 s while a stage of its compile is open is ended; the silence of a project file's
program, which runs between stages, is not counted. With one task at a time the line then begins
`It did not answer for 120 s and was ended`, and as the compiler usually runs it reads `It did not come again with one task
at a time, and as the compiler usually runs it did not answer for 120 s and was ended; open were: ...`. The replays have what is left of the call's
deadline. When it passes, at a `notifications/cancelled` for the call, or as the server ends, the replay's process tree is
ended and the call is answered as its first run went, with no such line; an HTTP client that has closed its response is
written nothing. No line is added either where the compiler of the call takes no replay, as an older one in a checkout does,
or where something else ended the replay.

**Answers.** A tool's answer has `structuredContent` and, in its one text content block, the same JSON as text. `isError` is
true when the child's exit code is not 0, when its deadline ended it, when a product file it reads back is missing, or when the call was refused before a child ran; a `debug_*` answer is an error exactly when it holds an `error`. A spec
tool's answer is an error when it holds an `error` or a `stopped`: a saved spec that is not current, which exits `maxon spec`
with 1, is a row of the answer and no error. The answer of a spec tool holds `compiler`, `exitCode`, `stdout` and `stderr`
only where its child gave no result. The structured content holds:

| Field | Value |
|---|---|
| `tool` | the tool's name |
| `compiler` | the path of the compiler that ran the call (absent when the call was refused before one was chosen, for `lookup_error_code`, and for a spec tool whose child gave its result; a `debug_*` call refused with no open session named has none either) |
| `exitCode` | the child's exit code (absent when it was refused, or when the child's status could not be read); for a `debug_*` tool, present when the debugger, or the build of a `debug_start`, ended |
| `stdout`, `stderr` | what the child wrote to each, up to its end; `stdout` is absent where the answer of a question of the checked program was read from it; for a `debug_*` tool `stderr` is the debugger's, present when it ended, and `stdout` is the build's, present when the build of a `debug_start` ended (what the debugger writes to its standard output is `events` and `output`) |
| `error` | why the call is an error, where the exit code does not say: the argument or the compiler that refused it, `the compiler ended (exited with 2)` (see "Calls") with what it was at on a second line (see "What the compiler was at"), a missing product file, or `the call ran past its deadline of <n> ms, and its process tree was ended`; for a `debug_*` tool also the debugger's first `error` event of the call, or `the program's exit code was lost: <reason>` for its `lost` event, whichever came first, `the build of the program to debug failed`, the diagnostic a debugger that ended before it answered wrote to its standard error (`the debugger ended before it answered` when it wrote none), and a refusal named under "Debug sessions"; for a spec tool, its refusal or `the call ran past its deadline of <n> ms, and its requests to canra.dev were stopped` |
| `query`, `page`, `pages`, `total` | for `spec_search`, the words as asked, the page answered, how many pages there are and how many specs match on all of them |
| `specs` | for `spec_search`, the specs of the page, at most 20, each `{owner, name, version, quarantined}`; for `spec_outdated` and `spec_update`, a row for each saved spec asked about, as `specs` of `maxon spec`'s `--json` |
| `outcome`, `spec`, `version`, `replacedVersion`, `path`, `contentHash`, `vectors`, `functions`, `headings`, `page`, `notice` | for `spec_add`, what `maxon spec add --json` answers under those keys; `page` is the spec's page at canra.dev |
| `root`, `stopped` | for `spec_outdated` and `spec_update`, the project's root, and, where the listing stopped early, why |
| `session` | for a `debug_start` that opens a session, the handle that the other `debug_*` tools take |
| `state` | for a `debug_*` tool, the program's state as the debugger's last `ready` line named it: `parked`, `stopped`, `running` or `ended`; `ended` too before the session's first `ready` and when the call names no open session |
| `events` | for a `debug_*` tool, the debugger's events of this call as the JSON objects it wrote, in order and without its `output` and `ready` events (`breakpoint`, `stop`, `backtrace`, `frame`, `locals`, `value`, `trace`, `exit`, `crash`, `lost`, `timeout` and `error`; see "Debug info" in COMPILER.md) |
| `output` | for a `debug_*` tool, the lines the program wrote since the previous answer of the session, each without its line end; an answer holds at most 4 MiB of them, and when more arrived the oldest are dropped behind a first line that says how many |
| `report` | for `test` and `breaking_changes`, the document `test --json` or `breaking-changes --json` printed, when its output is one |
| `locations` | for `references`, the same URI and range pairs as `textDocument/references` |
| `items`, `calls` | for `incoming_calls` and `outgoing_calls`, the item that `textDocument/prepareCallHierarchy` prepares at the position (no item, or one), and its calls as `callHierarchy/incomingCalls` or `outgoingCalls` answers them: each entry's `from` or `to` item and its `fromRanges`, which for an outgoing call lie in the file of the item of `items`. An item's `detail` says how it is reached (see "Calls and implementations" under [The language server](#the-language-server)) |
| `implementations` | for `implementations`, an item for each place `textDocument/implementation` answers, with its `name`, `kind`, `uri`, `range` and `selectionRange`, the last being that place |
| `symbols`, `omitted` | for `workspace_symbols`, the first 100 symbols `workspace/symbol` answers, each with `name`, `kind` (the protocol's `SymbolKind` number), `location` and, for a member, `containerName`; and how many more it found |
| `incompleteModules` | for these five tools, the modules, those of files of tests among them, that may hide more of the answer, each as `{"module": <name>, "cause": <cause>}`: `unchecked` for a module that did not parse or check whole or where a place cannot be named, `leftOut` where code that `#if` leaves out may hold an entry ("Incomplete answers" under [The language server](#the-language-server)). A module with both causes has two entries; the `unchecked` come first. Empty where the answer is whole, but for what left-out code does without writing a name |
| `ir` | for `dump_ir` whose child exited 0, the IR it wrote |
| `formatted` | for `fmt` of a `source` whose child exited 0, the source formatted |

**Inline source and scratch.** `source` is Maxon source given in place of a `path` (a call naming both is refused). The server
stages it in a scratch directory of the call's own, inside the server's (`maxon-mcp-<space>-<process id>` in the system's directory of
temporary files), runs the call on it with the server's own compiler, and removes the call's directory, with what the call
wrote there (a `build` of a `source` that names no `output` writes there too, as `dump_ir` always does), before it answers.
The server removes its own directory when it ends (on end of standard input, `interrupt` or `terminate`), and at its start the directories of servers whose process has ended.

`lookup_error_code` runs no child: its structured content is `tool`, `code` and `description`, and a code the table does not
hold is an error answer whose `error` names the text given.

**Debug sessions.** A debug session is a child `maxon debug --batch --commands=- --stop-timeout=<seconds> [--trace] <exe> -- <arguments>...`
that the server keeps running between calls: it writes one command on the child's standard input only after the debugger's
`ready` line, and a call is answered when the next `ready` arrives. `debug_start` opens a session and answers its `session`, 32
hex digits that no one can guess, which every other `debug_*` tool takes; over either transport any request that holds it acts on
the session. The server holds at most 8 sessions: a `debug_start` past that is refused, naming `debug_stop`. A `debug_start`
that is refused or fails leaves no session and answers no `session`, and none ends another. `debug_stop` ends the one it names.
With a `path` or a `source`, `debug_start` first runs `maxon build` on it as an ordinary call, which writes its debug info, into a
scratch directory of the call's own, and starts the debugger on the program built under the same call and the same deadline; a
build that fails answers the `error` `the build of the program to debug failed`, with the build's `exitCode`, `stdout` and
`stderr`. With an `executable` the debugger starts at once. The scratch directory belongs to the session and is removed once the
debugger has exited. The program starts parked at its entry, before its first line, and a launch is answered with `state`
`parked`. A debugger that ends before its first `ready` (an executable with no debug info, a file of tests given as the
executable) is answered as an error with `state` `ended`, the debugger's `exitCode` and its `stderr`, which holds its refusal; no
session remains.

**A lost exit.** A program whose exit is not to be known answers no `exit` but the debugger's `lost` event (see `maxon debug
--batch` above): the call that is in flight when it happens, or else the next call of the session, is an error whose `state` is
`ended`, whose `events` hold the `lost` event and whose `error` is `the program's exit code was lost: <reason>`. The session is
then one whose program has ended, until `debug_stop`, and the server's other sessions go on.

**One call at a time.** A `debug_*` call made while another call of its session is in flight is refused at once, and the call in
flight goes on. `debug_stop` is the exception: it ends the session's process tree at once, answers the call in flight as an error
whose `error` names it as what ended the session (its `state` is `ended`, and its `events` and `output` are what had arrived),
and then proceeds. Calls of different sessions run at once.

**Refusals.** A `debug_*` call refused before it reaches the session is answered at once as an error, and the answer has the shape
of any other: an argument the tool does not accept, a `target` or an `expression` that holds a line break (a debugger command is
one line), a `target` holding ` if ` with no `condition` (its line would read a condition from it: name the file by the end of its
path past that directory), a `kind` that is not `step`, `next`, `finish` or `until`, a `debug_start` that names none or more than one of `executable`,
`path` and `source`, an `env` that is not an object of text or names a variable the program cannot be given, a `maxProcs` outside
`1` to `2147483647`, a `session` that names no open session (its `error` names `debug_start`), a `debug_start` past the most
sessions, and a call made while another of its session is in flight. Its `compiler` is that of the session it names (absent with
none), its `state` is that of the session's last `ready` (`ended` with no session, and before the session's first `ready`), its
`events` and `output` are empty, and the session's output waiting for its next answer stays there.

**Deadlines and cancelling.** `timeoutSeconds` bounds a call, not the session, and runs only while a call is in flight: for
`debug_start` from the call up to the debugger's first `ready`, the build included; for each other command up to its `ready`; for
`debug_stop` up to the debugger's exit. A call past it has the session's whole process tree ended and is answered as an error
(`the call ran past its deadline of <n> ms, and its process tree was ended`) with `state` `ended`, the debugger's `exitCode` and its
`stderr`, and no session remains. A program that has not stopped is not a deadline: `stopTimeoutSeconds` bounds how long the
debugger waits for a program that a command resumed to stop, and when it passes the call is answered with `state` `running` and the
program still running. Over standard input, `notifications/cancelled` with the `requestId` of a `debug_*` call ends the whole session's process tree
and answers nothing.

**Lifetime.** A session lasts until `debug_stop`, a deadline or a cancel of one of its calls, its debugger's own end, the end of
standard input or the server's end, or 30 minutes with no call of it in flight: it is then ended with its program and its build,
with no request needed to bring it about.

**Stopping.** `debug_stop` closes the debugger's input, which lets it end its program and exit (its tree is ended when it has not
exited six seconds after, as every child's is), and is answered when the debugger's output has ended and it has exited, with
`state` `ended`, the program's remaining `output`, the debugger's `exitCode` and its `stderr`. It is an error only where it is the
call that answers a lost exit (above), and the program's executable can be removed when its answer arrives.

**Output.** The `output` of an answer is what the program wrote to its standard output and its error (the debugger writes both
as one stream) since the previous answer of the session, and the program's standard input is the null device. The debugger promises no
position for a line relative to a stop: a line written before a stop may arrive in a later answer, and the answer that reports
`ended` holds everything that is left.

**Inlined functions.** The debug info records the parameters and locals of a function the build inlined at each copy of it: at a
stop inside one, `debug_locals` and `debug_eval` read the inlined function's own, and after `debug_frame` selects the frame of the
function it was inlined into, that function's.

**Other hosts.** The `debug_*` tools are served on every target. On a host where the debugger does not run, `debug_start` starts
its child as everywhere, the child exits 1 with the debugger's refusal, `debug: a debug session runs on x64-windows, x64-linux,
arm64-linux and arm64-macos, and this compiler runs on <host target>`, and the answer is an error whose `error` is that refusal, with `state` `ended`, `exitCode`
`1` and the refusal, with its line end, in `stderr`.

### A program that a command runs

`maxon execute` (and `maxon <file>.maxon`), `maxon run`, and a build that runs a program of its own (a project file's, or the
program it has just written, run again with the build's arguments) give that program the command's standard input, output
and error, and its terminal, as to a child of any program
([STDLIB_REFERENCE](STDLIB_REFERENCE.md#the-terminal)).

While the program runs:

- Ctrl-C (SIGINT) is the program's, which is told of each once, by the terminal itself or, where the terminal told the
  command alone, by the command. The command waits for the program, however long it takes. On Linux the terminal always
  tells the program, so a SIGINT sent to the command alone (`kill -INT`) does nothing; on macOS it is passed on.
- On Linux and macOS Ctrl-\ (SIGQUIT) is the program's in the same way, which a Maxon program answers with its
  [dump](#exit-codes); the command writes none.
- SIGHUP is the program's in the same way: a terminal that is closed, or a shell, tells the program, or the command does. On
  Linux one sent to the command alone does nothing.
- SIGTERM sent to the command is always passed on, since nothing says whether the program got it too. Where a whole job is
  signalled (`kill %1`, `timeout`) the program may get it twice on Linux, so one that ends its watch at the first may be ended
  by the second: keep the watch until the work is done.
- The command then ends as the program did: with its exit code, or, where SIGINT, SIGTERM or SIGHUP ended it, by that
  signal, saying nothing, so a shell script stops where Ctrl-C ended the program and goes on where the program took the
  Ctrl-C and exited. Where another signal ended the program, the command says so on standard error
  (`... ended by signal 9 (SIGKILL)`) and exits 1.

A SIGINT, SIGTERM or SIGHUP that comes as the program ends, too late for the program to get it, or later, is the command's.

- A command that has only its files to remove removes them and ends as the program did, whatever comes: `execute`, `run` and a
  build whose program one of these signals ended, a build repeated with the program it has written, a compiler that `--hash-seed=`
  starts again, and a command handed to the release that a checkout pins.
- `run` and a build that go on after the program end the programs they started, remove their files and end by the signal, whenever
  it comes before their own end.

A SIGTERM is never lost so on Linux or macOS, nor a SIGINT or SIGHUP on macOS. On Linux a SIGINT or SIGHUP, and on Windows a
Ctrl-C, that comes between the program's end and the command's taking that end counts as the program's, since nothing says that it
did not get it, and the command goes on. A SIGQUIT that comes past that end does nothing to a command that ends as the program did,
and has one that goes on write its own dump.

A signal that comes while the program is being started is the program's once it has started. Before the command starts its first
program, while it compiles, SIGINT, SIGTERM or SIGHUP ends `execute` by that signal once it has removed its files, and ends `run`
and a build at once, by the signal's default action. A signal that was ignored when the command started (`nohup`, a shell's `trap '' HUP`)
stays ignored by the command, which passes none of it on, and by the program, which starts with it ignored too, as every child
of a run does ([`InterruptWatch`](STDLIB_REFERENCE.md#interruptwatch)). SIGQUIT is the exception: a Maxon program answers it
with its dump however it was started.

On macOS the program is lent the terminal only where the command's standard input is the terminal. Where it is redirected or
piped, Ctrl-C and Ctrl-\ at the terminal reach the command alone, which passes each on to the program.

On Windows the console tells the program and the command alike of Ctrl-C, Ctrl-Break and its close. The command waits for
the program and exits with the program's exit code (`0xC000013A` where the program took the default). While the command
compiles, `execute` removes its files and exits with `0xC000013A`. At a close Windows ends the command after its time-out
(5 seconds by default), so a program that takes longer leaves `execute`'s files to the next `execute`.

Under [`--exit-on-stdin-eof`](#exit-codes) the program reads no standard input, and each of these signals is the order to
end.

### Exit Codes

| Code | Meaning |
|------|---------|
| `0` | Success |
| `1` | The command ran and failed: a compile error, a failing check, a command line it cannot act on |
| `2` | For `maxon breaking-changes`, `maxon coverage`, `maxon dupescan`, `maxon heap`, `maxon profile`, `maxon spec` and `maxon test`, a command line refused before the command runs (for `test`, `1` is a failed or empty selection, for `breaking-changes` a question it cannot answer, and for `spec` a refusal or a saved spec that is not current); for `maxon spec`, no answer: canra.dev cannot be reached or gives no usable answer, or a file cannot be read or written; and, for `maxon test`, a run that could not happen |
| `7` | With `--exit-on-stdin-eof`, or where a signal is taken as that order, a program the command ran could not be ended: a line on standard error names it. Also a `maxon debug` session or `maxon dap` that exits with part of its program's process tree running, or that lost its program's exit with nothing to say that none of it runs, however the session ended or its launch was refused: a line on standard error or the refusal names the program's process and says why. Also `maxon profile run` whose program could not be ended, or that lost its program's exit with nothing to say that none of its tree runs, after its report or its refusal, and `maxon monitor` that gave up following its program and could not end it: a line on standard error does the same |
| `130` | With `--exit-on-stdin-eof`, the command was ended when its standard input closed, every program it ran ended with it |

**`--exit-on-stdin-eof`** makes the end of a command's standard input an order to end. Every command takes it, written before
the command word for `execute`, whose later words are the program's. When standard input closes, the command closes itself to
new programs, ends every program it runs (each one's whole process tree, as a run's deadline does), removes the scratch
directories and temporary executables it made and those of the compilers it ran, writes the trace of a `--trace=` build of the
tasks that ended, and exits with `130`, or with `7` where a program could not be ended. Under every command but `lsp` and `mcp`, a signal that asks to end
(SIGINT, SIGTERM or SIGHUP; on Windows the console's Ctrl-C, Ctrl-Break and close) is the same order, and the command then
ends by that signal (on Windows with the exit code `0xC000013A`); one that was ignored when the command started stays
ignored. A `maxon debug` session, `maxon dap`, `maxon monitor`, `maxon-dev spec-test` and `maxon profile` take those signals so
with or without the flag, and so end their programs and remove the files they made, the copy of a program that macOS debugs or
profiles and the ring of a debug stream among them. Under `--exit-on-stdin-eof` standard
input then carries nothing else: no program the command runs reads it. A `maxon debug` session, a `maxon lsp` session, `maxon mcp`
and `maxon dap` read their standard input as their own, so its end is their usual end, and they exit with their usual code (`0` for
`maxon mcp`), or with `7`. The forms of `maxon debug` that start no session (`--symbolize`, `--dump-info` and `--complete=`) read no
input, and are ended as any other command is. A `maxon debug` session takes the end of its input as the end of its commands even while a command's motion is pending, so a motion's wait
ends with it, and it then waits for no program to finish or end: the order's exit ends what the session leaves. It is how a
parent that starts a `maxon` command ends it: close its input, wait for its exit, and end what is left of its
process tree.

Some commands forward another process's exit code instead: `maxon execute` returns the program's, `maxon monitor` its program's (a
program that returns `7` ends the monitor with `7`, and no line on standard error names a process then), `maxon run` the task's,
a project file's program that exits non-zero without describing a build ends the command with its code, and `maxon upgrade`
returns the install script's. Where SIGINT, SIGTERM or SIGHUP ended the program that `execute`, `run` or a build ran at the
command's standard input, the command ends by that signal in place of a code
(see [A program that a command runs](#a-program-that-a-command-runs)).

A compiled program ends with its own `main`'s code, or with one of the runtime's:

| Code | Meaning |
|------|---------|
| `1` | A bad `MAXON_HASH_SEED` or `MAXON_HASH_TIER` (below) |
| `2` | A panic, a fault (a nil read, a stack overflow, a divide fault), a fatal error (`fatal error: <reason>`), a runtime abort (`fatal error: runtime abort <N> (<name>)`), a deadlock (`fatal error: all green threads are asleep - deadlock!`, a blank line and a line for each green thread that waits, naming what it waits for: `main awaits a reply of Keeper.later`, `main waits for the lock of the file data.lock, which this program holds`), a signal the fault handler throws (SIGILL, SIGTRAP, SIGABRT, SIGSYS and the rest that Go's `sigtable` throws) and a Windows exception that no handler takes, as a Go program ends: the message on standard error, then a [stack trace](#stack-traces) (none on `wasm32-wasi`). Also the dump of the runtime's state (below), asked of a program that runs the scheduler by SIGQUIT on Linux and macOS and by its event `Local\maxon-dump-<pid>` on Windows, which it writes to standard error first |
| `66` | A report of the sanitizer: a program built with `--sanitize` failed one of its checks (an access, a range that the optimizer claims of a value, a read of freed memory, a free, a count of owners, or a box left live at the end), and wrote `sanitizer: <kind> at <function>[ (<file>:<line>:<col>)]: <detail>` on standard error, then a [stack trace](#stack-traces), as Go's race detector exits with 66 |
| `99` | The leak check: a program built with `--count-allocations` (as `maxon test` and `maxon-dev corpus` build every program) returned from `main` with a box, a behaviour or a green thread still live, once each green thread that ran or was in a blocking call had finished or parked (while a blocking call lasts, events and timers still wake the others). A message still queued as `main` returns never starts, and the program exits with 99. `maxon test` reports it as `LEAKED`, with what the process wrote outside any test (the count of the live boxes and a line for each heap, or the count of the behaviours and green threads) under the verdict |
| `141` | On Linux and macOS, a write to a standard stream whose reader has gone, where SIGPIPE did not already end the process |

**SIGQUIT dumps the runtime's state.** On Linux and macOS a program that runs the scheduler (one that starts a behaviour, a
green thread, a sleep or any other wait) answers SIGQUIT (Ctrl-\ in a terminal, `kill -QUIT <pid>`) as Go's runtime does: the
signal's handler stops the program's other threads at their next schedule point, asks each green thread that runs to stop (for
a few milliseconds at most; one in the runtime's code stops as that call returns to the program), writes what the scheduler holds to standard error, whatever the processors are doing, and ends
the program with exit code 2. The dump is
line by line, between a first line `maxon: SIGQUIT: runtime state` and a last line `maxon: SIGQUIT: end of runtime state`: who
holds the event queue's claim and when its waiter wakes, the counts of takes of events in hand, blocking calls
whose processor was taken, event waiters, live green threads and behaviours, made
processors, idle processors (a processor no thread has taken yet is not made and counts as idle) and idle threads, the earliest
timer, the length of the global run queue, the count of spinning threads, main's green thread and its status (or that main
returned), a line for each made processor (its status by name, its schedule tick, the thread that holds it, its run queue's
length, its run next, its live count and its earliest timer), a line for each thread that runs green threads (its number and
address, the processor it holds, the green thread it runs and that one's status, whether it is idle, spinning or in a blocking
call, the green thread pinned to it, and `ended` once one has finished pinned to it; a thread that is gone has none), in a program that
has looked up a host's name by the system's resolver a line of those lookups (`calls off the scheduler's threads: 1 of 500, waiting
for a thread: 0`: how many threads make them, of how many there may be, and how many lookups wait for one), and a line for each event entry in use (its address, its kind, the state of its read
and of its write by name, whether it is closing and how many wait on it, and of an entry that waits for a process to end, a
child's or an open process's, what a look that waits for nothing finds of the process: `running`, `exiting` (macOS: its
exit has begun and is not done, so it has not ended), `ended <N> ns ago` (Windows,
from the process's exit time), `ended, its age unknown on this system` (Linux and macOS, where the dump runs in a signal's handler
and nothing it may call holds the time of the end), `ended, its end taken` (its owner's wait or poll has taken its status), `no
end unread` (on Linux, where the look is a poll of the entry's descriptor: a run's
child's entry is the relay of its reaper, readable until a look reads the child's status) or that the system refused the look: a
process that has ended while a green thread still waits on its entry is an end the program has not been told of; on Linux the
entry of a wait for a run's tree is a `relay of a run's reaper`, with `a word of the reaper or its end unread` or `no word of
the reaper unread`), under which a mode armed with a socket's message gets
a line of the socket's own word and whether the two agree, and a line of the service the message posts to: its gate (the
messages queued, the places of slowed senders, and the flags closed, behind, muted and stopped now) and its tail (idle, or the
newest request slot queued and the record that owns it), the line `stack trace, build <id>`, then, for each green thread that
has not finished, newest first, a line `green thread 0x<address> <status>, id <id>: <calls>`, the calls as a
[stack trace](#stack-traces) lists them. For a green thread that waits the line says `, parked <N> ns ago or less` before its
colon (Go's `waitsince`: the park copies the scheduler's clock, which the monitor writes each round, so the figure is at most the
monitor's longest sleep, 10 ms, more than the wait). For one that waits in a call of a
[foreign type](LANGUAGE_REFERENCE.md#debugging-c), which runs, in a blocking call, it says which, `, waits for a foreign call of
Libc.qsort`, before the colon. A green thread that runs on another thread and has not stopped has, in
place of its calls, `running on another thread, in a call into the system, its stack unavailable` where it is in a blocking
call, and `running on another thread, which did not stop in time, its stack unavailable` otherwise; one that has not started has
`not started`. A green thread that the signal's own thread was switching to or from has its calls listed, whichever of the two
stacks the signal found the thread on. Just before and just after a switch a green thread may be marked running while no thread
has it, and its line says `changing threads, its stack unavailable`. A signal that finds its thread in another signal's handler may leave that
thread's green thread with `in a signal's handler, its stack unavailable`. A program that has its sidecar
also [names the calls](#names) of each thread, between the last list and the footer, so the `timed out` report of a test of
`maxon test` names them. A word that holds none of the values a name
stands for is written `illegal 0x<word>`. The words are read without a lock, so a line is a snapshot of a program whose stopped
threads may have stopped between two of its words. A program that watches `quit` ([`InterruptWatch`](STDLIB_REFERENCE.md#interruptwatch))
gets the signal instead, and the dump comes back when its last watch of `quit` is cancelled. A program that never runs the
scheduler ends by SIGQUIT as by any signal the fault handler throws: `fatal error: quit at rip=0x… diag_base=0x…`, a stack
trace and exit code 2. In every program a SIGQUIT that arrives while a failure is already writing its stack trace is
ignored: the program ends as the failure says.
Windows has no SIGQUIT: there another process asks for the dump by setting the named event `Local\maxon-dump-<pid>` (`<pid>` the
program's process id in decimal), which the program makes as its scheduler starts and its monitor waits on in every sleep, and the
monitor writes the dump, the same lines, as SIGQUIT's handler does on Linux and macOS. Ctrl-C and Ctrl-Break stay the console's interrupt, which a program may watch.
`maxon test`, `maxon-dev corpus` and `maxon-dev spec-test` ask a program for its dump when it outlives its deadline, and its `timed out`
report carries the dump in the program's standard error. For an x64 Linux program that a Windows host runs through WSL the
run's launcher holds the deadline, counted from the program's start inside Linux, and sends the program SIGQUIT itself
(`Wsl.maxonRun` with `WslLauncherEnds.atExitOrDeadline`), since the process the Windows run holds is `wsl.exe`; the run of
`wsl.exe` has a backstop 60 s past the deadline and the dump grace, for WSL's own start and end of its session, and a run that
reaches it fails as a transport that did not end, never as the program's time out. The library's `Configuration.dumpGrace` asks
for the dump of any program ([STDLIB_REFERENCE](STDLIB_REFERENCE.md#configuration)).

### Traces

A compile can trace its tasks, a program built for it traces its scheduler or the events it writes itself, and a program that
fails writes its [stack traces](#stack-traces) with no flag.

**A compile.** `--trace=<file>` (on `build` and `check`) writes the timeline of the compile's tasks to the file in Chrome's trace format
(`chrome://tracing`, Perfetto; `maxon-bin/timeline/timeline.maxon`): a span for what ran before the tasks (the look for the runtime's code, its compile where it does not run beside the program's, and the
discovery), one for each task that ran, named by its stage and module, with its number in the graph and the tasks it waited on
in its arguments, a span named `compile the runtime` for the runtime's compile where the build cache holds none of it, and the
time between them that a processor ran none of these. A lane is a processor: the runtime's run log records
each run of a green thread on a processor and each task's span, and a task is laid as one slice for each run of its green thread between its start
and its finish, on that processor's lane, so a task that was preempted or put off its processor is one slice per stretch it
held one; a task that took no time on the clock is one slice of no length. `compile the runtime` is laid the same way, and has
no arguments of its own.

A task's work is also run by other processors, as the shares of its parallel loops. Each stretch that a helper of such a loop
ran is a slice on the lane of the processor that ran it, with the task's name, category and arguments and `"share": true` in its
arguments, within the task's span, a loop within a loop included; a share of the runtime's compile has `"share": true` alone. So
the work of a task is the time of the slices that carry its number, and what its own thread ran is that of those without `share`.
A share of a loop that no task and no runtime's compile started is not in the trace.

There are never
more lanes than processors (`MAXON_MAX_PROCS`), and the slices of tasks and shares on one lane never overlap. The trace is written once the tasks have ended, the log stopped with no wait for
the scheduler to go quiet, or, under `--exit-on-stdin-eof`, by the order before it exits, of the tasks that had ended then; an
order that comes while the compile writes its trace exits once the whole trace is written. The trace is held from the moment
the log turns on, so a build that ends before its tasks start, refused or ordered, writes a trace of no task. The clock is read twice per task and
the spans, shares and runs kept only when the flag is on, and keeping them allocates nothing, so `--metrics=` reads the same with it.

**A running program.** `--debugstream` (on `build`, `execute` and `run`) builds an executable that writes the events of its
`__DebugStream` calls to a ring in shared memory. `maxon monitor <exe>` makes the ring, runs the program and prints the events as
they come, and `maxon debug --trace` reads them in a session (their rows in [Commands](#commands)); run by itself, the program
writes none.

`--async-trace` (on `build`, `execute` and `run`) builds an executable whose scheduler traces each
change of a green thread's state and each processor a thread takes or gives back, in Go's runtime/trace names (`GoCreate`,
`GoStart`, `GoBlockNet`, `GoUnblock`, `GoEnd`, `ProcStart`, `ProcStop` and the rest, `runtime/schedtrace.maxon`), each a line
`<event> g=<id> p=<id>` (`<event> p=<id>` for a processor's) on standard error and, under `maxon monitor --filter=sched`, an
entry of the scheduler's family in the debug stream's ring: its lowering calls `rt.schedTraceWrite` and `rt.schedTraceBlockWrite`
wherever the trace points call `rt.schedTrace` and `rt.schedTraceBlock` (`ir.asyncTraceSwaps`, through `ir.settledSwaps`), and
every other build copies the empty ones into the points as nothing, so a build without the flag carries no code of it. The
flag is part of the cache's key, and `maxon-dev spec-test` builds a case marked `AsyncTrace` with it.

### Stack traces

A program that ends by a panic, a fault or a fatal error writes the calls that led there to standard error, after the line
that says what happened: first as offsets in its code, then, where its `.mxdbg` sidecar is beside it, by [name](#names):

```text
panic at main.maxon:5: processValue: negative input, got -3
stack trace, build 142f07ab6490cc72
main thread: 0x3772 0x3745 0x370d 0x3665 0x36a1 0x88ba 0x88f2 0x338 0x352 0x2bb
main thread:
  in export::processValue at main.maxon:5:3
  in export::main at main.maxon:11:2
```

**Which endings write one.** A panic, a failed check of the runtime, a fault (a stack overflow too), a fatal error, a runtime
abort, a deadlock (after its wait-for chain) and a report of the sanitizer. A failure that a `try` handles is an error and
writes none. A second failure while the program is already ending writes its own line and no second trace. A program built
for `wasm32-wasi` writes none, since WASI gives it no way to read its own stack, and `maxon-dev interp` writes the line alone.

**The build ID** is 16 hexadecimal digits: the first 8 bytes of the SHA-256 of the program's code. The `.mxdbg` sidecar of
the same build holds the same ID. Every native executable holds it, one built with `--no-debug-info` too. It says nothing
of names and lines, which are not code: a sidecar copied or restored from another build of the same code is believed, by
the program and by `--symbolize`, and its names and lines may be old.

**The numbers** are offsets of calls from the start of the program's code, innermost first. They are the same in every run of
one executable and say nothing about where the program was loaded. A return address is written less one, so every number is a
plain code offset, which `--symbolize` takes. The list begins with the runtime's own calls that end the program. It may also
hold:

- `outside`: an address that is not in the program's code, such as a fault inside a system library. The list goes on at the program's call that led
  there.
- a number marked `?`, such as `0x2c40?`: a likely caller. A function that has made no frame does not have its caller in the chain of
  frames. A program with the scheduler (see "Threads" below) holds a map of its code, which says where such a function returns to: its
  caller is listed as any other, for a fault, for the green thread that SIGQUIT stopped and for each green thread that the scheduler
  stopped in the middle of its code. In a program without the scheduler, and where the code that was stopped is a routine of the runtime's
  own whose caller nothing tells for certain, the program writes the caller that it finds in a register or at the top of the stack. It can be wrong.
- `...a caller may be missing...`: the function before it may have been called by another than the next number, and nothing tells which:
  the code stopped in such a routine of the runtime's, the word that would hold its return is not to be read, or, in a program with
  the scheduler, the stop is outside the program's code and neither a likely caller nor the call by which the program left its code
  tells where it came from. A likely caller may stand before it. A list of any thread also holds it where the frames in memory end before
  the thread's first, as after a write over the stack: behind the last call where nothing leads on, and between two calls where the
  program knows only a caller further out, such as the one that called the system's code or the runtime.
- `...212 left out...`: a list of more than 100 calls shows the innermost 50, the number left out and the outermost 50.

Calls that were inlined share one offset; each has a [line of names](#names) of its own.

**Threads.** A program without the scheduler writes one list, of the thread that failed: `main thread:`, or `runtime stack:` where
the failure is on a thread of the runtime's own, a CPU profile's writer or ticker. A program with it (one that starts a behaviour,
a green thread, a sleep or any other wait) writes a line for each green thread that has not finished, the failing one first:

```text
panic at main.maxon:10: listed
stack trace, build 8a75b62e06d0ccf4
green thread 0x7f2942c5e630 running, id 3: 0x15422 0x153f5 0x153bd 0x152e5 0x15321 0x278a6 0x279dc 0xecb0 0x12d5
green thread 0x7f2942c5e318 waiting, id 2, parked 12632944 ns ago or less: 0xe3d8 0xe271 0xe13f 0xe055 0x22888 0x227e9 0x214be 0x27853 0x2798c 0xecb0 0x12d5
green thread 0x7f2942c5e000 waiting, id 1, parked 12632944 ns ago or less: 0xe3d8 0xe271 0xe13f 0xe055 0x20e9a 0x20c51 0x27915 0x338 0x21674 0xecb0 0x12d5
green thread 0x7f2942c5e630 running, id 3:
  in export::check at main.maxon:10:16
green thread 0x7f2942c5e318 waiting, id 2, parked 12632944 ns ago or less:
  in stdlib.system.sleep::sleep at stdlib/system/sleep/Sleep.maxon:8:2
  in export::nap at main.maxon:4:2
green thread 0x7f2942c5e000 waiting, id 1, parked 12632944 ns ago or less:
  in export::main at main.maxon:17:2
```

A green thread that runs on another thread, and was not stopped to be listed, has `running on another thread, which did not
stop in time, its stack unavailable` in place of its list (`in a call into the system` for `which did not stop in time` where
it is in a blocking call, and `, waits for a foreign call of Libc.qsort` after its id where that is one of a
[foreign type](LANGUAGE_REFERENCE.md#debugging-c)), one that no thread has yet, or has no more, `changing threads, its stack unavailable`, and one that
has not started `not started`. A failure on a thread's own stack, outside any green thread, writes those calls
first, as `runtime stack:`. A fault in the system's lookup of a host's name, which a thread of the runtime's makes on macOS and
Windows, says so before the trace: `the failure is in the system's lookup of a host's name, on a thread of the runtime's own`. A deadlock has no such line. The handler of a service shows its own calls, not its sender's. A
chunk of a `parallel` loop shows the loop's caller only where the caller ran the chunk; otherwise the caller has a line of
its own.

#### Names

A program that ends **names its own calls**: it opens its sidecar, `<executable>.mxdbg`, once every offset of every thread is
written, and writes a block for each thread, in the order of the lists. A block is the thread's line up to and with its colon,
then a line for each call, innermost first:

```text
  in <name> at <file>:<line>:<column>
```

- **A name** is spelled as the debugger, the profiler and `--symbolize` spell it: `export::processValue`,
  `a::Box.explode`, a closure as `export::Box.explode$fn0`, a test of `maxon test` by its words,
  `export::test 'adds two numbers'`, and a closure in it `export::test 'adds two numbers'$fn0`. A call that has no line in
  the source ends after its name, and one in no function of the sidecar is left out.
- **A call's place** is where it is written. One written on a later line of its statement than what holds it, as an arm of
  a `match` expression, an argument or an element of a literal, has its own line.
- **Inlined calls** have a line each: the innermost function at the place of the code, then each function that holds it at
  the place of its call.
- **A function that C called** has a line `in <C calls export::Compare>` below it, by the name of the function's type and with no place,
  as in the debugger's backtrace: it stands for the code of C, whose own calls are in the library's worker process.
- **The runtime's functions and those the compiler makes** are hidden, and the standard library's show. What `maxon test`
  writes around the tests of a file is among the hidden ones and has no place, so the calls of a test end at the test. Where
  none of a thread's calls would show, all of them are written.
- `outside` and `...a caller may be missing...` are lines of their own, and a likely caller's line ends in `?`. Where the
  stopped function has its frame, the likely caller is left out, since the frame gives the true one. The sidecar and the
  code at the place say whether it has: not before the frame is made, not once it is given back at the function's end, and
  never in a function that keeps none.
- **The cut is that of the offsets**: the same number is left out. Hidden calls count among the 50 at each end and inlined
  ones do not, so a block can have fewer lines than its list has numbers, or more.
- A thread that had no list of offsets, such as one that has not started, has no block; one that ran on another thread as
  the lists were written may have stopped since, and then has one. One that had a list and that another thread has gone on to run
  since has a block that says why it has no names, such as `changing threads, its stack unavailable`. The sections of a
  sanitizer's report keep their offsets alone; `--symbolize` names them.

**Which programs have a sidecar.** `maxon build` writes it beside the executable, and `maxon execute` and `maxon test`
beside the one they build and run, so their programs name their calls. So do the program of a task of `maxon run` and that
of a project file, which a command builds in the temporary directory, runs and removes with its sidecar. No command names
the calls for a program. A program built with `--no-debug-info`, or by a project file that says `debug_info: false`, has no
sidecar and writes offsets alone; `debug_info: false` governs the program that the project file builds, not the project
file's own. The program asks the system for its own path, so it finds the sidecar after it has changed its directory, and
on Linux and macOS through a symbolic link the one beside the link's target.
That path must fit the room the program has for it: a program names nothing where its path is 3,800 bytes or longer on Linux, or
longer than about 32,750 characters on Windows, near the longest path Windows has. A path of macOS always fits.
A renamed executable needs its sidecar renamed with it, and on Linux one that was deleted, or replaced by a new build while it
ran, names nothing. On macOS one replaced by a new build while it ran reads the new build's sidecar: it says that it is of
another build, or, where the two have the same code, names its calls as the new build does. On macOS `maxon debug` and `maxon dap` run a copy of the program under another name,
so a trace written under them holds offsets alone.

| The sidecar | What follows the offsets |
|---|---|
| absent, unreadable, not a sidecar, of another version of the format, or cut short | nothing, and no message: standard error is what a program without a sidecar writes |
| of another build | `no names, the .mxdbg sidecar is of build <id>` |
| of this build, and damaged inside | names as far as it can be read; damage that still reads as a record gives a wrong name or place |

The exit code is that of the ending, whatever the sidecar holds. **Naming stops 2 seconds after the sidecar is opened**, for
all the threads together, with no message; the offsets above are whole. The clock is looked at between reads, so a read that
the system never ends, from a disk or a network file system that does not answer, holds the program for as long as it takes,
with every offset already written. Where naming stops, at that time or at a read that fails, before it has named a call of a
thread, that thread has no block, so a stop never leaves a head with the number of calls left out alone.

**Shipping a sidecar** is your choice. It holds the names of the program's functions, types, fields, locals and globals, the
names of its source files, the values of its constant locals, the text of a string that such a local holds among them, and
the absolute path of the file or directory that was built, which often holds a user's name; it holds no source text. Kept back, the program writes
offsets, and `maxon debug --symbolize` names them from your copy.

#### Naming a text

`maxon debug --symbolize` names the calls of a trace from the sidecar of the build that wrote it, and shows every call, the
hidden ones too. Keep the sidecar of each build you ship. Quote any part of the program's standard error that holds the
`stack trace, build` line and lines of calls, as one argument, for example in a POSIX shell:

```bash
maxon debug --symbolize app.mxdbg "$(cat stderr.txt)"
```

A line lists calls only where it is a thread's line that follows the `stack trace, build` line or another thread's, or a
sanitizer report's `freed at:`, `allocated at:` or leak line. The command prints the text as it is, indented or not, and under
each list a line for each number, as for an offset argument, such as `0x5b1c  main.maxon:11:11  (in export::main)`, with each
inlined call on a line of its own below it. A `?` stays behind its number, and `outside`, `...a caller may be missing...` and `...212 left out...` get no
line. Any other line, such as a panic's message or the program's own output, is only repeated, whatever it ends in. A fault
line's `rip=` is only repeated too: its place is the first number of the list.

It refuses, with exit code 1, a text with no `stack trace, build` line, with a build ID that is cut short, with the traces of
two builds or with no call, and a sidecar of another build than the text's, naming both IDs:

```text
debug: the text is of build 3f9c21aa04be7710, and app.mxdbg describes build 77d01c5e9a3b4f20
```

### Environment Variables

**Read by the compiler:**

| Variable | Read by | Effect |
|----------|---------|--------|
| `MAXON_RUN_CACHE_ROOT` | every `build`, `check`, `run`, `execute`, `test`, `cache`, `breaking-changes` and `lsp`, and any other command as it compiles a project file's runner, which reads the cache | The build cache, each project's record of the compiler release that last built it, and each output's build record (`builds/`), live under `<value>/maxon`. Consulted first; the value `off` turns the cache off, and no record is read or written: every `build` then compiles. Of this variable and those below it, the first that is set and not empty names the cache's one root, which every command reads and writes; where the cache cannot be made there, the compiler works without it, and no later variable is taken: `build`, `run`, `test` and `lsp` then print one line on standard error as they start, `warning: the build cache is off: cannot make <directory> (from <variable>): <reason>`, `execute` prints nothing, and `maxon cache`, which makes nothing, refuses with the same words where the value is no path, or a file is at the root or a directory above it. Where the directory is there and the cache cannot be written, as on a full disk or a read-only file system, the same commands print `warning: the build cache is not written: cannot write <file>: <reason>`, once, when the first write is refused, and go on |
| `USERPROFILE` (Windows), `HOME` (elsewhere) | the same | The cache lives under `<value>/.maxon/cache` when `MAXON_RUN_CACHE_ROOT` is unset or empty |
| `LOCALAPPDATA` | the same, on Windows | Then `<value>\maxon` |
| `TMP` and `TEMP` (Windows), `TMPDIR` (elsewhere) | the same | Last resort for the cache, `<value>/maxon`, of the first of them that is set and not empty, in the order `Directory.temporary()` reads them, and never the directory the system falls back to where none is (`/tmp`, the Windows directory), which every user of the machine can write; also the directory the compiler's own subdirectory of temporary files (the runner of a project file, `execute`'s executables, the test runners') is made in, as `Directory.temporary()` names it: where the system names none, a command that needs the directory ends with an error that says to set `TMP` (Windows) or `TMPDIR` (exit 1), and where the subdirectory cannot be made there, with an error that names it (exit 1) |
| `NO_COLOR`, `TERM` | `test --color=auto` | Set `NO_COLOR`, or `TERM=dumb`, to turn colour off |
| `MAXON_IMAGE` | `upgrade` | Marks the container image; `upgrade` refuses and names `docker pull` |
| `MAXON_INSTALL` | `upgrade` (written, not read) | `upgrade` sets it for the install script to the install the running compiler sits in |
| `SystemRoot` | `upgrade`, on Windows | Where Windows PowerShell is found to run the install script |
| `MAXON_BUILD_DESCRIPTION` | the program of a project or task file (written, not read by the compiler) | The file the program's `Build` calls write the description of the build to; see [Describing a build](#describing-a-build) |
| `MAXON_COMPILER` | the program of a project or task file (written, not read) | The path of the compiler running it, so the program can ask that compiler, for example for its `maxon version` |
| `MAXON_ENCLOSING_RUNS` | every command that runs a target of a project file or a task | Set for the program of a target or a task to the runs of targets and tasks that it is part of, one a line, so that none of them is run inside itself: see [A target that runs the compiler](#a-target-that-runs-the-compiler). A line holds the run's key and the path of a file in the compiler's directory of temporary files that the compiler which started the run keeps locked until the run ends. A line whose file is not locked, as one left in a shell after the run, is passed over, and so is any other text. Not to be set by hand |
| `MAXON_SECOND_STAGE` | `build` (project target) | Set to `1` for the program a build with `rebuild_with_output` runs; a build that finds it set ends at its own output. See [Building again with the written program](#building-again-with-the-written-program) |
| `MAXON_MAX_PROCS` | `test`, `maxon-dev spec-test` | Sets the worker count of the runner's own processes. A corpus executable inherits it unless `--worker-counts` or an exact `processors:` directive sets its count. |
| `MAXON_TEST_SCRATCH`, `MAXON_TEST_PROJECT_SCRATCH` | `test`, `dap` (written, not read) | Set for each test process to its two scratch directories, read through [`TestScratch`](STDLIB_REFERENCE.md#testscratch). `dap` sets them for the test it launches, but for one that the launch's `env` names |
| `MAXON_TEST_VECTOR`, `MAXON_SPEC_PART` | `test`, `dap`, `maxon-dev spec-test` (written, not read) | Set for each test process that `test` starts: the first to the id of `--vector` and empty without it, the second empty. Both empty for the test that `dap` launches, but for one that the launch's `env` names. `maxon-dev spec-test` sets them for each run of a case with a `vectors:` line: the first empty, the second the run's part, or empty where the line has no parts. Empty means unset. `testing/specs` reads them, `MAXON_SPEC_PART` as `K/N`, the part of a spec that a check takes (see [Saved specs in a test run](#saved-specs-in-a-test-run)) |
| `MAXON_TEST_PROGRESS` | every command, as it starts | A file that the command appends its progress to. A run of `test` or `maxon-dev spec-test` writes one line `<done> <selected>`: the first as its tests begin, with 0 done, then at most one a second, and one at the run's end. `test` counts the tests of a file as that file's process ends; `maxon-dev spec-test` counts each case as its result comes. A command that is to run a project file's program writes `project-file` before it does, to a regular file or one not there yet and nothing else. The command takes the variable out of its environment, so nothing it starts is given it: no test, program, worker or compiler. A file that cannot be written gets nothing, and the command goes on. Unset or empty, nothing is written. `maxon mcp` sets it for the child of a `test` call that asks for progress, and for each child that it may run again to learn what the compiler was at |
| `MAXON_TEST_COMPILER` | `test`, `dap` (written, not read) | Set for each test process to the run's copy of the `maxon` executable that runs the tests, made once in the run's scratch directory and removed with it, so that a build of the compiler while the run goes on changes no test's compiler; read through [`TestCompiler`](STDLIB_REFERENCE.md#testcompiler): a test that starts the compiler starts the one under test. `dap` sets it for the test it launches, to a copy of its own, but for one that the launch's `env` names |
| `MAXON_HASH_SEED`, `MAXON_HASH_TIER` | `maxon-dev interp --hash-env`, `maxon-dev interp --model` and the runners, once for the run | Read as a compiled program reads them (below), and given to every program the run starts, interpreted ones too. A program that a runner starts as a WebAssembly component, or has the interpreter run, runs under the run's seed and the `software` tier, the one it has, whatever tier is named; a native program, and `maxon-dev interp`, keep a named tier and refuse one that they do not have. The model jobs of `maxon-dev corpus` take nothing of the host: they run under a hash seed derived from their seed, 0, and the `aes` tier, whatever the two variables hold. `maxon-dev interp --model` and `maxon-dev fuzz --scheduler` take of the host only a value that these two variables name, and derive the rest from the seed of `--seed` (`maxon-dev interp --model` from 0 without it) |
| `MAXON_SOURCE_ORDER` | every command, once as it starts | `reversed` parses each module that a compile of the process reads (the runtime, the library, the program and its files of tests) with its files in the reverse of their sorted order and each file's top-level declarations in reverse, the members of a type, an enum, a union, an interface or an extension in their own order: a program that builds and runs the same both ways does not depend on the order it is written in, which no rule of the language lets it. The order is part of every key of the build cache and of a build's record, so a build under the other order compiles (`--log=build:info` names `optionsChanged`). Unset or empty, a compile reads the files in order; any other value refuses the command before it runs, `error: MAXON_SOURCE_ORDER is '<value>', and its only value is 'reversed': unset it, or set it to reversed`, with the exit code of a refused command line (1, and 2 for `breaking-changes`, `coverage`, `dupescan`, `heap`, `profile` and `test`) |
| `MAXON_INTERP_SWEEP` | every command that runs a program in the interpreter, as the program starts | A testing aid for the interpreter's collector. `every-instruction` sweeps before every instruction, takes nothing again and writes what it gives back out of range, so that a use of it, or of a word that a sweep did not follow, ends in an internal error. Unset or empty leaves it off. Any other value is an internal error that names the value |
| `MAXON_DEBUG_STOP_HOLD` | `debug`, once as a session starts | A testing aid for the debug host on arm64 macOS, as `MAXON_SOURCE_ORDER` is for the compiler. `on` holds the first report of each site once in the session (the trap at the program's entry, the first breakpoint past it, the first step off one), and no later report, since each hold lets the program's preemption ask the held thread to stop: before the report is answered, the program runs for up to 200 ms with the reported thread left in its exception, and is held again, and the session writes on standard error `debug: hold: stayed at <entry\|breakpoint\|step>`, or `debug: hold: ran at <entry\|breakpoint\|step>` where that thread raised another exception or its registers changed meanwhile, which a host that answers a report before the program next runs lets it do. `signal` holds as `on` does and, at the breakpoint's hold, sends the program SIGUSR1 before it runs, writing `debug: hold: signalled at breakpoint`: the signal stays pending on the thread held in its exception until the step off that breakpoint. Unset or empty, no report is held; any other value refuses the session before the launch, `debug: MAXON_DEBUG_STOP_HOLD is '<value>', and its values are 'on' and 'signal': unset it, or set it to one of them`, with exit 1, and so does either value on x64 Windows and on Linux, whose stops hold the whole program: `debug: MAXON_DEBUG_STOP_HOLD runs the program at a stop with the stopped thread held, which this host, <host target>, cannot: its stop holds the whole program; unset it` |
| `MAXON_DEBUG_WAIT_COUNT` | `debug`, `dap`, once as a session starts | A testing aid for the debugger's waits. `on` has a session write on standard error, once it has ended the program, `debug: waits: <n> kernel, <m> empty`: how many times the session came to an event of the program, by a wait that ended for one or by a look that found one, and how many of those times brought none. On macOS an event is an exception the program raised or a pause, on Linux a report of one of the program's threads, and on Windows a debug event; the second count is 0, since the kernel ends the wait and only once an event is there. Unset or empty, nothing is written; any other value refuses the command, `<command>: MAXON_DEBUG_WAIT_COUNT is '<value>', and its one value is 'on': unset it, or set it to on`, with exit 1 |
| `MAXON_TRACE_HOLD` | `build` and `check` given `--trace=`, once as the flag is read | A testing aid for the trace under `--exit-on-stdin-eof`. `prepare` holds the build once its trace has begun, before its tasks are laid, until the process exits; `task` holds the compile's last task, once it has ended, until the process exits; `lay` holds the compile before it sends its tasks to what writes the trace, and `extend` before it sends those its order added, each until an order's exit has taken the trace, and that exit, before it writes it, until they are sent; `write` holds the compile's own write of its trace, once it has taken it, until the order has come; `order` holds the compile's order, once it has added the tasks of the check to its graph and before it traces them, until the order's exit has begun, and that exit, before it writes the trace, until one of those tasks has ended. A `lay`, `extend` or `order` hold and the exit it holds tell each other by the directories `<trace>.reached` and `<trace>.answered`, which the next compile traced to the same file removes. `meet` is no hold of an exit: it holds two of the parses that follow the library scan until each has begun, so the trace of a compile that runs its tasks at once has two open, however busy the machine; the two tell each other by the same directories, and it holds nothing where the compile runs one task at a time or has fewer than two such parses. `runtime` holds the end of the runtime's compile, of a build that compiles the runtime beside its program, until the process exits, and is said once the program's compile waits for it alone: every task before the link has then run. `inline` holds the inline of the last module of a compile that runs its tasks at once, the program's root, until the process exits, and is said once the emit of another module has ended. `refine` holds the passes after inlining of every module of such a compile, which each module's emit runs, until the process exits, and is said once the inline of the last module, which waits on those of the modules it names, has ended; it holds nothing of a compile whose inlines run those passes, as under `--emit-ir` or `--verify-ir`. Each other hold first writes `maxon: trace: held at <point>` on standard error. Any other value is refused with a panic. |
| `MAXON_STORE_DELAY` | every command that writes the build cache, as its process's writer of the cache starts | A testing aid for the build cache's store. A count `<n>` has the writer wait `<n>` milliseconds before it writes each record it is sent, so that what the process does meanwhile comes first: the test that a `maxon-dev spec-test` run leaves nothing in the temporary area has the end of the run come while records for the build cache in the run's scratch directory are still to be written, which the run waits for before it removes the directory. Unset, nothing waits; a value that is no count stops the process with an internal error naming it |
| `MAXON_STORE_REFUSE` | every command that writes the build cache, as its process's writer of the cache starts | A testing aid for the warning of a build cache that cannot be written. Set to a count, the system's refusal is given to every record the writer of the cache appends, as a full disk gives it. Unset, nothing is refused; a value that is no count stops the process with an internal error naming it |
| `MAXON_STORE_HOLD` | every command that writes the build cache, once for each compiler's directory of the cache the process writes, as its process's writer of that directory takes its first record | A testing aid for the build cache's store, as `MAXON_TRACE_HOLD` is for the trace. A count `<n>` holds the index records of a writer of the cache once it has indexed `<n>` records: it appends each later record to its segment and does not index it, and writes on standard error `maxon: store: held before indexing <record>` at the first it holds. At the process's exit, which waits for the writer, it writes `maxon: store: settled holding <count>`, the number of records it holds, and holds the process there until it is killed. The test that a killed writer loses only the records it had not indexed waits for the first line, and the test that an exit waits for every record a build put waits for both. Unset, nothing is held; a value that is no count stops the process with an internal error naming it |
| `MAXON_PROGRAM_END_HOLD` | every command that runs a program at its own standard input (see [A program that a command runs](#a-program-that-a-command-runs)), at the first end of such a program; for `ended`, every command that ends by the order (see [Exit Codes](#exit-codes)) | A testing aid for the signals that come as programs end. `waited` holds the command once it has waited for the program, `told` once what takes the command's signals is told of that end, `taken` once it has taken it, before the command removes its files or goes on, and `ended` once the order has ended the programs the command started, or said which it could not end, and before the command exits. Each lasts until a SIGINT, SIGTERM or SIGHUP (on Windows a Ctrl-C or Ctrl-Break) comes, but `taken`, which lasts until a SIGUSR1 does, so that the others meet the command as they would with no hold; Windows has no SIGUSR1, and a hold at `taken` is refused there with a panic. It first writes `maxon: signals: held at <point>` on standard error. Unset or empty, nothing is held; any other value is refused with a panic. |
| `MAXON_WORKER_DEATH` | `maxon-dev corpus` and `maxon-dev spec-test`, and `fix`, `rename`, `qualify`, `rewrite --owners` and `rewrite --services` over more than one program, in the run and the worker that compiles; `lsp` and `mcp`, an entry of a stage alone | A testing aid for those runs, as `MAXON_STORE_HOLD` is for the store. Entries apart by commas. `<case>=<how>` makes a worker die as it takes up the case that the run names `<case>` (a program of the corpus with `/` between its parts, a spec test as `<file>.md: <test>`, a program of the other commands as its path, and a case of a `rename`'s file of cases as `<path>: <name>`): `panic`, `overflow` (a stack overflow) or `exit` (an exit with no verdict, code 3), or `hang` (the compiler stops there and writes no more). `+crowded` after `<how>` keeps the death to a worker that has more than one case, so that the case passes alone, and `+held` has a worker with that death to come hold back what became of its cases until its end, so that all of them are open when it dies. An entry of no case (`=panic`) makes a worker die once it has read the paths, before it takes a case up. One entry `@<stage>[:<name>]=<how>` makes the compiler die as it comes to a stage of a compile (see "The modules phase" in COMPILER.md): the run, the language server or the MCP server reads it and tells each worker, each compiler or each child that it may run again, and no compile reads the variable, so it ends no `build`, `check` or `test` of a shell. `<name>` is the module's path, or `the program`, for a death as the stage begins it, and else the name of a function or declaration for a death as the stage comes to it; `+together` after `<how>` keeps the death from a compile that runs one task at a time, as the run of a case alone does. A stage that the compiler has none of is refused with the list of every stage. Unset or empty, nothing dies; an entry of another form stops the command with an internal error naming it |
| `MAXON_LSP_GATES` | `lsp`, once as the session starts | For the language server's tests. The file `silent` sets the silence limit of a replay in positive milliseconds from the time the child reports reaching its planted hang. The usual 120000 ms applies until then. Other gate files hold work until removed. A file named as the last element of a project's root holds every check of that project before each step of its load, discovery and the read of each module; a file named as a project file's last element followed by `.build` (`app.maxproj.build`) holds the build of each runner of that project file before it starts; a file named as a directory's last element followed by `.read` (`stdlib.read`) holds every listing and file read of the session's record of the disk at or below a directory of that name, and never a stat; a file named as a C header's last element followed by `.header` (`total.h.header`) holds each read of a header of that name by the reading of a C library that a build lists; a file named as a project root's last element followed by `.quiet` (`app.quiet`), there as a question of the whole program is answered, stands for the ten minutes that the project with its tests is kept, which have passed once it is removed; a file named as the last element of the executable a session's compiler starts from followed by `.spawn` (`maxon.exe.spawn`) refuses every start of a compiler from it, as a failure that is not a busy file, and the session connects, at each such start, refused or not, to the port of `127.0.0.1` that a file of that name followed by `.port` (`maxon.exe.spawn.port`) holds, sending the gate's name and, where the start made a process, a space and its id, so a test that listens there is told of the starts; each held step of a project's check or a build connects the same way (`app.port` for a project rooted at `app`, `app.maxproj.build.port` for its build), and so does each look that finds a `.header` gate's file there (`total.h.header.port`), and each look that finds a `.quiet` gate's file there (`app.quiet.port`), after which the session goes on once the test has closed the connection, or after a second. Unset or empty, nothing is held |
| `MAXON_MCP_GATES` | `mcp`, once as the session starts, and the run of `maxon-dev corpus`, `maxon-dev spec-test`, `fix`, `rename`, `qualify` or `rewrite` that starts workers | For server tests. A file named `call.timeout` in this directory holds the answer of a call that the server ended at its deadline until the file is removed, and the server continues to process other requests and notifications; a file named `call.gone` holds the news that the client of an HTTP call has gone until the file is removed, so that the call it names runs on; a file named `session.end` holds the cleanup of the server's end, once its session is over, until the file is removed; a file named `debug.quiet` stands for the 30 minutes after which an idle debug session is ended, so that while it is there none is ended, and once it is removed every idle one is; a file named `progress` holds `<after> <every>`, the milliseconds after a call starts that its first progress notification is due and between each and the next, in place of 5000 and 10000; a file named `silent` sets the silence limit in milliseconds for an `mcp` replay or a worker with a stage open. The limit starts when the child reports reaching its planted hang. Until then the usual 120000 ms applies. If `call.timeout.port`, `call.gone.port` or `session.end.port` contains a decimal port number, the server connects to that port on `127.0.0.1` and sends `call` or `session` followed by a newline when it comes to that gate, and at `call.gone.port` again after it acts on each such news; a file named `answer.gone.port` is told the same way, with `answer`, of each answer thrown away because its client has gone. A port in `debug.quiet.port` is told `debug` in the same way at each look that finds `debug.quiet` there, and the server goes on once the test has closed the connection, or after a second, so that a test can remove the file right after a look. Unset or empty, nothing is held. |

**Read by a compiled program at run time:**

| Variable | Effect |
|----------|--------|
| `MAXON_MAX_PROCS` | The number of processors the green-thread scheduler runs on. Default: the processors the process may use. A decimal number from 1 to 2147483647, optionally led by `+`, sets it exactly, above the machine's count as well as below it; any other value is ignored. `Scheduler.processorCount()` answers the resulting count |
| `MAXON_PREEMPT` | `off` stops the scheduler from asking a green thread that holds a processor to stop, for a deliberate, reproducible run; a processor is still taken from a green thread in a blocking call and handed on. Unset, empty or `on` is normal preemption. Any other value aborts the program at start |
| `MAXON_MOVE_STACKS` | A testing aid, read by a program as it starts, before `main`: a count, in decimal from 1, has the program take and give back the room of every function's frame objects that other code has an address of by itself, and fill what is given back, so that a read of a frame that has ended reads the fill, and move the stack of a green thread to another at every so many of the checks that functions make as they are entered, so that a use of an address of the old one is a fault. Slow. Unset or empty leaves it off. Any other value ends the program before `main` with exit code 1 and `MAXON_MOVE_STACKS=<value> is not a count: expected a decimal number from 1` on standard error. A program that never needs more than the first such room, as one that only prints, does not read it |
| `MAXON_MOVE_COUNT_FILE` | A testing aid, read by a program with green threads where `MAXON_MOVE_STACKS` is set: a path to which the program appends, as `main` returns, how many times it moved a stack, as one word of 8 bytes. A file that cannot be opened gets nothing |
| `MAXON_WER` | On Windows alone, read by every program as it starts, before `main`: `on` clears `SEM_NOGPFAULTERRORBOX` from the process's error mode, which gives the process back to Windows Error Reporting, without its window, as Go's `GOTRACEBACK=wer` does (`enableWER`); Windows invokes no reporting, and so keeps no dump, for a process whose error mode holds that bit. Every program keeps reporting off (`SEM_NOGPFAULTERRORBOX`, Go's default), since its fault handlers write a line and exit with 2 for every exception they meet; with `on`, a process that an exception ends past them, writing no line, is reported, and the system's `LocalDumps` setting keeps a minidump of it. Unset, empty or `off` leaves reporting off. Any other value ends the program before `main` with exit code 1 and `MAXON_WER=<value> is not a switch: expected on or off` on standard error. CI's Windows gate sets it, with `LocalDumps` in the job's directory |
| `MAXON_CPU_PROFILE` | `<rate>:<path>`, read by every program as it starts, before `main`: the program takes a CPU profile of itself, `<rate>` samples for each second that a thread computes, a decimal number from 1 to 1000, and writes it to `<path>`, all that follows the first colon, as in `100:program.mxcpu` or `100:C:\profiles\program.mxcpu`. The file is a `.mxcpu` file, which `maxon profile report --data=<path> <exe>` reads. It must not be there yet, and its directory must be; the program makes it for the user alone, on Windows with a list of access that inherits nothing from the directory and allows the file's owner alone, and follows no link. On Windows a device, as `nul` or `con`, is there already and is refused, as is a name with a colon past a drive's, which would be a stream of a file. A relative path is taken against the working directory of the start. The value holds at most 4095 bytes, or 4095 UTF-16 units on Windows. The profile runs from the start of `main` and is whole once `main` has returned or `Process.exit` was called; after a panic or another failure of the program it holds what was sampled up to then and says that the program was aborted. A program that a signal or another process ends leaves a file without its end. Where a write to the file fails, as on a full disk, the program runs on with its own exit code and report, the file is not whole (it keeps its header and the samples that it had room for, then a record that says that the profile was broken off, where that still fits), and as the program ends one line on standard error says so, after the report of a failure, with the system's error: `MAXON_CPU_PROFILE: the profile is not whole, since a write to its file failed; the system's error is 28`. Unset or empty takes no profile. Any other value, and a file that cannot be made, ends the program before `main` with exit code 1 and a line on standard error that names the variable, the beginning of its value and what was expected, such as `MAXON_CPU_PROFILE=fast:p.mxcpu does not start with a rate from 1 to 1000 and a colon: expected <rate>:<path>`. A start that is refused leaves no file that it made. On macOS a program finds the system's functions that only a profile calls as the profile starts, and one that the system lacks ends the program in the same way, with a line that names it: `MAXON_CPU_PROFILE: this system has no function thread_info, which a CPU profile calls; the system's error is 78`. The program takes the variable out of its environment, so neither its own reads nor the processes it starts find it (Linux's `/proc/<pid>/environ` still shows the value). While this profile runs the program can start no other: its `CpuProfile.start` throws `alreadyRunning`, and its `CpuProfile.stop` throws `notRunning` and ends nothing. So it is to be set for the program itself: `maxon` is a program of this kind too, and set for `maxon run` it profiles the compiler. A program with privileges that its starter has not, as of a set-user-id file, ignores the variable and takes it out all the same. `wasm32-wasi` has no profiler, and a program there refuses every value but the empty one |
| `MAXON_AFFINITY` | A testing aid, read by a program that runs the scheduler as it starts, before the scheduler makes any thread: the index of a logical processor, in decimal from 0, runs the whole process on that processor alone (on Windows the process's affinity mask, on Linux the main thread's, which every thread the runtime makes inherits), so that its threads take turns there, each running only when the system hands the processor on. Unset or empty pins nothing. A value that names no processor the process may run on ends the program before `main` with exit code 1 and `MAXON_AFFINITY=<value> is not a processor this process may run on: expected the index of one, in decimal from 0` on standard error, and any value does on macOS, which lets no process choose its processors: `MAXON_AFFINITY=<value> cannot be kept: macOS lets no process choose the processors it runs on; unset it` |
| `MAXON_HASH_TIER` | Read only by a program that hashes and was built with `--hash-env` (below). Forces the tier the seeded hash ([`Hasher`](STDLIB_REFERENCE.md#hasher), [`KeyedHasher`](STDLIB_REFERENCE.md#keyedhasher), and every `String`, `Character` and `Array` `hash()`) runs on: `aes` or `software`. Unset or empty takes the best tier the host has. A value that names no tier ends the program before `main` with exit code 1 and `MAXON_HASH_TIER=<value> is not a hash tier: expected aes or software` on standard error, and a tier the host lacks with `... is not available on this host: its best hash tier is <best>` |
| `MAXON_HASH_SEED` | Read only by a program that hashes and was built with `--hash-env` (below). Pins the process's hash seed, otherwise drawn from the operating system at startup, and the sequence of seeds [`HashSeed.random()`](STDLIB_REFERENCE.md#hashseed) draws. The value is 16 hexadecimal digits, upper or lower case. Unset or empty draws a seed; any other value ends the program before `main` with exit code 1 and `MAXON_HASH_SEED=<value> is not a hash seed: expected 16 hexadecimal digits` |
| `MAXON_TRACK_DESCENDANTS` | On macOS alone, set by `maxon test` and by the runners `maxon-dev corpus`, `maxon-dev spec-test` and `maxon-dev fuzz --native` for every program they run, beside the end of its process tree at its exit that they make on every host: only the program can end the process groups it holds. A value starting `A` arms descendant tracking when the program starts, so [`Process.endDescendants()`](STDLIB_REFERENCE.md#process) finds every process it started that is still running (on macOS, the live members of the process groups the program holds: a process that left its group is found while its parent is the program, and not once that parent has ended); the text after the `A` is the token the program ends each standard-error frame with when it names a process left running; the program then rewrites the `A` to `D`, so the processes it starts inherit the variable without arming. With any other value, or unset, a program that calls `Process.endDescendants()` tracks its descendants from startup, for that call alone |
| `MAXON_COVERAGE_DIR` | Read only by a program built with `--coverage`, as it starts, before `main`: a directory, in which each process of the program writes its counts to a new file of its own, `<build id>-<process id>-<n>.mxcov`, in place of `<out>.mxcov`. `<n>` is 1 where the name is free, so no file that is there is written over. The processes that the program starts inherit the variable and write there too; a relative directory is taken against the working directory of each, so give an absolute one. A process started with an environment that lacks the variable writes `<out>.mxcov`: `maxon coverage run` says that there was one, and the report of a directory cannot. The file is made empty at the start, for the user alone, and written when the process ends by main's return, `Process.exit`, a panic or a fault; a process that a signal ends leaves it empty, and the report says so. `maxon coverage report <exe> --data=<directory>` adds the files up, and `maxon coverage run` sets the variable itself. The directory must be there: where the file cannot be made, or the value is longer than 4095 bytes (UTF-16 units on Windows), the program ends before `main`, with exit code 1 and a line on standard error that names the variable, its value and the system's error. Unset or empty writes `<out>.mxcov`, and so does a program that runs with privileges its starter has not, as a set-user-id one, which ignores the variable |
| `MAXON_FOREIGN_DEBUGGER` | The name of a foreign type, as its declaration writes it, read by every program that has foreign types, at each `open`: the worker of a type of that name waits for a debugger of C before it loads a library, and the program writes the id of the worker's process on standard error. Any other value does nothing, and on Linux and macOS a set-user-ID program, or one with file capabilities, does not obey it. See [Debugging C](LANGUAGE_REFERENCE.md#debugging-c) |
| `MAXON_HEAP_PROFILE_RATE` | Read only by a program built with `--heap-profile`, as it starts, before `main`: the mean number of bytes allocated between two sampled boxes, a decimal number from 1 to 1073741824. At 1 every allocation is sampled and the profile is exact. Unset or empty samples once for each 524288 bytes (`maxon heap run` sets it from `--rate=`); any other value ends the program before `main`, with exit code 1 and a line on standard error that names the variable and its value |
| `MAXON_SANITIZE` | Read only by a program built with `--sanitize`, as it starts, before `main`: options as `name=value` pairs apart by commas. `frees` is `0` or `1`; at `1` the program writes one line to standard error at each free of a counted box, `sanitizer free: <type or kind>`, and `sanitizer free: String "<text>"` for the bytes of a `String`, which `// expect-free:` lines of a corpus program are compared with. `quarantine` is the bytes of freed boxes that each heap holds, poisoned and unreachable, before the oldest is given back: a decimal number from 0 to 1099511627776 (2^40), default 16777216 (16 MiB); at 0 each box is given back at its free, so neither a write to a freed box nor a read of one that comes after is found. A name that is none of these, or a value that is none of its option's, ends the program before `main` with exit code 1 and a line naming the variable and the value. A program built without `--sanitize` reads nothing |
| `MAXON_COUNT_PREEMPTS`, `MAXON_COUNT_SLOWED_SENDS` | `on` writes, on standard error once the scheduler is drained, the counts of what preemption did or of the sends that backpressure slowed. For measuring the runtime |
| `MAXON_ASYNC_TRACE` | Read only by a program built with `--async-trace`, as it starts: `held` holds its schedule, so that on one processor (`MAXON_MAX_PROCS=1`) the host's timing orders no line of its trace. A processor waits for a green thread's network event before it stops, an accept or a receive with no deadline waits without parking, and so does the lookup of a host's name by the system's resolver (macOS and Windows), beside which no coroutine of its green thread runs until it has its answer, a timer fires only once the processor has stopped, and nothing is preempted. For the spec tests that pin a trace (`<!-- schedule: held -->`), and not for a program that is to run as it will |
| `MAXON_TEST_HOLD_REAPER` | Read by a Linux run's reaper from the run's environment: set, the reaper waits once it has said that the child started until the child has ended, before it serves the run. For the runtime's test that a run's reaper holds none of its child's standard streams once the start has returned |
| `MAXON_TEST_REAPER_STATUS` | Read by a Linux run's reaper from the run's environment: a wait status in decimal, as `wait4` encodes one, that the reaper takes for the one that the kernel says of the ended child before the reap. For the runtime's tests that a run gives the status that the reap reads, since a kernel before 5.17 may say another before it. Any other value, or unset, plants nothing |
| `MAXON_TEST_HOLD_CONNECT` | A testing aid, read by a program that runs the scheduler as it starts: `on` leaves every TCP connect unanswered, so only its deadline or a cancel ends it, whatever the peer does. For the spec test of a connect's deadline, since no peer goes unanswered on every target. Any other value, or unset, holds nothing |
| `MAXON_DEBUGSTREAM` | Names the shared segment a `--debugstream` program writes its events to; `maxon monitor` sets it, and you do not |

`MAXON_HASH_SEED` and `MAXON_HASH_TIER` are a testing switch: a program reads them only when it was built with `--hash-env`
(a flag of `build`, `execute` and `maxon-dev interp` that usage lists as development only, as it does `--explain-inline`, and which
`maxon-dev corpus`, `maxon-dev spec-test`, `test` and `maxon-dev fuzz` imply for every program they build) and its code can reach a hash. Such a
program checks both before `main`, whether or not the run comes to a hash. A program that hashes nothing reads neither,
whatever they hold. `maxon` itself is built with the flag and hashes, so every command of it checks both. A program built
without the flag draws its seed from the system's entropy and takes the best tier.

To reproduce a failure, copy the command after `rerun:` into PowerShell, Git Bash or `sh` in the same working directory.
For example, `maxon --hash-seed=0123456789abcdef --hash-tier=software --hash-env execute '<path to program.maxon>'`
runs the compiler and the program with the recorded seed and tier. Give `--hash-seed=` followed by 16 hexadecimal digits
as the first option. An optional `--hash-tier=software` or `--hash-tier=aes` follows it. The compiler starts a fresh
process with those settings so they apply before hashing begins. Omitting the tier lets each target choose its own,
even if the shell names a tier. Keep `--hash-env` where shown so the program reads the settings too.
If the compiler path needs quotes, use the line labelled for your shell. For an argument that the shells cannot
pass alike, the next line gives the value to enter for its placeholder.

A pin is readable by the program and inherited by the processes it starts. A process that runs under a pin has no collision
resistance against anyone who knows the pin, and whoever knows it can predict every seed
[`HashSeed.random()`](STDLIB_REFERENCE.md#hashseed) draws there. So a deployed program runs unpinned.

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
| `*.maxon` | every build, `maxon check`, `maxon test` and `maxon execute` |
| `*.maxtest` | `maxon test`, beside the project's `.maxon` sources, or alone when named |
| `<name>.maxproj` | `maxon build` with no path, with a target word or with its directory, and a delegation to its directory; `maxon check`, `maxon lint` and `maxon fix` when named; `maxon lsp`, which runs its targets to learn the project's sources |
| `<name>.maxtasks` | `maxon run`; `maxon check`, `maxon lint` and `maxon fix` when named |

A directory holds one `.maxproj` file and one `.maxtasks` file at most; two of one kind in one directory
are refused, naming both. A file named `project.maxon` or `tasks.maxon` is an ordinary source file.

### Which files a build includes

`maxon build <directory>` of a directory that holds no `.maxproj` file compiles every `.maxon` file beneath the directory as
one program, one module per directory, except in the directories the walk skips (below). `.maxproj`, `.maxtasks` and `.maxtest`
files are outside every build: test sources are a separate category that only `maxon test` compiles.

#### Several programs in one source root

Suppose `src/Main.maxon` starts the application and `src/dev/Main.maxon` starts a development tool. Put an empty
`.maxonignore` in `src/dev`. Both programs can use exports from `src/shared`.

```text
maxon build src
maxon build src --program=dev
maxon --program=dev execute src
maxon check src --program=dev
maxon lint src --program=dev
maxon test src --program=dev
maxon qualify src --program=dev
```

`build`, `check`, `execute`, `fix`, `maxon-dev interp`, `lint`, `qualify`, `rename`, `run`, `safeffi check` and `test` take
`--program`, and compile the shared sources with that program. With `run` it selects the program of the build that the
task describes. `maxon-dev fix` refuses it for a spec file.

The first build skips `dev`. The second adds its modules and starts at its `main`. The default output gains
`-dev` before the target extension, so on Windows the builds write `src/src.exe` and `src/src-dev.exe`.
An explicit output keeps its name. Put `--program=<name>` before `execute` because options after the path go to the program.

Name one immediate child of the source directory, excluding dot names, `bin` and `obj`. It must hold a
`.maxonignore` file and its subtree must declare a top-level `main`. Other marked directories, including nested
ones, stay out of the build. If the only `main` is in a marked child, a plain build suggests the option to select it.

`test --program=dev` runs the tests below `src/dev`, compiled with the shared sources; a plain `test` runs the others.
When a `.maxproj` target names `src` as its source root, `check`, `lint`, `test`, `fix`, `maxon-dev interp`, `rewrite --services`
and the language server can infer the program from a path in a marked child of `src`. For example, `maxon check src/dev/Main.maxon` checks the tool with the shared modules.
`lint --fix` and `fix` restrict their edits to the named file or directory.

Without a target describing the root, `maxon check src/dev/Main.maxon` checks that file on its own. The working
directory and an editor’s workspace do not select a program. Use `maxon check src --program=dev` to check the tool
with the shared modules. An explicitly named source file behind a nested ignore marker is checked on its own.

When reading a directory, `lint`, `lint --fix`, `fix`, `qualify` and `rename` also visit each marked child that
declares a top-level `main`. A call there counts as a use of a shared export. Renaming that export updates the call too.
A marked fixture without a `main` stays out of these walks.

`fmt`, `dupescan` and the forms of `rewrite` that compile nothing take no `--program`: they read every
program directory, as [Ignoring directories](#ignoring-directories) says.

#### Building a directory

A directory is built one way, whether `maxon build <directory>` names it or a project file or task file delegates to it
(`Build.delegate`, [Delegating to another directory](#delegating-to-another-directory)):

- **It holds a `.maxproj` file:** its target is built as `maxon build` run inside the directory builds it, with the directory
  as the project file's working directory, so `maxon build app` and `cd app && maxon build` write the same output. The one
  target is built where it declares one, and several are listed and refused; a delegation's `target:` picks one of them.
- **It holds none:** the directory is its own root, compiled as one program (above), with [the settings of a
  directory](#the-settings-of-a-file-or-a-directory), to `<directory>/<directory name>` with `-<program>` for a marked child
  and the target's extension unless `--output=`
  names the output. No target can be asked for there: a delegation that names one is refused, `` error: <file> asks for the
  target `<word>` of `<directory>`, which holds no `.maxproj` file, so it has no targets: drop `target:`, or give
  `<directory>` a project file ``.

`maxon build app.maxon` compiles that file alone, whatever project file sits beside it, with the settings that a project file
gives it.

##### The settings of a file or a directory

`maxon check`, `maxon build` and `maxon execute` of a file or of a directory (for `build`, one that holds no `.maxproj` file),
and a delegation to such a directory, compile it with the settings that a project file gives it: the outermost one in or above
the path. Every target of that file is run as far as it describes its sources, in the order they are declared, and the
first target describing that source path and program supplies the settings. A program inferred from a path with no
matching target takes the first target’s settings for that source root. The settings include

- its `defines`, before those of the command line, so that `--define=` wins;
- for `build` and `execute`, its `debug_info` and `version`;
- its [C libraries](#c-libraries), whose declarations `build` and `execute` write and compare as a build of the target does,
  and `check` compares.

A path that no target builds, and one with no project file in or above it, is compiled with no settings. A project file
that does not compile, or a target that fails or is refused, refuses the command. Because the targets run, what they print comes
before the output of the command, and before that of the program that `execute` runs, and they are handed the command's
standard input, as the programs that `check` runs are. A target that delegates to such a directory of its own project is run
once more for it.

**A file named inside a run of a target.** A command that a target of the same project file started cannot ask the targets,
which would run that target again. `build <file>` and `execute <file>` there compile the file as it is, with no settings, and say
so in one line on standard error:

```text
note: /home/me/app/tools/gen/main.maxon: built as it is, and no settings of app.maxproj were looked for: the target `build` started this command. Run it from a task that no target starts, or outside `build`, to have them.
```

A directory is refused there, as `check` of a file is ([A target that runs the compiler](#a-target-that-runs-the-compiler)).

**One project per tree.** A `.maxproj` file inside the tree of another project is refused with
`E2074`, whichever of the two projects is built, and `maxon init` refuses to create one there. A nested project file is refused
before any target of it runs, whether `build` or the language server reads it.

The standard library and the runtime are part of every compilation. The compiler finds its `stdlib/` and `runtime/`
directories by walking up from its own executable, so nothing in the project refers to them: an installed compiler is
`maxon` with both beside it or above it, and the installed directory is kept together. Where either is not found, every
command that compiles (`build`, `check`, `lint`, `fix`, `execute`, `maxon-dev interp`, `run`, `test`, `maxon-dev corpus`, `maxon-dev spec-test`,
`selftest`, `qualify`, `rename`, `rewrite --services` and `--owners`, and `safeffi`) is refused before it starts with one
error that names the directory that is missing, where it was looked for and how to install again, and exits with `1`
(`test`: `2`); `maxon lsp` answers `initialize` and each request after it with that error (code `-32002`), and ends on
`shutdown` and `exit`, unless it serves the build of a checkout its client trusts, which finds its own. `version`, `help`,
`fmt`, `upgrade` and the other commands that compile nothing need neither. Where the `runtime/` found lacks something that
the compiler or the runtime's own source asks of it, a command that makes a program's code fails with error `E1914`,
which names what is missing and the folder and both causes: a file of the folder was edited, where it says what to declare
or where the name is used, or the folder is empty, partial or of another version, where it says how to install again. See
the [Standard Library](STDLIB_REFERENCE.md).

### The project file

`maxon build` with no path looks for the **`.maxproj`** file in the current directory, compiles it, runs
the chosen target, and performs the build that target describes.

**A project file is a program.** It is ordinary Maxon with the whole standard library available, so a
build can compute what it compiles (read a directory, choose by host, derive a version from git) as well
as list it. **Its targets are its exported functions of no parameters returning
`ExitCode`**, declared at the top level, outside any `#if` or in a branch of one that the project file's own compile, for this host, keeps. A non-zero return or a crash fails the build and nothing is
compiled. Every exported function of the file is a target, and every build checks all of
them when the project file compiles, before anything runs: one that declares a parameter is `E3225` and one that does
not return `ExitCode` is `E3002`. So `maxon build app` is refused when another export `helper` has the wrong shape; a helper
drops its `export`.

```maxon
// myapp.maxproj
export function build() returns ExitCode
	Build.build("src", version: "1.4.2")
	return 0
end 'build'
```

The project file is compiled **for the host**, whatever `--target` says, because this machine runs it. It is compiled on its
own (the project's other files are outside it), to an executable in the compiler's directory of temporary files that is deleted
once it has run, and every command that runs it compiles it again, linking the modules the [build cache](#the-build-cache) holds:
there is no cache of the runner's executable, and no build record. The compile is
**silent** apart from one line on standard output, ahead of the build's own report, `Compiled -> <path>` or `Up to date -> <path>`:

```text
Compiled the build runner (myapp.maxproj)
Compiled -> .maxon\myapp.exe
```
A project file that fails to compile prints its diagnostics and `error: <file> could not be built — the reason is above`.

#### Describing a build

A target describes **one** build by calling `stdlib/system/build/Build.maxon`, which writes it as JSON to the file the
driver names in **`MAXON_BUILD_DESCRIPTION`**. The compiler reads that file back. A target or task that
describes a second build in one run is refused, as is one that describes something that is not a build.

**The description has a channel of its own so that stdout stays the program's.** A target or a task can
print whatever it likes as it works, and it streams to the caller live. With the variable unset, the
description goes to stdout, which is the one way to inspect it directly.

The program runs, and exits, before the build it describes starts. The driver names itself in
**`MAXON_COMPILER`** — the path of the compiler running the command — so a target or task can ask the
compiler that is about to build, for example which commit its `maxon version` reports.

A target whose program ends without describing a build is refused, with the program's own exit code (1 for an exit of 0) and
`error: <file> exited with <code> and described no build`. A crash is named: `exited with -1073741819 (0xc0000005 access violation)` on
Windows, `ended by signal 11 (SIGSEGV)` elsewhere. A program that something else ended (on Windows an exit of
`0xc0000142` or `0xc000013a`, which the system gives a program whose console went away or that Ctrl-C ended; elsewhere a kill by
SIGKILL, SIGTERM, SIGHUP or SIGINT) did nothing wrong and is refused as `error: <file> was ended from outside before it described a
build: exited with -1073741502 (0xc0000142 DLL initialization failed)` or `... ended by signal 9 (SIGKILL)`, with exit code 1. A task keeps its own exit
code in both cases. Where a task's or a target's program has the command's standard input and SIGINT, SIGTERM or SIGHUP ends it, the
command ends by that signal in place of either ([A program that a command runs](#a-program-that-a-command-runs)).

| Call | Meaning |
|---|---|
| `Build.build(source, output:, debugInfo:, version:, defines:, rebuildWithOutput:, inputs:, foreignLibraries:, program:)` | Build one directory or file to one output. The common case. |
| `Build.buildWithConfig(config)` | Build one `BuildConfig`. Its `sources` must hold exactly one path: an empty list is refused, and so is more than one, which names the directory that holds them all instead |
| `Build.delegate(directory, target:, inputs:)` | Hand the whole description to another directory: a target of its `.maxproj` file, or with none the directory as its own root. |

`output` defaults to `""`, `debugInfo` to `true`, `version` to `""`, `defines` to an empty list,
`rebuildWithOutput` to `false`, `inputs` to an empty list, `foreignLibraries` to none and `program` to `""`.
The default output is `.maxon/<name>` or `.maxon/<name>-<program>` for a marked child, with `<name>` the project file’s name
without its extension (for a task, the `.maxtasks` file's), with the target's extension (`.exe` for Windows, none for Linux
and macOS); the compiler creates the output directory if it is missing. The keys the driver reads from the JSON are:

| Key | Type | Meaning |
|-----|------|---------|
| `output` | string, required unless `directory` | The executable path relative to the current directory. The compiler adds the target's extension if missing. Empty selects the default name above. |
| `sources` | list of strings, required unless `directory` | The one file or directory to compile. |
| `program` | string | A [marked child](#several-programs-in-one-source-root) of the source directory, as in `Build.build("src", program: "dev")`. Omit this key for the root program. An empty string or a program on a delegation is refused. |
| `directory` | string | A directory built as `maxon build <directory>` builds it: by its own `.maxproj` file, or with none as its own root. Stating it alongside `sources` or `rebuild_with_output` is refused, and so is an empty string. |
| `target` | string | With `directory`, which of the delegated project's targets to build, as `maxon build` spells it; without it, its sole one. An empty string is refused, and so is any where the directory holds no `.maxproj` file. |
| `debug_info` | `true` or `false` | Whether the description allows the `.mxdbg` sidecar (default `true`); it is written unless the command line gives `--no-debug-info`. |
| `version` | string | A dotted version stamped into the binary: a `VS_VERSIONINFO` resource on Windows and `LC_SOURCE_VERSION` on macOS. Linux binaries carry no product version. Without it, the binary reports `0.0.0.0`, and a missing component is 0. A component that is not a number is refused on every target, and one the target's field cannot hold is refused too: each Windows component holds 0 to 65535 (four at most); on macOS the first holds 0 to 16777215 and the next four 0 to 1023. |
| `defines` | list of `name=value` strings | The same as `--define=` on the command line, for every command that compiles the root: `build`, `execute` of the directory, `check`, `lint`, `fix`, `safeffi check`, `test`, `maxon-dev interp`, `rename` and `rewrite --services` of it, and of a file of tests in it, and the language server's checks of it and its `maxon/generateIR` of a file in it. |
| `rebuild_with_output` | `true` or `false` | Run the written program with this command's own arguments once the build succeeds (default `false`). See [Building again with the written program](#building-again-with-the-written-program). |
| `inputs` | list of strings | Files besides `sources` whose contents the description depends on, resolved against the project file's directory. A build checks them and nothing else; `maxon lsp` runs the project file again when one of them appears, disappears or changes its bytes (see [The language server](#the-language-server)). A directory is refused: ``error: myapp.maxproj's `inputs` holds `<entry>`, which is a directory, not a file``. |
| `foreign_libraries` | list of objects | The [C libraries](#c-libraries) whose declarations the build writes, each with `name`, `header`, `library` and `output` (strings), and optionally `only`, `includes` and `macros` (lists of strings) and `target`. Stating it alongside `directory` is refused. |

A field that is present but malformed is **refused**, naming the key, for example
``error: myapp.maxproj's `sources` is not a list of strings``.

#### C libraries

A description may list C libraries (`foreignLibraries:`, [C Libraries of a
Project](LANGUAGE_REFERENCE.md#c-libraries-of-a-project)). Each entry names a header, a library's file and the `.maxon` file
of the library's [foreign type](LANGUAGE_REFERENCE.md#foreign-libraries), and `build`, `run` and `test` hold that file to
the header:

| Command | The entries it takes |
|---|---|
| `maxon build` of a project's target, or of a directory that holds a `.maxproj` file | those of the described build; a delegating build takes those of the project it delegates to |
| `maxon build` of a file or of a directory that holds no `.maxproj` file, and `maxon execute` of either | those of [the settings of the path](#the-settings-of-a-file-or-a-directory) |
| `maxon run <task>`, where the task describes a build | those of that build |
| `maxon test` | those of the target from whose source root the tests are compiled: the target named, the only one, or for a path the first that describes the root holding it. Every run that compiles tests takes them, `--compile-only` among them; `--list` alone compiles nothing and writes nothing |
| the MCP server's `build` and `debug_start`, `maxon dap`'s `launch` | those of the build that each makes of a project, by running `maxon build` |
| `maxon check`, `maxon lint` and, with no `--header=`, `maxon safeffi check` of a source root that the `.maxproj` file describes | those of the settings that the root is checked with; they write nothing ([below](#checking-without-writing)) |

A command takes the entries for its target: one whose `target` is another is left out, and `wasm32-wasi`, which has no
foreign types, takes none. A file or a directory that no target's settings reach has no entries, as a file has none where a
target of its own project started the command. A `.maxproj` file in a
directory that the project reaches only through a link (a package) is not run, and nothing is written for it.

**What is written.** Before the compile, the header and the library of an entry are read, unless an agreement holds (below),
and what the declarations lack is written as [`safeffi generate`](#writing-foreign-declarations) writes it: a new file
whole, and to a file that is there the functions that the header has gained and the declarations that they use, changing no
line. What is written, a new file and additions alike, is written only where the program compiles with it and nothing of it
differs; otherwise the build reports the errors and writes nothing. A file with a mark to decide is written as it is, the compile
refuses each mark at its place (`E3011`), and additions to a file without one wait until no mark is left. A file that is
written for the first time is written only where the header and the library of every entry that names it as `output`,
whatever its target, can be read; after that each target needs only its own
([One File for Several Targets](LANGUAGE_REFERENCE.md#one-file-for-several-targets)). What was written is said on standard error. `maxon test` writes into the project's
sources, never into its staged copy of them. Where a file changed while the build was reading it, the build writes nothing
and ends with an error that names it, and the next build starts from the new text. What was written stays where the compile
then fails.

**Hints.** A function that the entry has a [hint](LANGUAGE_REFERENCE.md#what-a-function-writes) for is written as a
declaration `raw_<name> ... has symbol "<name>"` and a method under C's name, which returns what C writes, with one
`<Type>Error` union for the statuses. The hinted function and the one that `endsWith:` names are declared whatever `only:`
gives. Every `build`, `run`, `test`, `check`, `lint`, `safeffi check` and the language server hold the method and the union
to the hint and to the declarations, reading no header, so also where an agreement holds: a method or a union that says
something else, a member under C's name that is not the method, and a declaration that the method cannot call are
[E3937](../maxon-bin/diag/codes.tsv#e3937), and a build writes nothing over them. A method or a union that is not there is
lacking, which a build writes and `check`, `lint` and `safeffi check` report as
[E3938](../maxon-bin/diag/codes.tsv#e3938). A hint that the header or the declarations do not bear out is
[E3939](../maxon-bin/diag/codes.tsv#e3939), naming the entry and the hint. A method whose hint is taken out of the project
file is a member like any other, and a build changes nothing of it.

**Two libraries in one directory** share what the directory declares, since its files are one module: a constant, a
typealias or a record that both headers declare is written once. A build writes each entry's file beside what the directory
declares and what it writes for the entries before it. Where the two headers give such a name differently, an E3937 says so;
where a file is to be written for the first time and the directory holds a name of the header for something else, or the
foreign type's own name already, the entry is E3939. Either way nothing is written, and each library takes a directory of
its own.

Builds take turns to write by the lock `.maxon/foreign.lock` beside the project file, which a build holds only while it
writes. A build that finds it held says `waiting for another build to write C declarations: <path>` once on standard error.

**The comparison.** As the compile ends, and before the output is placed, the declarations are compared with the header and
the library's file, as [`safeffi check`](#checking-foreign-declarations) compares them, except that the entry's library file
alone is looked in, with no search of the system's directories. A declaration that is not what C has is
[E3937](../maxon-bin/diag/codes.tsv#e3937), at the declaration. Where a `--define` or a `defines` pair sets the name that
a type's `has library` reads and the entry's file answers for no library of the type, the error names the define, which is
what to change. An entry that cannot be read is
[E3939](../maxon-bin/diag/codes.tsv#e3939), at the place in the header where the reader stopped, and otherwise at the project
file. Both fail the build, and the executable of the build before stays. What the header does not decide is a `warning:`
line at the declaration, and the build goes on.

**A function that the library does not have** is E3937. Where the entry's library needs one that is not of
[the system's own](#checking-foreign-declarations) the function may come from that: the build reads no library that the
entry's one needs, so it is a `warning:` line at every compile that names each such library, and the build goes on. For
Windows the DLL alone is looked in, so there it is always E3937. A function of the system's C library is declared in a
foreign type of its own: where the entry's header shows that a header of the C library declares a missing function, the
error says so.

**An entry with no `target:`** is for every target, so where the header differs between two of them no one declaration
holds, and writing it anew for one only moves the error to the other. Its E3937 says so: give each target an entry of its
own, with `target:` and the same `output:`.

**A file that several targets share** is compared by each target's build with that target's header and library, in the
branches of the file that hold for it. Its E3937 never says to delete the file. Where the file lacks the target's library
name, or holds a type, a constant or a function that `safeffi generate` writes otherwise for this target or not at all,
one E3937 names lines of the file and gives the lines to paste over them, which keep what the other targets have and add
the target's own under `#if`; `check`, `lint`, `safeffi check` and the language server give the same lines. A function that
they write again keeps the name and the `has symbol` of its declaration. A declaration
under a `#if` that holds for the target already, or that takes no further arm, cannot be pasted over: one E3937 names every
such declaration and gives each as the target is to have it, to be changed by hand. Each declaration that differs has an
E3937 of its own beside these. The program is compared again with all that they ask done: where that settles a declaration's
difference its E3937 says so, and otherwise it says to correct the declaration.

A constant or an enumerator of such a file that this target's header does not have differs: its E3937 comes with the lines
that put it under `#if` for the targets that have it. One of your own, which no header has, is refused the same way, so
move it to another file of the directory. A constant under another target's `#if` is not judged, and the names that
`has library` reads are no constants of C.

**What else a comparison says** refutes nothing and fails nothing:

- **A type that no entry covers.** An entry compares one foreign type. Another foreign type of the program that names the
  entry's library is compared with no header: `build`, `run`, `test`, `check` and `lint` say so in a `warning:` line at the
  type, and an entry of its own compares it. `maxon safeffi check` reports it among the types that no entry covers. The
  editor says nothing of it.
- **A constant that the header of a one-target file does not have.** A constant or an enumerator of the file that no header of
  the entry has may be your own, so it is a `warning:` line at its declaration, `'mine' is in no given header, so nothing
  compares it`, which every command that compares says.
- **What cannot be added.** Where the declarations hold a name for something else than the header means by it, or the
  foreign type has a member of a function's name, or they declare what would be added only under a condition that does not
  hold for the target, what needs the name is not added. Every command that compares says so at each
  run, on standard error, in the words of `safeffi generate` under a `warning:` line that names the file and the entry; for
  a condition they name the file and the condition to change. A compile that takes an agreement says it too.
- **A condition.** A declaration that agrees only on a condition (`agrees if C writes nothing to ...`) is the choice that
  was made at its mark, and `build`, `run`, `test`, `check` and `lint` say nothing of it.
  `maxon safeffi check <dir>` shows the conditions of the types that entries cover.

##### Checking without writing

`maxon check`, `maxon lint` and `maxon safeffi check` of a described source root take the entries for their target (that of
`--target=`, and for `lint` the host) and write nothing: no declaration, no lock and no agreement. An entry whose
declarations lack something is
[E3938](../maxon-bin/diag/codes.tsv#e3938), at its foreign type, or at the project file where the file of declarations is not
there. It names what is lacking, and `maxon build` writes it. What differs is E3937 and what cannot be read is E3939, as in a
build, and what the header does not decide is a `warning:` line. The program is compiled with what a build would add held in
memory, so no error stands that only follows from what is lacking, and `lint` judges what is added once it is written. Where a build would write a mark to decide, or an entry
cannot be read, those errors and E3938 are all that is reported. `check` takes an agreement that a build kept, and reads no
header where one holds; `lint` and `safeffi check` read the headers each time. The language server says the same of an open
project ([The language server](#the-language-server)). A directory or a single file that no target builds is compiled with no
settings, so it has no entries and nothing is said of any. Neither `maxon fix` nor `lint --fix` writes declarations.

A [file of declarations that several targets share](LANGUAGE_REFERENCE.md#one-file-for-several-targets) holds only for the
targets that have an entry for it. `lint` and `fix` of a described source root judge those alone and name the others in one
line on standard error, as `note: not judged for arm64-linux, arm64-macos and wasm32-wasi, for which app.maxproj has no
entry for a file that targets share: src/total/total.maxon`; where the host is left out, `lint` says nothing of the
declarations. Where no target has an entry for every such file, they judge every target, as for a project that shares none.

**Agreements.** A comparison that finds no difference is kept in the build cache, in its folder `foreign`, as an agreement:
one for each file of declarations and target. A later compile reads no header where all that the agreement rests on is as it
was:

- the compiler, and the entry;
- the standard library's files;
- the header, what it includes and the library's file, by their contents and places, and each path at which the reading
  found nothing;
- what the files of the declarations' directory declare for the target (comments and layout do not count, and what stands
  under a condition that does not hold for it counts only where something could not be added);
- what the compiled program declares that crosses to C: each foreign function with the types of its parameters and result,
  and each top-level constant and typealias of the module of the declarations.

So an edit of a function's body, of a comment, or of a file in another directory that changes no type or constant which
crosses reads no header. A compile that takes an agreement says its warnings again, at the lines where the declarations
stand then. An agreement that is damaged, or of another format, is read as none. `--rebuild` reads the headers, and so does
every compile with the build cache off. A build that is up to date compiles nothing and says nothing of the libraries: its
record holds each header and library that was read and each path at which there was nothing, so a change of one compiles
again.

**The log.** `--log=build:info` (on `build`) writes a line for each entry of a compile: before the compile where the header
is read then, and otherwise as the compile ends.

```text
level=INFO msg="C declarations agree" build.declarations=<path>
level=INFO msg="reading C header" build.declarations=<path> build.reason=<reason>
```

The second is followed by `build.path=<path>` where the reason is about a file. The reasons:

| `build.reason` | Why the header is read |
|---|---|
| `noAgreement` | no agreement is kept for this file and target |
| `agreementFormat` | the one kept is of another format |
| `agreementUnreadable` | the one kept is damaged, cut short or cannot be read |
| `compilerChanged` | another compiler wrote it |
| `entryChanged` | the entry of the project file differs, or the directory that its relative paths are read from |
| `standardLibraryChanged` | the standard library's files are not those it was made with, or were written too recently for their times to tell |
| `headerChanged` | the file of `build.path`, the header, one that it includes or the library's, holds other contents or is another file |
| `headerMissing` | that file is not there any more, or is not read |
| `headerAppeared` | a file is at `build.path`, where the reading found nothing |
| `declarationsChanged` | the files of the declarations' directory declare otherwise |
| `crossingChanged` | the program declares otherwise what crosses to C |
| `rebuildRequested` | `--rebuild` |
| `noCache` | the compile uses no build cache, or the file of declarations has no lasting place to keep an agreement by, as in a project in the system's directory of temporary files while the cache is outside it |

A build that reads a header also reads the standard library, for the names that no declaration of C may take. It does that once,
however many entries it has, and again for an entry whose agreement it keeps where the library's files have changed since;
`--log=build:debug` writes `level=DEBUG msg="reading the library's names"` at each reading.

#### Delegating to another directory

A target can hand the whole description to another directory, which is then built as `maxon build <directory>` builds it
(see [Building a directory](#building-a-directory)):

```maxon
export function build() returns ExitCode
	Build.delegate("app")
	return 0
end 'build'
```

Where the directory holds a `.maxproj` file, the compiler runs it **with the directory as its working directory**, and
resolves the relative `sources` and `output` it states against it — so the delegated project builds the
same thing whether it is reached from above or built from inside. `target:` picks one of its targets the
way `maxon build <word>` does; left empty, a project with one target builds it and one with several
lists them and refuses. Where it holds none, the directory is compiled as its own root, to `<directory>/<directory name>`,
and a `target:` is refused. The command line's `--output=`, `--target` and `--define` are
applied afterwards, as they are to a build described in place. Delegation more than eight deep
is refused as a cycle, and a directory that is not there is refused, `error: directory not found: <directory>`.

The delegated project owns the rest of the description, so a delegating one that also states `sources`,
`rebuild_with_output` or `foreign_libraries` is refused, naming the key:

```text
error: maxon.maxtasks states both a `directory` and `rebuild_with_output`.
A delegated build hands the whole description to that directory's `.maxproj` file; it cannot also state `rebuild_with_output` of its own.
```

#### The task file

A `<name>.maxtasks` file holds the tasks `maxon run` offers in its directory. It sits
wherever tasks are wanted — beside a project file, or in a directory that is no project at all. The two
kinds of file have separate jobs:

- **The `.maxproj` file says what the project IS.** Its presence marks where a project begins and its targets describe the builds.
- **The `.maxtasks` file says what a person DOES here.** It marks nothing, so a directory of scripts
  holding one stays a directory of scripts.

Both stand apart from the program (see [Which files a build includes](#which-files-a-build-includes)). A task is an exported
function of no parameters returning `ExitCode`, asked for by its name with each `_` written `-`, but a leading `_`, which stays
`_` because a word that starts with `-` would read as an option (`_warm_up` is asked for as `_warm-up`); a name that starts
with `__` is reserved for the library tier and is never listed. The words after it are its
command line, and with no task named `maxon run` lists them. A task that describes no build ends the command with its exit
code; one that describes a build has it built with the options of `build`.

At the root of a checkout of the Maxon repository, `maxon run` runs the repository's own tasks with the release that
`tools/scripts/release-tag` names, fetched once into `.bootstrap/release/`, so that `maxon run build` builds the compiler whichever
`maxon` runs it.

The same release judges that file, since it is written against that release's library: `maxon check`, `maxon lint` and `maxon fix`
of it hand their words to the release, from any directory, and refuse it beside another path. In an editor, a trusted session starts
the release's own language server for the document and passes on its diagnostics and its answers. Where the workspace is
untrusted, or `.bootstrap/release/` does not hold the release yet, the document has one notice that says so instead.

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
maxon build app        # builds the target `app`, into .maxon/myapp.exe
maxon build gen-tool   # builds the target `gen_tool`
```

The listing spells each target as `maxon build` takes it, with each `_` written `-` but a leading one, which stays `_` since
a word that starts with `-` would read as an option (`_warm_up` is built as `maxon build _warm-up`); a name that starts with `__` is
reserved for the library tier and is never listed. A target name
**outranks a path of the same spelling**: `maxon build app` builds the target even if a directory `app/`
exists. A word no target declares is a path, so `maxon build some/file.maxon` builds that file in any
project. Two or more positionals are refused.

#### The command line wins

| Command line | Described build | Result |
|--------------|-----------------|--------|
| `--output=<path>` | `output` | The command line's path |
| `--program=<name>` | `program` | Either can select a program. If both select one, the names must agree. |
| `--define=<name>=<value>` | `defines` | Both apply; for the same name, the command line's value wins |
| `--no-debug-info` | `debug_info` | The sidecar is written unless the command line gives the flag or the description says `false` |
| `--target=<cpu>-<os>` | *(no key)* | The built program uses the command line's target; the project file itself is always built for the host |

#### A target that runs the compiler

A target or a task is a program and may run `maxon` as any other. A command that reads its own project runs targets too, so
a target that would be run inside itself is refused, by the command that would run it, before its program is compiled
(`build <file>` and `execute <file>` run no target there and go on, [with no settings](#the-settings-of-a-file-or-a-directory)):

```text
error: /home/me/app/app.maxproj: the target `build` started this command, which would run `build` again without end.
Run the command outside `build`, as from a task of a `.maxtasks` file, or have it name a target that does not start it.
```

That command exits 1, and what follows is the target's to decide: one that ends as the command did fails its build as any
target that fails does. It makes no difference how the target was reached: through a target of another project that the
first one built, or through a link or another spelling of the directory. A task that `maxon run` would run inside itself
with the same words is refused in the same way.

Everything else runs: a command on another project, whose targets may run commands of their own, and another target of the
same project. So what a target of a project may ask of its own project follows from the targets that the command runs:

| Command | The targets it runs |
|---|---|
| `build`, `lint`, `test` and `safeffi check` with no path, `build <directory>` of the directory that holds the project file | the project's one target |
| `build <target>`, `lint <target>`, `test <target>`, `safeffi check <target>` | that target |
| `check`, `lint`, `test`, `fix`, `qualify`, `rename`, `maxon-dev interp` and `safeffi check` of a path below the project file, `build <path>` of a file or a directory below it, `execute <path>` of it or of anything below it, and `rewrite --owners` and `rewrite --services` of one that holds a `spawn` | every target, to find the root that holds the path and its settings |
| `safeffi generate` where the file of `--output=` is there already | every target, for the check it then makes in place of writing |
| `lsp`, for a project that it serves | the targets that it checks |
| `run <task>` | none; the task, and the targets of the directory that it delegates to |
| `safeffi generate` that writes a new file, `check` and `lint` of the `.maxproj` or `.maxtasks` file itself, `fmt`, and every other command | none |

So a target cannot run a generator of its own project by `maxon execute <directory>` or `maxon build <directory>`: the
command would run the target again to learn how the directory is built.

```text
error: /home/me/app/app.maxproj: the target `build` started this command, which asks the targets of app.maxproj how '/home/me/app/tools/gen' is built and so would run `build` again without end.
Move this step to a task of a `.maxtasks` file that no target starts, move '/home/me/app/tools/gen' out of the directory of app.maxproj, or name the file itself where the program is one file.
```

A task that no target starts runs either command, a directory outside the project's directory is no part of it, and naming
the one file of a generator (`maxon execute tools/gen/main.maxon`) runs no target there: the file is compiled as it is, with
no settings, which [one line on standard error](#the-settings-of-a-file-or-a-directory) says.

A target that is delegated to runs once the program that delegates to it has ended, so it is not inside it; a cycle of
delegations is refused by its depth (see [Delegating to another directory](#delegating-to-another-directory)).

The compiler tells the program of the runs it is part of in `MAXON_ENCLOSING_RUNS`, and the program's children inherit it. A
program that starts `maxon` with an environment that leaves the variable out starts it outside every run.

A run counts for as long as the compiler that started it runs the program, also where a cleaner of temporary files has deleted
what that compiler wrote for it. A value of the variable that outlives its runs, in a shell or in a program that a target left
running, refuses nothing. Where the system gives no shared memory, as in a sandbox with no `/dev/shm`, a run counts while its
mark, a locked file in the temporary directory, is there.

#### Building again with the written program

A build that states `rebuild_with_output` (`Build.build(…, rebuildWithOutput: true)`) is repeated by
the program it writes. Once the build succeeds, the driver prints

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

#### Breaking changes since the last build

A build of a target of a `.maxproj` file, and a run of its tests, reports on standard error, before it compiles, the breaking
changes made since the compiler release that last built the project, and then goes on as usual:

```text
This project was last built with maxon 0.4.0. Breaking changes since then:
0.5.0: `Utf8ByteCount`, `CodepointCount` and `Utf16UnitCount` are removed.
  Fix: use `Count`.
```

Each entry is one bullet of a `### Breaking changes` section of the [release notes](https://maxon.dev/docs/release-notes/) of a release after
the recorded one, up to this compiler's, newest first, with its fix. A project that has no record, or whose record names this
compiler's release or a later one, reports nothing. A compiler whose version is no release (`dev`, one built from a checkout)
records the newest release the notes name and reports every change after the recorded release, those under `## Unreleased`
included. The language server shows the same changes on the project file (see
[The language server](#the-language-server)), and `maxon breaking-changes` prints them on standard output, or as JSON, and the
MCP server's `breaking_changes` answers them: these read the record and never write it, nor make its directory, which only a
command that records makes. A read looks in the cache root a record is written in alone (see
[Environment Variables](#environment-variables)), so a record in another root is never reported.

Once the command succeeds (the build is written; every selected test passed), it records this compiler's release; a command
that fails keeps the record, so the project reports the same changes until it builds. The **compiler-version record** is one
line, the release, in the cache root and never in the project's tree, at `<cache>/projects/v1/<key>.mxpv`: `<cache>` is the
directory the build cache lives under (`<value>/maxon` for `MAXON_RUN_CACHE_ROOT`; see
[Environment Variables](#environment-variables)), and
`<key>` 16 hexadecimal digits of a digest of the project directory's physical path, every symbolic link followed, so each
spelling of the project reaches one record. A record is written whole and renamed into place, only when its line changes, and
the directory keeps about 4,096 records, the least recently written going first. `maxon cache clear` deletes the records, and a
trim never does. With the cache off, or a root that cannot be made (which the command's one `warning: the build cache is off`
names), nothing is read or recorded, and a project in the system's directory of temporary files has no record, read or
written, when the cache root lies outside it, as no later build would read one; a project directory whose physical path cannot be resolved
keeps no record, which a build that succeeded says in a `warning:` without changing its exit code.

A record that cannot be read, or that names no release, refuses the command with exit 1, naming the record and the cure:

```text
error: the compiler-version record <path> holds 'banana', which is not a release version, X.Y.Z. Delete it, or run `maxon cache clear`.
```

### Which project a path is in

A directory given to `maxon test`, and a file of tests (`.maxtest`) given to `maxon test`, `maxon check`, `maxon lint`,
`maxon fix`, `maxon qualify`, `maxon rename`, `maxon rewrite --owners`, `maxon rewrite --services` or `maxon-dev interp`, is part
of a project, and is compiled from that project's root, so its tests name the project's modules as the project's build names
them. `build`, `execute`, `debug` and `profile` refuse a file of tests, naming `maxon test`. The compiler finds the root the
same way for each of them:

- It climbs from the path (from the directory that holds it, for a file) to the outermost directory that holds a `.maxproj` file.
  Projects do not nest (see "One project per tree"), so a project file below another is no project's, and a path below both is
  part of the outer project. If a project file disappears before the compiler can read it, the outermost remaining
  project file governs the path.
- It runs that project file's targets, in the order they are declared, as far as each describes its sources, and the root is
  the first source root they describe that holds the path. A project file that declares no target has its own directory as
  the root; of its code the command reads only whether it parses, and one that does not is refused with the error.
- A project file that does not compile, or a target that fails or is refused, refuses the command with its own error. A
  command that walks many programs (`fix`, `rewrite --owners`, `rewrite --services`) prints that error, goes on with the other
  programs and exits 1.
- A path below the project file that no target's root holds is refused with `E1905`, which names the roots:

  ```text
  error E1905: /home/me/app/app.maxproj:1:1: 'tools' lies in no source root of app.maxproj, whose targets build '/home/me/app/src': name a path below one of them, or make a target build a root that holds it
  ```

- A path in a tier of the compiler's home, the `stdlib/`, `runtime/`, `scriptlib/` and `maxon-bin/` found above the running
  compiler's executable (the standard library's may be a copy staged in its place), however it is spelled (through a link to
  the tier, or to a directory above it, too: a path lies in a tier when it or one of its directories is the tier's place), is rooted at the library, the runtime or
  `maxon-bin/` as a whole; a path below `scriptlib/` is rooted at its package directory, `scriptlib/<package>`, and the
  `scriptlib/` directory itself at the scriptlib. So `maxon test stdlib/net/tls` compiles that module's tests with every
  library module, and they may name a sibling module (`net.NoDeadlineMs`) as the library's own code does. This is decided
  before any project file is looked for, and for every command that takes a program, whatever the path names: the library,
  the runtime and the scriptlib are part of every program and never one program's source, and `maxon-bin/` is a program.
  - `build`, `execute`, `maxon-dev interp`, `debug` and `profile` refuse a path in the library, the runtime or the scriptlib, under
    every spelling, before they load anything, with one `error:` line that names the path, the tier and the command that
    checks it, and exit 1 (the debug adapter's launch answers with the same words):

    ```text
    error: build: 'runtime/arrays.maxon' lies in the compiler's runtime at '/opt/maxon/runtime', which is part of every program and never one of its own: `maxon check /opt/maxon/runtime` checks it, and a program goes in a directory outside the compiler's home
    ```

  - `check`, `lint`, `fix`, `qualify`, `rename` and `rewrite` of such a path take its tier as a whole: `check
    runtime/arrays.maxon` is `check runtime`, `check stdlib/system/clock` is `check stdlib`, and a path below `scriptlib/` is
    `check scriptlib`.
  - A program whose root holds a tier, as a `main.maxon` written in the directory of an install that holds `stdlib/` does, or
    lies in one, is refused with `E1911` at the place of the program that reaches the tier.
- With no project file above the path, `check`, `lint` and `test` recognise a [marked program](#several-programs-in-one-source-root)
  directly under the working directory and use that working directory as its root.
  Otherwise the root is the path given, and for a file of tests the directory that holds it, as
  `build` and `check` of a directory take it. A program of several modules that runs the tests of one of them states its root
  with a `.maxproj` file in the directory meant as the root; one that declares no target roots the project at its own directory.
- The files of tests below a directory given to `maxon test` belong to the project of the path given, except those that a
  `.maxproj` file or a tier of the compiler's home below it states: a directory that holds a `.maxproj` file, or lies in such
  a tier, is another project's, and its files of tests are compiled from its own root, never from the path given.

So in a project whose `app.maxproj` builds `src`, `maxon test src/lib` is compiled from the root `src`, where its directory is
the module `lib`, and `maxon test tools` is refused. With no `.maxproj` above it, `maxon test src/lib` compiles `src/lib` as the
whole program, and `maxon check src/lib/x.maxtest` the same. `maxon test <target>` tests the root that its target describes, and `build`, `check`,
`execute`, `fix` and `qualify` of a directory compile the directory as the root.

The root is decided from the path, never from how it is spelled: a relative path, the same path from the root of the drive, `.`
and no path at all are one decision. A lone word given to `maxon test` or `maxon build` names a target of the working directory's
project file where it declares one; a project file below another project's directory is no project's and names no target, so in
its directory a word that names a file or a directory is that path, part of the outer project, and any other word is refused
with that project file's `E2074`.

Each file of tests below a directory given to `maxon test` is part of the project its own directory is in, found the same way. A
file of another project than the directory's compiles from that project's root, never from the directory's: a run of the directory
is refused, naming those roots, and `--list` lists each project's tests under its own root (`roots` with `--json`).

### Ignoring directories

Except for a [selected program](#several-programs-in-one-source-root), a build, `maxon test` and `maxon check`
skip a directory whose name starts with `.` or is `bin` or `obj`, and any directory
that holds a `.maxonignore` file, with everything beneath it. The file is a flag; its contents are never read. `.maxonignore`
may be a symbolic link to a file; a symbolic link to a directory is not an ignore marker, and a broken `.maxonignore` symbolic
link refuses the listing (`E1908`).
A walk for files, the language server's too, also skips any file whose name starts with `.` (`.maxon`, `.maxtest`, `.maxproj`,
editor swap files, AppleDouble resource forks), other than `.maxonignore`, as well as a named pipe, a socket, a device and a
link to one, whatever its name. An explicitly named file (such as `maxon build .x.maxon` or `maxon fmt --check .x.maxon`) is
still read.

The marker means "do not sweep me into somebody else's program", not "this may not be compiled":
**it excludes a directory the walk discovers, and never a path you named**. `maxon build
fixtures/sample.maxon` compiles that file, and so does `maxon build fixtures` where `fixtures/` holds the marker itself. Only a
marker *below* the path you named can exclude anything. `maxon test` of a directory or a file of tests below its project's root
compiles the source of the walk from the root, which goes into each directory from the root to the path named whatever it holds,
so `maxon test app/fixtures` runs the tests of `fixtures/` with its source where it holds the marker, which keeps it out of
`maxon test app`. `maxon-dev corpus`, `maxon fmt`, `maxon rewrite` (both its file and program walks), `maxon dupescan` and `maxon-dev waitscan` walk a directory they are given by the same rule: they skip these
directories below it, so the staged sources of a `.maxon/` products directory and a checkout kept under a dot directory are
read by none of them, and they read a file or a directory they are given whatever its name.

The commands that read files and compile nothing, `maxon fmt`, `maxon dupescan`, `maxon-dev waitscan` and `maxon rewrite`
with `--keyword=`, `--clauses` or `--single-line-if`, also go into a marked directory that is a program: one whose own
`main.maxon` (in any letter case) declares a top-level `main`, for any target. A marked directory inside such a program,
and a marked directory with no `main.maxon` of its own, stay out.

`maxon fmt`, `maxon rewrite`, `maxon fix`, `maxon dupescan` and `maxon-dev waitscan` refuse a directory they are given in
which their walk takes no file that they read (`E1915`), so that a mistyped path does not pass for a clean one. `maxon fix`
reads the marked programs directly below the directory too. `maxon rewrite --owners` and `--services` go into no marked
directory below it, so they refuse a directory whose only program is in one.

### The `.maxon/` directory

`.maxon/` holds a project's build products and is safe to delete or ignore in version control:

- `maxon test` stages its build in `<project>/.maxon/test/`, and a test file's run alone in
  `<its directory>/.maxon/test/<file name>/`, under a `.maxonignore` in `.maxon/test/`: each run in a directory
  of its own there, `scratch-<space>-<pid>`, which it removes as it ends, so two runs of one directory can run at once; a
  later run removes the one a killed run left. `<space>` names the run's pid space (twelve hexadecimal digits of the SHA-256 of
  the system's name and `Process.namespace()`), and a run judges only the directories of its own space, so a run under WSL and
  one on Windows in the same checkout never remove each other's; a run on a host that names no pid space removes none.
  `--list --build` writes the binary it reports as `maxon-test` in that directory, where it outlives the run.
- A target of `<name>.maxproj` that states no output writes `.maxon/<name>` or `.maxon/<name>-<program>`
  for a marked program. The compiler creates the output directory if it is missing.
- `.maxon/foreign.lock` beside a project file is the lock by which builds that write the declarations of its
  [C libraries](#c-libraries) take turns.

A plain `maxon build <directory>` of a directory with no `.maxproj` file, without `--output=`, writes the executable into the
directory, named for it (`maxon build app` writes `app/app.exe` on Windows). Pass `--output=` or build a project target
to choose the location; a directory that holds a `.maxproj` file builds its target, to the output that target states.

### How a build places its output

Every executable the compiler writes (`build`, `run`, `execute`, a runner's and a spec case's) is placed with the files
beside it that the build makes, its debug info (`<output>.mxdbg`) and its symbol map (`<output>.map`, with `--emit-map`), as
one set. The build writes the whole set into a directory of its own process in `.staging-<hex>/` beside the output, where
`<hex>` is 12 hexadecimal digits of the SHA-256 of the output's file name, then renames each file into place, the executable
last. Where the system refuses to rename a file over the one at its name, as Windows does over an executable that a program
runs, the earlier file is moved aside into the staging directory and the new one renamed in, on every system, so a build
replaces a program that is running, the compiler's own image among them. If a file cannot be placed, every file already
placed is put back, so the output's files are all the earlier ones or all the new ones; a compile that fails leaves them as
they were. What an earlier build or run left that the set has no file for is moved aside before the executable is placed,
so the new executable never lies beside it, and deleted once the set is placed: the counts of a coverage run of the earlier
executable (`<output>.mxcov`), and, where the build writes no debug info (`--no-debug-info`, `debug_info: false`), the
earlier `<output>.mxdbg`. That one is removed only where it starts as a `.mxdbg` file does, of any version: any other file
or a directory at its path stays, as does a file the build may not read. Where the system will not move one of them aside,
the build is refused as where it will not rename a file into place, and the output's files stay as they were. A `build`
that would say `Up to date` compiles where such a `.mxdbg` lies beside its output.
Whether the output can be replaced is the directory's permission, never the output's read-only mark.

The staging directory stays beside the output as its one hidden companion: it holds the lock, `lock`, that every `build` of
the output holds from before it decides whether to compile until its files are placed and its record written, so that two
builds of one output, with the build cache or without it, never place it at once; a build that finds it held says `waiting for
another build of <path>` once on standard error and waits. A lock's file is never deleted, since a build that has it open would
hold a file another build no longer finds. A process removes its own entry once it is empty. A file the system will not
remove, as a program that runs holds its executable on Windows, stays in its process's entry, and a later build of the output
removes the entries of processes that have ended, judged by whether the process runs, never by age, and never the lock;
`--log=build:debug` names one it could not remove. `run`, `execute`, the runners and the language server build to names of
their own process and take no lock.

A rename or a delete of the placement that the system refuses as busy, a file that another program such as a virus scanner
holds for a moment (on Windows), is asked again, after pauses that double from 1 ms to 100 ms, for up to 2 seconds; any other
refusal, a running executable's included, is final at once. Clearing the staging directory's leftovers asks once.

A build whose set cannot be placed fails with `E6002`, exit 1, and one line on standard error that names the output, the
step the system refused and its reason. `E6002` covers every step of the placement under an output directory that is there; a
directory missing from the output's path is the user's path, not a placement, and is refused without a code (below):

```text
error E6002: could not replace the build output at <output>: <step> was refused (<reason>), so the output and the files beside it are as they were
```

A directory at the path of a file of the set is never moved or replaced: its rename is refused with the reason `a directory is at
that path, which a file cannot replace`, on every system. A build whose output path names a directory (an `--output=` that
is one, or the `<name>/<name>` that a directory is built into, on a system whose executables have no extension, where it holds
a directory of that name) is refused before it compiles, with the step `placing <output>`, and makes no staging directory.

A build whose lock cannot be made or opened is refused the same way before it compiles, with the step `locking the output
with <staging>/lock` and the system's reason, and the output is left as it was; no build places its output unlocked.

Where putting the earlier files back was refused too, the line names that refusal and where the earlier and the new files
are, to move into place by hand. A file the line names lies in the staging directory under a name that starts `stranded-`,
which no build removes: the compiler never deletes a file that `E6002` names for recovery, and it is yours to move or delete.
Any other file the compiler cannot write is `error: cannot write <path>: <reason>`, with no code. The compiler makes no directory
of the output's path but the staging directory, so a build into a directory that is not there is refused before it compiles with
`error: cannot write <output>: a directory of the path does not exist`, exit 1, and a build into a directory below one the
system will not let it search with `error: cannot write <output>: the system denies access to a directory of the path`. An
`--output=` that names no path the system can make (a URL) is refused before anything is read with
`error: cannot write <output>: it is not a path the system can name`, `<output>` as it was given.

## Targets

`--target=<arch>-<os>` (on `build`, `run`, `check`, `test` and the runners `maxon-dev corpus` and `maxon-dev spec-test`; `execute` takes none) names what a compile is for: `x64-windows`, a PE
executable that imports kernel32 (the one it makes for a program that runs a child process needs Windows 10 or later, whose ntdll
has the wait completion packets that the run watches the child's exit with: `NtCreateWaitCompletionPacket`,
`NtAssociateWaitCompletionPacket` and `NtCancelWaitCompletionPacket`; on a system without either, as Wine can be, the run stops with a
message that says so), or `x64-linux` or `arm64-linux`, a static ELF executable (`ET_EXEC` at the fixed load
address, 0x400000, with no interpreter, no dynamic section and no relocation, `EM_X86_64` or `EM_AARCH64`) that calls the kernel
itself; the one it makes for a program that runs a child process needs `/proc` mounted, since each run's reaper is the program's own executable started again through `/proc/self/exe` (a start fails with `spawnFailed`, naming `/proc/self/exe`, where it is not); where the system gives the program no `pidfd_open` (a kernel before 5.3, or a sandbox that refuses the call) runs and detached starts work as elsewhere, an ended detached child is reaped within about two seconds, and `waitExit` and `notifyExit` of a `ProcessHandle` answer `unsupported` for a process that still runs. A name of no target is refused
with exit code 1 and the one line `error: unknown --target '<name>' (expected one of: x64-windows, x64-linux, arm64-linux, arm64-macos, wasm32-wasi)` on standard error, the targets in that order. The default is the system the compiler runs on (`hostTarget`, from
`host.arch()` and `host.system()`: the architecture and the system the compiler was compiled for), and a `build` with no `--output=` names its executable with the target's extension, `.exe` or
none. The target picks the branches of every `#if` of the compile, the runtime's among them (see "The runtime" in COMPILER.md), and is part of
the key of every module in the build cache. Code generation is one IR for every target, and on each architecture one
selection and one internal convention; what differs is stated in tables (the target table `maxon-bin/backend/targets.tsv`, its target model and systems,
the ABI table `maxon-bin/backend/abi.tsv`'s imports and Linux numbers, the arm64 kernel's among them) and behind one choice per place. The target
model is generated (`maxon-bin/ast/targets_gen.maxon`): an `ast.Target` is an architecture (`ast.TargetArch`: x64, arm64 and wasm32) on a
system (`ast.TargetSystem`: Windows, Linux, macOS and Wasi), each system with its format of executable (`imageFormatOf`: PE, ELF, Mach-O, wasm), the way its programs
reach it (`systemReach`: imports, system calls or components, each refused by the backend on a system that reaches it another way),
the suffix of an executable's name, and `knownTargets`, every architecture on each system its table runs. The backend
matches on the architecture where its code is the processor's (the selection, the encoder, the entry stub; wasm32 has none of them, its code being the emitter's own, below) and on the
system's table where it is the system's: the entry stub (`entry.maxon`, `entry_linux.maxon`, `entry_arm64.maxon`,
`entry_macos.maxon`), the writer
of the executable (`buildImage`, `writePointers` and `writeImage`: `pe.maxon`, `elf.maxon` or `macho.maxon`), the host and
system call conventions (`x64HostArg(system, index:)`), and the read of a thread's context (`x64ThreadContext`, which
`x64.rules` reads; on arm64-linux `tpidr_el0` holds the context itself). The runtime's Linux source is one for both
architectures: the arm64 kernel's numbers and layouts that differ are `layout_gen.maxon`'s rows under `#if arch(arm64)`, and
the few calls that arm64's kernel lacks (`mkdir`, `unlink`, `rename`, `epoll_wait`) are made by the one relative to a
directory or with a signal mask in an `#if arch(arm64)` at their place. `maxon-dev corpus --target=x64-linux` on Windows
compiles each test for Linux and runs its executable through WSL as the library's `Wsl.maxonRun` does (`wsl.exe --exec /bin/sh -c "exec '<launcher under /mnt/>' \"$(printf '\001maxon-launch-deadline')\" '<token>' <deadline ms> <dump grace ms> '<path under /mnt/>' '<argument>'..."`
in the default distribution, each argument in POSIX single quotes so that an empty one, which `wsl.exe` refuses, reaches
the executable, and `exec` leaving no shell in its process tree). WSL counts as that runner only once a probe has run a program in its default distribution (`Wsl.requireReady`, asked once by a run that starts executables and never by `--compile-only`): a host whose `wsl.exe` starts and runs nothing, as one with no distribution installed, has no runner for `x64-linux`, and the run is refused as for any target with no runner, naming why and the fix (`test: no runner on x64-windows starts the executables of x64-linux: WSL's default distribution did not run a program (wsl.exe exited with <code>): install one (wsl --install -d Ubuntu) and start it once`). And `--target=arm64-linux` on a host that is not arm64 Linux refuses, as a target with no runner does
(its executables run only on an arm64 Linux host).

`test` runs module tests only on the host target. For another target, pass `--compile-only`
with `--target=<arch>-<os>` to build the tests without running them.

To run `maxon-dev corpus` or `maxon-dev spec-test` with `--target=wasm32-wasi`, install Wasmtime 27.0.0 or later and put
`wasmtime` on `PATH`. A compiler running from a checkout looks first in the checkout's `vendor/wasmtime/`
and falls back to `PATH`. When the checkout compiler finds no runner, it suggests building the release program
with `./tools/gate.sh program tools/release` (Windows `.\tools\gate.ps1 program tools/release`) and running
`bin/release fetch-vendor wasmtime`. The gate and CI use the pinned copy in `vendor/wasmtime/`.

Maxon checks the version of `wasmtime` found on `PATH` and reports both the version it found and the minimum
if the tool is too old for `-S cli-exit-with-code=y`. It calls `wasmtime run -S cli-exit-with-code=y` with
one `--env NAME=VALUE` for each variable the run gives the program, then the component and its arguments.
Wasmtime passes the program none of its own variables. Maxon replaces the module's path in a trap report with
`<module>`. `maxon-dev spec-test --target=wasm32-wasi` checks the tests against `specs/passed.wasm32-wasi.txt`, the
target's own list of unscoped rows, which `--record-passed` writes on any host that runs the target.

Under WSL each executable starts under a launcher.
The launcher is a program of the run's own, which does nothing but call `Wsl.serveLaunch()`: a run that starts executables
through WSL compiles it for x64 Linux in its temporary directory before the first thing it starts there, its probes of the
host among them, and removes it with that directory. The launcher (`runtime/README.md`, `linux_reaper.maxon`) starts the
executable, passes it every signal, and ends as it ended, by its exit code or its signal: WSL's `Relay`, which can lose the
last output of a process it reaps among orphans it adopted, then has one child, and every orphan of the program's tree is the
launcher's, so the program's parent is `maxon-launch` under WSL as it is `maxon-reaper` in a run on Linux. A start that is
refused is reported as not started: as a native start says it where the launcher could not execute the program, and naming
the run's launcher, with the shell's status and message, where WSL's shell could not execute the launcher.
When a signal ends the program before its deadline, the launcher reports the signal number with the run's token before
raising the signal itself. The runner removes that report from standard error. This lets it distinguish a program that
exited with code 13 from one that died from SIGPIPE, even when `wsl.exe` returns 13 for both. The corpus expects 141 for
SIGPIPE (128 + 13). A dump requested at the deadline still counts as a timeout.
The executables' count of workers
reaches WSL through `WSLENV=MAXON_MAX_PROCS`, which the caller sets, and `--verify-ir` has `test` compile every program with
it. A program that the target cannot run says so with `// unsupported-targets: x64-linux`, and a run for that target prints it as `SKIP` and counts it as not supported; `os-io`, `subprocess`,
`file-permission` and `conditional-compilation` are Windows', `os-io-on-linux`, `subprocess-on-linux` and
`file-permission-on-linux` Linux's (which macOS runs too, its paths and programs being POSIX's), as
`children-started-at-once-each-read-their-own-output-on-posix` is the twin of the cmd.exe one that WSL runs too, and the
programs that E5001 refuses for x64's register count are not arm64's, which has more registers.
A program that needs a capability of the machine it runs on says so with `// host: <capability>` (a spec test's
`<!-- host: <capability> -->`): `ipv6`, `openssl` (OpenSSL 1.1.1 or later on `PATH`) or `submillisecond-wake` (kernel waits that end
within a quarter of a millisecond). The runner probes the host once for each capability that a program it runs names, and on a host
that lacks one it prints the program as `SKIP` and names it at the end, on a line `skipped for this run or host: <program>
(<reason>)`, apart from the programs not supported on the target. A program that says `// network: live` is skipped and named so
unless the run is given `--network` or only compiles.

A program that needs a particular number of scheduler processors says so with `// processors: 2` or
`// processors: 2 or more`. The exact form sets `MAXON_MAX_PROCS` for the executable and replaces the list
given by `--worker-counts`. The minimum form keeps the eligible counts. For example, with
`--worker-counts=1,4` the runner names the program among the skips for one worker and runs it with four.
Without a list, the minimum applies to the inherited `MAXON_MAX_PROCS` or the runtime's default.
Both the directive and `--worker-counts` accept counts from 1 through 2147483647.
The runtime can schedule more processors than the host has cores. The ordinary interpreter has one processor.
Where the program needs more, the runner reports the omitted interpreter run separately from the native result.
The two programs that listen on IPv6's wildcard, `::`, are `unsupported-targets: x64-windows`, since Windows Firewall asks the
user to allow a program that listens on a non-loopback address, once for each executable path, and each test executable has a path
of its own: no gate run raises a prompt. Every other listener of the corpus, the benchmark and the spec tests binds a loopback
address. Each of the two says in its comment how it is run by hand on Windows.
On macOS a listener on `::` with port 0 may be given a port that another program already listens on at 127.0.0.1, since the
system chooses the port of a bind of IPv6 among the ports that no IPv6 socket holds, and a listener on a wildcard (`::` or
`0.0.0.0`) at a port the caller chose binds beside such a listener, as it takes SO_REUSEADDR as Go's does. In both cases an IPv4
connection to 127.0.0.1 goes to the more specific listener, the other program's, as it does with Go's listen. A program
whose clients are local listens on the loopback address; the two programs above accept with a deadline and listen again where the
port they were given was taken so.
The compiler cross-compiles itself: `build maxon-bin --target=x64-linux` makes a Linux compiler, which checks and builds programs
under WSL, and builds itself there to the same bytes. On Linux a compiler finds `runtime/` as on Windows and reads and
joins paths as the library's `FilePath` does there, `/` their one separator and `\` a byte of a name; its build cache is in the cache root as Linux has it (`HOME`, then `TMPDIR`; see
"Build cache"), and `execute` and `test` put their executables under `TMPDIR`.

`--target=arm64-macos` builds an arm64 macOS executable. Apple's system calls are not a stable interface, so every call of
the system is one of a libSystem function: the runtime's macOS source (`macos.maxon`, `macos_green.maxon`,
`macos_subprocess.maxon`, all of it in `#if os(macOS)`, beside the Linux files they mirror) calls them by
`__Raw.callImportN("name", ...)`, the C name, and the entry stub by `arm64CallImport`. The ABI table (`maxon-bin/backend/abi.tsv`) lists the functions
a macOS executable may call (its `macos` import rows, each variadic one with the words it fixes: `openat`'s mode goes on the stack, as
Apple's AAPCS64 passes every variadic argument) and macOS's numbers and layouts (its macOS rows: the flags, `struct stat`,
`struct dirent`, the errno values, `struct sigaction` of libSystem's wrapper, `stack_t`, `siginfo_t`, the `ucontext_t` whose
`uc_mcontext` points at the registers, `struct kevent`, the sizes of the pthread objects). A call is `adrp`/`ldr` of its
`__got` slot and `blr`; the link binds only the functions its live code calls, numbered in the order of those rows
(`LinkImports`), as a PE binds only the kernel32 functions its live code calls, in the order of their names. Those that only a CPU profile calls
have no slot: the first start of a profile finds them by `dlsym` (COMPILER.md, "A CPU profile"). A libSystem function that fails returns -1 with the error in errno,
which the runtime's `checked` turns into -errno, so the macOS source reads its calls as the Linux source reads system calls,
and an `int` result is sign-extended from its lower half (`intResult`), which AAPCS64 leaves the upper half of undefined.
dyld calls the entry, `LC_MAIN`, as C's main: the entry keeps the word before the arguments as where the process started
(the kernel lays out the count, the arguments and the environment as Linux's does), makes the `pthread_key_create` key
whose slot of a thread's TSD array (`tpidrro_el0`) holds its context, gives the main thread its context there, moves to a
stack of the reserve, gives each thread a `sigaltstack` (with a guard page below it) and the fault handler (the action of each signal
the ABI table marks throw or panic: `SIGSEGV`, `SIGBUS`, `SIGFPE`, `SIGILL`, `SIGTRAP`, `SIGABRT`, `SIGSYS`, `SIGEMT`, `SIGQUIT`) through
libSystem's `sigaction`, whose trampoline the handlers return through, and exits by `_exit`. A worker starts in
`rt.threadStart`, which `pthread_create` runs on a stack of the reserve (`pthread_attr_setstacksize`); a parked thread
waits on a mutex and a condition of its own (macOS 13, the oldest it runs on, has no futex); preemption is `SIGURG` through
`pthread_kill`, as on Linux; the event queue is a kqueue whose user events (`EVFILT_USER`) break its wait and signal each user
event's event entry, whose read and write filters (`EV_CLEAR`) report a handle's, and whose `EVFILT_MACHPORT` filter
reports a message queued on a debugger's exception port, which it leaves there; a run of a program is `posix_spawn` with `POSIX_SPAWN_CLOEXEC_DEFAULT`.

The executable is written by `macho.maxon`: a PIE `MH_EXECUTE` for arm64 with 16 KB
pages, `__PAGEZERO` over the low 4 GB, `__TEXT` from the start of the file at 0x100000000 (the headers, `__text` and `__const`, the read-only data),
`__DATA` (`__data`, then `__got` on a page of its own) and `__LINKEDIT`, and 14 load commands: the four segments,
`LC_SYMTAB` and `LC_DYSYMTAB` of an empty symbol table, `LC_LOAD_DYLINKER`, `LC_MAIN`, `LC_UUID` (the first 16 bytes of the code's
SHA-256), `LC_LOAD_DYLIB` of libSystem, `LC_BUILD_VERSION` (macOS 13.0 as the lowest version, 27.3 as the SDK), `LC_SOURCE_VERSION`, `LC_DYLD_CHAINED_FIXUPS`, an empty
`LC_DYLD_EXPORTS_TRIE` and `LC_CODE_SIGNATURE`. `buildMachOImage` is given the Mach-O symbols to bind (`_exit`, the C name with the platform's underscore), one 8-byte slot of `__got` each, bound by name
through chained fixups (`DYLD_CHAINED_PTR_64_OFFSET`, `DYLD_CHAINED_IMPORT`), and `writePointers` makes each word of the
data that holds an address a chained rebase of the target's offset from the base, each page of `__DATA` a chain of its
own. `writeImage` signs a Mach-O image under its file's name, as ld64 does (`codesign.maxon`): an ad-hoc CodeDirectory
(version 0x20400, its executable segment `__TEXT`) of the SHA-256 of each 4 KB page of the file before the signature, hashed
by the library's `sha256` (`crypto/sha2`), as the build id of the code and the parts of a sharded spec run are. The output of
`build` (and of the build tasks of `run`) is linker-signed and carries no entitlement. An image the compiler builds to run
itself, in its temporary directory (`execute`, `maxon <file>.maxon`, `test`, `maxon-dev corpus`, `maxon-dev spec-test` and `maxon-dev fuzz
--native`), is plain ad-hoc instead and carries the `get-task-allow` entitlement, as a plist blob and a DER blob in the
CodeDirectory's special slots 5 and 7, so that another process of the same user may take its task, as a debugger does; macOS
takes no entitlement from a linker-signed signature. The tests of `maxon-bin/backend` build an executable that calls
`_exit(0)`, signed both ways, and one that writes through a rebased pointer and exits with a byte that another one points
to, and read them back: the load commands, the segments, the fixup chains from the page starts, and the signature's hashes
and blobs.

`--target=wasm32-wasi` builds a WebAssembly component of WASI 0.2.6, a `.wasm` file, and the compiler writes all of it: no external tool is
run or needed at build time (the release carries no `wasm-tools`). Each module's IR is translated into wasm function bodies by `backend/wasm_emit.maxon` (with
`wasm_ops.maxon` for the operations, `wasm_routines.maxon` for the drop and copy routines and `wasm_words.maxon` for the types of their words), with no instruction selection or
register allocation, since a function has as many locals as it wants; `wasm_link.maxon` keeps the live code and data and lays out one core
module that imports 12 fixed WASI functions and exports its memory, `cabi_realloc` and `wasi:cli/run@0.2.6#run`; and `wasm_component.maxon` wraps
that module in the envelope a runtime runs, written by the compiler's own encoder (`wasm_binary.maxon`) and the same bytes for every program but the module it embeds. A word is 64 bits and an
address 32, memory grows by the page (the host takes none back), and the frames of the functions that have slots lie on a shadow stack in it. A build for the target
takes no build cache and writes no debug info, and refuses what needs what a component has not, as `error: <option> has no wasm32-wasi implementation: <why>` and
the refused exit code of the command (1 for `build`): `--coverage` and `--heap-profile` (no sidecar places what they count), `--debugstream` (no segment to share with
a monitor), `--emit-map` (the functions of a module are numbered, not named) and `--fast-preemption` (a program is never preempted).

A program of the target is one thread with no scheduler. It writes standard output and standard error, reads its arguments and its environment, the clocks and
`Random`, sleeps (`sleep` blocks the whole program) and ends with its exit code, through the host's exit-with-code, which `ExitCode`'s range of 0 to 255 needs and the runner's
`-S cli-exit-with-code=y` allows; a panic prints `panic at <file>:<line>: <message>` and exits with 2, as on every target.
It prints no trace of the calls, since WASI gives a program no way to read its own stack and the host is told of an exit, not of a failure. A trap, such as a
recursion that outgrows the host's stack, is reported by the host in its own words and with its own exit code: Wasmtime lists the calls by the names of their functions, with no source lines. The hash tier of the target is the software one. What the 12
imports have no function for is refused at compile time with **E3104**, at the call or construct of the program's own code that lowers to a runtime entry the system has no
implementation of, or where that code names as a value a function of the library that does, and the message names the entry (`'File.readText(...)' lowers to the runtime entry '<symbol>', which has no wasm32-wasi implementation`): files and
directories, standard input, process identity and the path of the executable, `Subprocess`, sockets (`TcpClient`, `TcpListener` and what is built on them, TLS and HTTP), shared memory, the processor count and the
threads' clocks, and the scheduler: green threads, `async`, `spawn`, services and their messages, behaviours and the scheduler's queries. A `parallel` loop is not refused: it runs its iterations on the one thread. The runtime's own source, which shares its files with the other systems, is not refused; a call there of what the target
does not lower is a trap where it is reached. A program that drops or clones a type that leads back to itself (a linked list) uses WebAssembly's tail calls (`return_call`), so an engine without them cannot run it. To run a component directly, use `wasmtime run -S cli-exit-with-code=y <file>.wasm`, as the
runner of `maxon-dev corpus` and `maxon-dev spec-test` does (above).
