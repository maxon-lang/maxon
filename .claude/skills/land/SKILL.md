---
name: land
description: How an agent lands a change on main in maxon — `gate land`, the landing rounds that serialise on main's fast-forward push, the focused landing gate and which steps a change needs, the rules about red CI, slow tests, a report of the sanitizer, gate time and what the landing report must carry. Use it before landing or pushing anything to main, when writing a brief that ends in a landing, and when a landing gate or CI fails.
---

# Landing a change on main

Every agent lands its own work, on every machine. A landing is a fast-forward push of a gated, rebased tip to
`origin/main`. Never force-push, never push a merge commit, never move `tools/scripts/seed-tag` by hand (a new seed goes through the
coordinating session).

**`.\tools\gate.ps1 land` (`./tools/gate.sh land` on Linux and macOS: tools/gate/'s `land`, `tools/gate/land`; the script has `bin/gate` build itself anew where its sources changed, and then runs it) does steps 3 to 5 below and is how every agent lands**, so that four agents (three machines and
the cloud agent) never push a tip on a main it was not checked against: see "The landing rounds".

## The order of a landing

1. **Commit in your own worktree.** The patch is cut from commits against the merge base, never as "the diff against
   origin/main": main moves, and such a diff reverts what landed meanwhile. **A change to Maxon source is held to the
   duplication ledger** (the step `duplication ledger`, `tools/dupes/`; `maxon-bin/AGENTS.md`, "No duplicated
   logic"): every group the change takes part in is folded, or gets a row with its
   reason, and the landing report says what was folded. `./tools/gate.sh dupes` (`.\tools\gate.ps1 dupes`) runs that step alone, on
   the compiler built from your sources, and refuses a row as the step does (one whose places are not sorted, one out of the order of the rows, a stale one): run it after editing
   `tools/dupes/` and before the focused gate, whose run reaches the step late. **A change to a test is held to the waits ledger**
   (the step `waits ledger`, `tools/waits/README.md`): a loop that sleeps or yields to look again for a state with an event waits
   for that event instead, and any other such loop gets its row. `./tools/gate.sh waits` (`.\tools\gate.ps1 waits`) runs that step
   alone, by the `maxon-dev` built from your sources. Squash a task's commits into one before you rebase, and keep
   `git rerere` off in a task's worktree: a replayed resolution from an earlier rebase is stale. A red variant (the
   tree with the fix undone, to show a test fails before it) is built as its own binary under `temp/<task>/`, from a
   tree of its own, never by editing the tree you land.
   **A change to a soundness rule** (a diagnostic that refuses unsound programs, or the checker's wait, ownership,
   borrow or call-recording analysis) **gets an adversarial review before it lands:** a fresh agent given the diff and
   the code, never the author's argument, which tries every way a call can reach the changed rule (direct, `async`,
   `await`, `awaitAny`, an iterator's factory, `current` and `advance`, interpolation, operators, interface, generic,
   closure and extension calls, across modules) for a program the compiler accepts and the interpreter's oracles fail.
   A task that lands more than once gets that one review before its last landing, over the whole of the task's changes; its earlier
   landings get none ("A task that lands more than once", below).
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
.\tools\gate.ps1 land [--squash --message-file=<path>] [--gated] [--dry-run] [--rounds=<n>] [--accept-rise=<reason>] [--earlier | --completes=<commit>,...]
```

Run it in the worktree of the branch to land, with the work committed (a changed tracked file stops it). Git must be in the middle of
nothing there: a rebase, `git am`, a merge, a cherry-pick or a revert (between its commits too), a bisect or unmerged paths stops it at
once, before it fetches, checks or takes the machine's lock, naming which and the command that ends it. It runs, in order:

1. without `--gated`, a fetch, `--squash` if asked, and where the branch lacks a part of `origin/main` a rebase onto it, as in
   2.1: a conflict that no tool merges stops the landing before any step, with the checkout untouched, naming the commits of main
   that touch the files, the files and what to do ("A conflict with main", below), and the
   generated files are written again (`gate generate`) and amended into your commit when the rebase calls for it (a tool resolved a
   conflict, or either side changed a generator, a file one reads or a `*_gen.*` file), or with no rebase to make when the branch
   itself changed one of those. Then one focused gate over the whole
   branch, on that tip. The rows that the gate's spec step records in `specs/passed.txt` are amended into your commit and
   printed; any other tracked file it changes stops the landing.
   **`--gated`** takes the tip as it stands, leaving out this rebase, and this gate when a passing focused gate
   is recorded for the tip's exact tree and its merge base with `origin/main`: `check --focused` writes that record when it
   passes on a working tree with no uncommitted change and no untracked file (in `maxon-gate/` of the
   checkout's own git directory, never a tracked file), and a failing one takes it away. Where the gate wrote rows of the
   lists of passes, and nothing else changed, the record is for the tree that holds them: amend exactly those into the commit, and `--gated`
   takes it. `--squash` keeps the tree, and the record with it.
   **A tip of another tree stands on the newest recorded pass** whose base is in the history of the tip's merge base with main: a
   landing that a round stopped after its gate passed, with your fix committed on top, or a fix on top of a passed tip. The landing
   replays the passed tree over main and runs the focused gate over what a round would recheck (the paths that both sides change, a
   generator change of either) and the paths in which the tip differs from that replay, or over the whole branch's paths
   when one of those is neither a document nor a case that stands alone (a program, a project, a spec file). It prints the pass and those paths, and a
   stopped round says when `--gated` would find such a pass. A task's last landing stands only on a pass with the same `--completes=`
   commits. With no such pass, where the replay conflicts by hand, or where the gate's own sources or the seed pin differ from the
   passed tree, the landing
   stops, naming the tree: run `check --focused` on this tip, or land without `--gated`. Every push of any
   round holds the tip to the same rule: gated by this landing, rebased over rows of the self compile times alone, or
   recorded, itself or as the pass that the tip stands on. Then, once and before the first round, the landing compares the self compile time (below), unless it is `--earlier`;
2. at most `--rounds` rounds (default 5). A round:
   1. fetches, and where the branch lacks a part of `origin/main` rebases onto it. A rebase that leaves the branch no commit that main lacks, main holding its changes already, stops the landing. A rebase that stops on no conflict (a file that another program holds) is put
      back and tried again, up to five times; an abort that fails is said as none, with what the checkout is left as. A conflict
      in a file that no tool merges exits 1 before the rebase is made ("A conflict with main", below). It prints the **tier** and why: **none** when main has not moved since the tip
      was checked, or gained only rows of `docs/self-compile-times.md`; **rebased** for anything else. A rebased tip is
      rechecked over what the rebase calls for (`check.rebasedPaths`): the exact paths that both your commits and main's
      change, the files whose conflict a tool resolved, and whether either side changed a generator, a file one reads or a
      `*_gen.*` file. A **disjoint** rebase shares no path and changes no generator. Its recheck runs the compiler
      through C1, `single-line ifs`, `layout` and the case steps. With **overlap**, the focused gate checks the shared
      and resolved paths and runs `generators` for a generator change. In every recheck, `test files` includes the rows of
      `heldlists.maxon` selected by your own changes. The step `source tests` runs where your own
      commits change a file below `maxon-bin/`, since main may bring the other half of what its tests hold to each other (a
      constant, where your commits remove its row). Documentation in the recheck (a `.md`
      file outside `specs/` and `tests/`, or `releases_gen.maxon`, which holds the text of the release notes alone) is read
      by the checks of documents, `site pages`, `samples`, `canra specs` (a document below `.canra/`) and `layers`
      (`docs/COMPILER.md`). A change to `docs/STDLIB_REFERENCE.md` also selects the reference audit. The generated files are written again
      (`gate generate`) and amended into your commit first when a tool resolved a conflict or a side changed a generator, and
      what the recheck writes again is amended in as in 1. A rebase conflict in a file a tool merges is resolved by it
      (`specs/passed.txt`: the union of the rows, none that a side deleted, the scopes of a row both sides hold
      united; the self compile times: the rows of both sides; `RELEASE_NOTES.md`, where both sides only added whole bullets and
      headings under `## Unreleased`: the bullets of both, main's first, a bullet both added once, and any other change of it
      by hand; `tools/fuzzshards/lanes.tsv`, where both sides only added rows, each with its comment lines: the rows of both, main's
      first, any other change of it by hand; a `*_gen.*` file: main's copy, written again);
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
   land again`, followed by ` with --gated` exactly when the tip's pass is recorded or one that it stands on (so the next landing runs no gate but what its
   rounds call for). Land again, with `--rounds` raised if main is busy.

**A conflict with main** is found by replaying the branch over it in git's object store, which touches no file, branch or index of
the checkout: before each rebase, and, after a fetch of main, before each long step of a gate (every step but those that only read
files, in the branch's gate and a round's recheck), about once a minute while the step `test files` runs, before a second
measurement of the self compile time, and before a short step when a minute has gone by since the last question. It exits 1 with
`main's commit <hash> (<subject>) conflicts with the branch in <files>: rebase the branch onto origin/main, resolve the conflicts,
and run `gate land` again`, or, where several commits of main touch the files, `main's commits <hash> (<subject>), ... touch
<files>, where main conflicts with the branch: ...`. During a gate the gate ends at once, with the processes of the steps that run;
nothing is pushed and the branch is as it was, so rebase, resolve and land again. A conflict that a tool merges does not end it, and
without one the gate runs on the tip it began with: the questions move no ref that a step reads (`origin/main` stays where it was).
A fetch or a replay that fails stops nothing and is said once as a `NOTE:` line. The replay needs **git 2.38**: with an older one a
landing says so in a `NOTE:` at its start, and finds a conflict only by the rebase before the gate and in each round.

**If either rebase changes the seed pin or `tools/gate/`**, the landing goes on by itself, once: it writes the generated
files again where the rebase calls for it, builds the gate of the rebased tip into `bin/gate-landing` and runs that gate to
the end, which gates the rebased tip itself, makes the rounds that are left and prints `Landed:`. Do nothing and let it
finish. That gate leaves out a step it can show to be the same as one already passed, saying `not run again: it passed under
the same stamp`. Where the gate does not build, or moves again while the built gate makes its rounds, the landing stops with
the branch rebased and nothing pushed: fix what the message names, and land again without `--gated`. Edits to the contents of
existing regular `.maxtest` files under `tools/gate/` are no move; a round still rechecks a test file both sides edited.
Never pass `--continued` yourself: it is the built gate's own form.

Each round prints a line, `Round <n> of <rounds>: tier <x>; recheck <t>; <pushed | dry run | main moved before the push, another
round | stopped>`, (or, for a round that hands the landing to the gate built from moved sources,
`the gate's sources moved: the gate built from them makes this round again`), where `<x>` is `none`, `rebased (disjoint)` or `rebased (overlap: <paths>)` (`a generator change: <paths>` after the
shared paths, or in their place when the sides share none). A round that stops after its rebase says that rebase's tier too. Just
before the `Landed:` line comes `Landing time: <work> working, <wait> waiting for this machine's lock, from start to push <wall>`. **Every time a landing prints counts only the time it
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

