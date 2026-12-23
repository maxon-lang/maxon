---
name: land
description: How an agent lands a change on main in maxon — `gate land`, the landing rounds that serialise on main's fast-forward push, the focused landing gate and which steps a change needs, the rules about red CI, slow tests, a report of the sanitizer, gate time and what the landing report must carry. Use it before landing or pushing anything to main, when writing a brief that ends in a landing, and when a landing gate or CI fails.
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
   for that event instead, and any other such loop gets its row. `./tools/gate.sh waits` (`.\tools\gate.ps1 waits`) runs that step
   alone, on the compiler built from your sources. Squash a task's commits into one before you rebase, and keep
   `git rerere` off in a task's worktree: a replayed resolution from an earlier rebase is stale. A red variant (the
   tree with the fix undone, to show a test fails before it) is built as its own binary under `temp/<task>/`, from a
   tree of its own, never by editing the tree you land.
   **A change to a soundness rule** (a diagnostic that refuses unsound programs, or the checker's wait, ownership,
   borrow or call-recording analysis) **gets an adversarial review before it lands:** a fresh agent given the diff and
   the code, never the author's argument, which tries every way a call can reach the changed rule (direct, `async`,
   `await`, `awaitAny`, an iterator's factory, `current` and `advance`, interpolation, operators, interface, generic,
   closure and extension calls, across modules) for a program the compiler accepts and the interpreter's oracles fail.
   Each program it writes lands as a spec case; a hole it finds is fixed in the change, **and `fuzz` learns its shape in the
   same change** ("Tests", the rule on a gap in the oracles), so that the next hole of its kind needs no reviewer.
   **Never run a whole test suite before a landing**, whatever the change: not the whole corpus, not every spec. That is
   CI's. Run the focused tests that show the change does its job: the cases it wrote or touched and, for a rule that
   refuses more or accepts more, the builds of `stdlib/` and `maxon-bin/` and the cases that a search for the feature or for
   the diagnostic's code finds. What CI then finds is fixed forward by the change's author.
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
4. **Run the focused gate on the rebased tip** (below; `gate land` rebases first and runs it once, over the whole branch, on the
   rebased tip, and runs it again, over what a round's rebase calls for, when main gains more than rows of the self compile times
   while it lands). The full gate (`.\tools\gate.ps1 check`, `./tools/gate.sh check`) is CI's job on
   main; run it yourself only for what CI cannot see.
5. **Push fast-forward.** A refused push means main moved: rebase, run the focused gate again, push.
6. **Report** (below), and go on with your work: never wait for, watch or poll your commit's CI run. The coordinating
   session watches main's CI and decides who fixes a red run; whoever it assigns fixes it forward at once. When the
   fault is another machine's (a Windows fault found from the Mac), say so to the coordinating session at once.

## The landing rounds

```powershell
.\tools\gate.ps1 land [--squash --message-file=<path>] [--gated] [--dry-run] [--rounds=<n>] [--accept-rise=<reason>]
```

Run it in the worktree of the branch to land, with the work committed (a changed tracked file stops it). Git must be in the middle of
nothing there: a rebase, `git am`, a merge, a cherry-pick or a revert (between its commits too), a bisect or unmerged paths stops it at
once, before it fetches, checks or takes the machine's lock, naming which and the command that ends it. It runs, in order:

