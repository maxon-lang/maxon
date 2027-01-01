# The compiler — instructions for agents

The Maxon compiler is `maxon-bin/`, written in Maxon and compiling itself. It replaced the old compiler outright (which is
in git history, at the parent of the commit that brought this one in from `maxon-lang/maxon-rewrite-bootstrap`, the
archived repository that holds its history), and it grows into every surface the old one
had. Treat every design choice as the foundation of that compiler, not as experiment code. `docs/COMPILER.md`
describes the pipeline, the packages and the IR, `docs/SUBSET.md` the language and `docs/DIFFERENCES.md` where it differs from
Maxon; read them before changing the compiler. These rules bind
`maxon-bin/`, `runtime/`, `stdlib/`, `specs/`, `tests/`, `tools/`, `apps/` and `examples/`; where the
root `AGENTS.md` says otherwise, this file wins for them.

## Direction

- **Finish fast.** Reaching a self-hosted compiler and then full Maxon quickly is the priority. This is a
  re-implementation of a language that already has a compiler and 17,649 spec tests, so do not spend time on extra
  tests, reviews or re-checking beyond what is required below; do what moves the plan forward.
- **Compatible with the old compiler, except for deliberate language changes.** Where this compiler has not deliberately
  changed the language (docs/DIFFERENCES.md, "Where it differs from Maxon"), follow the old compiler's syntax, rules,
  error codes, and runtime behaviour such as Win32 calls and command-line splitting. A new difference is a language
  change made on purpose and recorded in `docs/DIFFERENCES.md`, never an accident of implementation. A language change
  gets no shim and no deprecation period.
- **The converter is every agent's to keep working, and so is `maxon fix`.** A conversion is `convert`, then
  `maxon qualify`, then `maxon fix`. An agent whose conversion comes out wrong, or in a form the compiler
  refuses, fixes the tool whose work it is and converts again: `tools/convert/` (with a case in its tests) for a
  rewrite the tokens of one file decide, `maxon fix` (with a `tests/fix` pair) for one that needs a type, a
  range or an ownership fact, since `tools/convert/` holds no table of types. It never finishes the output by hand
  and reports the gap for someone else: the next conversion would pay for it again. The fix is part of the
  task that met it, whatever that task's area says, and lands before or with the conversion.
- **Reuse the old compiler's code and tests.** Read the old compiler in git history (`git show 3837104a4e:<path>`, the cutover's parent: it is never checked out) and pull its code with the
  converter (`tools/convert/`) wherever it fits rather than writing it again, and regenerate converted files instead of hand-editing them. Conversion is part of implementing a
  file, not an ongoing process: once a converted file is complete in maxon it graduates (the word `graduated` ends
  its line of `stdlib/files.txt`), leaves the conversion and is hand-edited from then on, and the regeneration neither
  writes nor compares it (docs/COMPILER.md, "The standard library"). Graduation goes one group directory of `stdlib/` at a time,
  with the conversion's rules that only that group used. Where maxon's code is not converted, read it first and follow
  its behaviour, edge cases and names.
- **Assume the source being compiled is correct.** Modules' stages keep running in parallel, each waiting only for
  what it reads. A check that needs another module's results is deferred to the latest point where the answer is
  actually needed, and done there quickly: a call to a function the module does not declare is assumed to exist
  elsewhere until the call is resolved, and only then is a missing or mismatched function an error. Correct programs
  pay nothing. A failed declaration is marked, not fatal: the check goes on past it, and a use of it is a consequence.
- **Keep the architecture.** Per-module stages scheduled by what they read, unions over closed sets of types, explicit
  passes, and data the program owns. A reference that is not an owner's hold on its part (a declaration, a caller, an
  instance, an IR block) is a handle or an index, never a shared pointer. No dependency outside the repository, and no
  runtime-specific trick that the design depends on. The generators (`tools/gen/`) and the tools (`tools/gate/`, `tools/convert/`) are Maxon
  programs; the only Go is the Go side of the benchmarks' comparisons (`bench/`, `tests/bench/go/`) and, beside it,
  `tools/probes/goreference`, a reader to compare with, used where Go is installed, idiomatic Go with no dependency outside the standard library.
