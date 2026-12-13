# gate — the gate, in Maxon

The gate: every command of the repository's checks, builds, renewals, regenerations and landings. One program, a module per command and per helper:

| Module | Holds |
|---|---|
| `main.maxon` | `gate <command> [arguments]`, run in the repository's root, the machine's lock and the clean of `bin/` before a command, the paths of the arguments taken from the launch directory: `selfab`, `stdlib`, `build`, `compiler`, `generate`, `preempt`, `cache`, `specs`, `specstep`, `selftime`, `land`, `seed`, `chain`, `suites` and `check`, and `program`, `selfargs`, `digest` and `passedrows` |
| `bindir/` | the owners of the entries of `bin/` and their lives, and the clean of `bin/` that every command which takes the machine's lock begins with |
| `check/` | `gate check`, the gate, the one list of its steps on every host: the compiler from the seed, the generators and the check that nothing they write changed, the check of the curves' generated tables, then the suites in this process, and the proof that the seed reproduces itself, with `--host-only`, `--part=` and the table of the steps' times; and `gate check --focused`, the focused gate: the steps that always run, those the paths a change touches call for (`ruleOf`), and the case steps (`cases.maxon`) that run the change's own cases, which one closed table chooses by path (`Selection`, `selection.maxon`), with the note of main's last decided CI run, and the record of a pass for the tree it checked, in the checkout's git directory, that `gate land --gated` needs (`record.maxon`); `gate land` runs it itself (`changedRun`, `planned`) |
| `selfab/` | `gate selfab` compares the self-build of two versions of the compiler (docs/COMPILER.md, "Tests") |
| `library/` | `gate stdlib [--check]`, the curves' tables of the library (`stdlib/crypto/curves/CombTables.maxon`), its one generated file, which the gate's step `curve tables` checks, with the compiler of the sources as they are |
| `compilers/` | the host's seed, which every run of the seed asks for and which `tools/scripts/fetch-seed.sh` replaces first when its record is not of the release that `tools/scripts/seed-tag` names as it is (`hostSeed`), `maxon-bin/.maxon/maxon` and its stamp (`gate build`, through C1; `gate compiler`, from the seed when it is not current, or always with `--from-seed`, the gate's step), the flags of HEAD's version and the arguments of a build of `maxon-bin/` (`gate selfargs`), and the trees of the repository's Maxon source: the compiler's (`compilerTrees`) and with `tools/` (`sourceTrees`) |
| `programs/` | `tools/convert/`, `tools/gen/` and `tools/fuzzshards/` built by `maxon-bin/.maxon/maxon` (`tools/gen/` by the seed, since `maxon-bin/.maxon/maxon` is built from what it writes; `tools/fuzzshards/` by the compiler of the run that asks, `gate program <source> <compiler>`) into `bin/` and kept with a stamp of what each was built from (`gate program`, `gate generate`) |
| `stamp/` | the SHA-256 digest of files by their full names (`gate digest`), a stamp's short name, and whether a kept stamp holds |
| `specs/` | the runs of the spec tests (`run.maxon`): `gate specs --record [<file.md>...]`, which writes `specs/passed.txt` again, `gate specstep`, the gate's spec step, each whole run replayed from the kept results when their stamp holds, and the focused gate's `spec cases` (`selected`, of named files, never replayed; and for a change of `maxon-bin/` or `runtime/` but a file of tests, or of `stdlib/`, first the check `every spec file, native check`, the whole run natively on the shared library, `required`, which replays as the spec step does and records nothing), and on Windows the run under WSL of the rows scoped without `x64-linux` |
| `seed/` | `gate chain`, the gate's step `compiler reproduces itself`: the fetched seed (`.bootstrap/`, `tools/scripts/seed-tag`) builds C1, C1 builds C2 and C2 a C3 of the same bytes; a new seed is frozen and published by `tools/seed.ps1` or `tools/seed.sh` (`tools/scripts/freeze-seed.sh`, `tools/scripts/publish-seed.sh`) |
| `dupes/` | the step `duplication ledger`: the compiler's `dupescan --json` of the source trees (`compilers.sourceTrees`: `maxon-bin`, `runtime`, `stdlib` and `tools`), each group given an area of its table (`areaTable`), and each area held to its ledger file in `tools/dupes/`, an `audited` list of one row for each group, and in a focused gate, which knows the change's paths and base, the cause of a stale row or an unexplained group in an area the change did not touch: the groups the change altered, against a scan of the base (docs/COMPILER.md, "Tests") |
| `suites/` | `gate suites <compiler>`, the suites a compiler must pass (the samples of `docs/*.md` among them, `samples.maxon`), in their lanes and phases, the table of the units compiled for every target and the tier of the corpus each unit's module includes (`targetunits.maxon`), the host's lanes and the parts of the gate (`--host-only`, `--part=`), the debug info step (whose programs are the corpus's `tests/check/debug-info-*.maxon`), the step `server tests` (`maxon test tests/servers`, the servers' tests, in the lane `servers`, on every host: the tests start the compiler that runs them), the focused gate's steps that run a Node.js tool, `site pages` (`sitepages.maxon`, the site's sync in `website/`) and `extension types` (`extensiontypes.maxon`, the TypeScript compiler's `--noEmit` check of `vscode-extension/`), through one runner that fails naming a missing `node`, a module missing from `node_modules/` or installed at another version than `package-lock.json` locks, and the command that installs it (`nodetool.maxon`), and what the runner makes of a program's targets (`hostskipped.maxon`), and the runs of named files of tests (`testfiles.maxon`), of the focused gate's `test files` and of `real git tests`: each file's directory with `--filter=<its path>`, which compiles it with the other files of tests of its module, whose helpers it may call, or its project for a file of a project of tests of its own below `tests/`, whose other modules it may name, and with no filter for a file that declares no test; `gate check` and its focused gate run it in their own process |
| `selftime/` | `gate selftime`, the timing of the build of `maxon-bin/` by the seed, C1 and C2 and of C2's cached rebuild after a touch, the median of five runs of each figure the watch reads, the row of `docs/self-compile-times.md` it writes and the watch of this machine's last rows (each figure per thousand lines of `maxon-bin/`, marked past the wider of those rows' spread and its own runs'), the ladder of `gate scale` that C2 then runs, whose row it writes in the file's second table, whatever the verdict (a bent or nondeterministic ladder is a row that says so and a word of the `Landed:` line and of the commit message), the wait before each of C2's timed builds until the machine has settled and the check that it stayed quiet through the build (both from `Process.machineCpu`, less selftime's own and the build's processor time), a build on a busy machine timed again, a row of one that stayed busy marked `busy machine` and one of a wait that hit its bound marked `unsettled`, and `gate selftime union`, which a landing's rebase resolves a conflict in the file's two tables with |
| `scale/` | `gate scale [--rungs=<n>] [--knob=<name>] [--compiler=<path>]`: the ladder of programs that the generator (`corpus.maxon`, the table of growth shapes in `knobs.maxon`) writes, each rung built twice uncached on one worker by a fresh copy of the compiler with `--timings` and its program run against the generator's witness; the verdict on the growth of the allocations (`verdict.maxon`: the difference ratio, `linearBound`, the repeat guard), the WATCH on the processor time, and the row of the table "Growth with the size of a program" of `docs/self-compile-times.md` (`row.maxon`), which `measureLadder` and `growthRow` give `gate selftime` |
| `timings/` | the gate's one reader of the compiler's `--timings` report: its stages and the line of the process's allocations and bytes allocated, which `gate scale` and `gate selfab` read |
| `quiet/` | whether the machine is quiet enough to time a build: the baseline of the other processes' use, the wait until it settles, the bracket that checks a timed build stayed quiet and the processes it names; `gate selftime` and `gate scale` time their builds under it |
| `rows/` | the union of two sides of a table of rows that people and landings append to, each row where it was |
| `land/` | `gate land`, the landing of a branch on main, its rounds, the tier, none or rebased, that what main gained calls for (`tier.maxon`), its git and the resolution of a conflict in a file that a tool merges or a generator writes (`git.maxon`), the landing lock on origin (`lock.maxon`) and the clock of its working time (`clock.maxon`); the focused gate runs in this process, on the branch and on a rebased tip, and `Landing.requireGated` is the one place that lets a tip go without it, which every push asks first |
| `passedrows/` | the rows of `specs/passed.txt` and their scopes, the union of two sides of it in conflict (`gate passedrows union`, which the landing's rebase runs) and the count of the scoped rows |
| `cachetest/` | `gate cache`, the gate's step that holds the build cache to an uncached build |
| `preempt/` | `gate preempt`, the stress of fast preemption |
| `selftouch/` | a copy of a checkout with a build cache of its own, whose modules are touched and rebuilt |
| `hosts/` | the host's target and seed, the bash that runs the repository's shell scripts, how a compiler is told the executable it writes, and the check that the machine's lock is held |
| `sys/` | what every command does with the system: `Failure`, the programs it runs (`ran`, `execute`, `capture`), files and trees (`Files`, a tree held to compare and put back, a directory's names sorted, `sortedNames`, and the files below it in a source walk, `filesBelow`), the names of a file a generator writes (`isGeneratedFile`) and of a directory a walk leaves out, a detached worktree of a revision (`Worktree`), the clock |

## How it runs

`tools/gate.ps1` (Windows) and `tools/gate.sh` (Linux and macOS) at the repository's root start it: each builds `tools/gate/` with the host's seed
into `bin/gate` when the content of what that build reads (the files of `tools/gate/`, `runtime/` and `stdlib/`, and the seed) is not
what the executable's fingerprint (`bin/gate.fingerprint`, `bin/gate.exe.fingerprint`) keeps, which costs nothing measurable when no file was written since (a file written again as it was is no
change), and runs it in the root with the arguments. The gate names its own executable, after those of the gates above it, to every
program it starts (`MINIMAXON_RUNNING_GATE`, a list apart as `PATH` is, `sys.ran`): a launcher whose gate the list names, as
`main.maxtest` starts them, runs that gate as it is and builds none, which would write over the running one, however that gate was
started. It names the directory it
was started in in `MINIMAXON_LAUNCH_DIR` (a path given to `--tree=`, `--table=` or
`--message-file=` is taken from there, and an absolute one reaches the gate whole under every PowerShell host). `tools/gate/` uses only what the seed compiles, since
`tools/gate/` owns the compiler of every other command: it builds and stamps `maxon-bin/.maxon/maxon` (`compilers/`) and the programs of the
repository (`programs/`). On arm64 Linux, which has no seed, `./tools/gate.sh suites <compiler>` builds it with the compiler of the
suites, and every other command refuses. `tools/seed.ps1` (`tools/seed.sh`) only calls them.

Every command puts itself at the background priority (`Process.setPriority`, below-normal on Windows and a nice of 10 elsewhere),
as maxon's spec-test runs, so that what it starts inherits it and leaves the machine usable for a foreground job. Every command
but `land`, `passedrows` and `selftime union` takes the machine's lock of the heavy commands (`sys.holdMachineLock`: the
library's `FileLock` of `minimaxon-heavy.lock` in the directory of temporary files), saying `waiting for another gate/build on
this machine` when another holds it, and names itself in `MINIMAXON_HEAVY_OWNER` to the programs it starts, which then take none;
under it, it first cleans `bin/` of what no tool owns (`bindir/`). A landing takes the lock for each of its steps (`tools/gate/land`),
and `passedrows` and `selftime union`, merges of text that a landing's rebase runs, take none. The gate's step `gate's tests` runs
`maxon test tools/gate`, and `layout` holds `tools/gate/` to `fmt`.

## Notes

- A program's standard output and error are collected and written to the gate's when it ends, rather than as they come:
  the library's `Configuration` sends a child's output to a stream of its own or collects it, and has no way to send its
  standard output to the parent's standard error.
- `gate selfab --note`'s row is dated by the UTC day: the library has no local time.
- `--base-compiler` is a path from the repository's root, where the gate runs every command.
- A program of the repository (`tools/convert/`, `tools/gen/`, `tools/fuzzshards/`) is kept in `bin/` with a stamp of what it was built from, so that a run whose
  inputs are as they were builds nothing.
- A spec run's output is the runner's standard output followed by its standard error, not the two interleaved; the lines the
  gate reads from it (the counts, `LOST`, `NEW`, `DROPPED`) are on standard output.
- `gate selftime` reads the machine's processor time (`Process.machineCpu`) less its own and the build's: before each timed build it
  waits in windows of a second, for at most 30 s, until two windows in a row are under the settle line, and after it sets the other use
  during the build against the busy line, and times a build on a busy machine again. Both lines come from the baseline it reads once a run
  (the low quartile of ten windows, capped at a tenth of the processors) and print with it. `Process.list` only names the busiest processes. Its Commit MB cell is the build's `ProcessUse.peakCommit`, a dash on Linux and macOS,
  where the system keeps no such figure of a child that has ended.
- `gate land` refreshes the landing lock between the steps of its checks once it is 5 minutes old; an interrupted landing leaves
  the lock to go stale (15 minutes); and the landing does not clean `bin/` before each step (every other command cleans it when it starts).
- `gate preempt` runs its builds in rounds of three, each a coroutine of the command.