1. without `--gated`, a fetch, `--squash` if asked, and where the branch lacks a part of `origin/main` a rebase onto it, as in
   2.1: a conflict that no tool merges stops the landing before any step, with the checkout untouched, naming the commit of main
   that brought it, the files and what to do ("A conflict with main", below), and the
   generated files are written again (`gate generate`) and amended into your commit when the rebase calls for it (a tool resolved a
   conflict, or either side changed a generator, a file one reads or a `*_gen.*` file), or with no rebase to make when the branch
   itself changed one of those. Then one focused gate over the whole
   branch, on that tip. The files that the gate writes again (a generator's `*_gen.*`, the rows its spec step records in
   `specs/passed.txt`) are amended into your commit and printed; any other tracked file it changes stops the landing.
   **`--gated`** takes the tip as it stands, leaving out this rebase and this gate, and only when a passing focused gate
   is recorded for the tip's exact tree and its merge base with `origin/main`: `check --focused` writes that record when it
   passes on a working tree with no uncommitted change and no untracked file, and leaves it so (in `maxon-gate/` of the
   checkout's own git directory, never a tracked file), and a failing one takes it away. Without such a record the landing
   stops, naming the tree: run `check --focused` on this tip, or land without `--gated`. A commit, an amend or a rebase after
   the gate makes another tree, which needs its own gate; `--squash` keeps the tree, and the record with it. A record of a gate that
   left `install-extension` to CI (below) stands only while the VS Code still cannot be had: the landing asks again, and refuses the
   record, naming why, once it can. Every push of any
   round holds the tip to the same rule: gated by this landing, rebased over rows of the self compile times alone, or
   recorded. Then, once and before the first round, the landing compares the self compile time (below);
2. at most `--rounds` rounds (default 5). A round:
   1. fetches, and where the branch lacks a part of `origin/main` rebases onto it. A rebase that leaves the branch no commit that main lacks, main holding its changes already, stops the landing. A rebase that stops on no conflict (a file that another program holds) is put
      back and tried again, up to five times; an abort that fails is said as none, with what the checkout is left as. A conflict
      in a file that no tool merges exits 1 before the rebase is made ("A conflict with main", below). It prints the **tier** and why: **none** when main has not moved since the tip
      was checked, or gained only rows of `docs/self-compile-times.md`; **rebased** for anything else. A rebased tip is
      rechecked over what the rebase calls for (`check.rebasedPaths`): the exact paths that both your commits and main's
      change, the files whose conflict a tool resolved, and whether either side changed a generator, a file one reads or a
      `*_gen.*` file. **Disjoint**, no shared path and no generator change: the focused gate runs over no path, so the compiler
      through C1, `layout` and `single-line ifs`, and the case steps say they ran no case. **Overlap**: the
      focused gate runs over that set alone, plus `generators` for a generator change. Of the set, documentation (a `.md`
      file outside `specs/` and `tests/`, or `releases_gen.maxon`, which holds the text of the release notes alone) is read
      by the checks of documents, `site pages` and `samples`, and of the tests only by `releases.maxtest`, which reads that
      text: no other test and no lint runs for it. The generated files are written again
      (`gate generate`) and amended into your commit first when a tool resolved a conflict or a side changed a generator, and
      what the recheck writes again is amended in as in 1. A rebase conflict in a file a tool merges is resolved by it
      (`specs/passed.txt`: the union of the rows, none that a side deleted, the scopes of a row both sides hold
      united; the self compile times: the rows of both sides; `RELEASE_NOTES.md`, where both sides only added whole bullets and
      headings under `## Unreleased`: the bullets of both, main's first, a bullet both added once, and any other change of it
      by hand; a `*_gen.*` file: main's copy, written again);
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
   land again`, followed by ` with --gated` exactly when the tip's pass is recorded (so the next landing runs no gate but what its
   rounds call for). Land again, with `--rounds` raised if main is busy.

**A conflict with main** is found by replaying the branch over it in git's object store, which touches no file, branch or index of
the checkout: before each rebase, and between the steps of a gate (the branch's and a round's recheck) when a minute has gone by
since the last question, after a fetch of main. It exits 1 with `main's commit <hash> (<subject>) conflicts with the branch in
<files>: rebase the branch onto origin/main, resolve the conflicts, and run `gate land` again`: during a gate the gate ends at once,
nothing is pushed and the branch is as it was, so rebase, resolve and land again. A conflict that a tool merges does not end it. A
fetch or a replay that fails stops nothing and is said once as a `NOTE:` line. The replay needs **git 2.38**: with an older one a
landing says so in a `NOTE:` at its start, and finds a conflict only by the rebase before the gate and in each round.

**If either rebase changes the seed pin or `tools/gate/`**, the landing stops with the branch rebased, before regeneration,
checks or a push. Run `gate land` again without `--gated` to rebuild the gate and check the rebased tip.
The landing continues when the only changes under `tools/gate/` are edits to the contents of existing regular `.maxtest`
files that leave the gate's build inputs unchanged and the seed pin stays the same. A round still rechecks a test file
both sides edited.

Each round prints a line, `Round <n> of <rounds>: tier <x>; recheck <t>; <pushed | dry run | main moved before the push, another
round | stopped>`, where `<x>` is `none`, `rebased (disjoint)` or `rebased (overlap: <paths>)` (`a generator change: <paths>` after the
shared paths, or in their place when the sides share none), and just before the `Landed:` line `Landing time: <work> working, <wait> waiting for this machine's lock,
from start to push <wall>`. **Every time a landing prints counts only the time it
worked** (the Landing time line, the rechecks of the round lines, the step times, `gate time: total`, the gate time of the `Landed:`
line): one clock stops while the landing waits for this machine's lock of the heavy commands, so a
landing that sat behind another gate does not read as a slow one, and the 15% gate-time watch compares work with work. The machine's lock holds every `gate`, `selftime` and `selfab` run and heavy script
for a whole step (`selftime` for one timed run at a time), so no other gate runs beside a step; only a process that does not take it (a hand-run build, a benchmark, another tool)
can slow one, and nothing prints that: when a step is over its recent times with no cause in the landing, look at what else ran on the
machine before explaining it. A failing step in any round never pushes and the command exits 1
naming the step. At the end it prints one line to paste to the coordinating
session:

```text
Landed: <subject> at <sha> (gate <total>, slowest <two steps>; tier <x>)
```

(`tier <x>` is `none` or `rebased`, the highest of any round.) The line ends `, left to CI: install-extension` when the last gate that
ran `driver tasks`, of those the landing stands on (its own, a `--gated` record or a round's recheck), left that task out. The
`Landed:` line follows `Landing time:` at once.

**The self compile time is compared by the landing itself** (docs/COMPILER.md, "The self compile time"), once, after the branch's gate and
before the first round, and only for a change whose focused gate runs `compiler reproduces itself`. The base is main as the branch was
rebased onto it (with `--gated`, the recorded tip's merge base with main). It prints the figure of the base and
of the tip, or that there is none to compare, and goes on. A rise over 20% is measured again on both sides, and one that holds stops the
landing before the push, a `--dry-run` too: find the cause. Land with `--accept-rise=<reason>` only when the rise is what the change has
to cost; the landing then adds `Self-compile-rise: <base ms> -> <tip ms> (+<percent>%): <reason>` to the tip's commit message, the tree
and so its gate unchanged. Say the rise and the reason in the report. There is no command of its own to run.

**One dedicated machine times main** (`gate selftime --follow`, docs/COMPILER.md "Tests"), the newest commit each time it is free, so
a row stands for the commits skipped since the row before. It is the one writer of the rows of `docs/self-compile-times.md`. Workers do not run `selftime`, after a task or ever, and put no row in a commit of their own. A
rebase over rows alone is tier `none`, and a conflict in the table is resolved by tool to the rows of both sides.

`--squash --message-file=<path>` makes your commits since the merge base with `origin/main` one commit with that message and
`--dry-run` runs the first round up to the push and stops there. Never push to `main` around it.

## The focused gate

One command, the same on every machine and from every script (`gate land`, a hand-run landing):

```powershell
.\tools\gate.ps1 check --focused [--since=<rev>]
```

(`.\tools\gate.ps1 check --focused` and `./tools/gate.sh check --focused` are the same.) `--since` defaults to the merge base with `origin/main`;
the paths that count are those changed since it plus the working tree.
**A host that cannot have the extension's VS Code** needs no flag. Before its first step, a focused gate (`check --focused` and
`gate land`) whose plan has `driver tasks` asks `vscode-extension/scripts/vscode-reach.js`, and on `unreachable: <cause>` leaves the
one task that needs it, `install-extension`, to CI: every other task and target of the step runs, the plan and the end say
`left to CI: install-extension (<cause>)`, and the pass is recorded. A probe that fails fails the gate. The full gate never asks.
**A host that cannot run one step** runs
`check --focused --skip="<step>"`, the name as the plan prints it: that step alone is left out, every other still runs, and the plan and
the end of the run say `skipped by --skip: <step>`. A name the plan does not have is refused, naming the steps it has, and a second
`--skip=` is. Such a run is no pass: it records nothing and takes the tree's record away, so `gate land --gated` stops on it, and
`gate land` refuses `--skip`. The worker hands the branch, with the step named, to a host that runs every step, which runs the
whole focused gate and lands.
It is built from the gate's own step list (`tools/gate/check`), each step having a rule by its name (`ruleOf` in `tools/gate/check/focused.maxon`), so
a step added to the gate is either left out of the landing or given its rule there, never listed a second time. A landing runs the
tests the change touches: each rule names its step's subject, what the step tests, not everything that could change its verdict;
everything else is CI's, fixed forward. A gate test (`tools/gate/check/ci.maxtest`) holds every step that it leaves out or narrows to a
job of CI's gate as the rows of `tools/scripts/targets/targets.tsv` make them, so a change of the table cannot leave one to no lane.

**Always**, on every landing and in every round: the compiler through C1, `layout` (`fmt --check`) and `single-line ifs` over the changed
files that are still there, and the six case steps below. The two read a scratch tree of those files and the `.maxonignore` files above
them, so they check exactly the changed files that the whole-tree run would check. A case is a file the diff itself changes, a program
that names a support file it changes, a server test of the spec runner for a change of its source, or a file of tests beside a changed
source: nothing is inferred from a source file's text, and a source of the compiler, its runtime or its library selects no case of the
corpus.

**The change's own cases** (`Selection`, `tools/gate/check/selection.maxon`: one closed table, each path of the first row that holds it):

| Changed path | Runs |
|---|---|
| `tests/check/debug-info-*`, `tools/gate/suites/debuginfo.maxon` | the step `debug info`, and the program as a corpus case |
| `tests/modules/<case>/…` | the project `tests/modules/<case>` as a corpus case |
| a `.maxtest` file anywhere, `.manual.maxtest` included, but one below `stdlib/` that is not manual (held by `stdlib's tests`), or a `.maxon` file of a project of tests of its own below `tests/` (`tests/servers/`) | its tests, compiled with its directory's other files of tests, or with its whole project in a project of its own; a file that declares no test (`tests/servers/harness/Spawn.maxon`) runs every test of its directory, or of its project (`test files`) |
| `tests/bench/*.maxon` | `corpus <them> --compile-only --verify-ir` for each of the four targets (`benchmark cases`) |
| any other `tests/**/*.maxon` but a file of a project of its own, `tests/fix/<stem>.fix` or `.fixed` | that program as a corpus case (a fix case by its `.fix` file) |
| `specs/<f>.md`, a deleted one too, or a row of `specs/passed.txt` added, removed or rescoped | every test of that spec file (`spec cases`) |
| `maxon-bin/driver/spec*.maxon`, the spec runner, which decides what a spec-test run reads, skips and refuses | every `tests/servers/cli/spec-test-*.maxtest` but a manual one, as files of tests (`test files`, one `test tests/servers --filter=...`) |
| a deleted case of any other kind; any other path | no case |
| besides: a `.maxon` file outside `tests/` and `stdlib/`, a deleted one too | the files of tests of its own directory but the manual ones (`test files`), as Go runs a package's tests; a directory with none adds nothing. `releases_gen.maxon`, the text of the release notes, runs `releases.maxtest`, which reads it, in their place |

`corpus cases` is one `corpus <cases> --verify-ir --debug-info` on the host (split where its paths would pass a command line's length on Windows) and
one `corpus <cases> --behaviours --worker-counts=1,2,4` (the runner takes those that schedule). A program that names the host in
`// unsupported-targets:` is left to `other targets`, which runs it, as `corpus cases` runs the host's, on each other target whose
executables the host runs (`x64-linux` under WSL on Windows: a Windows machine without WSL fails the step); a host that runs no other
target's executables names it as CI's. `wasm cases` compiles every program, project and fix case that a changed path names, the host's
and the one it skips alike, for `wasm32-wasi`, none run
(`corpus <cases> --compile-only --target=wasm32-wasi --verify-ir`; the runner leaves out a case
that lists `wasm32-wasi` among its unsupported targets, so one that fails there is a defect of the target or needs that marker for a
facility the target lacks); CI's `wasm` part compiles the whole corpus (`corpus compiles for wasm32-wasi`). `spec cases` is one `spec-test specs --only=<file.md>... --require-passed --record-passed
--sanitize --no-shared-library` (on Windows the Linux record runs with the same `--only=` set): it is held to the listed rows of its files
that are unscoped or name the host, records what passes (amended into the tip), and drops the rows of a deleted file; every other row is
written back as it was. `test files` is one `test <directory> --filter=<file>...` for each directory that holds a case, with `--manual`
for a `.manual.maxtest`: a file of tests may call its siblings' helpers, which `maxon test <file>` does not compile, and a file of a
project of tests of its own is run as that project (`test tests/servers --filter=<file>...`), whose other modules it may name; a changed
file that declares no test runs its directory, or its project, unfiltered. A case step that selects nothing prints `ran no case` and why.

**By the paths changed** (each step whose subject changed): a compiler build input under `maxon-bin/`, `runtime/` or `stdlib/`
(source, project or ignore file, table or generator input), or the seed pin
`tools/scripts/seed-tag`, adds the chain (`compiler reproduces itself`: C2 is built by the changed back end, linked with the changed
runtime, and builds a byte-identical C3); `tools/gate/land/` or what a landing merges and regenerates by (`tools/gate/main.maxon`,
`programs/`, `rows/`, `passedrows/`, `selftime/`, `check/record.maxon`) adds `real git tests`; a generator change, a path of
`tools/gen/`, a generator's input or a `*_gen.*` file, adds `generators`, which fail on a stale generated file, and `generators' tests`;
`stdlib/crypto/` or `tools/gate/library/` adds `curve tables`; a `.maxon`, `.maxtest` or `.maxonignore` file under `maxon-bin/`,
`runtime/`, `stdlib/` or `tools/`, or `tools/dupes/`, adds `duplication ledger`; a source below `tests/`, a spec file, a `.maxtest` or `.maxonignore` file under `maxon-bin/`, `stdlib/` or `tools/`, `tools/waits/`, or the sources of the scan (`maxon-bin/waitscan/`), of the spec runner (`maxon-bin/driver/spec*.maxon`) or of the step (`tools/gate/waits/`) adds `waits ledger`; a `.maxon` file, or a `.maxtest` file but a manual one (a deleted
one too), of a module of `stdlib/` whose directory holds files of tests adds `stdlib's tests`, run as `test stdlib/<module>` for each
such module, the library's base (`core`, `_helpers`) as any other (a module whose files of tests declare no test, helpers its spec
tests compile with, is named and runs none); `docs/`, `website/`, `maxon-bin/`, `runtime/`, `stdlib/`, `tools/`, `specs/`, `tests/`,
`vscode-extension/` or `RELEASE_NOTES.md` adds `site pages` (`node scripts/sync-docs.mjs --check` in `website/`, which checks every
repository path the documents cite: regenerate with `node website/scripts/sync-docs.mjs` and commit the pages; it needs `node` on `PATH`
and `npm ci` run in `website/`); `vscode-extension/` adds `extension types` (`node node_modules/typescript/bin/tsc --noEmit` in
`vscode-extension/`, what `npx tsc --noEmit` and its `npm run check-types` run: it fails on any type error of the extension's
TypeScript, its tests' included, and needs `node` on `PATH` and `npm ci` run in `vscode-extension/`); a path under `tools/gate/scale/`
adds `compile grows linearly` (the ladder of `gate scale`, its builds and lints judged by their allocations alone); a path under `runtime/`, `maxon-bin/model/` or `tests/runtime/model/`, the scheduler lane's driver files (`fuzzscheduler.maxon`, `modelrun.maxon`) or a test of the runtime with a `// model-harness:` line adds `fuzz scheduler` (200 seeds of `fuzz --scheduler`, about three minutes on 4 processors); a path under a tree
of `tools/gate/suites/trees.maxon` (`runtime/`, `stdlib/`, `maxon-bin/`, `tools/convert/`, `tools/fuzzshards/`, `tools/benchrun/`,
`tools/gen/`, `tools/gate/`, `tests/servers/`, `tests/coverage/`, `tools/scripts/`) adds that tree's `lint <tree>` (`maxon lint`, with
`--tests` for a tree that holds files of tests: `check`, `build` and `test` run none of the lint rules; the library's, ~10 s, judges it
whole against its uses, so a path under `tests/library/` or `tests/support/` calls for it too); a driver file adds `lint driver files`,
which lints every driver file, `maxon.maxtasks` with the pinned release that judges it, and a support file of the
corpus adds `lint support files`; a path under `stdlib/` adds `stdlib compiles for <target>` for every target (`check stdlib --tests
--codegen --verify-ir --target=<target>`, a few seconds in all): a branch of the library or of its files of tests that only another
target compiles is met here; a path under `stdlib/`, or `maxon-bin/driver/testrun.maxon`, which generates the entry of an executable of
tests, adds `stdlib's tests compile` (`test stdlib --compile-only`, every module's tests built as one program and none run), which meets
a cycle that the entry, which calls them all, makes among the modules (`E2012`) and that no one module's tests show; `examples/`, `bench/` or `website/src/snippets/` adds `examples and benchmarks`; `tools/scripts/` adds `script programs` (the programs
under it built by the scripts that hold which they are, none run; `lint tools/scripts` lints them as the same scripts stage them); a changed
checked document (every `.md` or `.mdx` file that git tracks but those below `specs/`, `tests/` or the site's blog, and the pages that
`sync-docs` generates) adds `samples`, of the changed documents alone. A step that needs `node` fails, naming what is missing
and the command that installs it, on a host without it: it never passes there; and it fails, naming the package and `npm ci`, when its
directory's `node_modules/` holds another version of a package than `package-lock.json` locks (an install from before a pull that moved
a dependency). A driver file the repository ships (a `.maxproj` or `.maxtasks` file outside `tests/`), `tools/gate.ps1`, `tools/gate.sh`,
`tools/scripts/`, `tools/gate/` or `vscode-extension/` adds `driver tasks`, which runs every task of the repository's files of tasks
(`maxon run build` among them, through the launcher and the chain) and builds every target of its project files, all in one copy
of the repository that git lists, at `bin/driver-tasks`; a change of `maxon-bin/`, `runtime/` or `stdlib/` alone does not, since the chain builds the compiler as the task
`build` does. It needs `node` on `PATH` for the extension's tasks, and fails naming it on a host without. Where the extension's VS Code
cannot be had it leaves `install-extension` to CI (above).

**In a round that rebased** (step 2.1 of the landing rounds) the focused gate runs over the paths the rebase calls for, not the branch's:
none for a disjoint rebase, so the steps that always run and no other.

**Left to CI**, named in one line: `selftest` and `gate's tests` (a changed source runs the files of tests of its own directory), the
corpus but the cases the change touches, both spec steps (the whole run with `--sanitize`, and `specs unshared`) and every spec file the
change does not touch, the behaviours, `benchmarks compile`, the debug info outside its own files, `check maxon-bin`, `check runtime`,
`check stdlib`, `stdlib's tests` of every module the change does not touch, `server tests` (a changed file of `tests/servers/` runs
through `test files`, and so do the tests of `spec-test` for a change of the spec runner), `coverage tests`, `generators' tests` but for a
generator change, the converter, `driver tasks` for a change of the compiler, its runtime or its library, the fuzz, bench and nightly
runners, `TMPDIR unset`, `unwritable output`, `self compiles for arm64`, the cache and `cache after a rerun`, `stdlib compiles for
<target>` and the chain for a change outside what calls for them, and every cross and other-target lane: the compiles of the corpus and of
the other units of every target for each other target, and the corpus of each other target but a changed case the host skips. A change whose break only those
show is fixed forward. The run prints which steps it chose and the paths or cases that called for them, then each step's time, then
`gate time: total X min; slowest: ...`. The self-build comparison (`gate selfab`) is not a step either: run it by hand when a layout, a
lock or a hot path of the back end, the IR or the runtime moved.
Main's last decided CI verdict (the newest commit of main whose status `ci/main-verdict` is green or red: an undecided one, whose lanes GitHub never gave a runner, says nothing and gets a NOTE of its own; read with `gh api`, main's newest 30 commits and then each one's status, newest first, up to the first that decides, and none among them is not known) is printed as a NOTE when it is red, which does not stop the landing.

**A compiler change that fixes tests in spec files the diff does not touch** records them with
`.\tools\gate.ps1 specs --record <file.md>...` (the rows of those files alone, every other row as it was) and commits the list;
`.\tools\gate.ps1 specs --record` with no file records the whole directory.

**The full gate is CI's alone.** A red there is fixed forward.

## On the Mac

- **The machine lock.** Several agents share the Mac. The gate's own lock keeps two gates (and `selftime`, `selfab`)
  from running at once; a build or test run by hand takes no lock, and `gate selftime`'s quiet wait and its system-wide
  check after each timed build catch it, with any other load, so a perturbed timing is retimed or marked, never a WATCH.
  Run heavy hand commands as `./tools/gate.sh locked -- <program> [args...]`, which takes the lock.
- **The environment.** `TMPDIR=/private/tmp/claude-502`,
  `MAXON_RUN_CACHE_ROOT=off`; tests get `< /dev/null`. Nothing ever runs with its working directory inside `~/Dev/maxon`,
  which is read-only: name its files by absolute path from elsewhere.
- **No Rosetta.** x64 targets are compiled (`build maxon-bin --target=x64-windows`), never run.
- **Which lanes are CI's.** macOS runs no Linux or Windows executable: the arm64-linux, x64-linux and x64-windows
  lanes are CI's, on main. The OrbStack VM `ubuntu` is there for a Linux reproduction, never `maxon-linux`.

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
- **A bug in what a program does is a gap in the oracles too.** For a wrong value, a memory error, a leak, a hang or a
  race that the compiler let through, run the failing program under `maxon interp` with the fix undone. If the
  interpreter reports it, no program had the shape: the fix's test is one, and `fuzz` gets the shape, shown by a run of its
  lane that finds the hole with the fix undone. A shape that no generator can hold is named in the commit message with the
  reason. If it stays silent, teach it to see the class in the same change, with a test that is red under `interp`
  before the fix. What it cannot see by design (the optimizer's and the backend's work, the machine) goes to `--sanitize`
  or `--verify-ir` the same way. The commit message says in one line which oracle sees the bug now. An oracle's change
  larger than the fix is a finding of its own, filed with the program.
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
