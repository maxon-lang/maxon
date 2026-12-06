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
| `maxon version` | print `maxon <version> (<commit> <date>) (<host target>)`, maxon's line: the three are constants of `maxon-bin/commandline` that a build may replace with `--define` (`commandline.compilerVersion` and the two beside it), `dev (unknown unknown)` by default, so that what the compiler prints depends on nothing but its source and the build's defines. Every build of the compiler by the gate and its scripts stamps them as maxon's `maxon-bin/maxon.maxproj` does (`versionDefines` in `tools/gate/compilers`): the commit (`git rev-parse --short HEAD`), the day it was committed, and a version only for a tag `v<version>` or a branch `release/<version>`. They are of HEAD alone, never of the clock or the machine, so every compiler of one commit (C1, C2 and C3) is stamped alike and C2 and C3 stay the same bytes |
| `maxon upgrade [--dry-run]` | update the install this compiler runs from to the newest release, as maxon's `upgrade` does (`maxon-bin/driver/upgrade.maxon`): it runs the published install script again (`install.ps1` through Windows PowerShell under `SystemRoot`, `install.sh` downloaded by `curl` and run by `/bin/sh`, without touching `PATH`), with `MAXON_INSTALL` set to the install this executable sits in, `<root>/bin/maxon` beside `<root>/stdlib`; a container image (`MAXON_IMAGE`), a Homebrew keg and a checkout (the root holds `maxon-bin/`) are refused with the command that updates each, and so is any other layout, with the install command. `--dry-run` prints the root and the command and runs nothing |
| `maxon <file>.maxon [args...]` | a first argument ending in `.maxon` runs that file as `execute` does, with the words after it as its arguments, maxon's form for a file whose first line is `#!/usr/bin/env maxon` |
| `maxon execute <file\|dir>` | compile to the compiler's directory of the temporary directory (`minimaxon`, under `TEMP` on Windows and `TMPDIR`, or `/tmp` when that is unset or empty, elsewhere, where every executable the compiler and its tests build goes, so that a scanner can be told to leave that one directory alone), as `minimaxon-execute-<process id>-<name>.exe`, and run; exits with the program's code |
| `maxon check [--tests] [--codegen [--verify-ir]] <file\|dir>` | diagnostics only, exit code 1 when there are any; `check runtime` checks the runtime's source and holds it to the functions the compiler calls (see "The runtime" in COMPILER.md); `--tests` checks every module's files of tests (`.maxtest`) with its source, and a project with a file of tests and no `main` is clean for it (a check makes no executable, so it owes no entry; one with neither a file of tests nor a `main` is `E3001`); a `.maxtest` file named as the path is checked as `test` compiles it, with the source of the project around its directory and no other file of tests (`--tests` adds none); `--codegen` also carries every function of the modules, and every instance of a generic they make, through lowering, the optimizer and code generation for the target, whether or not anything calls it, and links and writes nothing, as maxon's `check-stdlib` does for the library (a generic with no instance is checked against its bounds and compiled for none, as there); `--verify-ir` then verifies that code as `build`'s does |
| `maxon corpus [--update-positions] [--behaviours] [--manual] [--slowest=N] [--repeat=N] [--worker-counts=N,N,...] [--env-runner=path] [--executables=N] [--target=<arch>-<os>] [dir\|file.maxon\|file.fix]...` | run the corpus (default: the nearest `tests` directory from the executable upward; see "Tests" in COMPILER.md), or the programs and projects that the paths take, compiled for the target and run through its runner: a directory takes every one within it, and a program's own path takes it, even one that says `// runs: manual`; several paths are one run of all they take, each once and sorted by path, each named by its path below the `tests` directory that holds it; `--repeat=N` runs each program N times as the jobs `file#1`..`file#N` that share one compile, side by side in the runner's window. The flags of the spec files (`--record-passed`, `--skip-passed`, `--require-passed`, `--save-results=`, `--replay-results=`, `--no-shared-library`, `--only-errors`, `--only=`, `--filter=` and `--shard=`) are refused |
| `maxon spec-test [dir\|file.md] [--only=FILE.md]... [--filter=PATTERN]... [--shard=K/N] [--network] [--verbose] [--interpret] [--require-passed\|--skip-passed] [--record-passed] [--no-shared-library] [--only-errors] [--executables=N]` | run maxon's spec tests (see "Tests" in COMPILER.md), by default those of the nearest `specs` directory from the executable upward; `--only=FILE.md` (repeatable) runs only the spec files of the directory it names, by file name (`--only=strings.md`), and a name the directory does not hold is refused, except with `--record-passed`, where it names a deleted file whose rows the record drops; `--filter=PATTERN` (repeatable) runs only the tests whose label `<spec>/<test>` (the spec file's name without `.md`) holds a pattern, and a pattern that selects no test of the named files refuses the run; `--shard=K/N` runs the K-th of N parts of the spec files, a file being in part (H mod N) + 1 for H the first 64 bits, big-endian, of the SHA-256 of its name without `.md`, so every host cuts the same parts (the filters are judged before the cut), as maxon's `spec-test` does. A run that `--only=`, `--filter=` or `--shard=` selects is held, with `--require-passed`, to the rows of `specs/passed.txt` of the tests it selects that are unscoped or name the host; with `--record-passed` it rewrites the row of each test it ran, drops the rows of its tests that their files no longer hold, and writes every other row back as it was, scope included; it takes neither `--save-results=` nor `--replay-results=`, which keep the results of every test |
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
| `maxon dupescan [--json] [--min-tokens=N] [--similarity=P] [--include-generated] <path>...` | report the duplicated and near-duplicated code of the `.maxon` and `.maxtest` files under the paths, for a person or an agent to fold into one (`maxon-bin/dupescan`); a file a generator writes, `*_gen.*` of any extension, is left out but with `--include-generated`. A place is one of three: a run of whole statements of one block in the body of one function, method or test (a callable), where a run that is a body's whole statement list takes in its declaration's header and `end`; a run of two or more consecutive whole callables of one file or of one type, with nothing but line ends and indents between them, so that a constant, a field, an alias or the end of a type ends it; or a whole callable of a family (below). Nothing else holds a place: not the top level, the fields of a type, the cases of an enum or a union, an interface or a constant's initializer. Two tokens are alike when they are of one kind and, where either is the name a call calls (bare or after `.`) or a label (of a call's argument or a record literal's field), written alike; any other token (a local, a parameter, a member read, a type, a literal) is alike by its kind alone. So a copy that renames values, changes literals, or inserts, deletes or changes statements still matches, and one that calls other functions or passes other labels does not. A copy is found from its seeds: two statements of callables' bodies whose first 12 tokens (line ends and indents not counted) are alike, read on into their nested blocks and the statements after them but never past the end of their block, and written alike where those tokens hold a statement of a stretch of one shape (below). Seeds are chained across the statements a copy changed, each next seed at most 40 tokens past the end of the statement the last one started; the chained regions are aligned token by token and cut into the runs of whole statements that each lie in one callable, and a pair of runs is a copy when its size is at least `--min-tokens` tokens (default 50, line ends and indents not counted) and at least `--similarity` percent of its tokens are alike (default 80). Two runs of one callable in two of its blocks (two branches, two arms of a `match`, the bodies of two sibling loops) are a pair as any other. Two runs of callables are a copy when a seed joins each callable to its counterpart, each callable's body is at least `--similarity` percent alike its counterpart's, and each run's size, its callables' bodies counted, is at least `--min-tokens`; so a callable whose body holds fewer than 12 tokens, which no seed reaches, is never in a run and ends one. A copy's size counts the statements that start alike, the statements between them within that gap, and the statements at its edges that are alike to their end. A repeating stretch is a run of sibling statements each of which has the shape of the statement a period after it (the kinds of its tokens, by the rule above), or, where a copy inside the callable pairs the stretch with itself shifted by the period, is at least `--similarity` percent alike to it (a list of table pushes, a run of `exchange`s); or it is a run of consecutive callables each of whose bodies is at least `--similarity` percent alike the body of the callable a period after it (a list of accessors). A copy counts one period of a stretch, of statements or of callables, toward its size, unless its counterpart lies outside the stretch and writes it word for word alike, so that a list copied verbatim keeps its whole size; inside a stretch, the places are its whole periods from its first statement or callable on. Across callables, a group is a maximal set of two or more callables, a run of callables counting as one, every two of which a copy joins, and in each of which the copies toward all the others share a stretch of at least `--min-tokens` tokens (line ends and indents not counted); its place there is the first such shared stretch. Two places of a group each lie inside their callables' copies of each other, but are not necessarily aligned with each other. Inside one callable, a group is a maximal set of its runs every two of which are a copy. Whole callables of fewer than `--min-tokens` tokens from header to `end`, each with a body (its statements, without the header and `end` lines) of at least 12 tokens, and written alike token for token by the rule above, are one family: one group, with one place for each callable; `--similarity` does not apply to it. Near-alike small callables, and variants that reach the saving only together, are not reported. A group each of whose places lies in a different place of another group is left out, and a place copied by two places that do not copy each other is in two groups. A group's size, its saving and each place's figures come from its places: the size is the first place's, counted as a copy's is against each other place, the least of those, and a family's is a whole callable's tokens, header to `end`. A group is reported when its saving, the size times one less than the count of its places, reaches `--min-tokens`, and groups are ranked by saving, then by path and line. Not reported: two places that differ in which functions they call, even when one selector parameter would fold them; a near-copy that edits the first 12 tokens of every statement it aligns, which nothing seeds; a copy that reaches the size only by counting a neighbouring statement that does not start alike; and a repeat whose period's statements a copy reordered, which is not a stretch. Each group names its places (`file:first-last` lines and the callable each is in), how alike each is to the first by the rule above and by text, the lines only it has (`only here`) and the lines of the first it has no counterpart of (`not here`), and the names and literals the places write differently, one row per set of texts, which are the parameters of the function that would replace them. A path is written with `/` between its parts on every host, and the files are scanned and listed in the order of those paths. A place's callable is read from the parse of its file, every branch of its directives included, and named by its name, a test as `test '<name>'`, and a method after the declaration that holds it and a `.`: a type, a service, an enum or a union by its name, and an extension as `extension <its target as written>` (`extension Array with X`); a place that is a run of callables is named `<first>..<last>` by its first and last callables. A syntax error abandons the declaration it is in, which then holds no place, and a file the parse cannot recover holds none. `--json` prints the same as one JSON document: `files`, `skipped`, and `groups`, each with `tokens`, `similarity`, `places` (`file`, `firstLine`, `lastLine`, `scope`, `similarity`, `textSimilarity`, `extraLines` and `missingLines` as `{first, last}` spans) and `substitutions` (an array of texts, one per place). A file that does not lex is reported as `skipped` and left out, and is an error when it was named on the command line. Exit 0 when the scan ran, whatever it found; 1 when a path cannot be read or a file named on the command line does not lex; 2 when the command line is wrong |
| `maxon fmt [--check] <path>...` | put the `.maxon` files and the Maxon code blocks of the `.md` files under the paths in the one layout; `--check` changes nothing and exits 1 listing the files that are not in it (see "Layout" in SUBSET.md and "Changing the language" in COMPILER.md) |
| `maxon fix [--check] [--choices] <path>...` | apply the change that each diagnostic names, round by round, until the program checks clean or what is left names none (`maxon-bin/driver/fix.maxon`). It makes a change only where it is the one change that keeps what the program means; where several changes differ in what the program does (a copy, where the program may mean one value that two names share), it makes none, and the diagnostic stands, its message naming each. `--choices` makes the change the diagnostic names there too: only a run over the spec files or the library passes it, never a person's `fix` or the converter's. A path is a `.maxon` file, a program of its own; a file of tests (`.maxtest`), checked as `test` compiles it, with the source of the project around the directory that holds it, of which only the file of tests is changed; a project's directory, whose `.maxon` and `.maxtest` files are all fixed, and which needs no `main` when it holds a file of tests; or spec files, whose tests' maxon blocks are fixed (see "Tests" in COMPILER.md). `--check` changes nothing, names each file it would fix and exits 1 when there is one |
| `maxon interp <file\|dir> [--seed=N] [--frees] [--race]` | development only: run under the tracking interpreter, which runs frozen values, services and their messages, and reports a violation of the memory model; `--frees` lists the values freed, in order; `--race` runs the race oracle, which the test runner and `fuzz` always run |
| `maxon fuzz [--seed=N] [--count=N] [--schedules=N] [--keep=DIR] [--native] [--proofs] [--concurrent] [--services] [--dump]` | development only: write random programs, check them and run them under the interpreter (`maxon-bin/fuzz`), each staged in the library tier; `--native` also runs the executable of each that compiles and compares it with the interpreter; `--proofs` writes programs that aim at the range analysis's proofs instead; `--concurrent` programs of parallel loops, async lends and services, each under six schedules whose outputs must agree; `--services` runs the send graphs of up to four services under the interpreter's oracles of backpressure instead (see "Tests" in COMPILER.md) |
| `convert [--specs [--advance-source]] [--write] [--check] [--out=DIR] [--listing=FILE] [<path>...]` | the converter, a Maxon program of its own (`tools/convert/`, which neither the seed nor `maxon-bin/` builds: `maxon build tools/convert --output=bin\convert.exe` builds it, as the gate does once in each run that converts the library or the specs, and the gate's step "converter" checks it with `check tools/convert --tests` and "layout" holds it to `fmt`): convert existing Maxon `.maxon` source files to minimaxon syntax and layout, marking unsupported constructs with `// TODO` comments and warnings on stderr; `--check` writes nothing and prints each kind of warning with its count and files, most frequent first (run `maxon qualify` after converting a project of several modules); `--specs` converts maxon's spec files, which is how `specs/` is made. Formatting each converted snippet with the compiler's `fmt` is most of a conversion, so `--layout-cache=FILE --layout-key=KEY` keeps each snippet's layout in FILE and takes it from there while KEY is the one the file was written for, and `--layout-dir=DIR` has the compiler format the snippets from DIR, not from the directory of temporary files (on Windows reading files just written there took ten times as long); `gate specs` passes `bin\specs-layout.cache`, the digest of what `fmt` runs (`maxon-bin/syntax`, `ast`, `diag`, `table`, `maxon-bin/driver/fmt.maxon`, `runtime/`, `stdlib/`; a change to the checker is none of them) as the key, and `bin\specs-layout\` A source file's top-level declaration of a name that minimaxon has built in (the tables of the built-ins, from which `tools/gen/builtin` writes `tools/convert/builtins_gen.maxon`) is left out, with the comment above it, since the built-in is the declaration every other module uses; a spec test's program keeps one, as a program may declare such a name. Maxon's `WaitDeadlineMs` is written `Count` unless the file declares it (the library's Subprocess does, for its own `MxWaitDeadline`). The types of maxon's Subprocess that the compiler builds in too are declared by the library under the prefix `Mx` (`MxSubprocess`), and a spec test that runs a child through `Subprocess` names them so (see "Where it differs from Maxon" in DIFFERENCES.md). A capability word before a type argument (`Array with immutable Key`) is left out (see "Where it differs from Maxon" in DIFFERENCES.md). A block that is the first operand inside brackets (`let n = (try f() otherwise 'e' ... end 'e') as T`, `xs.push(match x 'm' ... end 'm')`) is bound on lines of its own before the line, since minimaxon reads no line break inside brackets. A spec test whose expected output names a line of its own program (`main.maxon:9`) keeps each blank line inside a body as an empty comment, which the layout keeps, so its lines stay where maxon's are. It lays out what it converts with the compiler's `fmt`: the gate's, `maxon-bin\.maxon\maxon.exe` in the repository, or the compiler the environment variable `MAXON_COMPILER` names A library file's cast of a raw buffer to the bare `__ManagedMemory` (maxon's `as isolated __ManagedMemory`) is left out, since the row's buffer is one already. |
| `bin\sample.exe [-threads] [-top N] [-focus TEXT,...] [-o FILE] <exe> [arg...]` | profile an executable that `build --emit-map` made: `tools/sampler/`, a Maxon program over the library's `Sampler` (`maxon build sample --output=bin\sample.exe` builds it), runs it, samples its main thread (with `-threads`, every thread that ran since its last look) every millisecond, walks its `rbp` frames in the stack the `Sampler` copied (64 KiB above the stack pointer), and prints the functions by self and by total samples, with the callers of the 15 top ones and of those whose symbol contains a `-focus` text, and the wall time; code outside the image (a Windows DLL) is charged to the function that called it, found by scanning the copied stack; the program's own output is written when it ends, and `sample` exits with its code. x64 Windows only: on Linux and macOS the `Sampler` captures threads too, but no frame walk or map is written for them, and the tool says so |
| `.\tools\gate.ps1 selfab [--base=REV] [--base-compiler=EXE] [--runs=N] [--full] [--note=TEXT]` | compare the self-build of two versions of the compiler: A (`--base`, a git revision, `HEAD` by default, checked out in a temporary worktree; or `--base-compiler`, a C1 made of its sources) and B (the working tree). Each is built as C1 by the seed in its own `.bootstrap/` (for the worktree of `--base`, a copy of the repository's seed when that revision pins the same seed release; one that pins another, or has no `tools/scripts/seed-tag`, is refused, and the error says to run that tree's `tools/scripts/fetch-seed.sh` or to pass `--base-compiler`), copied with its C1 into a temporary directory (so the checkout is never touched) with a build cache of its own and built once to warm that cache; then N times (11 by default), a comment line no earlier run wrote is added to the end of one source file of the leaf module `driver` or of the low module `diag`, and the rebuild of `maxon-bin/` is timed on both, interleaved with the order alternating. The tool prints, for each of the two modules, the medians, their ratio and the range of the ratio over the pairs of runs. `--full` times instead `<C1> build maxon-bin` with the cache off (`MAXON_RUN_CACHE_ROOT=off`), after one run of each that is not counted. It also prints the share of a build that `--timings` gives the `bodies` and `verify` stages (the check of function bodies), and the count in the IR that `--emit-ir` writes (after the optimizer) of the `bounds` operations and of the calls of `rt.panicEmptySlot` (counted for both versions by the working tree's `ircount`), the run-time tests that a compiler made by each version still holds; the failures that a `try xs.get(i)` takes to its handler are not among them. `--note`, with `--full`, also prints a row for `docs/self-compile-times.md`. It runs under the machine-wide lock, works on Windows, Linux and macOS, and is a command of the gate written in Maxon (`tools/gate/selfab`, `tools/gate/README.md`); `--base-compiler` is a path from the repository's root |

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
and its symbol, which `tools/sampler/` reads. A profile of `maxon-bin/` is three commands:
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
| `MAXON_BUILD_DESCRIPTION` | the program of a project or task file (written, not read by the compiler) | The file the program's `Build` calls write the description of the build to; see [Describing a build](#describing-a-build) |
| `MAXON_COMPILER` | the program of a project or task file (written, not read) | The path of the compiler running it, so the program can ask that compiler, for example for its `maxon version` |
| `MAXON_SECOND_STAGE` | `build` (project target) | Set to `1` for the program a build with `rebuild_with_output` runs; a build that finds it set ends at its own output. See [Building again with the written program](#building-again-with-the-written-program) |
| `MAXON_MAX_PROCS` | `test`, `spec-test` | Sets the worker count of the runner's own processes, and reaches each program it starts |
| `MAXON_TEST_SCRATCH`, `MAXON_TEST_PROJECT_SCRATCH` | `test` (written, not read) | Set for each test process to its two scratch directories, read through [`TestScratch`](STDLIB_REFERENCE.md#testscratch) |
| `MAXON_HASH_SEED`, `MAXON_HASH_TIER` | `interp` and the runners | The interpreter reads them as a compiled program does (below) |

**Read by a compiled program at run time:**

| Variable | Effect |
|----------|--------|
| `MAXON_MAX_PROCS` | The number of processors the green-thread scheduler runs on. Default: the processors the process may use. A decimal number from 1 to 2147483647, optionally led by `+`, sets it exactly, above the machine's count as well as below it; any other value is ignored. `Scheduler.processorCount()` answers the resulting count |
| `MAXON_PREEMPT` | `off` stops the scheduler from preempting a green thread that holds a processor, for a deliberate, reproducible run. Unset, empty or `on` is normal preemption. Any other value aborts the program at start |
| `MAXON_HASH_TIER` | Forces the tier the seeded hash ([`Hasher`](STDLIB_REFERENCE.md#hasher), [`KeyedHasher`](STDLIB_REFERENCE.md#keyedhasher), and every `String`, `Character` and `Array` `hash()`) runs on: `aes` or `software`. Unset or empty takes the best tier the host has. A value that names no tier ends the program before `main` with exit code 1 and `MAXON_HASH_TIER=<value> is not a hash tier: expected aes or software` on standard error, and a tier the host lacks with `... is not available on this host: its best hash tier is <best>` |
| `MAXON_HASH_SEED` | Pins the process's hash seed, otherwise drawn from the operating system at startup, and the sequence of seeds [`HashSeed.random()`](STDLIB_REFERENCE.md#hashseed) draws. The value is 16 hexadecimal digits, upper or lower case. Unset or empty draws a seed; any other value ends the program before `main` with exit code 1 and `MAXON_HASH_SEED=<value> is not a hash seed: expected 16 hexadecimal digits` |
| `MAXON_TRACK_DESCENDANTS` | Set by `maxon test` and `spec-test` for every program they run. A value starting `A` arms descendant tracking when the program starts, so [`Process.endDescendants()`](STDLIB_REFERENCE.md#process) finds every process it started; the text after the `A` is the token the program ends each standard-error frame with when it names a process left running; the program then rewrites the `A` to `D`, so the processes it starts inherit the variable without arming. With any other value, or unset, a program that calls `Process.endDescendants()` tracks its descendants from startup, for that call alone |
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
| `<name>.maxproj` | `maxon build` with no path or with a target word |
| `<name>.maxtasks` | `maxon run` |

A directory holds one `.maxproj` file and one `.maxtasks` file at most; two of one kind in one directory
are refused, naming both. A file named `project.maxon` or `tasks.maxon` is an ordinary source file.

### Which files a build includes

`maxon build <directory>` compiles every `.maxon` file beneath the directory as one program, one module per directory,
except in the directories the walk skips (below). `.maxproj`, `.maxtasks` and `.maxtest` files are outside every build: test
sources are a separate category that only `maxon test` compiles.

**One project per tree.** A `.maxproj` file inside the tree of another project is refused with
`E2074`, whichever of the two projects is built, and `maxon init` refuses to create one there.

The standard library is part of every compilation; the compiler finds it by walking up from its own
executable, so nothing in the project refers to it. See the [Standard Library](STDLIB_REFERENCE.md).

### The project file

`maxon build` with no path looks for the **`.maxproj`** file in the current directory, compiles it, runs
the chosen target, and performs the build that target describes.

**A project file is a program.** It is ordinary Maxon with the whole standard library available, so a
build can compute what it compiles (read a directory, choose by host, derive a version from git) as well
as list it. **Its targets are its exported functions of no parameters returning
`ExitCode`**, declared at the left margin. A non-zero return or a crash fails the build and nothing is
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
once it has run, and every build compiles it again: there is no cache of the runner. The compile is **silent** apart from
one line on standard output, ahead of the build's own report:

```text
Compiled the build runner (myapp.maxproj)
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

| Call | Meaning |
|---|---|
| `Build.build(source, output:, debugInfo:, version:, defines:, rebuildWithOutput:, inputs:)` | Build one directory or file to one output. The common case. |
| `Build.buildWithConfig(config)` | Build one `BuildConfig`. Its `sources` must hold exactly one path: an empty list is refused, and so is more than one, which names the directory that holds them all instead |
| `Build.delegate(directory, target:, inputs:)` | Hand the whole description to a target of another directory's `.maxproj` file. |

`output` defaults to `""`, `debugInfo` to `true`, `version` to `""`, `defines` to an empty list,
`rebuildWithOutput` to `false` and `inputs` to an empty list. **A
build that states no output is written to `.maxon/<name>`**, `<name>` being the project file's name
without its extension (for a task, the `.maxtasks` file's), with the target's extension (`.exe` for Windows, none for Linux
and macOS); the compiler creates the output directory if it is missing. The keys the driver reads from the JSON are:

| Key | Type | Meaning |
|-----|------|---------|
| `output` | string, required unless `directory` | Where the executable goes; the compiler adds the target's extension where the path does not end in it. Relative to the current directory. Empty means `.maxon/<name>`. |
| `sources` | list of strings, required unless `directory` | The one file or directory to compile. |
| `directory` | string | A directory whose own `.maxproj` file describes this build. Stating it alongside `sources` or `rebuild_with_output` is refused, and so is an empty string. |
| `target` | string | With `directory`, which of the delegated project's targets to build, as `maxon build` spells it; without it, its sole one. An empty string is refused. |
| `debug_info` | `true` or `false` | Whether the description allows the `.mxdbg` sidecar (default `true`); it is written only when the command line also gives `--debug-info`. |
| `version` | string | A dotted version stamped into the binary: a `VS_VERSIONINFO` resource on Windows and `LC_SOURCE_VERSION` on macOS. Linux binaries carry no product version. Without it, the binary reports `0.0.0.0`, and a missing component is 0. A component that is not a number is refused on every target, and one the target's field cannot hold is refused too: each Windows component holds 0 to 65535 (four at most); on macOS the first holds 0 to 16777215 and the next four 0 to 1023. |
| `defines` | list of `name=value` strings | The same as `--define=` on the command line. |
| `rebuild_with_output` | `true` or `false` | Run the written program with this command's own arguments once the build succeeds (default `false`). See [Building again with the written program](#building-again-with-the-written-program). |
| `inputs` | list of strings | Files besides `sources` whose contents the description depends on, resolved against the project file's directory. The compiler checks them and nothing else yet (they are for the language server, which returns in a later release). A directory is refused: ``error: myapp.maxproj's `inputs` holds `<entry>`, which is a directory, not a file``. |

A field that is present but malformed is **refused**, naming the key, for example
``error: myapp.maxproj's `sources` is not a list of strings``.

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
lists them and refuses. The command line's `--output=`, `--target` and `--define` are
applied afterwards, as they are to a build described in place. Delegation more than eight deep
is refused as a cycle. A directory with no `.maxproj` file is refused.

The delegated project owns the rest of the description, so a delegating one that also states `sources`
or `rebuild_with_output` is refused, naming the key:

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
function of no parameters returning `ExitCode`, asked for by its name with each `_` written `-`; the words after it are its
command line, and with no task named `maxon run` lists them. A task that describes no build ends the command with its exit
code; one that describes a build has it built with the options of `build`.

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

The listing spells each target as `maxon build` takes it, with each `_` written `-`. A target name
**outranks a path of the same spelling**: `maxon build app` builds the target even if a directory `app/`
exists. A word no target declares is a path, so `maxon build some/file.maxon` builds that file in any
project. Two or more positionals are refused.

#### The command line wins

| Command line | Described build | Result |
|--------------|-----------------|--------|
| `--output=<path>` | `output` | The command line's path |
| `--define=<name>=<value>` | `defines` | Both apply; for the same name, the command line's value wins |
| `--debug-info` | `debug_info` | The sidecar is written only when the command line gives the flag and the description allows it |
| `--target=<cpu>-<os>` | *(no key)* | The built program uses the command line's target; the project file itself is always built for the host |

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

### Ignoring directories

A build, `maxon test` and `maxon check` skip a directory whose name starts with `.` or is `bin` or `obj`, and any directory
that holds a `.maxonignore` file, with everything beneath it. The file is a flag; its contents are never read.

The marker means "do not sweep me into somebody else's program", not "this may not be compiled":
**it excludes a directory the walk discovers, and never a path you named**. `maxon build
fixtures/sample.maxon` compiles that file, and so does `maxon build fixtures` where `fixtures/` holds the marker itself. Only a
marker *below* the path you named can exclude anything. `maxon corpus`, `maxon fmt`, `maxon fix`, `maxon rewrite` (both its file and program walks) and `maxon dupescan` walk a directory they are given by the same rule: they skip these
directories below it, so the staged sources of a `.maxon/` products directory and a checkout kept under a dot directory are
read by none of them, and they read a file or a directory they are given whatever its name.

### The `.maxon/` directory

`.maxon/` holds a project's build products and is safe to delete or ignore in version control:

- `maxon test` stages its build in `<project>/.maxon/test/`, and a test file's run alone in
  `<its directory>/.maxon/test/<file name>/`, under a `.maxonignore` in `.maxon/test/`.
- A project target's build that states no output is written there, as `.maxon/<name>` for the project
  file `<name>.maxproj`, and the compiler creates the output directory if it is missing.

A plain `maxon build <directory>` without `--output=` writes the executable into the directory, named
for it (`maxon build app` writes `app/app.exe` on Windows). Pass `--output=` or build a project target
to choose the location.

### Not in this compiler yet

The old compiler's up-to-date build (a build record beside the output, `Up to date -> <path>`, `--rebuild`), its tree lock
and build lock (the `.maxon-tree.lock` file and the output's lock, exit code 2 when held), the staging directory that
a build's output is renamed out of, and the renaming aside of a running compiler's image to `maxon.previous` return in a
later release. Until then `build` always compiles (a module whose key has not changed is linked from the build cache), the
output is written in place under no lock.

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

- `maxon lint` (#414) and `maxon check-scriptlib`, and scriptlib (`.maxon` scripts that import the compiler's script library) (#423).
- The language server (`maxon lsp`, #405) and the VS Code extension's features that need it (#406); `vscode-extension.yml` stays off until it returns.
- The MCP server (`maxon mcp`), and the agent instructions it served (#407).
- The debugger on Linux and macOS (#408; `maxon debug` runs on x64 Windows; `--symbolize` and `--dump-info` work everywhere), its missing REPL commands (#409), and `dap-server` (#411).
- WebAssembly output (#425), the sanitizer (#424), and coverage (#412).
- `scale-test` and the scale-rows workflow (#415).
