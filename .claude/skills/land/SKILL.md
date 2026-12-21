---
name: land
description: How an agent lands a change on main in minimaxon — `gate land`, the landing rounds that serialise on main's fast-forward push, the focused landing gate and which steps a change needs, the rules about red CI, slow tests, a report of the sanitizer, gate time and what the landing report must carry. Use it before landing or pushing anything to main, when writing a brief that ends in a landing, and when a landing gate or CI fails.
---

# Landing a change on main

Every agent lands its own work, on every machine. A landing is a fast-forward push of a gated, rebased tip to
`origin/main`. Never force-push, never push a merge commit, never move `tools/scripts/seed-tag` by hand (a new seed goes through the
coordinating session).

**`.\tools\gate.ps1 land` (`./tools/gate.sh land` on Linux and macOS: tools/gate/'s `land`, `tools/gate/land`, which the script builds with the seed and runs) does steps 3 to 5 below and is how every agent lands**, so that four agents (three machines and
the cloud agent) never push a tip on a main it was not checked against: see "The landing rounds".

## The order of a landing

1. **Commit in your own worktree.** The patch is cut from commits against the merge base, never as "the diff against
   origin/main": main moves, and such a diff reverts what landed meanwhile. **A change to Maxon source is held to the
   duplication ledger** (the step `duplication ledger`, `tools/dupes/`; `maxon-bin/AGENTS.md`, "No duplicated
   logic"): every group the change takes part in is folded, or gets a row with its
   reason, and the landing report says what was folded. `./tools/gate.sh dupes` (`.\tools\gate.ps1 dupes`) runs that step alone, on
   the compiler built from your sources, and refuses a row as the step does (an unsorted one, a stale one): run it after editing
   `tools/dupes/` and before the focused gate, whose run reaches the step late. **A change to a test is held to the waits ledger**
   (the step `waits ledger`, `tools/waits/README.md`): a loop that sleeps or yields to look again for a state with an event waits
   for that event instead, and any other such loop gets its row. Squash a task's commits into one before you rebase, and keep
   `git rerere` off in a task's worktree: a replayed resolution from an earlier rebase is stale. A red variant (the
   tree with the fix undone, to show a test fails before it) is built as its own binary under `temp/<task>/`, from a
   tree of its own, never by editing the tree you land.
   **A change to a soundness rule** (a diagnostic that refuses unsound programs, or the checker's wait, ownership,
   borrow or call-recording analysis) **gets an adversarial review before it lands:** a fresh agent given the diff and
   the code, never the author's argument, which tries every way a call can reach the changed rule (direct, `async`,
   `await`, `awaitAny`, an iterator's factory, `current` and `advance`, interpolation, operators, interface, generic,
   closure and extension calls, across modules) for a program the compiler accepts and the interpreter's oracles fail.
   Each program it writes lands as a spec case; a hole it finds is fixed in the change.
2. **Look at CI first:** main's last decided verdict, the commit status `ci/main-verdict` of its newest commit that has a
   green or red one (`gh api repos/{owner}/{repo}/commits/<sha>/status`; the focused gate prints it). A run's own conclusion
   is not the verdict: a lane GitHub never gave a runner makes it failed, and the verdict undecided, which is neither green
   nor red (docs/COMPILER.md, "Continuous integration"). A red main does not stop a landing when its red has a
   known cause and somebody is fixing it: land, and say in the report what is red and who has it. Hold only when nobody
   owns the red (finding its owner is then the first job) or when your change touches what fails. Never wait for a run
   that is in progress.
3. **Rebase onto `origin/main`** and resolve your own conflicts. A generated file in conflict is regenerated, never
   merged by hand. Never cherry-pick a fix that has not landed into a branch that needs it: land the fix, or rebase
   once after it lands, since a carried copy conflicts again at every rebase.
4. **Run the focused gate on the rebased tip** (below; `gate land` runs it on the branch as it is, and again on the rebased
   tip, over what the rebase calls for, when main gained more than rows of the self compile times). The full gate (`.\tools\gate.ps1 check`, `./tools/gate.sh check`) is CI's job on
   main; run it yourself only for what CI cannot see.