(`tier <x>` is `none` or `rebased`, the highest of any round.) The `Landed:` line follows `Landing time:` at once.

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

## A task that lands more than once

Only its last landing is a substantial one:

- **An earlier landing is `gate land --earlier`.** It runs the least that keeps main usable: the compiler is built from its own sources
  (`compiler through C1`), `single-line ifs` and `layout` run over the changed files, the selected cases pass (the case steps including the tests selected by input, `stdlib's tests` for a changed
  test of theirs, and `debug info` for a changed program of that step or a changed file that checks under `--verify-ir`) and the support files that it changes are linted (`lint support files`), which no case step does for every
  target, and `server harness` runs for a changed source of the server tests. Six checks of the project run too, as on every
  landing, each where the change touches what it reads: `site pages` and `CI workflows`, before the compiler is built, then `lint maxon-bin` (with
  its tests), `duplication ledger`, `layers` (`maxon-bin/resolve/layers.maxtest`) and `source tests` (the tests that read the
  compiler's sources), beside each other and beside the case steps. A heavy step, beside or in turn, starts beside another
  only while the system has the memory for it with a fifth of the machine's kept free, and says how long it waited
  (docs/COMPILER.md, "A heavy step starts only while").
  It runs no other lint, no waits ledger, no other step, compares no self compile time, and gets
  no review. Its line says `an earlier landing of its task`: keep the commit it names.
- **The last landing is `gate land --completes=<commit>,...`**, with every commit that the task's earlier landings put on main. Its
  focused gate is over the paths that they and the branch change, and not over what only other work changed in between; the self
  compile time is compared with the build before the first of them. After one that passed that gate and then stopped, add `--gated` to the
  same command: it takes that pass, and never one of `check --focused`, which holds the branch alone.
- **One review, before the last landing, over the whole of the task's changes**, a soundness rule included: give the reviewer the commits
  of the earlier landings with the branch.

What the other lints and the waits ledger find in the code of an earlier landing is the last landing's to fix. A task that lands once takes neither flag.

## The focused gate

One command, the same on every machine and from every script (`gate land`, a hand-run landing):

```powershell
.\tools\gate.ps1 check --focused [--since=<rev>]
```

(`.\tools\gate.ps1 check --focused` and `./tools/gate.sh check --focused` are the same.) `--since` defaults to the merge base with `origin/main`;
the paths that count are those changed since it plus the working tree.
**A host that cannot run one step** runs
`check --focused --skip="<step>"`, the name as the plan prints it: that step alone is left out, every other still runs, and the plan and
the end of the run say `skipped by --skip: <step>`. A name the plan does not have is refused, naming the steps it has, and a second
`--skip=` is. Such a run is no pass: it records nothing and takes the tree's record away, so `gate land --gated` stops on it, and
`gate land` refuses `--skip`. The worker hands the branch, with the step named, to a host that runs every step, which runs the
whole focused gate and lands.
It is built from the gate's own step list (`tools/gate/check`), each step having a rule by its name (`ruleOf` in `tools/gate/check/focused.maxon`), so
a step added to the gate is either left out of the landing or given its rule there, never listed a second time. Each rule names its
step's subject, what the step tests, not everything that could change its verdict;
everything else is CI's, fixed forward. A gate test (`tools/gate/check/ci.maxtest`) holds every step that it leaves out or narrows to a
job of CI's gate as the rows of `tools/scripts/targets/targets.tsv` make them, so a change of the table cannot leave one to no lane.

**A landing runs the test files, cases and spec files the diff changes, plus the tests selected by input below.**

**Always**, on every landing and in every round: the compiler through C1, `single-line ifs` over the changed files that are still there,
`layout` (`fmt --check`) over those files, and the case steps below. The two read a scratch tree of those files and the `.maxonignore` files above
them, so they check exactly the changed files that the whole-tree run would check.

Where a selected step takes `maxon-dev` (the corpus and the spec tests among them), `compiler through C1` builds it beside `maxon`
on four processors or more, and that step finds it made (`docs/COMPILER.md`, "Use").

**The change's own cases** (`Selection`, `tools/gate/check/selection.maxon`: one closed table, each path of the first row that holds it):

| Changed path | Runs |
|---|---|
| `tests/check/debug-info-*`, `tools/gate/suites/debuginfo.maxon` | the step `debug info`, and the program as a corpus case |
| `tests/modules/<case>/…` | the project `tests/modules/<case>` as a corpus case |
| a `.maxtest` file that declares a test, `.manual.maxtest` included, but one below `stdlib/` that is not manual (held by `stdlib's tests`), `maxon-bin/resolve/layers.maxtest` (held by `layers`), the files of `source tests` (held by it) and `modelplants.manual.maxtest` (next row) | its tests (`test files`) |
| `maxon-bin/dev/modelplants.manual.maxtest`, a plants file of a harness, a harness that has one, or a support file that such a harness names | the tests of that manual file that plant the rows which the change touches, in a run of their own (`test files`) |
| `tests/bench/*.maxon` | `corpus <them> --compile-only --verify-ir` for each of the four targets (`benchmark cases`) |
| any other program of the corpus under `tests/`, `tests/fix/<stem>.fix` or `.fixed` | that program as a corpus case (a fix case by its `.fix` file) |
| `specs/<f>.md`, a deleted one too, or a row of `specs/passed.txt` added, removed or rescoped | every test of that spec file (`spec cases`) |
| any other path (a source, a support file, a `.maxon` file of a project of tests below `tests/`, a `.maxtest` file that declares no test), and a deleted case of any other kind | no case of its own |

**Additional tests by input.** The step `test files` adds each test file that still exists and whose inputs
match a changed path in `tools/gate/check/heldlists.maxon`.
A trailing slash covers the whole tree. Additions, edits, deletions and both paths of a rename count.
Each test file runs once per step even if several inputs and the test itself change together.

| Changed input | Test files |
|---|---|
| `stdlib/` or `docs/STDLIB_REFERENCE.md` | `maxon-bin/driver/stdlibreference.maxtest` |
| `maxon-bin/ast/builtins_functions.tsv`, `stdlib/core/Array.maxon` or `stdlib/core/Interfaces.maxon` | `tests/servers/lsp/completion-members.maxtest` |
| `runtime/` | `maxon-bin/driver/runtimestacks.maxtest` and `maxon-bin/driver/addressledger.maxtest` |
| `tests/support/runtime/` | `maxon-bin/driver/runtimestacks.maxtest` |
| `runtime/`, `maxon-bin/ir/linkswaps.maxon` or any of `linker.maxon`, `start.maxon`, `entry.maxon`, `entry_arm64.maxon`, `entry_linux.maxon`, `entry_macos.maxon` in `maxon-bin/backend/` | In `tests/servers/cli/`, `a-hello-world-links-only-the-listed-parts-of-the-runtime-and-refuses-a-reserved-first-argument.maxtest` and `a-program-that-profiles-itself-links-no-scheduler-no-monitor-and-no-heap.maxtest` |
| `tests/runtime/a-program-that-profiles-itself-links-no-scheduler-no-monitor-and-no-heap.maxon` or the hello-world test file above | The profiling test above, which builds that program and uses the hello-world list |
| `maxon-bin/mxdbg/`, `maxon-bin/driver/cache.maxon` or any of `unit.maxon`, `unitjoin.maxon`, `unitfile.maxon`, `lines.maxon`, `sidecar.maxon`, `debugtypes.maxon`, `locals.maxon`, `heldwords.maxon`, `statements.maxon` in `maxon-bin/backend/` | In `tests/servers/cli/`, `build-under-three-hash-seeds-and-at-one-worker-writes-the-same-cache-entries.maxtest` and `build-whose-runtime-is-compiled-before-beside-or-not-at-all-writes-the-same-executable.maxtest` |

The same table applies to `--earlier` and `--completes`. In a recheck after a rebase, the branch's own paths
also select rows, even on a disjoint rebase. The stamp for a recorded pass includes all inputs of the selected
rows, including the test files themselves. A change to the reference alone invalidates a pass of the reference audit.
The stack audit also reads `tests/runtime/`. A change there invalidates its recorded pass without selecting
the audit on its own.

`corpus cases` is one `corpus <cases> --verify-ir --debug-info` on the host (split where its paths would pass a command line's length on Windows) and
one `corpus <cases> --behaviours --worker-counts=1,2,4` (the runner takes those that schedule). A program that names the host in
`// unsupported-targets:` is left to `other targets`, which runs it, as `corpus cases` runs the host's, on each other target whose
executables the host runs (`x64-linux` under WSL on Windows: a Windows machine without WSL fails the step); a host that runs no other
target's executables names it as CI's. A test of the runtime among them that the machine model runs is a case of
`corpus cases` too, whose run alone makes its run there, on every host (of CI's jobs, those of `x64-linux` alone make that run): the model
runs one whose targets include x64-linux or that says `// model-target: x64-windows`, unless it expects a compile error or is a command
case. `wasm cases` runs every program, project and fix case that a changed path names, the host's
and the one it skips alike, on `wasm32-wasi`
(`corpus <cases> --target=wasm32-wasi --verify-ir`, by the vendored `wasmtime`, which the step fetches and without which it fails;
the runner leaves out a case that lists `wasm32-wasi` among its unsupported targets, so one that fails there is a defect of the
target or needs that marker for a facility the target lacks); CI's `wasm` part runs the whole corpus
(`corpus on wasm32-wasi`). `spec cases` is one `spec-test specs --only=<file.md>... --require-passed --record-passed
--sanitize --no-shared-library` (on Windows the Linux record runs with the same `--only=` set): it is held to the listed rows of its files
that are unscoped or name the host, records what passes (amended into the tip), and drops the rows of a deleted file; every other row is
written back as it was. `test files` is one `test <directory> --filter=<file>...` for each directory that holds a case, with `--manual`
for a `.manual.maxtest`: a file of tests may call its siblings' helpers, which `maxon test <file>` does not compile, and a file of a
project of tests of its own is run as that project (`test tests/servers --filter=<file>...`), whose other modules it may name; a directory
below `maxon-bin/dev/` is run by `maxon-dev`, and a server test or a test of the gate that runs a command of `maxon-dev` is given it
(`MAXON_DEV_COMPILER`). A case
step that selects nothing prints `ran no case` and why.

**By the paths changed**, each step whose subject changed:

| Changed path | Adds |
|---|---|
| a compiler build input under `maxon-bin/` but `maxon-bin/dev/` (its marker apart), `runtime/` or `stdlib/` (source, project or ignore file, table or generator input), or the seed pin `tools/scripts/seed-tag` | the chain, `compiler reproduces itself`: C2 is built by the changed back end, linked with the changed runtime, and builds a byte-identical C3 |
| such an input below `maxon-bin/dev/`, a file of tests apart | `maxon-dev builds`: `maxon-dev` built from the sources as they are, once, whatever step needs it first |
| a file whose main job is to check under `--verify-ir`: `maxon-bin/ir/verify*.maxon`, `maxon-bin/ir/framedclosures.maxon`, `maxon-bin/ir/stringboxes.maxon`, `maxon-bin/opt/ownership*.maxon`, `maxon-bin/opt/takenplaces.maxon`, `maxon-bin/opt/readguards.maxon`, `maxon-bin/opt/keptfailures.maxon`, `maxon-bin/backend/*_check.maxon`, `maxon-bin/backend/rolereach.maxon` | `debug info`, whose `build maxon-bin --program=dev --verify-ir` holds the compiler's own sources to the changed check |
| a generator change: `tools/gen/`, a generator's input or a `*_gen.*` file | `generators`, which fail on a stale generated file, and `generators' tests` |
| `stdlib/crypto/`, `tools/gate/library/` | `curve tables` |
| a `.maxon`, `.maxtest` or `.maxonignore` file under `maxon-bin/`, `runtime/`, `stdlib/`, `tools/` or `apps/`, or `tools/dupes/` | `duplication ledger` |
| a `.maxon`, `.maxtest` or `.maxonignore` file under `maxon-bin/`, `maxon-bin/resolve/layers.tsv`, `docs/COMPILER.md` | `layers`: `test maxon-bin/resolve --filter=layers.maxtest`, which holds each module of `maxon-bin/` to its row of `layers.tsv`, and the document's table to the same |
| a file below `maxon-bin/`; in a round that rebased, one that your own commits change | `source tests`: `maxon-bin/driver/kindtests.maxtest`, `driver/deeds.maxtest`, `resolve/wordsizes.maxtest` and `resolve/reserved.maxtest`, which read the compiler's sources and hold them to a list or a table beside them (`test maxon-bin/driver` and `test maxon-bin/resolve`, each filtered to its two) |
| a source below `tests/`, a spec file, a `.maxtest` or `.maxonignore` file under `maxon-bin/`, `stdlib/`, `tools/` or `apps/`, `tools/waits/`, or the sources of the scan (`maxon-bin/dev/waitscan/`, `maxon-bin/dev/waitscan.maxon`), of the reader of spec files that it uses (`maxon-bin/driver/casefile.maxon`) or of the step (`tools/gate/waits/`) | `waits ledger` |
| a `.maxtest` file but a manual one, a deleted one too, of a module of `stdlib/` whose directory holds files of tests | `stdlib's tests`, `test stdlib/<module>` for each such module, the library's base (`core`, `_helpers`) as any other; a module whose files of tests declare no test (helpers its spec tests compile with) is named and runs none |
| `stdlib/` | `stdlib compiles for <target>` for every target (`check stdlib --tests --codegen --verify-ir --target=<target>`, a few seconds in all): a branch of the library or of its files of tests that only another target compiles is met here |
| `stdlib/`, or `maxon-bin/driver/testrun.maxon`, which generates the entry of an executable of tests | `stdlib's tests compile` (`test stdlib --compile-only`, every module's tests built as one program and none run): it meets a cycle that the entry, which calls them all, makes among the modules (`E2012`) and that no one module's tests show |
| a tree of `tools/gate/suites/trees.maxon` (`runtime/`, `stdlib/`, `maxon-bin/`, `tools/convert/`, `tools/fuzzshards/`, `tools/wsllauncher/`, `tools/benchrun/`, `tools/gen/`, `tools/sitesync/`, `tools/ci/`, `tools/gate/`, `tests/servers/`, `tests/coverage/`, `tools/probes/`, `tools/stress/`, `apps/maxgrep/`) | that tree's `lint <tree>` (`maxon lint`, with `--tests` for a tree that holds files of tests, and with `--program=dev`, which holds every module, for `maxon-bin/`: `check`, `build` and `test` run none of the lint rules). The library's, ~10 s, judges it whole against its uses, so `tests/library/` and `tests/support/` call for it too |
| a driver file the repository ships (a `.maxproj` or `.maxtasks` file outside `tests/`) | `lint driver files`, which lints every driver file, `maxon.maxtasks` with the pinned release that judges it |
| `tools/stress/`, `tools/probes/` | `stress programs`: every program of `tools/stress/` built as `tools/probes/` stages it, none run (`lint tools/stress` lints them as it stages them) |
| a `.maxon` or `.maxtest` file below `tests/servers/`, a deleted one too | `server harness`: `test tests/servers --filter=tests/servers/harness/`, the harness's own tests, which read every source of the server tests and hold each to their rules, and hold the short list of commands to what the compiler prints (a few seconds) |
| a `.maxon` file below `maxon-bin/dev/interp/` or `maxon-bin/dev/cells/` | `interp roots`: `maxon-dev test maxon-bin/dev/interp --filter=roots.maxtest`, for which `maxon-dev` is built |
| a `.maxon` file below `stdlib/` | `cli lint`: the cases of `tests/servers/cli` that lint the library |
| a `.manual.maxtest` file (added, removed or renamed too), `tools/gate/suites/suites.maxon`, `tools/ci/manualtests.tsv` | `manual tests list`: `test tools/ci --filter=tools/ci/manuallist.maxtest`, the list of manual tests held to the tree |
| `stdlib/archive/`, `stdlib/compress/`, `tools/probes/` | `archive probe`: `probes archives` over a few hundred seeds (`tools/probes/README.md`); CI's `fuzz archives` runs many more |
| `.github/workflows/`, `.github/actions/`, `tools/ci/`, `tools/scripts/targets/targets.tsv`, a `.sh` file anywhere, the seed pin or `tools/gate/seed-build-flags` | `CI workflows`: `tools/ci/` built by the seed, then `bin/ci workflows`, which holds every workflow to its rule |
| `docs/`, `website/`, `maxon-bin/`, `runtime/`, `stdlib/`, `tools/`, `apps/`, `specs/`, `tests/`, `vscode-extension/`, any `.md`, `.mdx` or `.maxtest` file | `site pages` (`gate site --check`, `tools/sitesync/` built by the seed, checks generated pages, links and repository citations in prose and test comments. Regenerate with `./tools/gate.sh site` and commit the pages.) |
| `website/public/install.*`, `tools/scripts/fetch-seed.*`, `tools/scripts/lib/` | `release tool's tests`, which run the installers and the fetch of the seed |
| `vscode-extension/` | `extension types` (`node node_modules/typescript/bin/tsc --noEmit` there, what `npx tsc --noEmit` and its `npm run check-types` run: it fails on any type error of the extension's TypeScript, its tests' included) |
| a support file of the corpus (a `.maxon` file below `tests/support/`) | `lint support files`, of the changed ones alone |
| a checked document (every `.md` or `.mdx` file that git tracks but those below `specs/`, `tests/` or the site's blog, and the pages that `tools/sitesync/` generates) | `samples`, of the changed documents alone |

`extension types` needs `node` on `PATH` and `npm ci` run in `vscode-extension/`. A step that needs `node`
fails, naming what is missing and the command that installs it, on a host without it: it never passes there; and it fails, naming the
package and `npm ci`, when its directory's `node_modules/` holds another version of a package than `package-lock.json` locks (an install
from before a pull that moved a dependency).

**In a round that rebased** (step 2.1 of the landing rounds) the focused gate runs over the paths the rebase calls for, not the branch's:
none for a disjoint rebase. Your own paths still select rows of `heldlists.maxon` and, below `maxon-bin/`, `source tests`.

**Left to CI**, named in one line: `selftest`, `maxon-dev compiles maxon` (a landing builds `maxon-dev` only where one of its
own steps runs or builds it, and never compares the bytes the two compilers make), `gate's tests`, `server tests` and `coverage tests` (a changed file of tests of theirs
runs through `test files`), `real git tests` (likewise), the corpus but the cases the change touches, both spec steps (the whole run with
`--sanitize`, and `specs unshared`) and every spec file the change does not touch, the behaviours, `benchmarks compile`, the debug info
for any other change, `check maxon-bin`, `check runtime`, `check stdlib`, `stdlib's tests` of every module whose files of tests the
change does not touch, `generators' tests` but for a generator change, `CI tool's tests`, `release tool's tests` but for a change of the installers or of the seed's fetch, the converter, `driver tasks`, `examples and benchmarks`,
`lint support files` but for the changed ones, `compile grows linearly`, the fuzz steps (`fuzz scheduler` among them), the fuzz, bench and nightly runners,
`TMPDIR unset`, `unwritable output`, `self compiles for arm64`, the cache and `cache after a rerun`, `stdlib compiles for
<target>` and the chain for a change outside what calls for them, and every cross and other-target lane: the compiles of the corpus and of
the other units of every target for each other target, the corpus on `wasm32-wasi` but for the changed cases that
`wasm cases` runs, and the corpus of each other target but a changed case the host skips. A change whose break only those
show is fixed forward. The run prints which steps it chose and the paths or cases that called for them, then each step's time, then
`gate time: total X min; slowest: ...`. The self-build comparison (`gate selfab`) is not a step either: run it by hand when a layout, a
lock or a hot path of the back end, the IR or the runtime moved.
The focused gate gives `bin/ci main-advice` 15 seconds to follow first parents from main's tip for up to three pages of the history:
100 commits a page by GraphQL, and 15 by REST where GitHub refuses the query with HTTP 403, as in a cloud session.
It names the last green or red `ci/main-verdict`, the number of commits since it, and whether a newer run is under way, or
how many commits it read where none is decided.
A newer undecided verdict gets its own NOTE. A red verdict or a failed inquiry is advice and leaves the gate running.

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
- **After a change of the checker that should change no answer** (a rewrite, a speed-up), run `maxon-dev compare
  --base=<maxon of the base>` by hand before it lands (COMPILER.md, "Comparing the answers of two compilers"); no gate runs it.
- **A bug in what a program does is a gap in the oracles too.** For a wrong value, a memory error, a leak, a hang or a
  race that the compiler let through, run the failing program under `maxon-dev interp` with the fix undone. If the
  interpreter reports it, no program had the shape: the fix's test is one, and `fuzz` gets the shape, shown by a run of its
  lane that finds the hole with the fix undone. A mended hole of the ownership rules fills its row in the tables of forms
  (`maxon-bin/dev/fuzz/heldforms.maxon`), and those of its neighbours, the cells that differ from it in one member. A shape that no
  generator can hold is named in the commit message with the reason. If it stays silent, teach it to see the class in the
  same change, with a test that is red under `interp` before the fix. What it cannot see by design (the optimizer's and the
  backend's work, the machine) goes to `--sanitize`
  or `--verify-ir` the same way. The commit message says in one line which oracle sees the bug now. An oracle's change
  larger than the fix is a finding of its own, filed with the program.
- **A test holds on every system it is for and under any load**: it checks order, counts and grid, never how late a wake is.
  1. A test that names a path, process, signal, stack size or other figure of the host asks the host for it (a50b9d1f0). It runs once
     on each system it is for before it lands: ask the coordinating session for a host you lack, and report who ran it where.
  2. A wait names its event, the one that the test reads next, never a time, a count of threads or a `sleep` that is "long enough"
     (6c6a35e86; `Rendezvous`, `Latch`, `lookUntil`, `watchUntil` in `tests/support/`). A deadline guards against a hang alone: as
     long as the runner's own allows (`// deadline-ms`), and it names the step that hung. A failure that does not reproduce is a finding.
  3. A list or figure that has a source is read from there, never copied (44040e0cd).
  4. The runtime's own threads are held first, by `holdMonitor`, `holdTrims` or `claimDump` (313701c34). A case that keeps a word of its
     thread or processor across a print, or another call that may last, calls `keepThread` before it reads the first.
  5. `// runs: alone` is for a short test that a late wake can break, not a slow one: each such run costs its lane a drain.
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
- the `Canra:` line, when the gate named a covered spec;
- anything that failed once, anything left open.

Gate time is watched: a step more than about 15% over its recent runs on that machine is explained in the report.
A saving found on one machine is sent to the others the same day.

## What still goes to the coordinating session first

Seed renewals; a language rule the plan has not decided; a difference from maxon that is not recorded; a landing on a
failing gate (the owner decides, once, for those commits); deleting a branch that is not an ancestor of main; anything
of logging.
