---
name: land
description: How an agent lands a change on main in minimaxon — `gate land`, the landing queue with its lock on origin, the focused landing gate and which steps a change needs, the rules about red CI, slow tests, tests that are slow only under the interpreter, gate time and what the landing report must carry. Use it before landing or pushing anything to main, when writing a brief that ends in a landing, and when a landing gate or CI fails.
---

# Landing a change on main

Every agent lands its own work, on every machine. A landing is a fast-forward push of a gated, rebased tip to
`origin/main`. Never force-push, never push a merge commit, never move `tools/scripts/seed-tag` by hand (a new seed goes through the
coordinating session).

**`.\tools\gate.ps1 land` (`./tools/gate.sh land` on Linux and macOS: tools/gate/'s `land`, `tools/gate/land`, which the script builds with the seed and runs) does steps 3 to 5 below and is how every agent lands**, so that four agents (three machines and
the cloud agent) never push a tip on a main it was not checked against: see "The landing queue".

## The order of a landing

1. **Commit in your own worktree.** The patch is cut from commits against the merge base, never as "the diff against
   origin/main": main moves, and such a diff reverts what landed meanwhile. **A change to Maxon source is held to the
   duplication ledger** (the step `duplication ledger`, `tools/dupes/`; `maxon-bin/AGENTS.md`, "No duplicated
   logic"): every group the change takes part in is folded, or gets a row with its
   reason, and the landing report says what was folded.
2. **Look at CI first:** main's last decided verdict, the commit status `ci/main-verdict` of its newest commit that has a
   green or red one (`gh api repos/{owner}/{repo}/commits/<sha>/status`; the focused gate prints it). A run's own conclusion
   is not the verdict: a lane GitHub never gave a runner makes it failed, and the verdict undecided, which is neither green
   nor red (docs/COMPILER.md, "Continuous integration"). A red main does not stop a landing when its red has a
   known cause and somebody is fixing it: land, and say in the report what is red and who has it. Hold only when nobody
   owns the red (finding its owner is then the first job) or when your change touches what fails. Never wait for a run
   that is in progress.
3. **Rebase onto `origin/main`** and resolve your own conflicts. A generated file in conflict is regenerated, never
   merged by hand.
4. **Run the focused gate on the rebased tip** (below; `gate land` runs it on the branch as it is, and again on the rebased
   tip when main gained more than rows of the self compile times). The full gate (`.\tools\gate.ps1 check`, `./tools/gate.sh check`) is CI's job on
   main; run it yourself only for what CI cannot see.
5. **Push fast-forward.** A refused push means main moved: rebase, run the focused gate again, push.
6. **Report** (below), then watch your commit's CI run. A red run is fixed forward at once by whoever landed it;
   when the fault is another machine's (a Windows fault found from the Mac), say so to the coordinating session at once.

## The landing queue

```
.\tools\gate.ps1 land [--squash --message-file=<path>] [--gated] [--dry-run] [--who=<name>] [--wait=<duration>] [--rounds=<n>]
```

Run it in the worktree of the branch to land, with the work committed (a changed tracked file stops it). It runs, in order:

1. the focused gate on the branch as it is, **without** the lock. `--gated` leaves it out only when a passing focused gate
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
2. at most `--rounds` rounds (default 3: two that check without the lock, and the last). A round:
   1. fetches and rebases onto `origin/main`, **without the lock**. A conflict in a file that no tool merges aborts the
      rebase and exits 1, naming the files. It prints the **tier** and why: **none** when main has not moved since the tip
      was checked, or gained only rows of `docs/self-compile-times.md`; **rebased** for anything else. A rebased tip has the
      generated files written again (`gate generate`) and amended into your commit when the rebase resolved a conflict by
      tool or either side changed a generator, a file one reads or a `*_gen.*` file, and then the focused gate runs on it over
      your own paths (the merge base of the rebased tip is main), whose written-again files are amended in as in 1. A rebase
      conflict in a file a tool merges is resolved by it (`specs/passed.txt` and `skips.tsv`: the union of the rows, none that
      a side deleted, the scopes of a row both sides hold united; the self compile times: the rows of both sides; a
      `*_gen.*` file: main's copy, written again);
   2. takes the **landing lock**, the branch `land-lock` of origin ("The landing lock" below). A lock held by another is
      waited for (the holder is printed every 15 s, for at most `--wait`, 20 minutes, then it exits 1, saying to land again
      later); one older than 15 minutes is stale and is broken, saying whose it was. If origin refuses to move the branch at
      all (an agent that may push only its own branches), it says so and lands without the lock;
   3. fetches. If main is where 2.1 rebased onto, or gained only rows of the self compile times since, it rebases over them
      and pushes, `git push origin HEAD:main`, fast-forward only. If main gained anything else, or main refuses the push, it
      lets the lock go and starts the next round;
3. **the last round takes the lock first** and holds it through its rebase, checks and push (a refused push is tried once
   more, a second refusal exits 1), so a landing always finishes. `--rounds=1` is the last round alone, the whole recheck
   under the lock. The lock is therefore held for a fetch and the push in the common case, and a recheck only when main
   moved twice.


Each round prints a line, `Round <n> of <rounds>: tier <x>; recheck <t> without the lock and <t> under it; lock held <t>;
<how it ended>`, and just before the `Landed:` line `Landing time: <work> working, <machine wait> waiting for this machine's lock,
<origin wait> waiting for the landing lock, from start to push <wall>`. **Every time a landing prints counts only the time it
worked** (the Landing time line, the rechecks of the round lines, the step times, `gate time: total`, the gate time of the `Landed:`
line): one clock stops while the landing waits for this machine's lock of the heavy commands and for origin's landing lock, so a
landing that sat behind another gate does not read as a slow one, and the 15% gate-time watch compares work with work. Only `lock held`
is wall time, since it is what other landings wait for. The machine's lock holds every `gate`, `selftime` and `selfab` run and heavy script
for a whole step, so no other gate runs beside a step; only a process that does not take it (a hand-run build, a benchmark, another tool)
can slow one, and nothing prints that: when a step is over its recent times with no cause in the landing, look at what else ran on the
machine before explaining it. A failing step in any round never pushes: the lock is released (an interrupted landing leaves it to go stale) and the command exits 1
naming the step. It prints a `Landing:` line when it takes the lock, and at the end one line to paste to the coordinating
session:

```
Landed: <subject> at <sha> (gate <total>, slowest <two steps>; tier <x>; self compile C2 <ms> ms on <machine> <target> (<ms> ms per 1000 lines of maxon-bin/); its row is on main)
```

(`tier <x>` is `none` or `rebased`, the highest of any round.) The push is made when `Landing time:` is printed; the `Landed:` line follows the timing
of the build (`Timing the build of maxon-bin/ ...`), which can wait for the machine's lock, so wait for the command to end and do not report
the landing from the lines before it.

**The self compile time is recorded by the landing, not by you.** A landing whose commits change `maxon-bin/` or `runtime/` (not
the skip table alone, specs, `stdlib/` or documents) builds `maxon-bin/` on the commit it has pushed with `gate selftime`
(the median of five C2 builds and of five cached rebuilds after a touch, each after a wait of up to 30 s for the machine to settle, under the machine lock and **not** the landing lock), adds a row to `docs/self-compile-times.md`
and pushes it as a commit of its own that changes only that file (under the landing lock for the fetch, rebase and push),
and says so after `tier <x>` in the `Landed:` line. Never run `.\tools\gate.ps1 selftime` by hand after a task, never put a row in your
own commit, and do not gate a row. The row's Host cell is this machine's name and its target (`workstation x64-windows`): the
lowercased hostname, or `MAXON_SELFTIME_MACHINE` when set (the cloud container sets it to `cloud`), and rows with no machine are the
coordinator's. A landing of other changes has no such part. **Read the line for `WATCH:`**: it means a watched figure — C2's
build time, C2's cached rebuild after a touch (the Cached column) or the peak of C2's memory (Peak MB) — per 1000 lines of `maxon-bin/`
rose over the median of this machine's last five rows that have it (at least three) by more than the wider of those rows' own spread
(least to most, in percent of their median) and the spread of the landing's five runs of it. No figure is compared in absolute terms,
so a larger `maxon-bin/` alone marks nothing; the words say which figure rose and both spreads;
quote it in the report and say what in the landing could cause it (a code generator change, a larger table), or that nothing
does. `WATCH, possibly perturbed` is a WATCH on a timing that the machine did not settle before (its row is marked `unsettled`):
quote it as possibly perturbed, not as a regression. `settled N s` says how long the timing waited for the machine. **`growth BENT` and `growth NONDETERMINISTIC`**
are the verdict of `gate scale` on the compiler the landing built (its row is in the second table of `docs/self-compile-times.md`, recorded whatever the verdict, and it never fails the landing):
quote them in the report and name the stage that grew faster than the program (run `gate scale`, `--knob=<name>` finds the shape); `growth WATCH` is the processor time of the top rung, a reading and no verdict;
`growth ladder failed` says why no row was written. `self compile time NOT recorded` or `its row is committed here and NOT on main` means
the landing happened and the row did not (the clause says the row's outcome alone; the lock's release has a clause of its
own, above): say so, and run `.\tools\gate.ps1 selftime`, then commit and land the row. A main
that gained only rows of that table is no change for the checks (tier `none`), and a conflict in the table is resolved by tool
to the rows of both sides.

The lock is what tells another agent to wait: no message announces a landing.

**The landing lock** is a chain of commits on `land-lock` that only grows. A lock's commit, on main's tree, says `<machine> <branch>
<UTC time>`; its release is a child that says `released <machine> <branch> <UTC time>` (`--who` may not be `released`). **Every move
is a fast-forward**: taking it, refreshing it (every 5 minutes of a landing's checks), releasing it and breaking a stale one each push
a new child of the tip just read with a plain `git push origin <sha>:refs/heads/land-lock`, which git and origin refuse when it is no
fast-forward, so of two landings that move one tip only one succeeds. The lock is **free** when the branch is absent, its tip is a
release, its tip is stale (older than 15 minutes), or its tip is the lock this landing could not release; any other tip, an older
gate's lock commit on main included, is held. **No session deletes the branch**, and nobody deletes it by hand: an origin may refuse a
delete (the cloud's does), and a lock whose holder died goes stale after 15 minutes, when the next landing breaks it. A release fails
no step: one that origin refuses because the tip moved past it means that another broke the lock as stale (said as lost); one refused
otherwise leaves the lock to go stale, the same landing's next take (the row's) takes it again without waiting, and the `Landed:` line
says `; the lock is NOT released: <why> (stale after 15m0s)`.

`--squash --message-file=<path>` makes your commits since the merge base with `origin/main` one commit with that message,
`--dry-run` does everything but the push to main, the lock included, and
`--who=<name>` names the holder when the hostname is no good name. Never push to `main` around it.

## The focused gate

One command, the same on every machine and from every script (`gate land`, a hand-run landing):

```
.\tools\gate.ps1 check --focused [--since=<rev>]
```

(`.\tools\gate.ps1 check --focused` and `./tools/gate.sh check --focused` are the same.) `--since` defaults to the merge base with `origin/main`;
the paths that count are those changed since it plus the working tree.
It is built from the gate's own step list (`tools/gate/check`), each step having a rule by its name (`ruleOf` in `tools/gate/check/focused.maxon`), so
a step added to the gate is either left out of the landing or given its rule there, never listed a second time. It holds a
change to what no later run can fix forward, and runs the change's own cases; everything else is CI's, fixed forward.

**Always:** build from the seed, `layout` (`fmt --check`), `single-line ifs`, the six case steps below and the chain
(C2 identical to C3). For a change to `maxon-bin/`, `runtime/` or `stdlib/` the build and the chain are the floor: C2 is built by
the changed back end, linked with the changed runtime, and builds a byte-identical C3. Nothing is inferred from a source file's text; a library module's change selects the cases whose resolved graph reaches it (below), and `maxon-bin/` and `runtime/` select nothing that way; a path of any of the three selects every spec file (below).

**The change's own cases** (`Selection`, `tools/gate/check/selection.maxon`: one closed table, each path of the first row that holds it):

| Changed path | Runs |
|---|---|
| `tests/check/debug-info-*`, `tools/gate/suites/debuginfo.maxon` | the step `debug info`, and the program as a corpus case |
| `tests/modules/<case>/…` | the project `tests/modules/<case>` as a corpus case |
| a `.maxtest` file anywhere, `.manual.maxtest` included, but one below `stdlib/` that is not manual (held by `stdlib's tests`, which runs it with the rest of the library), or a `.maxon` file of a project of tests of its own below `tests/` (`tests/servers/`) | its tests, compiled with its directory's other files of tests, or with its whole project in a project of its own; a file that declares no test (`tests/servers/harness/Spawn.maxon`) runs every test of its directory, or of its project (`test files`) |
| `tests/bench/*.maxon` | `corpus <them> --compile-only --verify-ir` for each of the four targets (`benchmark cases`) |
| any other `tests/**/*.maxon` but a file of a project of its own, `tests/fix/<stem>.fix` or `.fixed` | that program as a corpus case (a fix case by its `.fix` file) |
| `specs/<f>.md`, a deleted one too, or a row of `specs/passed.txt` added, removed or rescoped | every test of that spec file (`spec cases`) |
| `tools/gate/` | `gate's tests` (`maxon test tools/gate`), and `real git tests` for the land machinery's sources and the record of the focused gates (`tools/gate/check/record.maxon`) |
| a deleted case of any other kind; any other path | no case |

Besides its row, any path held by a unit of the table of every target (`targetUnits`, `tools/gate/suites/targetunits.maxon`:
`maxon-bin`, `runtime`, `stdlib`, the tools of `tools/`, and every project of tests of its own below `tests/` such as `tests/servers`,
found by its project file) selects that unit, a file that is no case (`tests/servers/lsp/NOTES.md`) and a deleted one included;
a path of `tests/modules/` selects none. A selected unit brings the tier of the corpus its module includes (`TargetUnit.tier`) as one
corpus case: `runtime/` selects `tests/runtime` and `stdlib/` selects `tests/library`, whose programs reach what no other program sees;
`maxon-bin/` and documents select neither. A changed case below a selected tier is dropped, as the tier runs it. A `.maxon` file of
`runtime/` or `stdlib/`, or one of the four documents its MCP cases read, also runs the step `server tests` (below).

Besides its row, too, a path of `maxon-bin/` or `runtime/` but a `.maxtest` file, or any path of `stdlib/`, a deleted one included,
selects the native check of every spec file (`specInput`; the case `spec every spec file, native check`): a spec test's verdict follows the compiler, runtime and library
it compiles against, so such a change can fail a spec file it does not touch. A spec test staged in a library module
compiles with that module's files of tests; the compiler's and the runtime's are compiled into none.

**By reach:** a changed `.maxon` file below `stdlib/<module>/` (a deleted one too, while its directory is there) names its library
module, `net/http` for `stdlib/net/http/conn.maxon`, and the step `cases by reach`, after the build, runs `corpus --list
--reaching=<module> tests` with the changed compiler for each, prints `by reach of <module>: N cases`, and adds them as the change's
own cases (below a selected tier dropped, each once, a host-skipped one to `other targets`). Maxon has no imports, so the resolved
module graph is the record of what a program uses of the library. `stdlib/core/` and `stdlib/_helpers/`, the library's base, name no
module, since every module depends on them: like `runtime/`, a change of them is held by `tests/library`, the chain, the server
tests and CI. Other files of `stdlib/` (`files.txt`, a document) name none.

`corpus cases` is one `corpus <cases> --verify-ir` on the host (split where its paths would pass a command line's length on Windows) and one `corpus <cases> --behaviours --worker-counts=1,2,4` (the
runner takes those that schedule), a program that names the host in `// unsupported-targets:` left to `other targets`. `other
targets` compiles, for each target but the host, every corpus case the change selects (`corpus <cases> --compile-only
--target=<t> --verify-ir`), but runs the host-skipped ones, as `corpus cases` runs the host's, on a target whose executables the host
runs (`x64-linux` under WSL on Windows: a Windows machine without WSL fails the step), and each selected unit by its row's command (`selftest --compile-only --verify-ir`, `check runtime`,
`check stdlib --codegen --verify-ir`, `test <dir> --compile-only`, `check <dir> --codegen --verify-ir`), so a `#if os` branch
meets every target before main; a change of `maxon-bin/` adds about 6 s a target, a change of `runtime/` about 75 s and one of
`stdlib/` about 50 s with their tiers, a change of documents alone nothing; the cases by reach add, on all four targets with the run under WSL, about 2 min for a change of `net/http` (48 cases), and a change of `system/stream` selects 188. For a change that selects every spec file, `spec cases` first runs the check
`every spec file, native check`: one run of every spec test natively on the shared library, `spec-test specs --require-passed` (the
results kept and replayed when their stamp holds, as the spec step's), about 95 s on Windows (11,412 passed). It
only fails on a listed row and never writes one: a row is recorded only by a run under `--interpret`, which the full gate's spec step
holds it to. Then, for any changed spec file, a check or not, `spec cases` is one `spec-test specs --only=<file.md>... --require-passed --record-passed
--interpret --no-shared-library` (on Windows the Linux record runs with the same `--only=` set), so a changed spec file runs twice, natively in the check and interpreted in the record: it is held to the listed rows
of its files that are unscoped or name the host, records what passes (amended into the tip), and drops the rows of a deleted
file; every other row is written back as it was. `test files` is one `test <directory> --filter=<file>...` for each directory
that holds a case, with `--manual` for a `.manual.maxtest`: a file of tests may call its siblings' helpers, which `maxon test
<file>` does not compile, and a file of a project of tests of its own is run as that project (`test tests/servers --filter=<file>...`),
whose other modules it may name; a changed file that declares no test runs its directory, or its project, unfiltered. A case step that selects nothing
prints `ran no case` and why.

**By the paths changed** (the landing commits their output, or they test the gate or the compiler): `tools/gen/`, a generator's input or a
`*_gen.*` file adds `generators`, which fail on a stale generated file, and `generators' tests` (also `runtime/`,
`maxon-bin/ir/`, `maxon-bin/opt/`, `maxon-bin/backend/`, `tests/runtime/`: programs other than the compiler, whose code those decide); `stdlib/crypto/` or `tools/gate/library/` adds `curve tables`; a `.maxon`, `.maxtest` or
`.maxonignore` file under `maxon-bin/`, `runtime/`, `stdlib/` or `tools/`, or `tools/dupes/`, adds `duplication ledger`; any path
under `maxon-bin/` adds `selftest` (the compiler's tests, which the build and the chain do not hold it to); a `.maxon` file under
`stdlib/`, or a `.maxtest` file there but a manual one (a deleted one too), adds `stdlib's tests` (`maxon test stdlib`, every library directory's tests in one run, which a module of only helpers passes: a module's files of tests hold its own code, which the cases by reach do not
run); a `.maxon` file under
`runtime/` or `stdlib/` adds `server tests` (`maxon test tests/servers`, about 40 s on Windows: its cases open those trees' files as an
editor's documents and find positions in their text, which a refactor that every compile accepts can move), as do `docs/CLI_REFERENCE.md`,
`docs/WRITING_MAXON_CODE.md`, `RELEASE_NOTES.md` and `maxon-bin/diag/codes.tsv`, the documents its MCP cases read by path and hold to the
tools, the agent instructions, the releases and the error codes; `docs/`,
`website/`, `maxon-bin/diag/codes.tsv`, `maxon-bin/diag/messages.tsv` or `RELEASE_NOTES.md` adds `site pages` (`node
scripts/sync-docs.mjs --check` in `website/`: regenerate with `node website/scripts/sync-docs.mjs` and commit the pages; it needs
`node` on `PATH` and `npm ci` run in `website/`); `vscode-extension/` adds `extension types` (`node node_modules/typescript/bin/tsc
--noEmit` in `vscode-extension/`, what `npx tsc --noEmit` and its `npm run check-types` run: it fails on any type error of the extension's
TypeScript, its tests' included, and needs `node` on `PATH` and `npm ci` run in `vscode-extension/`); a changed `docs/*.md` adds
`samples`, of the changed documents alone. A step that needs `node` fails, naming what is missing and the command that installs it, on
a host without it: it never passes there; and it fails, naming the package and `npm ci`, when its directory's `node_modules/` holds
another version of a package than `package-lock.json` locks (an install from before a pull that moved a dependency).

**Left to CI**, named in one line: `selftest` for a change outside `maxon-bin/`, the corpus but the tier of a changed unit, both spec steps (the whole run under the interpreter, and `specs unshared`), the behaviours, `benchmarks compile`, the debug
info outside its own files, `check maxon-bin`, `check runtime`, `check stdlib`, `stdlib's tests` and `server tests` for a change outside those paths, the converter, the fuzz, bench and nightly
runners, `TMPDIR unset`, `unwritable output`, `self compiles for arm64`, the cache, `stdlib compiles for <target>`, and every
cross and other-target lane. A change whose break only those show is fixed forward. The run prints which steps it chose and the
paths or cases that called for them, then each step's time, then `gate time: total X min; slowest: ...`. The self-build
comparison (`gate selfab`) is not a step either: run it by hand when a layout, a lock or a hot path of the back end, the IR or
the runtime moved.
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
- **Slow only under the interpreter is not manual.** Compute-heavy library code (big numbers, field arithmetic) runs
  40 to 300 times slower there: give the named tests a `<!-- native: reason -->` line in their spec file.
  Time a new spec both ways before landing it.
- **`// runs: alone` is for a short test that needs a quiet machine**, not for a slow one, and not for a test that
  holds nothing a late wake can break. Each alone run costs its lane a drain.
- **A gate test holds what does not depend on the machine's load.** Bounds on a wake's lateness belong in a manual
  test; the gate's version checks order, counts and grid.
- **A failure that does not reproduce is a finding, not a flake.** Report it with what the test was waiting on, and make
  the test say so itself next time (a watchdog that names the step, inside the runner's deadline).
- **Never loosen a bound, mark a test unsupported, or edit `specs/passed.txt` to get green.** A status changes through
  the conversion's rows.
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

One short message to the coordinating session after the landing (`gate land` prints it as its `Landed:` line; the lock tells
the other agents that a landing is on its way, so there is no "landing in 1 minute" message before the push):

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