5. **Push fast-forward.** A refused push means main moved: rebase, run the focused gate again, push.
6. **Report** (below), and go on with your work: never wait for, watch or poll your commit's CI run. The coordinating
   session watches main's CI and decides who fixes a red run; whoever it assigns fixes it forward at once. When the
   fault is another machine's (a Windows fault found from the Mac), say so to the coordinating session at once.

## The landing rounds

```
.\tools\gate.ps1 land [--squash --message-file=<path>] [--gated] [--dry-run] [--rounds=<n>]
```

Run it in the worktree of the branch to land, with the work committed (a changed tracked file stops it). It runs, in order:

1. the focused gate on the branch as it is. `--gated` leaves it out only when a passing focused gate
   is recorded for the tip's exact tree and its merge base with `origin/main`: `check --focused` writes that record when it
   passes on a working tree with no uncommitted change and no untracked file, and leaves it so (in `maxon-gate/` of the
   checkout's own git directory, never a tracked file), and a failing one takes it away. Without such a record the landing
   stops, naming the tree: run `check --focused` on this tip, or land without `--gated`. A commit, an amend or a rebase after
   the gate makes another tree, which needs its own gate; `--squash` keeps the tree, and the record with it. Every push of any
   round holds the tip to the same rule: gated by this landing, rebased over rows of the self compile times alone, or
   recorded. A branch cut before the last change to `tools/gate/` runs its own,
   older `tools/gate/` here, which may stop on a file that the gate regenerates (`specs/passed.txt`): land such a branch with
   `--gated` after its own `check --focused`, and the rebased tip is gated by the new `tools/gate/`. The files that this gate
   writes again (a generator's `*_gen.*`, the rows its spec step records in `specs/passed.txt`) are amended into your commit and
   printed, as after a rebase; any other tracked file it changes stops the landing;
2. at most `--rounds` rounds (default 5). A round:
   1. fetches and rebases onto `origin/main`. A conflict in a file that no tool merges aborts the
      rebase and exits 1, naming the files. It prints the **tier** and why: **none** when main has not moved since the tip
      was checked, or gained only rows of `docs/self-compile-times.md`; **rebased** for anything else. A rebased tip is
      rechecked over what the rebase calls for (`check.rebasedPaths`): the exact paths that both your commits and main's
      change, the files whose conflict a tool resolved, and whether either side changed a generator, a file one reads or a
      `*_gen.*` file. **Disjoint**, no shared path and no generator change: the focused gate runs over no path, so the compiler
      through C1, the chain, `layout` and `single-line ifs`, and the case steps say they ran no case. **Overlap**: the
      focused gate runs over that set alone, plus `generators` for a generator change. The generated files are written again
      (`gate generate`) and amended into your commit first when a tool resolved a conflict or a side changed a generator, and
      what the recheck writes again is amended in as in 1. A rebase conflict in a file a tool merges is resolved by it
      (`specs/passed.txt`: the union of the rows, none that a side deleted, the scopes of a row both sides hold
      united; the self compile times: the rows of both sides; a `*_gen.*` file: main's copy, written again);
   2. holds the tip to a gated one (1 above) and pushes, `git push origin HEAD:main`, fast-forward only. **The push is what
      decides which landing goes first**: origin refuses it unless main is still the commit that 2.1 rebased onto, so
      landings that race are serialised by it alone;
   3. a push that git says failed is decided by main as a fetch then finds it. Main is the tip: origin took the push although
      git did not hear it (a hook or the network past git's deadline), and the landing goes on as pushed. Main is no longer in
      the tip's history (main moved): origin's refusal is printed on a line of its own and the next round starts at 2.1, which
      rebases over the new main and runs the tier those commits call for, none for rows of the self compile times alone. Main
      is still in the tip's history (main unmoved): the refusal (a hook, a protected branch, a rejected ref) exits 1 at once,
      naming it. A refusal for another reason that coincides with a move of main takes another round, within `--rounds`;
3. when the rounds run out, nothing is pushed and it exits 1 with `landing stopped: main moved before the push in each of <n> rounds:
   land again`, followed by ` with --gated` exactly when the tip's pass is recorded (so the next landing does not repeat the
   first gate). Land again, with `--rounds` raised if main is busy.

Each round prints a line, `Round <n> of <rounds>: tier <x>; recheck <t>; <pushed | dry run | main moved before the push, another
round | stopped>`, where `<x>` is `none`, `rebased (disjoint)` or `rebased (overlap: <paths>)` (`a generator change: <paths>` after the
shared paths, or in their place when the sides share none), and just before the `Landed:` line `Landing time: <work> working, <wait> waiting for this machine's lock,
from start to push <wall>`. **Every time a landing prints counts only the time it
worked** (the Landing time line, the rechecks of the round lines, the step times, `gate time: total`, the gate time of the `Landed:`
line): one clock stops while the landing waits for this machine's lock of the heavy commands, so a
landing that sat behind another gate does not read as a slow one, and the 15% gate-time watch compares work with work. The machine's lock holds every `gate`, `selftime` and `selfab` run and heavy script
for a whole step, so no other gate runs beside a step; only a process that does not take it (a hand-run build, a benchmark, another tool)
can slow one, and nothing prints that: when a step is over its recent times with no cause in the landing, look at what else ran on the
machine before explaining it. A failing step in any round never pushes and the command exits 1
naming the step. At the end it prints one line to paste to the coordinating
session:

```
Landed: <subject> at <sha> (gate <total>, slowest <two steps>; tier <x>; self compile C2 <ms> ms on <machine> <target> (<ms> ms per 1000 lines compiled); its row is on main)
```

(`tier <x>` is `none` or `rebased`, the highest of any round.) The push is made when `Landing time:` is printed; the `Landed:` line follows the timing
of the build (`Timing the build of maxon-bin/ ...`), which can wait for the machine's lock, so wait for the command to end and do not report
the landing from the lines before it.

**The self compile time is recorded by the landing, not by you.** A landing whose commits change `maxon-bin/` or `runtime/` (not
specs, `stdlib/` or documents) builds `maxon-bin/` on the commit it has pushed with `gate selftime`
(the median of three C2 builds and of three cached rebuilds after a touch, and one lint, after one wait of up to 30 s for the machine to settle, under the machine lock), adds a row to `docs/self-compile-times.md`
and pushes it as a commit of its own that changes only that file (rounds of the landing's own kind: a fetch and a rebase, no check, and the push, which main refuses when it moved),
and says so after `tier <x>` in the `Landed:` line. Never run `.\tools\gate.ps1 selftime` by hand after a task, never put a row in your
own commit, and do not gate a row. The row's Host cell is this machine's name and its target (`workstation x64-windows`): the
lowercased hostname, or `MAXON_SELFTIME_MACHINE` when set (the cloud container sets it to `cloud`), and rows with no machine are the
coordinator's. When the landing's rebase changed `tools/gate/` or the seed's pin, the row is the pushed commit's gate's (`bin/gate-pushed`,
`gate land --time-row`), since the gate that runs the landing was built before the rebase and may not read that commit's table. A landing of other changes has no such part. **Read the line for `WATCH:`**: it means a watched figure — C2's
build time, C2's cached rebuild after a touch (the Cached column) the peak of C2's memory (Peak MB) or the wall time of C2's `lint maxon-bin --tests` (the Lint column) — per 1000 lines compiled
rose over the median of this machine's last five rows that have it (at least three) by more than the wider of those rows' own spread
(least to most, in percent of their median) and the widest spread of the runs of it of those rows and the landing's three (the row's spread columns; the lint is one run and has none of its own). No figure is compared in absolute terms,
so a larger `maxon-bin/` alone marks nothing; the words say which figure rose and both spreads;
quote it in the report and say what in the landing could cause it (a code generator change, a larger table), or that nothing
does. That explanation is the whole duty: no `selftime` rerun to confirm it, since the next landings' rows settle it. `WATCH, possibly perturbed` is a WATCH on a timing that the machine did not settle before (its row is marked `unsettled`):
quote it as possibly perturbed, not as a regression. `settled N s` says how long the timing waited for the machine. **`growth BENT`, `growth lint HEAVY` and `growth NONDETERMINISTIC`**
are the verdict of `gate scale` on the compiler the landing built (its row is in the second table of `docs/self-compile-times.md`, recorded whatever the verdict, and it never fails the landing):
quote them in the report and name the stage that grew faster than the program (run `gate scale`, `--knob=<name>` finds the shape; `lint HEAVY` is a lint of one target that allocates more than the build of the same program, whose excess is the defect); the ladder is the one that the focused gate's step `compile grows linearly` measured of the pushed commit's compiler, and is measured again only when the rebase changed the compiler's or the ladder's sources;
`growth ladder failed` says why no row was written. `self compile time NOT recorded` or `its row is committed here and NOT on main` means
the landing happened and the row did not (the clause says the row's outcome alone): say so, and run `.\tools\gate.ps1 selftime`, then commit and land the row. A main
that gained only rows of that table is no change for the checks (tier `none`), and a conflict in the table is resolved by tool
to the rows of both sides.

`--squash --message-file=<path>` makes your commits since the merge base with `origin/main` one commit with that message and
`--dry-run` runs the first round up to the push and stops there. Never push to `main` around it.

## The focused gate

One command, the same on every machine and from every script (`gate land`, a hand-run landing):

```
.\tools\gate.ps1 check --focused [--since=<rev>]
```

(`.\tools\gate.ps1 check --focused` and `./tools/gate.sh check --focused` are the same.) `--since` defaults to the merge base with `origin/main`;
the paths that count are those changed since it plus the working tree.
**A host that cannot run one step** (a cloud VM and `driver tasks`, which needs the VS Code download) runs
`check --focused --skip="<step>"`, the name as the plan prints it: that step alone is left out, every other still runs, and the plan and
the end of the run say `skipped by --skip: <step>`. A name the plan does not have is refused, naming the steps it has, and a second
`--skip=` is. Such a run is no pass: it records nothing and takes the tree's record away, so `gate land --gated` stops on it, and
`gate land` refuses `--skip`. The worker hands the branch, with the step named, to a host that runs every step, which runs the
whole focused gate and lands.
It is built from the gate's own step list (`tools/gate/check`), each step having a rule by its name (`ruleOf` in `tools/gate/check/focused.maxon`), so
a step added to the gate is either left out of the landing or given its rule there, never listed a second time. It holds a
change to what no later run can fix forward, and runs the change's own cases; everything else is CI's, fixed forward. A gate test
(`tools/gate/check/ci.maxtest`) holds every step that it leaves out or narrows to a job of CI's gate as the rows of
`tools/scripts/targets/targets.tsv` make them, so a change of the table cannot leave one to no lane.

**Always**, on every landing and in every round: the compiler through C1, `layout` (`fmt --check`), `single-line ifs`, the six case steps
below and the chain (C2 identical to C3). For a change to `maxon-bin/`, `runtime/` or `stdlib/` the build and the chain are the floor:
C2 is built by the changed back end, linked with the changed runtime, and builds a byte-identical C3. A case is a file the diff itself
changes: nothing is inferred from a source file's text, and a source of the compiler, its runtime or its library selects no case of its
own: it selects the corpus's cases that claim the IR (`// expect-ir:`) or the compiler's verdict (`// expect-error:`, and the programs of `tests/check/`, which must compile clean), which no build or chain holds, a source of the spec runner
its server tests, and a path of the library the library-tier cases (below).

**The change's own cases** (`Selection`, `tools/gate/check/selection.maxon`: one closed table, each path of the first row that holds it):

| Changed path | Runs |
|---|---|
| `tests/check/debug-info-*`, `tools/gate/suites/debuginfo.maxon` | the step `debug info`, and the program as a corpus case |
| `tests/modules/<case>/…` | the project `tests/modules/<case>` as a corpus case |
| a `.maxtest` file anywhere, `.manual.maxtest` included, but one below `stdlib/` that is not manual (held by `stdlib's tests`), or a `.maxon` file of a project of tests of its own below `tests/` (`tests/servers/`) | its tests, compiled with its directory's other files of tests, or with its whole project in a project of its own; a file that declares no test (`tests/servers/harness/Spawn.maxon`) runs every test of its directory, or of its project (`test files`) |
| `tests/bench/*.maxon` | `corpus <them> --compile-only --verify-ir` for each of the four targets (`benchmark cases`) |
| any other `tests/**/*.maxon` but a file of a project of its own, `tests/fix/<stem>.fix` or `.fixed` | that program as a corpus case (a fix case by its `.fix` file) |
| `specs/<f>.md`, a deleted one too, or a row of `specs/passed.txt` added, removed or rescoped | every test of that spec file (`spec cases`) |
| `tools/gate/` | `gate's tests` (`maxon test tools/gate`), and `real git tests` for the land machinery's sources and the record of the focused gates (`tools/gate/check/record.maxon`) |
| `maxon-bin/driver/spec*.maxon`, the spec runner, which decides what a spec-test run reads, skips and refuses | every `tests/servers/cli/spec-test-*.maxtest` but a manual one, as files of tests (`test files`, one `test tests/servers --filter=...`) |
| any path under `stdlib/`, whatever row it is of besides, a document and a deleted one too | the library-tier cases: the spec files whose cases have a `// --- stdlib-overlay:` section (`spec cases`), each of which judges a library of its own whole as its lint does, and `tests/servers/cli/spec-test-library-tier-cases.maxtest` (`test files`); the files are the named set `libraryTierSpecFiles`, held by a gate test to the spec files with such a section; the `<!-- tier: -->` files are not run, since they compile on the shipped library, which no lint judges there |
| any other path under `maxon-bin/`, `runtime/` or `stdlib/` but a document (`.md`), a deleted one too: its change can move the optimized IR of any program and the verdict the compiler gives it | every program, project and fix case of the corpus, in any directory, with an `// expect-ir:` or an `// expect-error:` line, and every program of `tests/check/`, as a change of each selects it (`corpus cases`) |
| a deleted case of any other kind; any other path | no case |

`corpus cases` is one `corpus <cases> --verify-ir` on the host (split where its paths would pass a command line's length on Windows) and
one `corpus <cases> --behaviours --worker-counts=1,2,4` (the runner takes those that schedule). A program that names the host in
`// unsupported-targets:` is left to `other targets`, which runs it, as `corpus cases` runs the host's, on each other target whose
executables the host runs (`x64-linux` under WSL on Windows: a Windows machine without WSL fails the step); a host that runs no other
target's executables names it as CI's. `wasm cases` compiles every program, project and fix case that a changed path names, the host's
and the one it skips alike, and none that only a source of the compiler selects for its claims, for `wasm32-wasi`, none run
(`corpus <cases> --compile-only --target=wasm32-wasi --verify-ir`; the runner leaves out a case
that lists `wasm32-wasi` among its unsupported targets, so one that fails there is a defect of the target or needs that marker for a
facility the target lacks); CI's `wasm` part compiles the whole corpus (`corpus compiles for wasm32-wasi`). `spec cases` is one `spec-test specs --only=<file.md>... --require-passed --record-passed
--sanitize --no-shared-library` (on Windows the Linux record runs with the same `--only=` set): it is held to the listed rows of its files
that are unscoped or name the host, records what passes (amended into the tip), and drops the rows of a deleted file; every other row is
written back as it was. `test files` is one `test <directory> --filter=<file>...` for each directory that holds a case, with `--manual`
for a `.manual.maxtest`: a file of tests may call its siblings' helpers, which `maxon test <file>` does not compile, and a file of a
project of tests of its own is run as that project (`test tests/servers --filter=<file>...`), whose other modules it may name; a changed
file that declares no test runs its directory, or its project, unfiltered. A case step that selects nothing prints `ran no case` and why.

**By the paths changed** (the landing commits their output, or they test the gate or the compiler): a generator change, a path of
`tools/gen/`, a generator's input or a `*_gen.*` file, adds `generators`, which fail on a stale generated file, and `generators' tests`;
`stdlib/crypto/` or `tools/gate/library/` adds `curve tables`; a `.maxon`, `.maxtest` or `.maxonignore` file under `maxon-bin/`,
`runtime/`, `stdlib/` or `tools/`, or `tools/dupes/`, adds `duplication ledger`; a source below `tests/`, a spec file, a `.maxtest` or `.maxonignore` file under `maxon-bin/`, `stdlib/` or `tools/`, `tools/waits/`, or the sources of the scan (`maxon-bin/waitscan/`), of the spec runner (`maxon-bin/driver/spec*.maxon`) or of the step (`tools/gate/waits/`) adds `waits ledger`; any path under `maxon-bin/` or `stdlib/`, or `docs/STDLIB_REFERENCE.md`, adds `selftest` (the
compiler's tests, which the build and the chain do not hold it to, and which hold the library reference to the library's public declarations); a `.maxon` file, or a `.maxtest` file but a manual one (a deleted
one too), of a module of `stdlib/` whose directory holds files of tests adds `stdlib's tests`, run as `test stdlib/<module>` for each
such module, the library's base (`core`, `_helpers`) as any other (a module whose files of tests declare no test, helpers its spec
tests compile with, is named and runs none); `docs/`, `website/`, `maxon-bin/`, `runtime/`, `stdlib/`, `tools/`, `specs/`, `tests/`,
`vscode-extension/` or `RELEASE_NOTES.md` adds `site pages` (`node scripts/sync-docs.mjs --check` in `website/`, which checks every
repository path the documents cite: regenerate with `node website/scripts/sync-docs.mjs` and commit the pages; it needs `node` on `PATH`
and `npm ci` run in `website/`); `vscode-extension/` adds `extension types` (`node node_modules/typescript/bin/tsc --noEmit` in
`vscode-extension/`, what `npx tsc --noEmit` and its `npm run check-types` run: it fails on any type error of the extension's
TypeScript, its tests' included, and needs `node` on `PATH` and `npm ci` run in `vscode-extension/`); a path under `maxon-bin/`, `runtime/`, `stdlib/` or `tools/gate/scale/` adds `compile grows linearly` (the ladder of `gate scale`, its builds and lints judged by their allocations alone); a path under a tree of `tools/gate/suites/trees.maxon` (`runtime/`, `stdlib/`, `maxon-bin/`, `tools/convert/`, `tools/fuzzshards/`, `tools/benchrun/`, `tools/gen/`, `tools/gate/`, `tests/servers/`, `tests/coverage/`, `tools/scripts/`), or one under `maxon-bin/`, `runtime/` or `stdlib/`, which hold the lint rules and what every lint judges a tree against, adds that tree's `lint <tree>` (`maxon lint`, with `--tests` for a tree that holds files of tests: `check`, `build` and `test` run none of the lint rules; the library's, ~10 s, judges it whole against its uses, so a path under `tests/library/` calls for it too, and a driver file adds `lint driver files`, which lints every driver file but `maxon.maxtasks`: the pinned release judges that one, and it has no `lint`); a path under `maxon-bin/`, `runtime/` or `stdlib/` adds `stdlib compiles for <target>` for every target (`check stdlib --tests --codegen --verify-ir --target=<target>`, a few seconds in all: nothing else compiles a branch of the library or of its files of tests that only another target compiles, and `other targets` runs only selected corpus cases, which a library path never selects); `examples/` or `bench/` adds
`examples`; `tools/scripts/` adds `script programs` (the programs under it built by the scripts that hold which they are, none run; `lint tools/scripts` lints them as the same scripts stage them); a changed `docs/*.md` adds `samples`, of the changed documents alone; a change of the test runner (`maxon-bin/driver/testrun.maxon`,
`unittests.maxon`) adds every step that runs `maxon test`, as each step's work declares (`Work.runsTests` in `tools/gate/suites/suites.maxon`):
`real git tests`, `selftest`, `stdlib's tests` of every module, `generators' tests`, `gate's tests`, `server tests`, `coverage tests`, `cache`
and `cache after a rerun`. A step that needs `node` fails, naming what is missing
and the command that installs it, on a host without it: it never passes there; and it fails, naming the package and `npm ci`, when its
directory's `node_modules/` holds another version of a package than `package-lock.json` locks (an install from before a pull that moved
a dependency). A driver file the repository ships (a `.maxproj` or `.maxtasks` file outside `tests/`), `tools/gate.ps1`, `tools/gate.sh`,
`tools/scripts/`, `tools/gate/` or `vscode-extension/` adds `driver tasks`, which runs every task of the repository's files of tasks
(`maxon run build` among them, through the launcher and the chain) and builds every target of its project files, all in one copy
of the repository that git lists, at `bin/driver-tasks`; a change of `maxon-bin/`, `runtime/` or `stdlib/` alone does not, since the chain builds the compiler as the task
`build` does. It needs `node` on `PATH` for the extension's tasks, and fails naming it on a host without.

**On a rebased tip** (step 2.1 of the landing rounds) the focused gate runs over the paths the rebase calls for, not the branch's:
none for a disjoint rebase, so the steps that always run and no other.

**Left to CI**, named in one line: `selftest` for a change outside `maxon-bin/`, `stdlib/` and `docs/STDLIB_REFERENCE.md`, the corpus but the cases the change selects, both spec steps (the
whole run with `--sanitize`, and `specs unshared`) and every spec file the change does not touch, the behaviours, `benchmarks
compile`, the debug info outside its own files, `check maxon-bin`, `check runtime`, `check stdlib`, `stdlib's tests` of every module the
change does not touch, `server tests` (a changed file of `tests/servers/` runs through `test files`, and so do the tests of `spec-test` for a change of the spec runner; a change of the test runner runs it whole), `coverage tests` but for a change of the test runner, `generators' tests` but for a
generator change, the converter, `driver tasks` for a change of the compiler, its runtime or its library, the fuzz, bench and nightly runners, `TMPDIR unset`, `unwritable output`, `self compiles for arm64`,
the cache and `cache after a rerun` but for a change of the test runner, `stdlib compiles for <target>` for a change outside `maxon-bin/`, `runtime/` and `stdlib/`, and every cross and other-target lane: the compiles of the corpus and of the other units of every
target for each other target, and the corpus of each other target but a changed case the host skips. A change whose break only those
show is fixed forward. The run prints which steps it chose and the paths or cases that called for them, then each step's time, then
`gate time: total X min; slowest: ...`. The self-build comparison (`gate selfab`) is not a step either: run it by hand when a layout, a
lock or a hot path of the back end, the IR or the runtime moved.
Main's last decided CI verdict (the newest commit of main whose status `ci/main-verdict` is green or red: an undecided one, whose lanes GitHub never gave a runner, says nothing and gets a NOTE of its own; read with `gh api`, main's newest 30 commits and then each one's status, newest first, up to the first that decides, and none among them is not known) is printed as a NOTE when it is red, which does not stop the landing.

**A compiler change that fixes tests in spec files the diff does not touch** records them with
`.\tools\gate.ps1 specs --record <file.md>...` (the rows of those files alone, every other row as it was) and commits the list;
`.\tools\gate.ps1 specs --record` with no file records the whole directory.

**When the full gate is required:** code whose effect only another lane shows and CI has no job for. Otherwise push
the branch as `cloud/<name>` or `<machine>/<name>`, which CI runs on every job, and land when the job that matters is
green: a Mac change to the Windows timed wait is the example.

## On the Mac

- **The machine lock.** Several agents share the Mac. The gate's own lock keeps two gates (and `selftime`, `selfab`)
  from running at once; a build or test run by hand takes no lock, and `gate selftime`'s quiet wait and its system-wide
  check after each timed build catch it, with any other load, so a perturbed timing is retimed or marked, never a WATCH.
- **The environment.** `TMPDIR=/private/tmp/claude-502`,
  `MAXON_RUN_CACHE_ROOT=off`; tests get `< /dev/null`. Nothing ever runs with its working directory inside `~/Dev/maxon`,
  which is read-only: name its files by absolute path from elsewhere.
- **No Rosetta.** x64 targets are compiled (`build maxon-bin --target=x64-windows`), never run.
- **Which lanes are CI's.** macOS runs no Linux or Windows executable: the arm64-linux, x64-linux and x64-windows
  lanes are CI's (`cloud/<name>` for a change only they can see, such as one to the Windows timed wait). The OrbStack
  VM `ubuntu` is there for a Linux reproduction, never `maxon-linux`.

## Tests

- **Modest repeats.** A fix lands with a test that fails before and passes after. Once a mechanism is proven, do not
  run hundred-fold campaigns.
- **No long test in the gate.** A test over about 2 s a run on a quiet machine is `// runs: manual` (corpus and
  behaviours), `<name>.manual.maxtest` (module tests) or a `<!-- manual: reason -->` line after the test's marker in its spec file (specs), run by name
  when its area is touched. A test that is slow only because it sleeps or polls too long is shortened instead.
- **A report of `--sanitize` is a defect, never a skip.** The spec step and `corpus --sanitize` build each program that passes
  again with the sanitizer's checks and run it once more, whatever its directives, and fail it for a `sanitizer:` line (exit 66)
  or a timeout. A report is a defect of the compiler or of the program, or a false positive of the pass, and the change that
  meets it fixes it. The run is native, so compute-heavy library code needs no marker for it.
- **`// runs: alone` is for a short test that needs a quiet machine**, not for a slow one, and not for a test that
  holds nothing a late wake can break. Each alone run costs its lane a drain.
- **A gate test holds what does not depend on the machine's load.** Bounds on a wake's lateness belong in a manual
  test; the gate's version checks order, counts and grid.
- **A failure that does not reproduce is a finding, not a flake.** Report it with what the test was waiting on, and make
  the test say so itself next time (a watchdog that names the step, inside the runner's deadline).
- **Never loosen a bound, mark a test unsupported, or edit `specs/passed.txt` to get green.** A status changes when the case
  passes, which `gate specs --record` writes.
- **Rows of `specs/passed.txt` may be scoped, and the gate writes the scopes, never you.** A row is `file.md: test` (every
  target holds it) or `file.md: test @x64-windows,x64-linux` (only those targets do; docs/COMPILER.md "Tests", scoped rows). Your gate's
  record step adds each new pass **scoped to your own host** (`x64-windows` on Windows, `arm64-macos` on the Mac, `x64-linux` in
  the cloud agent's container), adds your host to the scope of a scoped row it passes, and drops the suffix once every recording
  host that runs the test has it, so what a landing commits to `specs/passed.txt` is the record step's output: commit exactly
  that, and do not widen, narrow or drop a scope by hand, and never remove another host's target. Your host is held only to the
  rows that are unscoped or name it, so a scoped row of another host's passing cannot fail your gate, and a test that fails on
  your host and passes on theirs is theirs to fix, not yours to unscope. `arm64-linux` (CI) never records and is held to the
  unscoped rows only. On Windows the record step also runs, under WSL, the spec tests of the scoped rows that lack `x64-linux`
  (the line `specs on x64-linux: ...` says how many gained it) and adds `x64-linux` to the scope of each that passes: it adds no
  row and touches no unscoped one, and without WSL it prints one line and skips; commit what it wrote. The gate's spec line
  says how many listed rows are scoped, and the full gate names them; a rebase conflict in the list is merged by tool, uniting
  the scopes of a row both sides hold, and a list that holds one test in two lines (a clean git merge can leave it) is read as
  one row with the scopes united, an unscoped line winning, and written back as one line. A row the parser refuses (a typo in a
  target, a target that does not record, targets out of order) stops the gate and the landing, naming the line. A record of named files (the landing's `spec cases`, `gate specs --record <file.md>...`) rewrites
  the rows of the tests it ran and drops those of a deleted file; every other row, scope included, is written back byte for byte.

## The landing report

One short message to the coordinating session after the landing (`gate land` prints it as its `Landed:` line; there is
no "landing in 1 minute" message before the push):

- the commits and what each does, in a line;
- the gate's **total and its slowest steps**, and the step list when it changed;
- the counts of the case steps: corpus, specs passed, lost and new;
- main's last decided CI verdict, and when it is red, what is red and who is fixing it;
- anything that failed once, anything left open.

Gate time is watched: a step more than about 15% over its recent runs on that machine is explained in the report.
A saving found on one machine is sent to the others the same day.

## What still goes to the coordinating session first

Seed renewals; a language rule the plan has not decided; a difference from maxon that is not recorded; a landing on a
failing gate (the owner decides, once, for those commits); deleting a branch that is not an ancestor of main; anything
of logging.