- **Generated code is allowed when its input is the source of truth** (for example the parser's dispatch generated
  from the grammar). The generator is a module of the Maxon program `tools/gen/` (`tools/gen/README.md`), its output is checked in
  and deterministic, and the gate regenerates it and fails if the checked-in file differs.
- **Speed is a requirement.** Both the compiler's own build and its compile speed must stay fast. One dedicated machine measures it:
  `gate selftime --follow` times the build of `maxon-bin/` at the newest commit of main each time it is free (a row of
  `docs/self-compile-times.md` stands for its commit and those skipped since the row before), and marks
  `WATCH` when a figure per 1000 lines compiled (`maxon-bin/`'s and those of the runtime and library modules it builds) rose over this
  machine's base (a machine is its name and target) by more than the wider of the base rows' spread and the widest spread of
  the runs of those rows and the measurement's own three: C2's uncached build of `maxon-bin/`, C2's cached rebuild after a touch in one module (the Cached column),
  the peak of C2's memory, or the wall time of C2's lint of `maxon-bin/` (one run: only the base rows' spread of runs counts). The base
  moves only by `gate selftime accept` or `gate selftime --control` (docs/COMPILER.md, "Tests"), so a rise stays `STANDING` until then. A landing
  compares the self compile time of a change of the compiler with its base's by itself (docs/COMPILER.md, "The self compile time"), with no command
  run by a worker. A worker does not run `.\tools\gate.ps1 selftime`; run it by hand only when asked.
- **The design is CPU-cache optimized.** A worker keeps a module on its core from one stage to the next while its data
  is hot, rather than sweeping every module through one phase. Data is flat and indexed by handles: small fixed-size
  records in slices (the 8-byte token is the model), frequently used fields apart from rarely used ones, and no
  pointer graphs or maps on hot paths. Allocation is memory traffic, so keep it down.

## Building and testing

The compiler is `maxon-bin/`, written in Maxon, and nothing else in the repository compiles Maxon. Every build starts from
the seed, `.bootstrap/lib-<tag>-<target>/maxon` (`maxon.exe` on Windows): a compiler built from `maxon-bin/` and published
as the `seed-*` pre-release that `tools/scripts/seed-tag` pins, installed beside the `runtime/` and `stdlib/` of its release, which
`tools/gate.ps1` and `tools/gate.sh` fetch from its public URL
(`tools/scripts/fetch-seed.ps1` with PowerShell alone, `tools/scripts/fetch-seed.sh` with `curl`; no `gh` and no sign-in) where the gate cannot prepare itself, as where the seed is not installed whole for the pin and host target, and the gate
again before each run of it (`compilers.librarySeed`), since a rebase can move the pin under a running gate. No binary is committed. The gate itself
(`tools/gate/`) is a Maxon program that `.\tools\gate.ps1` (`./tools/gate.sh` on Linux and macOS) starts, after `gate prepare` has that seed build it where its sources changed, against the library of the seed's release and never the tree's (as `gate generate` builds `tools/gen/`, `gate site` builds `tools/sitesync/` and the gate and CI's jobs build `tools/ci/`, and every build of `maxon-bin/` by the seed builds C1: docs/COMPILER.md, "Use"), and runs: every command
of the repository is `.\tools\gate.ps1 <command>`. No landing needs Go; CI's part `fuzz` does, for `fuzz archives`,
and sets up the version of `tools/scripts/go-version`. Go 1.27 (at `C:\Program Files\Go\bin`, which may
not be on `PATH` in a fresh shell) also builds the Go side of the benchmarks' comparisons.

```powershell
.\tools\gate.ps1 build
```

builds the day-to-day compiler, `maxon-bin\.maxon\maxon.exe`, where maxon's scripts run it from: the seed builds C1 into `bin\` against its release's library, and C1
builds `maxon-bin/` against the tree's, so it carries today's code generator and runtime. It is the one compiler of the gate and its regenerations, which build it first when it is
not built from the sources as they are. `maxon run build` at the root (the task of `maxon.maxtasks`) runs `gate build --local`, which has the compiler that is there build the next one where its library is the tree's and it compiles the sources, and builds through C1 otherwise; every other command of the gate builds a local build again through C1. So a fresh clone
builds with only a release installed: `maxon.maxtasks` is compiled by the installed release the pin `tools/scripts/release-tag` names, never by the tree's
compiler (the gate's steps `driver files` and `driver tasks` fetch that release once into `.bootstrap/release/`, and CI's job `fresh-clone` installs it). `maxon run` in a checkout, by any other compiler, a stale build of the tree included, hands the command to that release, which also judges the file for `check`, `lint`, `fix` and the language server, so it
keeps to what that release compiles, and the gate's step `driver tasks` runs every task it offers in one copy of the repository that git lists, at `bin/driver-tasks`.
`gate build --dev` builds `maxon-dev` too, the compiler's development program (`maxon-bin\dev\`, `docs/MAXON_DEV.md`), by the C1 that built `maxon`.

```powershell
.\tools\gate.ps1 check
```

is the gate (`.\tools\gate.ps1 check`): it builds one compiler through C1, as `gate build` does (`maxon-bin\.maxon\maxon.exe`), runs the generators
(`tools/gen/`, built by the seed) and fails if a generated file changed, and then has that compiler run `selftest` (`test maxon-bin`, and `maxon-dev test maxon-bin --program=dev`), `check runtime`, `check maxon-bin`,
`fmt --check`, the samples of the documents (every Maxon block of each tracked Markdown page: a program, a ```` ```maxon fragment ````
in its surroundings, a ```` ```maxon error ```` with its refusals, and shown output; `docs/COMPILER.md`, "Tests"), the corpus, the corpus again for `--target=x64-linux` (compiled for Linux and run under WSL, so WSL and
a distribution must be installed: the step fails without them and never skips), every spec test (failing when one that
`specs/passed.txt` lists does not pass), and `fuzz` by `maxon-dev`. Every file of `stdlib/` is edited by hand but the curves' generated
`CombTables.maxon`, which the step `curve tables` holds to what `.\tools\gate.ps1 stdlib` writes.
`.\tools\seed.ps1` (`./tools/seed.sh`), which start `gate seed`, freeze and publish a new seed from HEAD, which must be pushed: `gate chain` (the current seed reproduces
itself), `gate build`, `release freeze-seed` (that compiler builds `maxon-bin/` for each native target, packaged as a
release archive is, with the commit's `runtime/` and `stdlib/` beside it) and `release publish-seed` (refused where git is in the middle of something in the checkout, `gate settled`; otherwise the tag `seed-<date>-<12 characters of HEAD>` pushed, the pre-release
created, `tools/scripts/seed-tag` written; `gate seed --dry-run` sends nothing); the pin is then committed (docs/RELEASING.md, "Renewing the seed"). Every gate whose parts include `main` holds the host's
seed to reproducing itself (seed builds C1, C1 builds C2, C2 builds a C3 identical to it).

- **Under WSL**, on a checkout of a Windows drive, permission bits bind only where the mount records them (the `metadata` option of
  `/etc/wsl.conf`). Without it the permission-denial cases of `specs/directory.md` pass without exercising a denial, and CI's native
  Linux lane is the evidence for them.
- **On Linux** (x64 and arm64) and **on macOS** (arm64) the seed is fetched the same way, and the gate is `./tools/gate.sh check`
  on each host. Every script runs `gate check` (`./tools/gate.sh check`, `.\tools\gate.ps1 check`), which
  holds the one list of steps (docs/COMPILER.md, "Building on Linux" and "Building on macOS"). A step is added or changed there, never
  in a script.
- **CI** (`.github/workflows/ci.yml`, docs/COMPILER.md, "Continuous integration") takes every lane's target, runner and gate jobs, through the program
  `tools/ci` that its workflows run, from its row of `tools/scripts/targets/targets.tsv` (docs/RELEASING.md, "Targets are rows of `tools/scripts/targets/targets.tsv`"): no workflow spells a target or a runner. Each row with the role `gate` runs
  `./tools/gate.sh check` from its own seed as `--part=` with its `gate-main` cell (`main` or `main+fuzz`) and as one job for each item of its `gate-parts` cell (`--part=selftest`, `--part=servers`, `--part=behaviours`, `--part=fuzz`, `--part=specs` and `--part=specs-unshared` on x64 Windows or `--part=specs+specs-unshared` elsewhere, what is compiled and not run in halves, `--part=cross1` and `--part=cross2`, and the corpus in halves, `--part=run1` and `--part=run2`, or whole, `--part=run1+run2`: a run of several parts joins them with `+`, as `--part=selftest+cross1`), at once, each with `--cap-minutes=<n>`, the cap of its row's `gate-cap` cell.
  The row with `host-only`, on GitHub's Windows runner, which has no WSL distribution or Mac, runs the lanes of x64 Windows alone (`.\tools\gate.ps1 check --host-only`). On every push the lanes of the `cross-built-compiler` row
  (`./tools/gate.sh suites <compiler> --part=<part>`, as one job for its `gate-main` cell and one for each item of its `gate-parts` cell, at once) run natively on GitHub's arm64 Linux runner, on a compiler another job cross-built.
- **A landing on `main` is `.\tools\gate.ps1 land`** (`./tools/gate.sh land`) (docs/COMPILER.md, "Tests"; `.claude/skills/land`): a rebase onto main, the focused gate
  on the rebased branch, then a fast-forward push: origin refuses it when main moved (that refusal is what makes agents on
  several machines land one at a time), and the next round, at most `--rounds` (default 5), rebases over the new main and, when
  main gained more than rows of the self compile times, runs the focused gate again. Never push to `main` around it.
- **Before a landing, the focused gate passes, through `gate land`.** It runs the files of tests, the cases and the spec files that the
  diff itself changes, and nothing because it lies beside a changed file, names it or reads it. It also runs the compiler through C1,
  the layout and single-line ifs of the changed files and the steps whose subject changed, the chain among them for a change of the
  compiler, its runtime, its library or the seed pin. The full gate
  (`.\tools\gate.ps1 check`, `./tools/gate.sh check`) is CI's, whose red is fixed forward. Nothing else is required: no test written first, no test per change, no timing by hand.
- **A new seed is published only when `maxon-bin/` outside `dev/`, `tools/gate/`, `tools/gen/`, `tools/sitesync/` or `tools/ci/` is to use a language feature, a built-in, a library API or a
  macOS libSystem import that the pinned seed or its release's library does not have.** Land the feature written without using it, run `.\tools\seed.ps1` (`./tools/seed.sh`) on
  the pushed commit, and commit the new pin (`tools/scripts/seed-tag`) with the first use of the feature. Where the seed's library and the tree's differ in
  something that `maxon-bin/`, `tools/gate/`, `tools/gen/`, `tools/sitesync/` or `tools/ci/` uses (a library rename, a type that moved), the code writes both spellings: the seed's
  under `#if bootstrap(true)` and the tree's under `#else`, since a build by a seed is given `--bootstrap` and every other build has `bootstrap(false)`;
  the commit of the new pin deletes the `bootstrap(true)` branches, since a build by the renewed seed compiles them against a library that no longer has the spelling they name. A case a built-in enum gains is marked by a `seedLacks` row of `maxon-bin/ast/builtins_types.tsv`, and the generated function that matches on the enum is written twice, the `bootstrap(true)` copy without it; the same commit deletes the row. No alias stands for the old spelling: a `typealias` over a nominal type
  is `E2015`, and every `typealias` is a brand, so none makes two types one. `runtime/`, `stdlib/` and `maxon-bin/dev/` are compiled only by C1 and the compilers after it, never by the seed, so they may use a new row, intrinsic,
  library API or language form in the landing that adds it, and `maxon-bin/dev/` holds no `#if bootstrap(true)` branch, since no build of it is given `--bootstrap`.
  The one exception is `maxon-bin/dev/fuzzwalk/`, whose files a generator copies into `tools/`, which the seed builds.
- **Add a test only when** a bug would otherwise come back, or nothing in the corpus covers a feature. A test of a part
  of the compiler is a `test 'name'` declaration in a `.maxtest` file of its module's directory, run by
  `maxon test maxon-bin/<module>`, a module below `dev/` by `maxon-dev test` (all of them by `maxon test maxon-bin` and `maxon-dev test maxon-bin --program=dev`); a test of a generator or of the gate is a `.maxtest` file of its module in `tools/gen/` or `tools/gate/`.
- **Corpus tests** under `tests/`, run by `maxon-dev corpus`, run whole programs (`tests/run/`), diagnostics (`tests/errors/`, with
  one `// expect-error: CODE [at L:C] [containing text]` per reported error), programs that must only compile clean (`tests/check/`), claims about the optimized IR
  of a program's functions (`tests/ir/`, with `// expect-ir: <function> has no|has some|has N <op>` and `calls|does not call
  <symbol>`, names only, docs/COMPILER.md "Tests") and multi-module projects (`tests/modules/<case>/`). Maxon's spec tests (`specs/`) are the corpus that measures progress: the count that passes
  may only go up. The full gate runs every spec test (`maxon-dev spec-test specs --require-passed`) and fails when a test that
  `specs/passed.txt` lists does not pass; a test that passes and is not listed is counted as new. A landing runs the tests of
  the spec files its change touches, or whose rows of the list it changes (`maxon-dev spec-test specs --only=<file.md>... --require-passed
  --record-passed --sanitize`), and records them; every other spec file is CI's. `gate specs --record [<file.md>...]` writes the list again (`--record-passed`), of every
  file or of the named ones, every other row as it was: it adds the new passes, each scoped
  to the host that recorded it (`file.md: test @x64-windows`, until every platform that runs it has passed it; docs/COMPILER.md, "Tests"),
  drops a listed test only where its spec file now holds it out of the run (a skip line, which the runner reads only for a case that waits on a filed issue), and keeps one that fails. A host is held only to the rows that
  are unscoped or name it, and scopes are written by the runner, never by hand. The spec files are edited by hand, as any
  test is: a language change that makes a listed test wrong edits the test in its spec file, never the list.
- **Determinism.** Never let the iteration order of a map, in the compiler or a generator, reach output, diagnostics,
  or the order in which registers, slots, blocks, strings or symbols are allocated: iterate lists or sorted keys, and
  merge parallel results in source order.

## Structure

- **The modules of `maxon-bin/` are layers** (`docs/COMPILER.md`, "Packages"). A module names only the modules above it in the
  list; a change that needs a cycle is a design problem, not a reason to merge modules. Put new code in the module
  whose phase it belongs to, and export only what another module uses.
- **What only `maxon-dev` uses stands below `maxon-bin/dev/`**: the development program's own files, and its modules,
  `dev.interp` (the tracking interpreter), `dev.cells`, `dev.model` (the machine model), `dev.specresults`, `dev.fuzz`,
  `dev.fuzzwalk` and `dev.waitscan`. `maxon` compiles none of them, and the compiler refuses a name of one from a
  module outside `dev/` (`resolve/layers.maxtest` holds the table of layers to the same): a declaration that both
  programs use belongs to a module above `driver`'s row.
- **A module's stage waits only on the modules it names.** Each stage of a module (parse, resolve, aliases, declare,
  constants, check, generate) is a task that waits for the module's stage before it and for the stages of the modules
  it names whose results it reads (docs/COMPILER.md, "The modules phase"); there is no barrier across all modules. A stage reads
  only results of stages it waited on, and never writes another module's declarations or types.
- **Data the driver owns stays out of the model.** `ast.Module` holds what describes a module; per-phase products
  such as IR and code units belong to the driver.

## Code quality

- **Fix the class, not the instance.** Before fixing a defect, find where else the same decision is made, and make it
  in one place that every caller goes through.
- **No workarounds.** Fix the cause. A symptom without a mechanism is the next thing to debug, never a known issue to
  describe as unexplained.
- **Never hand-write what a generator writes.** Syntax, AST nodes, tokens and keywords are edited in
  `maxon-bin/syntax/Maxon.g4`, the diagnostics in `maxon-bin/diag/codes.tsv` and `messages.tsv`, the targets' register files and
  conventions in `maxon-bin/backend/targets.tsv`, the IR's operations in `maxon-bin/ir/ops.tsv`, the x64 and arm64 forms in
  `maxon-bin/backend/x64.tsv` and `arm64.tsv`, the layouts and the system's numbers and imports in `maxon-bin/backend/abi.tsv`, and
  the built-in types in `maxon-bin/ast/builtins_types.tsv`, the runtime's entries in `maxon-bin/ir/runtime_entries.tsv` and the built-in functions in `maxon-bin/ast/builtins_functions.tsv`, `builtins_library.tsv` and `builtins_raw.tsv`; then `.\tools\gate.ps1 generate`. Never edit a `*_gen.*` file. Code that handles every member of a closed set (a node
  kind, an IR operation) matches on every one, with no default arm, so a new member fails the build where it is not
  handled yet.
- **No silent unhandled cases.** A type switch or `if` chain that does not cover every case ends in a panic with a
  message naming what was not handled, never a default value. No sentinel return values.
- **Diagnostics are deterministic and name the fix.** A compile error is a property of the program, says what is
  wrong and how to fix it, and is a `diag.CompileError` in the stage's error list. Any panic is an internal compiler
  error. A syntax error gets the parser's generic error, not a dedicated diagnostic.
- **No duplicated logic.** Factor shared code into one helper, including duplication that already exists.
  **The gate's step `duplication ledger` scans the repository** and holds each area's groups to its ledger in
  `tools/dupes/` (docs/COMPILER.md, "Tests"), and fails naming the area and the fix; `gate dupes` runs that step alone, before the focused gate. A change that takes part in a
  group folds it before the commit (the group's listed differences are the parameters of the function that
  replaces its places), or adds the group's row with the reason the copies stay. The scan matches code that looks alike; one decision made in two
  places that do not look alike is still found only by reading.
- **Comments explain why, never how, and never history.** Most code needs none. Git holds the history.
- **No magic values.** Name constants that carry meaning.
- **A runtime change names the Go mechanism it copies.** A change to how runtime/ locks, waits, wakes, schedules, polls,
  keeps time, starts or waits for a process, handles a signal, preempts or allocates names the Go file and function it
  copies, in its commit message (lock_spinbit.go lock2) and in the function's comment ("Go's lock2"). Where it differs
  from Go, the comment states the reason that still binds (the ownership model, a target, no collector). The reviewer
  reads that Go function beside the change and refuses a change that names neither.

## Working in this repository

- **Automate repetitive work with tools.** A change that repeats across many files (renaming built-ins, renumbering
  error codes, rewriting `tests/` and `maxon-bin/`, importing maxon code or specs) is done by a tool, not by hand. A tool
  that will be run again is a command of the compiler (`maxon-bin/driver`, as `rewrite`, `qualify` and `rename` are) or
  is a command of the gate (`tools/gate/`), or is a Maxon program of its own, as `tools/convert/` is; a one-off goes in the scratch
  directory.
- **A library behaviour that follows a standard lives in its Canra spec.** Before a feature, search Canra; where there is no
  spec, write and publish it first. When a fix or an enhancement changes behaviour that a saved spec covers, ask one question:
  *can the change be written as a vector (function, input, expected answer) that a program in another language would have to give
  too?* If yes, it belongs to the spec: an enhancement changes the spec first, and a bug that every vector passed adds its
  reproduction as an awaiting vector in the same commit. If no (an API's shape, speed, memory, sockets, wiping), it is Maxon's
  own and gets a test of ours. The commit says which in its `Canra:` line. No landing waits for the registry.
- **What the work teaches goes back to the spec**, though no vector can state it: what the text left to guess, a way to be
  unsafe that passes every vector, a technique that made a measured difference in speed or memory. `docs/CANRA_SPECS.md`, "Give back what
  the spec did not tell you", says what each must hold. It is drafted in the report of the work, and filed on the spec's page once the
  user agrees, since it is public; a maintainer of the spec publishes it. `Canra: suggested` says that it is filed. A
  flaw of `stdlib/` that can be exploited goes the way of `SECURITY.md` first, and to Canra once the fix is released.
- **What `stdlib/` holds.** A module belongs there when it needs the compiler or the runtime, or when a module that does
  depends on it. Any other is a Canra spec that a program implements for itself, only the part it needs. One that is
  there now stays until its spec has vectors and checks that prove an implementation, and after that only where a trial shows
  that writing the slice one program needs costs too much or gives a worse result. Common use alone is no reason.
- **Scratch files stay out of the repository**: logs, generated test projects, diffs and notes go in the system temp
  directory or your session's scratch directory.
- **Commit only when the user asks.** Commit messages describe what changed and why; the first line is a summary.
- **Keep `docs/` true per stage.** When a stage of the plan lands, update the documents for what it changed: `docs/SUBSET.md`
  (the language subset), `docs/CLI_REFERENCE.md` (commands and flags), `docs/COMPILER.md` (packages, pipeline, IR) and
  `docs/DIFFERENCES.md` (where it differs from Maxon).
