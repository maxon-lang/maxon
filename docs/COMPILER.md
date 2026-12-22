# The compiler: building, pipeline, IR and runtime

How the Maxon compiler (`maxon-bin/`) is built, gated and put together: the gate and its tests, the packages, the pipeline, the
build cache, the IR, the machine IR and the runtime. The command surface is `CLI_REFERENCE.md`, the language the compiler
implements is `SUBSET.md`, and what changed from the language the old compiler had is `DIFFERENCES.md`.

The Maxon compiler. It is written in Maxon (`maxon-bin/`), compiles itself, targets x64 Windows, x64 Linux, arm64 Linux and
arm64 macOS (`--target`), and writes a PE, ELF or Mach-O executable directly, with no external assembler, linker or C runtime.

It replaced the old compiler outright; it was built as minimaxon in `maxon-lang/maxon-rewrite-bootstrap`, the archived
repository that holds its history (the commit ids of `docs/self-compile-times.md` name that repository), and it grows into
every surface the old one had. It is compatible with the old compiler except for the language changes made on purpose
(`DIFFERENCES.md`). The runtime is Maxon source too (`runtime/`): it is loaded as a module
of every program, checked, lowered and linked with it. The generators (`tools/gen/`) and the gate (`tools/gate/`) are Maxon programs too;
the only Go is the Go side of the benchmarks' comparisons (`bench/` and `tests/bench/go/`, each a Go module of its own), which
nothing but a benchmark run builds.

## Use

The seed is the compiler built from `maxon-bin/` and published as the `seed-*` pre-release that `tools/scripts/seed-tag` pins, for
x64 Windows, x64 Linux and arm64 macOS (and arm64 Linux, which the gate does not use). Each seed archive holds the compiler with
the `runtime/` and `stdlib/` of the commit it was frozen from beside it. `tools/scripts/fetch-seed.sh` puts the binary alone into the
seed's slot and records `<tag> <target>` beside it in `<seed>.tag` (refusing a non-host target without `--output=PATH`); it stages the
archive's `runtime/` and `stdlib/` in `lib-<tag>-<target>/` beside the slot, with a second copy of the binary that finds them by walking
up from itself, and with that copy's own record, which alone says that the staging is complete (a seed whose archive carries no library
stages only the record), and replaces any other seed's staging for the same target beside the slot, leaving another target's (a WSL
fetch beside a Windows one).
`tools/scripts/fetch-seed.sh --print-record` prints the binary's record (or `none`) without fetching. Fetches into one slot at once are safe:
each stages its own copy beside the seed and installs it under the slot's lock (`<seed>.lock`), keeping a slot that already holds the
release, so no caller sees a partial seed or a missing record; a lock whose process ended without releasing it is refused, naming the
lock to remove. `tools/scripts/fetch-seed.sh TAG --copy-from=SEED` installs the seed at SEED the same way, with its library's staging
where SEED has one, when its record names TAG and the target (else it exits 10): the gate gives another tree the repository's seed with
it. A release is downloaded from its public URL, `<base>/<tag>/<asset>`, with `curl`, no sign-in and no `gh` (`<base>` is the
repository's releases unless `MAXON_DOWNLOAD_BASE` names another). A 5xx answer and a connection that was reset, cut short or timed out are retried, six attempts with 1, 2, 4, 8 and 16 seconds between them (`tools/scripts/lib/download.sh`, `download.ps1`); a 404 or another client error fails at once, naming the URL. The installers' lookup of the latest release (`releases/latest`, or `<base>/latest` of a mirror) is read through the same door, as are `release-postflight.sh`'s reads of the release and the site. The installers, which are served on their own and cannot source the libraries, hold a copy of that policy between marker lines that `website/scripts/sync-docs.mjs` writes and its `--check` (the gate's step `site pages`) holds to the libraries. `tools/scripts/fetch-seed.ps1` is its twin for the download of
the pinned x64 Windows seed, with Windows PowerShell's .NET alone, and writes the slot, its library's staging and its locks exactly
as `fetch-seed.sh` does. `tools/gate.sh` runs `tools/scripts/fetch-seed.sh --if-stale` and `tools/gate.ps1` runs
`tools/scripts/fetch-seed.ps1 -IfStale` on every start, so that building the tree on Windows needs no bash, and so
absent or stale seeds, and seeds whose library's staging is not recorded, are replaced, and on
a failed build of `tools/gate/` report `build tools/gate failed (exit N, seed TAG TARGET)` (or `seed none`). The gate checks the
record again against the pin as it is before each run of the seed, and runs `tools/scripts/fetch-seed.sh` when they differ, so a
seed the pin moved past under a running gate (the rebase of `gate land`) is replaced before it builds anything. Build-only scripts
(`tools/scripts/build-from-seed.sh`, `tools/scripts/cross-target-gate.sh`) refuse a missing, unrecorded or mismatched seed naming the
pinned tag and target, the recorded one or `none`, and `tools/scripts/fetch-seed.sh`. `tools/seed.ps1` (`tools/seed.sh` on Linux and macOS) freezes and publishes a new seed
(`maxon-bin/AGENTS.md`, "Building and testing"). No binary is committed. The day-to-day compiler is built from the host's
seed:

```powershell
.\tools\gate.ps1 build
```

which `maxon run build` at the root starts as well (the task `build` of `maxon.maxtasks`), so that a fresh clone builds with only the
release installed: the release compiles the task file alone, against its own library, and the task starts the launcher,
`tools\gate.ps1 build` through Windows PowerShell by its path under `%SystemRoot%` on Windows and `/bin/sh tools/gate.sh build`
elsewhere, takes no words, shows the launcher's output when it ends and exits with its code. The installed compiler compiles
nothing of the tree. The release is the one that `tools/scripts/release-tag` names, which the gate's steps `driver files` and `driver tasks`
install (`tools/scripts/fetch-seed.sh <tag> --output=.bootstrap/release/maxon`, once, into `.bootstrap/release/`, with its library beside
it) and compile and run `maxon.maxtasks` with, and CI's job `fresh-clone` installs: the tree's compiler never compiles that file, so it
keeps to what that release compiles, and it starts its children through the compiler's built-in `Subprocess`, whose output it prints
when the child ends. A release cut that changes an API the file calls moves the file to the new spelling and the pin to that release.
The launcher has the seed build `bin\c1.exe` against its release's library and C1 build `maxon-bin\.maxon\maxon.exe` against the tree's (it then removes `bin\c1.exe`): `maxon-bin/` compiled by itself, with today's code
generator and runtime even where the seed's are older. It is the one compiler every command of the gate uses, and nothing makes it but
that build through C1: a compiler the seed built alone would carry the release's runtime while every program it builds links the tree's.
The gate's step `compiler through C1` always builds it, and `.\tools\gate.ps1 build`, as every command of the gate that compiles, builds it unless it is already built from `maxon-bin/`, `runtime/`, `stdlib/`
and the seed as they are (`maxon-bin\.maxon\maxon.stamp` records what it was built from), which the recording of the spec tests (`gate specs --record`) and
the regeneration (`gate stdlib`) do first, so that nothing is recorded or regenerated with a compiler of other code; `tools/gate.ps1 build` does nothing when it is
already that build through C1. It finds `runtime/` by walking up from its own executable, so it stays in the tree.

The seed compiles against its own release's library, never the tree's: `tools/gate.ps1` and `tools/gate.sh` build `tools/gate/`, `gate generate` builds `tools/gen/`, and every build of `maxon-bin/` by the seed (the C1 of `gate build`, which the gate's compiler step runs, the chain's C1, `selfab`'s and `selftime`'s C1, and that of `tools/scripts/build-from-seed.sh`, which `tools/scripts/cross-target-gate.sh` runs) runs the copy of the seed staged in `.bootstrap/lib-<tag>-<target>/`, which finds the `runtime/` and `stdlib/` of that release beside it (`compilers.librarySeed`, `compilers.seedFor`; a program's stamp holds the library its compiler finds, `programs.key`). C1 builds C2, and every compiler after it, against the tree's `runtime/` and `stdlib/`, as Go's `cmd/dist` builds toolchain1 with the bootstrap toolchain from the bootstrap's own standard library. So the tree's `runtime/` and `stdlib/` are compiled by the tree's compiler alone, and may use a new row, intrinsic or language form in the commit that adds it: a move of a declaration from a built-in to the library is an ordinary landing, and a table can gain a row that the tree's `runtime/` reads in the same commit as the row. `maxon-bin/`, `tools/gate/` and `tools/gen/` may use only what the seed and its release's library have: a new library API reaches them at the next seed renewal, where the seed's library and the tree's differ in something they use, the code writes both spellings, the seed's under `#if bootstrap(true)` and the tree's under `#else` (a build by a seed is given `--bootstrap`, as Go's `cmd/dist` builds toolchain1 with `-tags=compiler_bootstrap`), and the commit of the new pin deletes the `bootstrap(true)` branches, since a build by the renewed seed compiles them against a library that no longer has the spelling they name; the build's own error names what is missing. A seed whose release staged no library (its staging is its record alone) makes every build by the seed fail, naming the renewal, `.\tools\seed.ps1` (`./tools/seed.sh`); nothing falls back to the tree's library. arm64 Linux, which has no seed, builds the gate with the compiler that `gate suites` is given, against the tree's library.

Every build the gate runs with the seed (`gen/`, the C1 of the compiler, the proof that the seed reproduces itself, `selfab`'s C1), and every build of the scripts with it (`tools/gate.ps1`'s and `tools/gate.sh`'s build of `tools/gate/`, `tools/scripts/build-from-seed.sh`, which `tools/scripts/cross-target-gate.sh` runs), has the build cache off (`MAXON_RUN_CACHE_ROOT=off`, see "Build cache"); a compiler built from the tree keeps it. A tree other than the repository the gate runs in (`selfab`'s worktree of the base revision, `selftime --tree`) is built by the staged copy of the seed in that tree's own `.bootstrap/`, which finds its release's `runtime/` and `stdlib/` by walking up from its own executable: `tools/gate/compilers`' `seedFor` copies the repository's seed, its record and its library's staging there when the tree's `tools/scripts/seed-tag` pins the same release, and otherwise fetches the release the tree pins into it with the tree's own `tools/scripts/fetch-seed.sh`, so a base from before a seed bump is built by its own seed and never against the repository's library.

```powershell
.\maxon-bin\.maxon\maxon.exe execute tests/run/arithmetic.maxon
```

```powershell
.\tools\gate.ps1 check
```

runs every check (see "Tests"). `.\tools\gate.ps1 generate` runs every generator, those of `tools/gen/` (see "Generated code"). Every
command of the repository is a command of the gate written in Maxon, `tools/gate/` (`tools/gate/README.md`), which holds the gate's steps, the
seeds' renewal, the regeneration of `specs/` and of `stdlib/`, the build and the landing: `.\tools\gate.ps1 <command>` on Windows and
`./tools/gate.sh <command>` on Linux and macOS start it (`.\tools\gate.ps1 check|suites|seed|specs|stdlib|build|land|...`), and the other
scripts only call them, so that every host runs the same steps. A script builds `tools/gate/` with the host's seed into `bin\gate.exe`
(`bin/gate`) when the content of what that build reads (the files of `tools/gate/`, `runtime/` and `stdlib/`, and the seed) changed,
which it keeps in `bin\gate.exe.fingerprint` (`bin/gate.fingerprint`; a file written again as it was is no change), and then runs it in the repository's root with
the arguments. Started under a running gate (`MINIMAXON_RUNNING_GATE`, in which every gate names its own executable, after those of
the gates above it, to the programs it starts), a script runs that gate as it is and builds none, since the build would write over
the executable that runs; a path given to `--tree=`,
`--table=` or `--message-file=` is taken from the directory it was started in
(`MINIMAXON_LAUNCH_DIR`), and an absolute one reaches the gate whole however the PowerShell host (`pwsh -File` included) hands it to
`tools/gate.ps1`. When nothing changed, the start costs well under a tenth of a second. The seed's own `build tools/gate` is no
such no-op: with its build cache it still takes a quarter of a second and writes the executable again, which Windows refuses
while another command of the checkout runs it.

Every command of the compiler and of the gate runs at the priority it was started with, and so do the compilers and executables
it starts.

A program that a command of the compiler or of the gate starts and waits for is an attached run, so it and the tree it starts end
when that command ends, however it ends (a gate stopped by hand, a stopped task, Ctrl-C, a hard kill), on every host. A test
program is not left running or suspended behind a stopped runner, and the runners do nothing of their own to bring that about:
it is what every attached run of every program is (`docs/STDLIB_REFERENCE.md`, `Subprocess`).

The runners, `corpus`, `spec-test`, `test`, `selftest` and `fuzz`, and `tools/benchrun/`, build and interpret every program as
`--hash-env` does, so that `MAXON_HASH_SEED` and `MAXON_HASH_TIER` in their environment pin the programs' hash (see "Where it
differs from Maxon"), and a run that finds neither set draws a seed and takes the host's best tier, and hands the pair to every program
it starts (`HashPins.forRun`), the tier being what the program's own target runs where that is not the host's best: a WebAssembly
component, which has no AES rounds, gets `software` (`HashPins.runningOn`). An interpreted program runs under the same pins (`HashPins.interpreted`): the run's seed, and
the tier named, or `software`, the interpreter's one tier, where the run took the host's best. A program of the corpus that fails
is listed with the two variables it ran under, and the command that runs it again under them: `(MAXON_HASH_SEED=… MAXON_HASH_TIER=…;
rerun: MAXON_HASH_SEED=… MAXON_HASH_TIER=… maxon --hash-env execute <file>)`, `maxon --hash-env --sanitize execute <file>` where the
build with `--sanitize` failed (a build flag goes before the command, since `execute` takes the word after it as the program's path), or
`interp` in place of `execute` where the interpreter's run failed; a spec test that fails after its program ran ends its line with the
pair, `MAXON_HASH_SEED=… MAXON_HASH_TIER=…`, whichever of its builds failed.

### Building on Linux

On x64 Linux the compiler is built and gated from `.bootstrap/maxon` (the fetched seed), with a POSIX shell and nothing
from Windows:

```sh
./tools/gate.sh check
```

is the gate (`./tools/gate.sh check`), ending `all checks passed`, and `./tools/gate.sh build` (or `maxon run build`) builds `./maxon-bin/.maxon/maxon`.
`./tools/gate.sh specs <maxon's specs directory>` regenerates `specs/` and writes the same files as on Windows: the
conversion's fixes are made on every target's branches of a test (see "Tests"). `./tools/gate.sh stdlib <maxon's stdlib
directory>` regenerates `stdlib/` the same way. The gate runs every step there that a
Linux host can: the corpus natively for `x64-linux`, and for `arm64-linux` only what is compiled (no emulator is ever used,
so arm64-linux's executables run on CI's native arm64 job alone); and it says of each step it skips that it skips it and why: the `x64-windows` corpus, the fault line
of an x64 Windows program (Windows only), and the fault line of an arm64-linux program. The compiler reads the directory of temporary files
from `TMPDIR`, and uses `/tmp` when that is unset or empty, as maxon does (the gate's step "TMPDIR unset" holds it to that);
the build cache is in maxon's cache root, as on every host (see "Build cache"). A Linux host never renews
the seeds: the renewal runs on x64 Windows, which cross-builds the Linux seed, and every Linux gate holds that seed to
reproducing itself (see `maxon-bin/AGENTS.md`, "Building and testing"). The host's kernel is Linux 5.3 or later (WSL 2's is), which the corpus's runs of child processes need, and it has `/proc` mounted, which each run's reaper is started through.

A test that starts a program of
its system names the host's with `#if os(...)`, as maxon's spec tests do: its shell is `cmd.exe /c` on Windows and `sh -c`
elsewhere, so the same test runs on each host and none starts a Windows program on Linux.

On a Windows machine the Linux gate is checked in WSL as a native Linux host would run it: in a clone on WSL's own file
system (under `~`, not `/mnt/c`), with
WSL's interop with Windows off for the run, so that no Windows program can be started from Linux, and no Windows directory
on `PATH`:

```sh
echo 0 | sudo tee /proc/sys/fs/binfmt_misc/WSLInterop
PATH=$(printf %s "$PATH" | tr : '\n' | grep -v '^/mnt/' | paste -sd:) ./tools/gate.sh check
echo 1 | sudo tee /proc/sys/fs/binfmt_misc/WSLInterop
```

With interop on, a Linux program that starts `cmd.exe` works under WSL and fails on any other Linux, which the gate would
then miss.

### Building on macOS

On an arm64 Mac the compiler is built and gated from `.bootstrap/maxon` (the fetched seed) in the same way, with nothing
else: `./tools/gate.sh check` is the gate, ending `all checks passed`, and `./tools/gate.sh build` (or `maxon run build`) builds `./maxon-bin/.maxon/maxon`. The native
lanes run the `arm64-macos` corpus (with `--verify-ir`, as every corpus is compiled) and its reruns, which no other host's gate
runs: the Mac's gate and CI's macOS jobs hold that target's executables. The gate says of each step it skips that it skips it and why: the
`x64-windows`, `x64-linux` and `arm64-linux` selftest, corpus and reruns, which macOS has no way to run, and the fault lines of
those three targets' programs; the debugger's sessions run on the Mac. `selftest` runs the tests that build and run a program on the host
with the arm64 test runtime (`arm64RuntimeUnit`); the machine IR's tests of hand-written x64 functions are linked into an
x64 Linux executable and not run. The compiler reads the directory of temporary files from `TMPDIR`, or `/tmp` when that is
unset or empty, and keeps its build cache in maxon's cache root as macOS has it (see "Build cache"); a Mac never renews the seeds, and its gate holds the macOS one to reproducing itself (see `maxon-bin/AGENTS.md`, "Building and testing").

### Continuous integration

`.github/workflows/ci.yml` runs on every push to `main`, `cloud/**` and `release/**`, on every pull request and on demand, in the
jobs `lanes`, `scripts`, `gate-main`, `gate-parts`, `fresh-clone`, `cross-built-compiler`, `cross-built-lanes` and `verdict`. `main` batches, as the maxon repository's CI does: a run that has started always finishes and a push replaces only the run that is
waiting, so a run covers every commit since the last decided one (below) and its summary names them (as does the issue a red run opens); on any other
branch a newer push replaces the older run.

**The table decides every lane.** Which target a lane runs, on which runner, in which jobs of the gate and with which flags is its row of
`tools/scripts/targets/targets.tsv` (the columns and the roles are in `docs/RELEASING.md`, "Targets are rows of `targets.tsv`"), and no workflow spells a target or a runner except
`runs-on:` followed by the runner of the row with the role `services`, the one runner a workflow may spell, since no job can read the table before a runner takes it. The repository-fact test
`targets-table-no-workflow-or-installer-spells-a-target-or-runner` in `tests/servers/cli` holds the workflows to that, and holds every role a workflow names to a row that has it and every role a row has to a reader.
The job `lanes` (on the services runner) reads the table through `tools/scripts/targets/matrix.sh` and emits two matrices of the rows with the role `gate`:
`matrix.sh json --columns target,runner,roles --with part=main native roles=gate`, one entry for each lane, and the same with `--each part=gate-parts` in place of `--with part=main`, one entry for each item of a lane's `gate-parts` cell;
and a third, for the row with the role `cross-built-compiler`, of both of those joined in one list (`crossbuilt`).
A job that is no target's lane (`lanes`, `scripts`, `cross-built-compiler`, `verdict`) runs on the services runner, and a job that is one has `runs-on: ${{ matrix.runner }}`; a step that depends on a role tests it with
`contains(format(',{0},', matrix.roles), ',<role>,')`, never by a runner's name. A lane's name in a run is its job's key followed by the matrix's values in parentheses.
`tools/gate` reads the same table through `matrix.sh`, which it runs once for each gate process (`hosts.bashProgram()`): the list of targets, and which target has no seed and runs a cross-built compiler, the row with the role `cross-built-compiler`.

The gate of each `gate` row is split in jobs that run at once, each a part of the gate (`--part=` of `gate check` and of `gate suites`, `partFlag` in `tools/gate/suites`). A command that runs several parts
joins them with `+`, as `--part=fuzz+cross`, and a comma is refused. The parts together are the whole gate, each lane in exactly one, and a test of `tools/gate/suites` holds that, for every row with the role `gate` or `cross-built-compiler`, `main` and the items of its `gate-parts` cell cover every part that every lane runs (`everyLaneParts`) once; the part `wasm` is run by the jobs of one row alone, which a second test holds.
The parts, and the lanes of the suites that each holds (`lanePart` in `tools/gate/suites` is the one table that places every lane; a lane it does not name is a panic, never `main` by default, so a lane that is added is placed on purpose):

| part | lanes | what they run |
|---|---|---|
| `main` | `checks`, `servers`, `builds`, `debug-info` | the generators, the compiler's own suites and tests, what is compiled and not run, the debug info, and, as on every host with a seed, the proof that the host's seed reproduces itself |
| `fuzz` | `fuzz` | the `fuzz` steps, one for each lane of the generator |
| `cross` | `cross`, `library` | the compiles of the corpus and of every unit of the table of every target ("Tests") for the targets the host does not run, and the library carried through code generation for every target |
| `specs` | `specs` | the spec tests on the host: every test, and the errors-only step that shares no results (`specs unshared`) |
| `run` | `native`, `native-behaviours`, and `<t>` and `<t>-behaviours` for each other target `<t>` whose executables the host runs | the corpus and the behaviours reruns on the host, and on the other targets under WSL or on the Mac |
| `wasm` | `wasm` | the whole corpus compiled for `wasm32-wasi`, and none run (`corpus compiles for wasm32-wasi`: `corpus --compile-only --target=wasm32-wasi --verify-ir`, which leaves out a case that lists `wasm32-wasi` in its `// unsupported-targets:`, so the compile is what keeps each such marker true: a case whose compile fails there is a defect of the target until it is marked for a facility the target lacks); the spec tests compiled for `wasm32-wasi` and run by the vendored `wasmtime` (`tools/scripts/fetch-vendor.sh wasmtime`, which the step runs first and which does nothing where `vendor/wasmtime` has the pinned version), held to the target's own list `specs/passed.wasm32-wasi.txt` (`spec-test specs --target=wasm32-wasi --require-passed`). Only `x64-linux`'s row gives its jobs this part; the lane is for a host that runs the vendored wasmtime, which every native target does, and the steps of a run of no part include it |

The job `gate-main` runs `gate check --part=main` on each lane (`./tools/gate.sh`, or `.\tools\gate.ps1` on Windows). The job `gate-parts` runs `gate check --part=<item>` for each item of each lane's `gate-parts` cell, one job each:
`x64-linux` (`fuzz,cross,specs,run,wasm`) has five, `fuzz`, `cross`, `specs`, `run` and `wasm`; `arm64-macos` and `x64-windows` (`fuzz+cross,specs,run`) have three, one that runs `fuzz` and `cross`, one that runs `specs` and one that runs `run`. A part other than `main` leaves out the steps before the suites (the generators and the library's
regeneration), names each step it leaves out, and builds the compiler through C1. In `run` the behaviours begin when the other lanes of the part have ended, as in the whole gate.
The row with no seed, `arm64-linux` (`fuzz+cross,specs,run`), has the same cell as `arm64-macos` and its jobs `cross-built-lanes` run `gate suites --part=<item>` and `--part=main` on the compiler that another job cross-built, which has no step before the suites and no build (below): its `main` holds `checks`, `servers` and `debug-info`, its `fuzz+cross` the `fuzz` lane and `library`, its `specs` `specs`, and its `run` `native` and `native-behaviours`.

**One cap for every gate job.** The job `lanes` writes the cap once (`cap=` in its step) into every matrix as `matrix.cap`; each gate job's `timeout-minutes` is `${{ fromJSON(matrix.cap) }}` and its `gate check` or `gate suites` gets `--cap-minutes=${{ matrix.cap }}`. The cap is 40 minutes.
A run that is given `--cap-minutes=<n>` (a positive whole number, or it is refused) prints, after the table's "lanes and phases", one line: the part's wall time against its job's cap and its budget, three quarters of the cap. A run without the flag prints no such line.
When the wall time passes the budget the run adds `::warning title=gate budget::`, which GitHub shows on the run, naming the part, its wall time and cap, its lanes by wall time, and the fix: give the longest lane a part of its own, by `lanePart`, `allParts` and the `gate-parts` cells of `targets.tsv`.
It is a warning and no failure, since a wall time belongs to the runner as much as to the change. The escalation, in order: move a lane to a part of its own; when one lane alone passes half the budget, run it in shards by index; run the lanes of a job at once only where the measured bounds of its lanes sum to at most three quarters of the job's wall time.
The wall time of a part on CI, as the gate prints it, is about: `main` 14 minutes on `x64-linux`, 16 on `x64-windows` and 20 on `arm64-macos`; `specs` 10, 11 and 18; `run` 24, 17 and 28; `fuzz+cross` 16 on `x64-windows` and 19 on `arm64-macos`; and on `x64-linux` `fuzz` 3 and `cross` 10; on `arm64-linux`, `main` 10, `fuzz+cross` 5, `specs` 9 and `run` 18. A job takes about a minute more for its checkout and its build of the compiler.

A row with the role `host-only-gate` (`x64-windows`) makes its gate jobs pass `--host-only`, since its runner has no WSL distribution or Mac: the gate then runs the lanes of x64 Windows alone. `--host-only` is a flag of the gate, not a second list of steps: the lanes of the other
targets' executables (`x64-linux`'s corpus and behaviours under WSL, `arm64-macos`'s on the Mac) are left out, and the run
names every step it leaves out, as `corpus on x64-linux: skipped on this host, --host-only: ...`, where a Windows machine without WSL
fails those steps. The compiles for the other targets (`compiles for x64-linux` and the like) still run, in the cross part.
Every Windows gate job runs with `MAXON_WER=on` and Windows Error Reporting's `LocalDumps` set to a directory of the job's, so a
program that an exception ends past the runtime's fault handlers, with no line on standard error, leaves a minidump there, which
a failed job uploads as its artifact `crash-dumps-<job>-<index>`.

Each job of the gate first sets its host up by the runner's OS. On Windows it turns git's line-ending conversion off, which the runner's git does on, and asks for long paths; the runner's Defender has real-time
protection off, so nothing scans the executables the gate builds. On macOS it authorizes the developer tools (`DevToolsSecurity -enable`), which a test that samples its child needs.
Before its gate, `gate-main` installs the Node version `vscode-extension/.node-version` names and runs `npm ci` in `vscode-extension/`, which
the gate's step `driver tasks` needs for the extension's tasks, and runs `tools/scripts/test-archive.sh` (on Windows with Git for Windows' bash, `tools/scripts/git-bash.ps1`), which packs and unpacks every archive format and
fetches a seed from a local directory with `zip` and `unzip` shadowed by commands that fail: a cold seed fetch may need no tool a host can lack. After its gate, a `gate-main` job whose lane has the role `vscode-suite` runs the VS Code extension's
end-to-end suite (`npm test` in `vscode-extension/`, over the same `node_modules/`, under `xvfb-run -a` on Linux, where `npm run package` then packages the `.vsix`); the step sets `MAXON_E2E_COMPILER` to
the compiler the lane's gate built, and runs after a failed gate too.

The job `fresh-clone` is the flow a developer follows, one job for each lane of `gate-main` (the rows with the role `gate`, the hosts
that have a seed): it installs the release that `tools/scripts/release-tag` names with the repository's own `website/public/install.sh` or `install.ps1` into a
directory of the runner's, checks the commit out with no git setting of its own, and runs `maxon run build` at the root in an
environment that holds what a developer's has and no more. On Linux and macOS that is `env -i` with `HOME` and a `PATH` of the
release and the system's directories, ahead of them a `gh` that fails; on Windows a `PATH` of the release, the Windows directories,
Windows PowerShell's and Git's `cmd\` (git, and no bash), with `GH_TOKEN` and `GITHUB_TOKEN` removed. The job then requires the
compiler's stamp to start `built c1`, and has that compiler build `examples/hello.maxon` and run it, printing `Hello, world!`. No
job's environment holds a token for the seed: every fetch is from the release's public URL.

The proof of the seed, in which the seed builds C1, C1 builds C2 and C2 a C3 that is the same bytes, takes about 16 seconds and is what proves a renewed seed on
its platform: each lane with the role `gate` holds its own seed to it (`x64-linux` the Linux seed, `arm64-macos` the macOS seed and `x64-windows` the Windows seed), and
the lane with no seed has none to hold.

**The lane with no seed.** The row with the role `cross-built-compiler` (`arm64-linux`) has no seed. The job `cross-built-compiler`, the workflow `.github/workflows/cross-built-compiler.yml` (which `nightly-fuzz.yml` calls too), runs on the
services runner, builds the compiler through C1 (`./tools/gate.sh build`), has it build itself for that row's target, and keeps that executable as the artifact `cross-built-compiler` (`matrix.sh list target native roles=cross-built-compiler` must name exactly one target);
it does not wait for the gate, since the workflow fails if the gate does. The job `cross-built-lanes` (one for each part of the row, on the row's runner, GitHub's native arm64 Linux runner) starts when it has ended, and runs that compiler natively, downloaded as `bin/maxon`, with
`./tools/gate.sh suites bin/maxon --part=<part> --cap-minutes=<n>`, which builds `tools/gate/` with that compiler: arm64 Linux has no seed, so `gate check`, `build`, `compiler` and every other command but `suites` refuse there,
and `suites` runs the lanes in `crossBuiltLanes` (`checks`, `fuzz`, `library` (the steps `stdlib compiles for <target>`: `check stdlib --tests --codegen` for every target), `debug-info`, `specs`, `native` and `native-behaviours`: the compiler's own suites and fuzz, the debug info, every spec test
(`spec-test specs --require-passed`, held to the unscoped rows of `specs/passed.txt`, as a host that does not record is; see "Tests"), and the corpus and the
behaviours reruns for `arm64-linux` with `--verify-ir`), each step the same as on every other host, and the `debug-info` lane, the one that runs the fault line of an `arm64-linux` program.
The cross-built compiler is a native `arm64-linux` program there, so every lane that runs what it builds is that job's; it leaves out only what is compiled and not run (`builds` and `cross`), the
cross-building host's work. No host uses an emulator. The
compiler finds `runtime/` and `stdlib/` by walking up from its executable, which sits in `bin/` of that job's checkout.

The job `scripts` runs the tests of the scripts that run once, whatever the lanes: `test-seed-slot.sh`, `test-install-scripts.sh` (`install.sh` on this Ubuntu job; `install.ps1` runs it on the Windows lane's job `gate-main`, under Windows PowerShell and PowerShell 7), `test-ci-verdict.sh`, `test-workflows.sh`, `test-matrix.sh` (the selection and the options of `matrix.sh`: `--columns`, `--with` and `--each`) and the bench helper's.
A job fails on the step that fails, with the gate's own output.

A run's verdict is not GitHub's conclusion of it. Every workflow but `ci-rerun.yml` (below) ends in the job `verdict`, the same
lines in each: it runs last whatever ran before it (`if: always()`, `needs:` every other job, on the services runner), reads the record
of each job of the attempt (`tools/scripts/ci-verdict.sh report`) and writes the verdict as one annotation on the run. The verdict is:

- **red** (`failure`) when a lane failed, timed out, or was cancelled after a runner took it: the annotation `Red` names those lanes;
- **undecided** when the only gaps are lanes GitHub never gave a runner: a job cancelled with no runner and no step. Its arm64
  macOS pool gives up on a job it could not place after about fifteen minutes, and GitHub's conclusion counts that run as failed.
  The annotation `Never placed` names the lanes and the re-run that is due, or why none follows;
- **green** (`success`) otherwise.

The job `verdict` exits 0 whatever the verdict, since the lanes' own conclusions already make the run red. While it runs it is no
lane of its own attempt; once it has ended it is one like any other, so a run whose job `verdict` GitHub never placed is undecided.
In `ci.yml` the job also publishes the verdict as the commit status `ci/main-verdict` on the run's commit (`publish`, which is
`report` and the status), but not for a pull request's run, which tests a merge rather than the commit; that status and the issue
of a red main (below) are `ci.yml`'s alone. A workflow that only another calls (`cross-built-compiler.yml`, `on: workflow_call`) runs
inside its caller's run, and has neither the job nor a place in `ci-rerun.yml`'s list.

The job `verdict` also weighs each lane that ran on a runner against its job's `timeout-minutes`, or GitHub's 360 when the job
has none. It reads the limits from the run's workflow file and each file that one calls, which its sparse checkout holds, and maps
a lane to its job by the job's key or `name:`, that name followed by a matrix's values in parentheses, or `<caller> / <job>` for a
job of a called workflow. A lane that GitHub skipped or never placed is not weighed. The log and the run's summary get a table of
each lane's time, limit and share of it, and a lane over 75% of its limit gets the warning `Near its time limit`. A lane that maps
to no single job gets an error annotation naming it. Neither changes the verdict: a runner's speed is no property of the program.
On `main`, `ci.yml`'s job opens the issue "A CI lane is near its time limit" when a lane is over that share and no such issue is
open, naming the lanes, their times and limits and the commits the run covers. Nothing closes it automatically: the commit that
restores the margin does.

`tools/scripts/test-workflows.sh`, in the job `scripts`, holds every workflow to this. It reads them through
`tools/scripts/lib/workflow-facts.sh`, the reader the job `verdict` weighs the lanes by, and fails when a workflow lacks the job
`verdict` or has another shape of it, when one is missing from `ci-rerun.yml`'s list, when a second `workflow_run` workflow
appears, when an action is pinned at two versions (every workflow pins `actions/checkout@v5`, `actions/upload-artifact@v6` and
`actions/download-artifact@v7`, the Node 24 releases), when an `upload-artifact` step does not overwrite, as a re-run of its job
meets the artifact its first attempt kept, and when a lane of a run could not be mapped to its one job: a job whose `name:` is
an expression, or whose `timeout-minutes:` is not a number, or a name that another job's lanes begin with.

An undecided verdict is `pending` while `.github/workflows/ci-rerun.yml` will still re-run its lanes, and `error` once it will not.
`ci-rerun.yml` starts when a run of any other workflow ends (`workflow_run`, whose list names each), and re-runs the failed jobs of
an attempt whose verdict is undecided: for a run of this repository's own commits, whatever the event (a push to any branch, a
schedule, `workflow_dispatch`, a release, a pull request from a branch of this repository), and never for a fork's; at most three
times, so the fourth attempt is final; and never while a newer run of the branch or a newer attempt exists, since a re-run joins
the branch's concurrency group and would replace that run. A scheduled night that a newer night follows is therefore reported as
never placed, not re-run. `ci-rerun.yml` has no job `verdict`: nothing re-runs it, and its own failure is the red signal. It
decides by the same script as the verdict, so a `pending` verdict is one a re-run follows; a newer run that appears between the
two leaves `ci/main-verdict` `pending`, and `ci-green.sh` asks the script again once the run has ended. An attempt cancelled
before GitHub created any of its jobs is **unstarted**: it is a run that its concurrency group replaced while it waited, on
`main` a run that a newer push replaced, or a re-run replaced the same way, which ran nothing, the job `verdict` included, so it
reports nothing. It gives no verdict and has nothing to re-run: `ci-rerun.yml` ends without a
re-run, and the script reads its state as `error`, since the run that replaced it decides. An attempt with no lane that was
not cancelled is refused, and fails the workflow that asked.

Undecided is never green and never red. Every reader of the verdict maps `success` to green, `failure` to red and any other state
to undecided: the focused gate's note of main's CI, the release's `tools/scripts/ci-green.sh` and `release-preflight.sh`, and
the issue of a red main, which a red verdict on `main` opens and a green one closes. A reader that
looks for main's last decided verdict passes over an undecided commit, and the next decided run covers its commits. `ci-green.sh`
waits on `pending` and fails at once on `error`, which re-running the failed jobs or pushing again settles.

`.github/workflows/nightly-fuzz.yml` runs `fuzz --native`, `fuzz --waits` and `fuzz --ownership --native --sanitize` every night, and on demand over a range given as `start` and `count`, on
every lane whose row of `tools/scripts/targets/targets.tsv` has the role `nightly-fuzz` (`arm64-macos` and `arm64-linux`). By default a night runs 20,000 seeds from the days since 2026-01-01 times 20,000, so no two nights
run the same seeds, and each mode runs the whole range. Its `prepare` job (on the services runner) decides the range, which it prints in its log and summary, from the day
GitHub created the run rather than the clock's, so that a re-run after midnight UTC fuzzes the same seeds, and reads those lanes from the table; its `cross-built-compiler`
job builds the compiler of the lane with no seed by `cross-built-compiler.yml`, as `ci.yml` does. Then the matrix jobs `fuzz` (the native mode), `fuzz-waits` (the waits mode) and `fuzz-ownership` (the ownership mode, each seed's executable built with `--sanitize`), each one job for each of those lanes, take each lane's compiler
through the composite action `.github/actions/nightly-fuzz-compiler`: the lane
with the role `cross-built-compiler` downloads the cross-built one into the place the others build theirs, and every other lane builds its own from the seed
(`./tools/gate.sh build`). The action then builds `tools/fuzzshards/`
with it, and the job runs `bin/fuzzshards maxon-bin/.maxon/maxon <start> <count> <the mode's flags>` over the same seeds. The modes are jobs of their own, since a night of the native one fills most of a job's bound and a job's name and `timeout-minutes` are fixed text
(`tools/scripts/test-workflows.sh`): the native job's bound is 120 minutes, the waits job's 180 and the ownership job's 240, each with a bound on its fuzz step a little under it, so that a night that runs long ends the step as a failure that keeps its summary and artifact. The program splits the range into one
`fuzz --seed=S --count=M --keep=DIR` process per core (`FUZZ_SHARDS`, `FUZZ_OUT`) and waits for all of them. It fails when one
does, and names the lowest failing seed and the command that reproduces it in the step's summary, headed by the flags of its run. The job keeps the failing
programs as an artifact, `fuzz-native-failures-<target>`, `fuzz-waits-failures-<target>` or `fuzz-ownership-failures-<target>`. The workflow reads the repository and writes nothing to it, and it runs the same locally, as in
`maxon build tools/fuzzshards --output=bin/fuzzshards` and `FUZZ_SHARDS=2 bin/fuzzshards maxon-bin/.maxon/maxon 1 100 --native`.


### The spec tests

`specs/` is edited by hand, as any test is: a test, its `<!-- manual: reason -->` line, and its expected blocks are written in the spec
file itself, and a language change that makes a listed test wrong edits that test in its file, never `specs/passed.txt`. No step of the
gate converts or rewrites a spec file. A case is left out of a run by its target (`<!-- unsupported-targets: ... -->`), its host
(`<!-- host: ... -->`), its flags (`<!-- network: live -->`) or `manual`, and never by a skip line: the runner reads a
`<!-- skip: ... -->` line only for a case that waits on a filed issue, whose reason names it as `maxon-lang/maxon#N` (`namesFiledIssue`); any other skip line,
and any comment line or block the runner does not read, is a refusal of the file (`specs/README.md`, SPECS.md). The format is maxon's
own: `<!-- test: name -->` (the name must be non-empty, and a spec file's name cannot contain `: `, the key separator) and the fenced
blocks ```` ```maxon ````, ```` ```exitcode ````, ```` ```stdout ````, ```` ```stderr ```` and ```` ```maxoncstderr ````, read through the library's
`MarkdownDocument.scan`, as the spec runner does. `maxon fix <spec file>` applies the fixes that minimaxon's language differences name (a `try`, a
cast, `.clone()`, `consumes`, `match consumes`, `mutates`, `mutates self`, `var`, `borrowed` on a result that a requirement lends, the
bound `where T implements Copyable` or `Droppable` that a generic body needs, written in the function's header, the module written
before a bare name that means one declaration of another module, as `qualify` writes it, for every such name of a test of several
directories before its first check, whatever error the test expects) to every test that runs a program. A test that expects
maxon's run-time trap where the fix would add a `try` is left as it is and named in the output (`left`), since the fix turns the trap into the
panic of a `try`; a test that expects a compile error and is first refused under another code by a fixable language difference
(arithmetic that needs a `try`, an integer cast, a clone, a copy of a slice's view, `.toArray()`, `mutates`, `var`, a bare name of
another module) gets the fixes of the errors that are not the expected one, round by round, until the first error is the expected one,
and its `maxoncstderr` block rewritten to the fixed program's diagnostics where they list its codes in order, since the fixes move text;
if that is never reached, the test keeps its text and fails, and the output names the code left; a program that checks clean after the
fixes gets the fixes, and the test fails for the diagnostic that minimaxon lacks. `fix` over spec files fixes each test on the lanes of
a parallel loop, on every core, as the runner runs them (`maxon-bin/driver/fixrun.maxon`); each check adds the test to a copy of the
library checked once for its target, and the results are taken in in the order of the tests, so the files written and the lines printed
are those of one test after another. `gate specs --record` records `specs/passed.txt` (see "Tests").

### Tests

`.\tools\gate.ps1 check` on Windows and `./tools/gate.sh check` on Linux and macOS are the gate, all `.\tools\gate.ps1 check`, whose step list
is the one every host runs; a step a host cannot run is skipped with a line that says so and why (see "Building on Linux"
and "Building on macOS"). In
order, it has the host's seed build `maxon-bin\.maxon\maxon.exe`
(`maxon-bin/.maxon/maxon` on Linux and macOS); runs the generators (`tools/gen/` built by the seed) and fails if a generated file
(`*_gen.*`) changed; and then runs the
suites on it (`.\tools\gate.ps1 suites`), which run, with the compiler: `selftest`, `check runtime` and `check stdlib` for the host's target and each target whose executables it runs (the others' are units of the table below), `maxon test stdlib` (the step `stdlib's tests`: every module's files of tests, each compiled in its module with the whole library, `test` of a path in the library rooting it at the library, CLI_REFERENCE.md, "Which project a path is in"), `check maxon-bin --tests` (the compiler's own source and its files of tests under the rules it has just been given), the lint of each tree that a step compiles (the table of trees, below), `check` of each driver file below the checkout but in `tests/` (the step `driver files`: `maxon.maxtasks`, and the project files of the gate and the generators, which only the seed otherwise compiles) and `lint` of each but `maxon.maxtasks`, which only the installed release compiles, against its own library (the step `lint driver files`), `lint` of each support file of the corpus (the step `lint support files`), then each of the driver files run (the step `driver tasks`, `tools/gate/suites/drivertasks.maxon`: every task of each `.maxtasks` file, as `maxon run` lists them, and every target of each `.maxproj` file, run by the compiler under test, all in one copy of the repository at `bin/driver-tasks`, which every run replaces: the files that `git ls-files --cached --others --exclude-standard` lists of the checkout (a commit of the working tree: what git ignores is not in it, and a tracked file the working tree no longer holds is left out; a tree that is no git working tree fails the step) among its own files and those of the source trees and `vscode-extension/`, with the seed staged once as the gate stages it for another tree. The copy is at the same place on every run, so its builds meet the build cache's entries of the run before. Each is held to a proof of what it makes: `build` to a compiler whose stamp says the chain built it, `build-extension` to the extension's package, `extension.vsix` in `vscode-extension/`, `install-extension` to its own package and to the extension installed, by the VS Code that the extension's end-to-end suite runs, into the copy, and a target to the program its build names. A task's proof is absent from the copy before the task runs, or the step fails naming it, and is taken out of the copy once it has held, so that no task is proven by what another made. A task held to no proof fails the step. The step prints `driver tasks: copy <t> s` and a line `driver tasks: <file> <task or target> <t> s` for each entry (`build` for a project file that declares one target); a failing run fails the step naming the file, the task or target, the command and its output, and keeps the copy and names it, until the next command of the gate that takes the machine's lock cleans `bin/`; a pass removes it; a host with no seed skips the step. That VS Code is one copy of each version for the user, outside every checkout (`vscode-extension/scripts/vscodeCache.js`; `vscode-extension/src/test/README.md` names the directory of each system), which `vscode-extension/scripts/vscode-cli.js` downloads where the cache does not hold it, in a directory of its own that it renames into place; the step ends a download that has not finished within 5 minutes and fails, and running that script by hand, which takes no lock and has no deadline, completes it), `fmt --check maxon-bin runtime tests stdlib docs`, the programs of `tools/` and `tools/scripts`, `examples` and `bench` (the Maxon blocks of the documents included), the samples of the documents (below), the ladder of generated programs built and linted at growing sizes (`compile grows linearly`, "The compile grows linearly with the program" below), `maxon test tests/servers` (the step `server tests`: the corpus of the compiler's servers, a project of its own whose cases start the compiler that runs them as a server, `maxon lsp` (`TestCompiler`), and speak to it over its standard streams, or run a command of it and read what it prints (`tests/servers/cli`), on every host, arm64 Linux included), `rewrite --single-line-if --check maxon-bin runtime stdlib` (no block if is left that the single-line form says the same), the duplication ledger (below), the waits ledger (below), the corpus (`corpus --verify-ir`, with no standard
input, every program compiled with the selection and the allocation of its functions held to their invariants, for every target: about five seconds on a corpus of a minute and a half), the programs that schedule behaviours again under one, two and four workers (`corpus --behaviours --worker-counts=`, one compile for the
counts; `behaviourWorkers` in `tools/gate/suites` names them), the same corpus and the same reruns for the `x64-linux` target (`corpus --target=x64-linux --verify-ir`, the
executables run under WSL, to which `MAXON_MAX_PROCS` is passed by `WSLENV`; a machine with no WSL or no distribution fails these
steps with what it lacks, and never skips them), and, on an arm64 Linux host alone, the corpus of `arm64-linux` (`corpus --verify-ir`, every program compiled with arm64's selection and allocation
held to their invariants, the same as CI's native job runs; an x64 host only compiles it), every program of `tests/bench/` compiled, and none run, with `--verify-ir` for each of the four native targets (`corpus tests/bench --target=<target> --verify-ir --compile-only`), every program of `examples/` and `bench/` carried through code generation, and none run, for each of the four native targets (`examples and benchmarks`, `check <program> --codegen --verify-ir --target=<target>`: a directory that holds a `main.maxon` is one program, a benchmark compared with Go is compiled with `bench/common/BenchProgram.maxon` beside it in a directory of their own, as `tools/scripts/bench_common.py` stages them, and a directory with a `.maxonignore` is left out), every Maxon program under `tools/scripts/` built, and none run, by the compiler of the run (`script programs`: `tools/scripts/script-programs.sh build` and `tools/scripts/multicore-stress/compile-all.sh build`, which hold which directories are programs and which preludes each program of `multicore-stress/` is compiled with, and take the compiler as `MAXON`; the step `lint tools/scripts` runs the same two scripts with `lint`, each program staged as it is built), the compiler's own source
built, and not run, for `arm64-linux` and `arm64-macos` (`build maxon-bin --target=<target> --verify-ir` with `MAXON_RUN_CACHE_ROOT=off`), the corpus and every unit of the table of every target (below) but the library compiled, and none run, for each target whose executables the host does not run (`compiles for <target>`: `arm64-linux` and `arm64-macos` on Windows and x64 Linux, `x64-windows` on x64 Linux and the Mac, `x64-linux` on the Mac and in a `--host-only` run; `corpus --compile-only --target=<target> --verify-ir`: a compiler panic fails it), every function of the standard library and of its files of tests, and every instance of a generic that they make, carried through code generation for every target, whether or not a program calls it, as maxon's `check-stdlib` does (`stdlib compiles for <target>`, `check stdlib --tests --codegen --verify-ir --target=<target>`, under a second a target: a program compiles only what it reaches, and the library's tests run only on their host, so a library function that none reaches, or a branch of the library or of its tests that only another target compiles, would otherwise never meet the back end), and every spec test compiled, and none run, for the one foreign target that `specsCompiledFor` in `tools/gate/suites` names for the host, the one no other lane runs them for (`x64-windows` on the Mac, none on Windows or Linux, since the Mac's gate and CI run `arm64-macos`'s spec tests natively on every push; `spec-test specs --compile-only --target=<target>`: a spec test must compile as its blocks say wherever the host's compile of it does), the build cache (a project whose main inlines a leaf of the module it names, built cold, warm and after
an edit of the leaf that the order mispredicts, on every worker and on one, each executable held to the uncached build of the same
source, and `--verify-cache`), the debug info (programs built for each target and `maxon-bin` for x64 Windows with and without `--no-debug-info`, each executable the same and every span verified, and a stack overflow's `rip=` and `diag_base=` symbolized to its line on x64 Windows, x64 Linux, arm64 macOS and, on CI's native arm64 job, arm64 Linux; see "Debug info"), every spec test (`spec-test specs --sanitize --require-passed`, which fails when a test that `specs/passed.txt` lists does not pass,
counts the new passes, and runs each test that passes under the interpreter too, for a proven access out of range alone), the tests that expect a compile error again on a library of their own each (`specs unshared`: `spec-test specs --require-passed --no-shared-library --only-errors`, see below), `fuzz` (300 generated programs, each one the checker accepts run clean under the interpreter), and `fuzz --proofs --native` (180 programs that aim at the range analysis's proofs, run under the interpreter and as executables), `fuzz --services --count=200` (200 send graphs of up to four services under the oracles of backpressure), `fuzz --waits --count=200` (200 programs of the waits lane, run under the interpreter alone) and `fuzz --concurrent --native --count=40` (40 programs of parallel loops, lends and services, each under six schedules and natively). It stops at the
first step that fails. A run whose parts include `main` ends with the step `compiler reproduces itself`: the host's seed builds
C1 of the tree, C1 builds C2 and C2 builds C3, which must be byte-identical to C2 (about 8 seconds on a desktop). It runs on
every gate rather than only after a renewal, and is how CI proves each platform's seed (`maxon-bin/AGENTS.md`, "Building and testing").
`--host-only` (`tools/gate.ps1 check --host-only`, CI's Windows job) is the gate of a host that cannot run the other targets' executables: it runs the lanes of the host's
own target (`ownLanes` in `tools/gate/suites`), names each step of the other lanes that it leaves out, compiles for the other targets as the hosts that do not run
them do, and ends, as every gate does, with the proof that the seed reproduces itself.

**Where a test starts.** `maxon test` starts each test process in the source directory of its file of tests (the module's
directory), whatever directory the command was run from, as Go's `go test` runs a test binary in its package's directory. A test that
reads its tree spells each path from its own directory (`".."` for the parent module, `"../../tests/..."` from a module two
directories below the checkout's root), so the run reads the same files from the checkout root and from any directory below it. A
test below `tests/servers` that needs the checkout's root takes it from `checkoutRoot()` (`tests/servers/harness/Checkout.maxon`),
the one walk-up from the project's scratch directory to the checkout.

**The units compiled for every target** (`targetUnits` in `tools/gate/suites/targetunits.maxon`) are one table of the parts of the
tree that a `#if os` branch can sit in, each a directory and the command that compiles it for a target and runs nothing: `maxon-bin`
(`selftest --compile-only --verify-ir`: x64's allocator once panicked on a file of tests that arm64 compiled), `runtime` (`check
runtime`), `stdlib` (`check stdlib --tests --codegen --verify-ir`, its files of tests with it), the tools by the names the host's steps use (`tools/gate`, `tools/gen`,
`tools/convert`, `tools/fuzzshards`, `tools/benchrun`), and every project of tests of its own below
`tests/` (a directory that holds a project file, `tests/servers` among them, outside `tests/modules/`, whose projects are cases of the
corpus), which is found and never named, so a new one needs no row. A tool or a project of tests is compiled as `test <dir>
--compile-only` when it holds a `.maxtest` file and as `check <dir> --codegen --verify-ir` when it holds none. The full gate's
`compiles for <target>` compiles the corpus and every unit but the library for each target whose executables the host does not run,
and `stdlib compiles for <target>` the library for every target, so none meets another target first on a host of it. Gate tests hold the table: every tracked `.maxtest` file belongs to a unit or to a case of
`tests/modules/`, a project of tests of its own is found and one of the corpus is not, each unit is compiled as its tests or as
its program, and every unit that holds a file of tests compiles its files of tests for the target.

**The samples of the documents** (the step `samples`, `tools/gate/suites/samples.maxon`) hold every Maxon code block of `docs/*.md` to
the compiler, so that a page of the website, which is made from these documents, never teaches what the compiler refuses. Each block
fenced ` ```maxon ` is a program of its own, written to a scratch directory and checked with `check` (all of them at once, in a
`parallel` loop: about five seconds for some four hundred blocks): a block with no line that begins `function main(` has an empty
`main` added after it, so a block of declarations alone is checked as written, and a block with a line that begins `test '` is a file of
tests, checked with `check --tests` beside a `main`. Two markers, the word after the language on the fence, leave a block out:
` ```maxon fragment ` is a block that is not a whole program (statements out of their function, a declaration cut short with `...`,
several files in one block), and ` ```maxon error ` shows code the compiler refuses, with the error it gives in a comment or in the
prose. Any other word there stops the step, so that a misspelt marker never hides a sample, and a block of another language
(` ```text `, ` ```bash `) is not Maxon. A block that teaches by a program is written as one and checked; a marker is for a block
that cannot be. The site highlights a marked block as Maxon, since its language is the fence's first word. The step fails naming the
document and the line of the fence of each block the compiler refused, with the compiler's errors, whose lines count from the line
after the fence. The blocks are those that the library's `MarkdownDocument.scan` finds, as the formatter and the spec runner read them
(a block in a list item has the fence's indent taken off each of its lines), and the step refuses a document with a block that no
line closes, or one that holds a fence with a tag that would close it, naming the document and the line, since either way the block's
extent is not what its author meant.

**The library reference** (`docs/STDLIB_REFERENCE.md`) is held to the library's public surface by a test of `selftest`,
`maxon-bin/driver/stdlibreference.maxtest`, as Go's `cmd/api` holds a release to its API. The surface (`stdlibSurface` in
`maxon-bin/driver/surface.maxon`) is every declaration of `stdlib/` that a program can name, kept by a compile for any target
the compiler knows: each `public` top-level declaration, and each `public` member, field, static, requirement and case of a public type,
an extension's members belonging to the type its target resolves to; a raw type that `E3185` keeps from programs is no part of it,
with its members. The reference is read by a grammar of the markdown alone, whose only knowledge of the program is which names are
declared. An **entry table** is one whose first header cell is a word of a closed set (`Name`, `Member`, `Method`, `Function`,
`Field`, `Field / method`, `Case`, `Type`, `Enum`, `Error enum`, `Constant`, `Iterator`, `Interface`, `Requirement`, `Matcher`) or
reads "`` `T` member ``" or "`` `T` case ``"; the rows of any other table are prose. Each backticked span of an entry's first
cell is an **entry**, named by the identifier path it starts with. An **owner heading** is a `##` to `####` heading whose whole text
names a declared type. An entry's owner is the qualifier of `Owner.member`, else the type a "`` `T` member ``" header names, else
the nearest owner heading above it when that type has a member of its name; otherwise it is a top-level entry. A top-level
declaration is documented by its owner heading or a top-level entry, and a member only by an entry its own type owns; an enum's
or a union's cases are also documented by a ` ```maxon ` block under its owner heading that declares the type. An entry, or a case
of such a block, that names nothing the library or the compiler's built-in tables declare is **stale**. The test fails with every
missing declaration, at its file and line, and every stale entry, at the reference's line, each with its fix.

**The duplication ledger** (the step `duplication ledger`, `tools/gate/dupes/`) holds the duplicated code of the repository to a
ledger. The compiler being checked runs `dupescan --json maxon-bin runtime stdlib tools` in the repository's root, and each group it
finds goes to an area: `convert` (`tools/convert/`), `scripts` (`tools/scripts/`, `tools/benchrun/`,
`tools/fuzzshards/`), `backend-opt` (`maxon-bin/backend/`, `maxon-bin/opt/`), `ir-interp` (`maxon-bin/ir/`,
`maxon-bin/interp/`), `check` (`maxon-bin/check/`), `maxon-bin` (the rest of `maxon-bin/`), `stdlib`, `gen` (`tools/gen/`),
`runtime` and `gate` (`tools/gate/`), the first whose directory holds the place (`areaTable` in `tools/gate/dupes/dupes.maxon`). A
group whose places are all in one area is that area's; one spanning areas of `maxon-bin/` is `cross-maxon-bin`'s, and any other
`cross-tree`'s. A place in no area fails the step, naming the file and the table to add its directory to. Each area has a ledger
file, `tools/dupes/<area>.txt`, outside `tools/gate/`, so a change of one does not rebuild the gate. Its first line is `audited`, and each row after it follows a blank line: a line `reason <why the copies stay>`, then a line `<file><tab><scope>` for
each place of the group, sorted, with no line numbers (the scope is the name of the place's callable as the scanner reports it, `<first>..<last>` for a run of callables; a family's
row has a line for each of its callables). Every area is audited, and the ledger is exact: an area matches
its groups and rows one to one, a group to the row of exactly its places (a group that repeats a place in one scope repeats the
line). A group with no row fails, printing the row to add; a row with no group fails as stale, printing the row as it now reads
(the reason over the groups left over that share a place with it) or `delete it`. A row with no reason, a malformed line or
header (a first line other than `audited`), a missing ledger file (to be written as `audited`, with a row for each group), a file of `tools/dupes/` that is no area's and a file the scanner skipped fail too. The step gathers
every one of these into one failure, each with its fix. A change that takes part in a group folds it, or adds its row with the
reason the copies stay. A group depends only on its
members' files, so a change moves only the groups that hold a file it touched, before or after it; such a group can still leave
or join an area the change did not touch (three copies in `maxon-bin/check/` that a changed file of `tools/gate/` joins become a
`cross-tree` group). A run that knows the change (the focused gate's: its paths and its base) says so: for a stale row or an
unexplained group in an area the change did not touch (it changed no file of the area and not its ledger file), it adds the cause,
read against a scan of the change's base in a worktree of it: the groups the change altered that are the area's or place a copy in
it, each shown as it is now or as it was before the change. A group is altered when the other scan has no group of the same places
with the same text at each place in a changed file, so one that only holds a changed file is no cause; with none, the ledger and the
scan disagreed before the change. A run without the change (the full gate) adds no cause.

`.\tools\gate.ps1 dupes` (`./tools/gate.sh dupes`) runs exactly this step, on the compiler built from the sources as they are (built first when it is
stale), without the change: the check an author runs on the ledger before the focused gate, which reaches the step only after the
steps ahead of it. It refuses what the step refuses, with the same text, since both are one function of `tools/gate/dupes/`.

**The waits ledger** (the step `waits ledger`, `tools/gate/waits/`) holds every loop of a test that sleeps or yields to a row with
its reason, so that no test looks again and again unseen. The compiler being checked runs `waitscan --json tests specs maxon-bin
stdlib tools` in the repository's root, and the step holds the loops of `tests/`, of the live cases of `specs/` and of the files of
tests (`.maxtest`) of the other trees to `tools/waits/waits.tsv`, one line for each: the file, the function or spec case, the loop's
label, and the reason, `subject` (the sleep is what is tested), `paced` (it spaces input or work) or `no event: <state>`, whose
state is of the closed list: the members of `UnsignalledState` ("Tests", below) and the lines of `tools/waits/states.tsv`, and
stands only for a test that can name no support file (any other calls `lookUntil`). `tools/waits/README.md` says what a loop, a row
and a state are, and what the step does not see. A loop with no row fails, and so does a row with no loop, printing the row to
delete or, for a test that moved, as it now reads; so do a reason or a state outside its closed set, a state that no row names, a
line that is malformed or out of its sorted place, and a text that the scan could not read whole, as one whose `#if` branches do not
parse together; a program that claims a compile error is not read. The step gathers them into one failure, which names the event of
each kind of party first and the row second: a loop that polls for a state with an event is converted, and gets no row.

`.\tools\gate.ps1 waits` (`./tools/gate.sh waits`) runs exactly this step, on the compiler built from the sources as they are (built
first when it is stale): the check an author of a test runs before the focused gate. It refuses what the step refuses, with the
same text, since both are one function of `tools/gate/waits/`.

`--focused` (`.\tools\gate.ps1 check --focused [--since=<rev>] [--skip=<step>]`, or `tools/gate.ps1 check --focused`,
`tools/gate.sh check --focused`) is the gate of a landing, the one every machine and script calls: CI runs the full gate on main and
its red is fixed forward, and a landing runs the tests the change touches: each rule names its step's subject, what the step tests,
and not everything that could change its verdict. It is no list of steps of
its own: `ruleOf` in `tools/gate/check/focused.maxon` gives each step of the gate's lists, and each of its six case steps, a rule by
its name (always, by path, on a generator change, or none: CI's), and a test holds every rule to a step that exists. Another test
(`tools/gate/check/ci.maxtest`) holds every step that the focused gate leaves out or narrows (a step with no rule or a rule by path,
and the full gate's steps of which a case step runs a part: the corpus and the behaviours, the benchmarks, the tests of each tree, the
spec steps, the corpus of each other target and the whole corpus compiled for `wasm32-wasi`) to a job of CI's gate as the rows of `tools/scripts/targets/targets.tsv` make them
(`ciJobs` in `tools/gate/suites/cilanes.maxon`: main and each item of `gate-parts` of every `gate` row, `--host-only` where the row says
so, and the same of the `cross-built-compiler` row, which runs `gate suites`), so a change of the table cannot leave one to no lane; `site pages` and
`extension types`, which only the focused gate has, CI runs in the site's workflow and the extension's end-to-end suite. Always, on every
landing and in every round of one: the compiler through C1, `layout` and `single-line ifs` over the changed files, and the case steps.

`layout` is `fmt --check .` and `single-line ifs` is `rewrite --single-line-if --check` of those of `maxon-bin`, `runtime` and `stdlib` that
hold a changed file, each run in a scratch tree that holds only the changed files that are still there, at their own paths, with the
`.maxonignore` files above them (`tools/gate/suites/changedfiles.maxon`). The walk is the whole-tree one, so each checks exactly the subset
of the changed files that CI's run over the whole tree checks: a file below an ignore marker is left out, and a file that does not parse is
skipped by `fmt`, where naming it on the command line would read the first and refuse the second.

The paths are those changed since `--since` (the merge base with `origin/main` unless given) and in the working tree, or, on a tip that a
landing rebased, those its rebase calls for (`rebasedPaths`, below). **The change's own cases** are chosen by one closed table
(`Selection` and `classify` in `tools/gate/check/selection.maxon`), a path being of the first row that holds it, and the directory rule
of the last row, which holds besides. A case is a file the diff itself changes, a program that names a support file it changes, a server
test of the spec runner for a change of its source, or a file of tests beside a changed source: nothing else is inferred from a source
file's text, and a source of the compiler, its runtime or its library selects no case of the corpus. What it makes of every program, and
the verdict it gives one, is CI's:

| Changed path | Runs |
|---|---|
| `tests/check/debug-info-*`, `tools/gate/suites/debuginfo.maxon` | the debug info step, and the program as a corpus case |
| `tests/modules/<case>/…` | the project `tests/modules/<case>` as a corpus case |
| `tests/support/**/*.maxon`, a deleted one too | every program of the corpus whose `// with:` line names it, as a change of each selects it |
| a `.maxtest` file anywhere, `.manual.maxtest` included, but one below `stdlib/` that is not manual (held by `stdlib's tests`), or a `.maxon` file of a project of tests of its own below `tests/` (`tests/servers/`) | its tests, compiled with its directory's other files of tests, or with its whole project in a project of its own, whose other modules it may name; a file that declares no test runs every test of its directory, or of its project (`test files`) |
| `tests/bench/*.maxon` | `corpus <them> --compile-only --verify-ir` for each of the four native targets (`benchmark cases`) |
| any other `tests/**/*.maxon` but a file of a project of its own, `tests/fix/<stem>.fix` or `.fixed` | the program as a corpus case, a fix case by its `.fix` file |
| `specs/<f>.md`, a deleted one too, or a row of `specs/passed.txt` added, removed or rescoped | every test of that file (`spec cases`) |
| `maxon-bin/driver/spec*.maxon`, the spec runner | every `tests/servers/cli/spec-test-*.maxtest` but a manual one, as files of tests (`test files`) |
| a deleted case of any other kind; any other path | no case |
| besides: a `.maxon` file outside `tests/` and `stdlib/`, a deleted one too | the files of tests of its own directory but the manual ones (`test files`), as a package's tests are run for a change of it; a directory with none adds nothing. `maxon-bin/driver/releases_gen.maxon`, which holds the text of the release notes alone, runs `maxon-bin/driver/releases.maxtest`, which reads it, in their place |

The focused gate stops at the first step that fails, so it runs the quick steps first: the steps before the suites, the suites' steps but the
long ones, the case steps, with `wasm cases` first, then the long steps (`longSteps` in `tools/gate/check/focused.maxon`: `real git tests`,
`driver tasks`, `examples and benchmarks`, `lint support files`, `compile grows linearly` and `debug info`), and `compiler reproduces itself` last.

Each case step runs its cases in one run however many there are (`test files` in one for each directory, and a run of the corpus split
only where its paths would pass a command line's length on Windows): `corpus cases` is `corpus <cases> --verify-ir` on the host, then
`corpus <cases> --behaviours --worker-counts=1,2,4` (the runner takes those that schedule), a program or project that lists the host in
`// unsupported-targets:` being left to `other targets`, which runs it, as `corpus cases` runs the host's, on each other target whose
executables the host runs (`x64-linux` under WSL on Windows), so that a case unsupported on the host is run before main and not only on
CI; a host that runs no other target's executables names those cases as CI's. `wasm cases` is `corpus <cases> --compile-only
--target=wasm32-wasi --verify-ir` over every program, project and fix case that a changed path names (or a support file it changes is
named by), none run, whether or not the host runs them: the runner leaves out a case that lists `wasm32-wasi` in its
`// unsupported-targets:`, so a case that fails to compile there is either a defect of the target or marked for a facility the target
lacks, and CI's `wasm` part compiles the whole corpus (`corpus compiles for wasm32-wasi`). `spec cases` is
`spec-test specs --only=<file.md>... --require-passed --record-passed --sanitize --no-shared-library`, and on Windows the record of
the tests that another host'"'"'s pass leaves for `x64-linux` runs under WSL with the same `--only=` set ("Tests", scoped rows); `test files` is one
`test <directory> --filter=<file>...` for each directory that holds a case (`tools/gate/suites/testfiles.maxon`), with `--manual`
when one is a `.manual.maxtest`, since a file of tests may call the helpers of the other files of tests of its module, which
`test <file>` does not compile; a file of a project of tests of its own is run as that project (`test tests/servers
--filter=<file>...`), since it may name the project's other modules, which a run of its directory does not compile. A filter is the file's path from the root, which no sibling's path holds (`golden.maxtest`'s selects
none of `x64_golden_gen.maxtest`'s), and a changed file that declares no test in any branch of its `#if`s (as `test <file> --list
--json` lists them, the compiler asked once for each file of tests) runs its directory with no filter, as what it changes
is the tests that call it. `real git tests` runs its file the same way. A case step with no case prints
`ran no case` and why. A missing case kind fails the gate's build, as a `match` over `PathKind` and `CaseStep` names every member.

The first-party trees that the gate compiles are the rows of one table, `trees()` in `tools/gate/suites/trees.maxon`: each row names a
directory, how its own step compiles it (`check`, `check` for each target, a build, `maxon test`, or the scripts of `tools/scripts/`), whether
its lint reads its files of tests, and the paths besides its own whose change calls for its lint (`tests/library/` and `tests/support/` for the library). A row
makes both its steps, the one that compiles the tree and `lint <tree>`, which `maxon lint` runs: `check`, `build` and `test` leave the lint
tier out ("The lint tier"), so a tree that only a compile step held would never meet a discarded result, an unused export or an unused
declaration. A gate test holds every unit that is compiled for every target (`tools/gate/suites/targetunits.maxon`) to a row, so no tree is
compiled by the gate without being linted, and holds a row's `--tests` to whether its tree holds a file of tests. The driver files have
the step `lint driver files` beside `driver files`: the root's `maxon.maxtasks` is judged only by the release that `tools/scripts/release-tag` pins, which `driver files` checks and `driver tasks` runs, and the tree's compiler never lints it, since a fresh clone builds with that release alone and a release without a `lint` verb leaves the file no lint tier. The step `lint support files` lints each support file of the corpus by itself, since no lint of a program that names one judges it ("Tests", `// with:`).

By the paths changed, each step whose subject changed: `compiler reproduces itself` (C2 and C3 are the same bytes) for a path of
`maxon-bin/`, `runtime/` or `stdlib/`, or the seed pin `tools/scripts/seed-tag`; `tools/gate/land/` or what a landing merges and
regenerates by (the sources of `tools/gate/main.maxon`, `tools/gate/programs/`, `tools/gate/rows/`, `tools/gate/passedrows/`,
`tools/gate/selftime/`) or the record of the focused gates (`tools/gate/check/record.maxon`) adds `real git tests` (`tools/gate/land/landing.manual.maxtest` and `follow.manual.maxtest`, the tests that run git); a generator change, a path of `tools/gen/`,
a generator's input outside it (`maxon-bin/diag/codes.tsv`, `messages.tsv`, `maxon-bin/syntax/Maxon.g4`,
`runtime/hashfold.maxon`, `runtime/growth.maxon`, `runtime/textops.maxon`, `docs/WRITING_MAXON_CODE.md`, the back end's tables) or a `*_gen.*` file, adds the
generators, which fail on a stale generated file, and the generators' tests;
`stdlib/crypto/` or `tools/gate/library/` adds `curve tables`, the check that the library's one generated file,
`stdlib/crypto/curves/CombTables.maxon`, is what `gate stdlib` writes; a `.maxon`, `.maxtest` or `.maxonignore` file under
`maxon-bin/`, `runtime/`, `stdlib/` or `tools/`, or any file of `tools/dupes/`, adds the duplication ledger (above); a source below
`tests/`, a spec file, a `.maxtest` file or a `.maxonignore` file under `maxon-bin/`, `stdlib/` or `tools/`, any file of `tools/waits/`, or
the sources of the scan, of the spec runner, whose reader the scan uses, or of the step adds the waits ledger (above); a `.maxon` file, or
a `.maxtest` file but a manual one (a deleted one too), of a module of `stdlib/` whose directory holds files of tests adds `stdlib's
tests`, run as `test stdlib/<module>` for each such module, the library's base (`core`, `_helpers`) as any other: a module's files of tests
hold its own code, and one whose files declare no test (helpers that its spec tests compile with, as `stdlib/net/tls/`'s) is named and
runs none; a path under `tools/gate/scale/` adds `compile grows linearly` (below, "The compile grows linearly with the program"); a path
under `stdlib/` adds `stdlib compiles for <target>` for every target (`check stdlib --tests --codegen --verify-ir --target=<target>`, a few
seconds in all), which meets a branch that only another target compiles; a path under `stdlib/`, or `maxon-bin/driver/testrun.maxon`,
which generates the entry of an executable of tests, adds `stdlib's tests compile` (`test stdlib --compile-only`): the tests of every
module built as one program and none run, so a cycle that the entry, which calls them all, makes among the modules (`E2012`) is met,
where no program of one module's tests shows it (CI's `stdlib's tests` builds that program to run it); a path under a tree of the table of trees
(`tools/gate/suites/trees.maxon`: `runtime/`, `stdlib/`, `maxon-bin/`, `tools/convert/`, `tools/fuzzshards/`, `tools/benchrun/`,
`tools/gen/`, `tools/gate/`, `tests/servers/`, `tests/coverage/` and `tools/scripts/`) adds that tree's `lint <tree>` (`maxon lint`, with
`--tests` for a tree that holds files of tests, which no check, build or test runs), and a path under `tests/library/` or `tests/support/`
adds `lint stdlib`, since its lint judges the library whole against its uses, the tests of the library staged in its modules, with the
support files they name, among them (about ten seconds; `maxon lint` in CLI_REFERENCE.md); a driver file the repository ships adds
`lint driver files`; a support file of the corpus adds `lint support files`; `examples/` or `bench/` adds `examples and benchmarks`; `tools/scripts/` adds `script programs`; a change under
`docs/`, `website/`, `maxon-bin/`, `runtime/`, `stdlib/`, `tools/`, `specs/`, `tests/` or `vscode-extension/`, or of `RELEASE_NOTES.md`
(the sources of the site's generated reference pages, the pages, and the trees whose paths the documents cite) adds `site pages`:
`node scripts/sync-docs.mjs --check` run in `website/`, which fails on a
page that differs from what its source generates and prints the page and its source, and on a link of any page of the docs that leads
to no page or to no heading of its page, printing the file, the line and the link. The step needs `node` on `PATH` and the modules
that `npm ci` installs in `website/`, and fails naming the missing one and the command that installs it. A change under
`vscode-extension/` adds `extension types`: `node node_modules/typescript/bin/tsc --noEmit` run in `vscode-extension/` (what `npx tsc
--noEmit` and the extension's `npm run check-types` run), which fails on any type error of the extension's TypeScript, its tests'
included, and prints it; the step needs `node` on `PATH` and the modules that `npm ci` installs in `vscode-extension/`, and fails the
same way without them. The gate holds the machine's lock while these two steps and `driver tasks` run a Node.js tool, so it gives each
a deadline, ends the process tree of one still running then, and fails with the last lines the tool wrote and what to do. A fetch of a
release by `tools/scripts/fetch-seed.sh` and a question to GitHub have deadlines the same way. Each of the two steps also holds its
directory's `node_modules/` to its `package-lock.json`: a package that
the lock locks at another version than npm's record of the install (`node_modules/.package-lock.json`), or that the install lacks and
the lock does not mark optional, fails the step, naming the package, both versions and `npm ci`, as an install of an older lock
checks against the dependencies the lock has moved on from. No other step of the gate compiles the extension: CI type-checks it within the extension's end-to-end suite
("Continuous integration"), on the lanes that run that suite. A changed driver file that the repository ships (a `.maxproj` or
`.maxtasks` file outside `tests/`), or a change of `tools/gate.ps1`, `tools/gate.sh`, `tools/scripts/`, `tools/gate/` or
`vscode-extension/`, adds `driver tasks` (below): the tasks start the launchers, which fetch the seed with `tools/scripts/` and run
the gate, and package and install the extension. A change of `maxon-bin/`, `runtime/` or `stdlib/` alone does not, since the chain
builds the compiler as the task `build` does. The steps `driver files` (`maxon check` of every driver file) and `driver tasks` run the root's
`maxon.maxtasks` with the installed release that `tools/scripts/release-tag` names, never the compiler under test (`driver files` accepts that
release's refusal of a file of tasks for having no `main`, and no other error), and name the release in their failure. A changed `docs/*.md` adds `samples`,
of the changed documents alone.

Left to CI and named in one line: `selftest` and the gate's tests, whose files a change of a source runs by its directory, the corpus but
the cases the change touches, the spec step under the interpreter and the unshared spec step and every spec file the change does not touch,
the behaviours, `benchmarks compile`, the debug info for any other change, `check maxon-bin --tests --verify-reads`, `check runtime`,
`check stdlib`, `stdlib's tests` of every module the change does not touch, `server tests` (a changed file of `tests/servers/` runs through
`test files`, and so do the tests of `spec-test` for a change of the spec runner), `coverage tests`, the generators' tests but for a
generator change, the converter, the driver files, `driver tasks` for a change of the compiler, its runtime or its library, the fuzz, bench
and nightly fuzz runners, `TMPDIR unset`, `unwritable output`, `self compiles for arm64`, `memcheck of a preempted program`, the cache and
`cache after a rerun`, `stdlib compiles for <target>` and the chain for a change outside what calls for them, and every
cross and other-target lane: the compiles of the corpus and of the other units of every target for each other target, and the corpus of each other target but a changed case the host skips. The run prints the steps it chose and the paths or cases that called for each,
prints each step's time and processor use, ends with `gate time: total X min; slowest: ...` and the time and processor use of every step, prints main's last decided CI
verdict (the newest commit of main whose `ci/main-verdict` is green or red, "Continuous integration"; read through GitHub's REST API with
`gh api`: main's newest 30 commits in one call, then each one's commit status, newest first, up to the first that decides, and none
among the 30 is not known), as a NOTE when it is red (a
red main with a known owner does not stop a landing), and a NOTE of a newer commit whose verdict is undecided, and exits 1 at the
first step that fails. A focused gate that passes on a working tree that holds `HEAD`'s commit and nothing else, and leaves it so, records
the pass for `HEAD`'s tree and the revision its paths were changed since (the merge base with `origin/main`, or `--since`), in
`maxon-gate/focused-passed.txt` of the checkout's own git directory (a worktree's own, never a tracked file); a gate that fails takes the
record of that tree and revision away, and a gate of uncommitted changes or of files that git does not track records nothing. It is
what `land --gated` (below) needs to leave out its first gate. **`--skip=<step>`** (`.\tools\gate.ps1 check --focused --skip="driver tasks"`)
leaves out the one step of the run that the host cannot run (a cloud VM that cannot reach the VS Code download that `driver tasks` needs)
and still runs every other step, so that the steps after it are proved too: the name is the one the run's plan prints for the step
(`  run  <name>  <why>`), and it must be a step the run has for this change, or the command is refused before any step runs, naming the steps
it has, so a typo never skips nothing. It names one step; a second `--skip=` is refused, and so is `--skip=` on the full `gate check`. The
plan prints `skipped by --skip: <name>` in the step's place, and a run that passes says `focused gate passed, but skipped by --skip: <name>`
and that it is no full pass: it records nothing and takes away the record of its tree and revision, as a failed run does, so no later
`land --gated` stands on it. `gate land` refuses `--skip=` (the step it left out would be proved nowhere before the push), so a skipped run is
only for a worker that hands its branch to a host that runs every step to land.


`land` (`.\tools\gate.ps1 land [--squash --message-file=<path>] [--gated] [--dry-run] [--rounds=<n>]`)
lands the checked-out branch on `main` for agents on several machines (and the cloud agent) that all push there, so that a tip is never pushed on a main it
was not checked against. In order: **(a)** the focused gate on the branch as it is, through the code of `check --focused` (`--gated` leaves it out only for a tip whose tree has a passing focused gate recorded with the tip's merge base with `origin/main` (above), and otherwise stops, saying that no passing focused gate is recorded for the tree and the merge base it names, and that `check --focused` on this tip, or a landing without `--gated`, goes on; it is how a branch cut before the last change to `tools/gate/` is landed after its own focused gate, since its own older `tools/gate/` runs this first gate and may stop on a regenerated file. The record is keyed by the tree, so `--squash` keeps it, and every push to main, of any round, first holds the tip to one that this landing gated, that a tier calling for no check rebased over rows of the self compile times, or that has such a record); then at most `--rounds` rounds (default 5), each of which does **(b)** a fetch and a
rebase onto `origin/main`, and when main gained more than rows of the self compile times since the tip was last checked, the focused gate again on the rebased tip, over what the rebase calls for (the tier, below); **(c)** holds the tip to a gated one (above) and pushes, `git push origin HEAD:main`, never forced, so only a fast-forward. **The push is the one point that decides which landing goes first**: origin refuses it unless main is still the commit that (b) rebased onto, so landings of several machines that race are serialised by it. A push that git says failed is decided by main as a fetch then finds it: main is the tip when origin took the push although git did not hear it (a hook or the network past git's deadline), and the landing goes on as pushed; main is no longer in the tip's history when main moved, which ends the round, origin's refusal printed on a line of its own, and the next round starts at (b); main still in the tip's history is a refusal with main unmoved (a hook, a protected branch, a rejected ref), which ends the landing at once, naming it. A refusal for another reason that coincides with a move of main takes another round, as any move does, within the bound of `--rounds`. When the rounds run out, nothing is pushed and the landing ends with exit 1 and `landing stopped: main moved before the push in each of <n> rounds: land again`, followed by ` with --gated` exactly when the tip's pass is recorded (a landing without `--gated` repeats the first gate). Each round prints a line, `Round <n> of <rounds>: tier <x>; recheck <t>; <pushed | dry run | main moved before the push, another round | stopped>`, `<x>` being `none` or `rebased` and what its recheck ran over (the tier, below), and just before `Landed:` a line, `Landing time: <work> working, <wait> waiting for this machine's lock, from start to push <wall>`.
**Every time a landing prints is working time**: one clock (`tools/gate/land/clock.maxon`) counts the time between two readings less the waits that fell
between them, a wait being the time spent waiting for another process's hold of the machine's lock (`tools/gate/sys/machinelock.maxon`),
and the Landing time line, the rechecks of the round lines, the step times (`timed`), `gate time: total` and the `gate <total>` of the `Landed:` line all read it, so a landing that sat behind another gate
on this machine reads the work it did and says apart how long it waited. The line's wall time runs from the start of the command (the branch's gate included) to the push. The machine's lock keeps a step's own time honest: every `gate`, `selftime` and `selfab` run and every heavy script takes it
for the whole of a step, so no other gate runs beside one (a landing lets it go between its steps, where another gate may run). What it cannot keep out is a process that does not take it, a hand-run build or another
tool, which slows a step and shows in no line. A failing step in any round pushes nothing and ends the command with the step named
(exit 1), and the rebase is aborted when it conflicts in a file that no tool merges (below), naming the files. On success it prints `Landed: <subject> at <sha>
(gate <total>, slowest <two steps>; tier none|rebased)`, a line to paste to the coordinator, with the highest tier of any round. A landing times nothing: the
self compile time of every commit on main is the follow's to record (below). A tip that cannot be read after the push is `an unknown commit (<why>)` there.
`--squash` makes the branch's commits since its merge base with `origin/main` one commit with the message of `--message-file` (the two go together) before (a);
`--dry-run` runs the first round up to the push and stops there, pushing nothing to main. A relative path of the arguments is relative to the directory the command was started
in. The machine's lock of the heavy commands (`tools/gate/sys/machinelock.maxon`) is held only while a step runs.

**The self compile time of every commit.** One machine, set aside for it, runs `gate selftime --follow` (`.\tools\gate.ps1 selftime --follow`, `tools/gate/land/follow.maxon`) as a standing job, and it is the one writer of the rows: a landing times nothing, and a worker runs no `selftime`. It takes the first-parent commits of `origin/main`, the oldest first, after the newest that has a row of this machine (the whole Host cell, `rowedCommits`); with no such row it begins at the tip. A commit that changes the table alone is skipped; a commit of documents is not, since every commit is timed. It says how many commits behind main it is, checks the commit out in a worktree it keeps at `bin/follow-tree/` (`git checkout --detach`, never in the checkout itself; `bin`'s clean keeps it, and it is made again where it is missing), and times it there as `selftime` does (below), under the machine's lock of the heavy commands, which it holds for one measurement at a time, gives way for (below) and lets go before it writes, commits and pushes the rows. It takes no lock and cleans no `bin\` otherwise.

**A timing gives way to every other user of the machine's lock.** A measurement holds the lock for minutes, so `selftime`, by hand or following, never waits for it in the system's queue, where every other command waits and gets the lock the moment it is given up. It looks at the lock once a second, lets it go at once, and keeps it only when it has stayed free for 15 s, since a landing lets go of it between its steps, for a rebase or a fetch. It prints `giving way to other work on this machine: waiting for its lock to stay free` as it begins to wait. A timing that has begun runs to its end, and one that runs under a holder of the lock (`gate locked`) waits for nothing. A commit that is not yet timed waits its turn: a backlog holds up no work.

**A WATCH is measured twice.** A measurement that the watch marks is made once more, under a hold of the lock of its own, and only the second is written. Marked again, the output says `WATCH confirmed at <sha>: <words>` and the words go in the row commit's message; otherwise it says `WATCH not confirmed at <sha>`. A measurement that fails is the commit's: the output says `NOT TIMED <sha>: <why>`, no row is written, and the commit is not measured again in that run. A failed fetch or push is the machine's and is tried again at the next poll, 60 s later, the unpushed rows staying on the branch and going with the next push. A table of `origin/main` that cannot be read ends the follow with exit 1.

**The rows are pushed** one commit each (`Self compile time of <sha>: C2 <ms> ms on <machine> <target>`, with a paragraph for a confirmed WATCH and one for the growth of the ladder), which changes that one file and so needs no gate. The push is in rounds that share the landing's rebase and its reading of a push that did not say it succeeded (`tools/gate/land/mainpush.maxon`): a fetch, a rebase over what main gained with no check, a conflict in the table resolved by tool to the rows of both sides, in the order of the dates of their commits, one row for each commit and machine (`gate selftime union`, `tools/gate/land/git.maxon`), and a push that only a fast-forward takes. A main that gained only rows of the table is no change for the checks of a landing (tier `none`). CI does not run for a push that changes only the table (`paths-ignore` of `.github/workflows/ci.yml`). At its start the follow refuses a checkout with a tracked file that differs from its commit, or one ahead of `origin/main` by anything but rows, and pushes the rows it is ahead by.

**The job is a loop that starts the follow again on exit 0 and stops on exit 1.** The gate that runs the follow was built from the checkout's sources. When `origin/main`'s `tools/gate/` or seed pin (`tools/scripts/seed-tag`) differ from those, the follow pushes its rows, leaves its checkout rebased on `origin/main`, prints `the gate's sources moved at <sha>: start it again` and exits 0; the next start builds the new gate from that checkout.

```powershell
while ($true) { .\tools\gate.ps1 selftime --follow; if ($LASTEXITCODE -ne 0) { break } }
```

The checkout is the follow's own: a row timed by hand in it (below) and committed there is pushed with the follow's, and any other change stops it.

**Four figures are watched: C2's build time, the Cached column (C2's rebuild with a warm cache after a touch in one module), Peak MB (the peak of C2's resident memory) and Lint ms (the wall time of C2's `lint maxon-bin --tests`, which alone shows a lint that has stopped using every core).** Each grows with what the build compiles, so each is compared per thousand lines compiled (`maxon-bin/`'s, the runtime's and those of the library modules it reaches, each compiled whole: the row's two columns of lines), never in absolute terms, with the median of the last five of this host's rows that have it and its Library lines (at least three are needed; the rows are the machine's own, the whole Host cell, since the figures of two machines are not comparable). **A figure is marked when its rise over that median is more than the wider of two spreads:** that of those rows' own figures per thousand lines (from the least to the most, in percent of their median), and the widest of the spreads of the runs of it of those rows and of the measurement's own three (the row's C2, Cached and Peak spread % columns; the lint is one run, so its line is the earlier rows' spreads alone, from their Lint spread % cells), since three runs, and five rows' medians, can all fall on one side of a figure that varies from run to run. The line is therefore the noise the measurement shows of itself on that machine, never a fixed percentage, and a larger `maxon-bin/` or a wider reach into the library alone marks nothing. The words say which figure rose, by how much, and both spreads (`C2's build took ...`, `the cached rebuild after a touch took ...`, `the peak memory of C2's build was ...`, `the lint of maxon-bin/ took ...`; the Watch cell `C2 +x%`, `Cached +x%`, `Peak MB +x%`, `Lint +x%`, each per thousand lines; a rise of the lint's time is a `WATCH` like the others and never a failure, and a row before the column has no Lint ms and is left out of its history). The growth of the ladder is in the output too, after the watch: `growth linear: g of the allocations made at the top rungs is 2.000, within 2.05`, `growth lint weight: ...` (or `growth lint HEAVY: ...` for a lint over 1.00 of the build's allocations), `growth BENT: ...` for a g over 2.05, `growth NONDETERMINISTIC: ...` for a rung whose two builds allocated differently, and `growth ladder failed: <why>` for a ladder that could not be measured, which leaves no row of the second table. A ladder is recorded whatever its verdict, and the row commit's message says it in a paragraph.

`selftime` (`.\tools\gate.ps1 selftime [--tree=<dir>] [--commit=<rev>] [--note=<text>] [--table=<file>]`) builds `maxon-bin/` of the tree (the repository's own by default) with the seed in that tree's own `.bootstrap/` (which makes C1; for another tree it is a copy, with its `.tag` record, of the repository's seed when the tree's `tools/scripts/seed-tag` pins that release, else the release the tree pins, fetched by that tree's `tools/scripts/fetch-seed.sh`, and a tree that has no pin there is refused with the fix named: give `selfab` a `--base-compiler`),
with C1 (which makes C2) and with C2, each without the build cache and inside the tree, since the compilers find `runtime/` and `stdlib/` by walking up from their own executable, and
writes one row to `docs/self-compile-times.md`, which whoever runs it by hand commits, to time an older commit again (`--table` names another file, `--commit` the revision the row is for, HEAD by default, `--note` its text, that commit's subject by
default). The seed and C1 build once, and C2 builds three times: its time and the peaks of its memory are each the median of the three, since one run, or the fastest of two, falls anywhere in the spread of one binary's runs, and the spread of the three is what the watch reads beside the rows'. A row has the date of the commit, its first eight digits, the note, the lines of `maxon-bin/` that are not blank, the
times of the seed, C1 and C2, the size in bytes of C2's code (`.text` of the PE file on Windows, `__text` of the Mach-O file on macOS, the first segment after the headers on Linux), the peaks
of C2's memory, the host, which is the machine's name and its target (`workstation x64-windows`, `coordinator x64-windows`, `cloud x64-linux`), the mark of the watch, and the
cached rebuild: C2 rebuilding `maxon-bin/` with a warm build cache after a comment line is added to a source file of `check`, the median of three rebuilds, each after a touch of its own, which are counted as C2's builds are, in a copy of the tree with a cache of its own
(`tools/gate/selftouch`, which `gate selfab` times its touches with too). Then come the Library lines: the lines that C1's build compiled besides `maxon-bin/`'s (its `lines compiled` with `--timings`), the runtime's and those of the library modules it reaches, and the spreads of the runs of C2's build, its rebuild and its peak. Last come Lint ms and Lint spread %: the wall time of C2's `lint maxon-bin --tests` (the lint of the compiler's own tree that the gate runs, uncached, with every core), one run, timed as C2's builds are, and Lint spread %, which is `—` since a run has no spread (the rows of three lint runs have their spread). A lint that exits other than 0 is no measurement: `selftime` fails naming its output and writes no row. Every timed build runs a fresh copy
of its compiler beside it (`FreshCopy`), since Windows keeps one placement of the code for each executable file. The machine's name is the
lowercased hostname (`Process.hostname`), or the value of `MAXON_SELFTIME_MACHINE` when that variable is set, which is how a cloud container, whose hostname changes, records as `cloud`. **Per OS:** the memory is the child's peak resident memory as the reap that took it measured it (`MxCollectedOutput.usage`: the peak working set on Windows, the maximum resident set on Linux and macOS); the library gives no peak commit, so that cell is `—`; the times are not comparable between machines, not even of one target. A timing is of a quiet
machine (`tools/gate/quiet/quiet.maxon`). Its one reading of the machine is `Process.machineCpu` (each OS's own figure: `GetSystemTimes`,
`/proc/stat`, `host_processor_info`), whose busy time counts every process, those the system denies a listing of and those that start and end
between two readings among them, less selftime's own processor time and the build's (`ProcessUse.cpu`). Both lines are the machine's own:
before the seed's build it reads ten one-second windows, and the baseline B is their low quartile, capped at a tenth of the processors P, which
it prints with the windows and the lines. Once, before the series of C2's builds, lints and rebuilds, and again before a build that is timed again, it waits, in windows of a second, until two windows in a
row each have other use at most B + P/16 (the use that moves C2's time by about 3%, inside a quiet machine's spread of runs), for at most 30 s, and says the wait and its line; a wait that hits the bound times the build anyway, and the row's Watch cell begins
`unsettled`, so a `WATCH` on it reads `WATCH, possibly perturbed`; the output says each wait and its line. When the other use during a build was more than B + 0.5 + P/16 processors on average over the build's wall time (the half processor is
the build's own side work that the machine counts, such as its I/O and a scan of the executable it writes) (a build or a test
run by hand or by a tool that does not take the machine's lock, a stuck system service), the build is timed once more, after the machine has settled again; when that attempt was on a
busy machine too its figure is kept, the row's Watch cell is `busy machine`, the output says how much other processes used and
name the busiest (from `Process.list`), and the row is compared with nothing. Neither mark's row is counted in the medians of later rows. Rows with no Host cell (written by `selftime.ps1` before the table had the column) or with a target alone are the coordinator's machine and are read as `coordinator x64-windows`
(or `coordinator <target>`). The watch's medians and the one row of a commit are by the whole Host cell, machine and target. The row replaces an earlier row of the same commit and host, and goes where its date puts it
in the table. The build runs at the gate's own priority, the one the gate was started with.

**The compile grows linearly with the program.** `scale` (`.\tools\gate.ps1 scale [--rungs=<n>] [--knob=<name>] [--compiler=<path>]`, `tools/gate/scale/`) builds a ladder of generated programs
and fails when the compile's cost grows faster than the program. The generator has one table of shapes of growth, the knobs (functions, files, long chains of `if`, call chains, loops under
register pressure, structs, strings, generics, interfaces, and the width of one struct, enum, union case, interface or tuple, whose every member the program names, and more), each with a base size; rung r doubles every knob, so each rung is twice the program below it, and `--knob=<name>` grows
that one knob alone, which finds the shape whose cost bends. The ladder has 6 rungs by default and `--rungs` takes 3 to 10 (the verdict reads three). `--compiler` names the compiler under test
(the day-to-day compiler by default). Every rung is built twice with `maxon build --timings` (the one `--timings` report that `tools/gate/timings` reads), with the build cache off,
`MAXON_MAX_PROCS=1` and `MAXON_PREEMPT=off`; `gate scale` runs them in a fresh copy of the compiler, as `selftime` builds, one after another once the machine is quiet, and the step and the recording's own measurement run them at once (below); the program's executable runs, and must print the witness that
the generator computed from the same table, so a rung that folded to a constant or was miscompiled fails rather than measure nothing. Every rung is also linted twice with `maxon lint --timings`, in the same
environment (a lint waits for no quiet machine: only its allocations are judged). The generator writes every rung to lint clean, so a lint that exits with a finding, or says anything but
that it linted the rung, fails the run naming the rung and its output.

**The verdict reads the allocations made.** The count is the machine's no more than the program's: the `heap:` line of `--timings` gives the process's allocations made and bytes allocated.
`g(r) = (f(r) - f(r-1)) / (f(r-1) - f(r-2))` is the difference ratio of a figure f by rung, which cancels what the build costs at every size (the runtime, the library, the start of
the process): a build linear in the program gives g = 2.00 exactly, and a cost that grows faster bends it. The run fails when g of the allocations made at the top pair of rungs exceeds
`linearBound`, 2.05 (`tools/gate/scale/verdict.maxon`), which refuses n log n (about 2.15 at these sizes) and a quadratic stage from about 2.5% of the growth. The two builds of a rung must give
identical allocations and bytes, or the run fails as nondeterministic, its words naming the stages whose allocations (the `allocations by stage` rows of `--timings`, added over a lint's reports) differ between the two compiles with what each made, the widest gap first and at most eight, the rest counted; when no stage differs the difference was made outside them, which is the count read while another thread still allocated, or a process that differed before its first task. The lints are a second series judged by the same code: the allocations of a whole lint (the `heap:` line of `maxon lint --timings`,
one figure for the lint, never one per phase) must also have g at the top pair within `linearBound`, and a rung's two lints must agree exactly; the words of a series that fails begin `lint`
(`lint BENT`, `lint NONDETERMINISTIC`). **A lint of one target allocates no more than the build of the same program:** at the top rung, `lint HEAVY` when the allocations of the lint divided by those of the build are over `lintBound`, 1.00
(`tools/gate/scale/verdict.maxon`); a lint of a target makes no code, so the bound is a rule and no tuned number, and it sees the constant-factor cost that g, which cancels it, cannot. A lint that checks several targets reports once for each compile it made ("Later targets"), and each report's `heap:` line is the process's total at that report
(`tools/gate/timings`, `Report.allocated`), so the lint is weighed by the first report's, the first target's compile, and never by the whole, which g still reads; the verdict's words say how many compiles the lint made (`the lint (one compile)`, `the lint's first compile (of the 4 it made)`).
The verdict passes only when both series and the weight do. The bound is not tuned to pass: a build or a lint that exceeds it has a stage that grows faster than the program, and the
fix is in that stage. **Never a verdict:** bytes allocated, the processor time and peak memory of the faster build of each rung, and the time of each stage are recorded and printed, and a
processor time is the machine's. The run takes the machine's lock of the heavy commands.

**The recording.** The measurement that adds the row of `docs/self-compile-times.md` also appends
a row to the table "Growth with the size of a program" of the same file, in the same commit. The row takes the ladder that the step `compile grows linearly` measured of the compiler it timed, which that step keeps in
`maxon-gate/growth-ladder.txt` of the checkout's own git directory beside the record of the focused gates (three lines: the inputs, the words of the verdict and the cells of the row after its Host cell). The kept ladder is that of the commit measured when its inputs are that commit's: the digest that identifies the compiler's sources (the `sources` line of the compiler's stamp: `maxon-bin/`, `runtime/`, `stdlib/` and the seed) and the digest of the ladder's own (`tools/gate/scale/` and `tools/gate/timings/`). A `selftime` run in a checkout whose step has not run on these sources, and a `--tree` other than the repository (the follow's worktree among them), find no ladder to take and run the default ladder (`--knob` unset, 6 rungs) after C2's own timings, judged by its allocations as the step judges it, its compiles at once; the output says which of the two it did. The ladder runs under the machine's lock the row's builds hold. The row is written whatever the verdict: a
bent or nondeterministic ladder is a row whose Watch cell says `BENT` or `NONDETERMINISTIC`, or `lint BENT` or `lint NONDETERMINISTIC` for the lint series, or `lint HEAVY` for a lint over the weight bound, and the CPU ms, Peak MB, g CPU and CPU ratio cells are the readings of the faster build of the top rungs' two (compiles at once share the machine, so they are no more than a reading), and the output and the row commit's message carry the same words (above); the row's last two columns are the top rung's lint allocations and g of them; a ladder that cannot be measured (a rung that does not build or lint clean, a program that prints another witness) leaves no row, says why in the output, and does not fail the self compile row. The union that resolves a conflict of the file keeps the rows of both tables, each in the order of its dates and one for each commit and machine (`tools/gate/selftime/table.maxon`).

**The step `compile grows linearly`** (`tools/gate/suites`, in the lane `checks`, so every host and every `main` job of CI runs it, and the focused gate when a path under `tools/gate/scale/` changes)
holds the compiler under test to the same verdict on every change, not only when its time is recorded. It runs the default ladder (the same generator, rungs, knobs, environment and witness check) with each rung built twice and linted twice, and judges the allocations of both series with
the code above, but it is a verdict only: no wait for a quiet machine and no fresh copy of the compiler. Whatever the verdict, it keeps the ladder for a row of these sources (above). Its compiles run at once on the gate's workers, so that the ladder
takes a fraction of `gate scale`'s time: the jobs are partitioned over four lanes, each running its jobs one after another, largest rung first, and the top rung's compiles, which each peak over a gigabyte, go to two lanes alone, so at most two of them run at once
(`tools/gate/scale/lanes.maxon`); each build writes its program to a path of its own. A compile's allocations do not depend on what runs beside it (one worker, no preemption), so the verdict is the one `gate scale` gives. The step prints each rung's allocations and the verdict's words, and fails with the words of the series that is not linear.

- **The tier** is what (b) repeats, from the files of the commits main gained since the landing's merge base with it (`classify` in
  `tools/gate/land/tier.maxon`), and the landing prints it and why. **none**: main has not moved since the tip was checked, or gained
  only rows of `docs/self-compile-times.md`: the rebase, no check. **rebased**: anything else. The recheck runs over what the rebase
  calls for (`rebasedPaths` in `tools/gate/check/focused.maxon`): the exact paths that both the landing's commits and main's change,
  the files whose conflict a tool resolved, and the paths of either side that are a generator, a file one reads or a `*_gen.*` file.
  The generated files are written again (`gate generate`) and put into the tip's commit when a tool resolved a conflict or a side
  changed a generator (`Rebased.regenerates`); then the focused gate runs on the rebased tip over that set alone, and `generators`
  when a side changed a generator. A **disjoint** rebase, which shares no path and changes no generator, so runs the steps that always
  run and no other: the compiler through C1, `layout`, `single-line ifs` and the case steps, which run no case. **Documentation** in that
  set (a `.md` file outside `specs/` and `tests/`, or `maxon-bin/driver/releases_gen.maxon`, whose first line says it is written from
  the release notes and which holds their text alone) is read by the checks of documents, `site pages` and `samples`, and of the
  tests only by `maxon-bin/driver/releases.maxtest`, which reads that text: no other test, lint or proof runs for it, since each
  side's ran on its own copy and `generators` holds what is written from the merged one. A generated file of code or tables of the
  compiler is a source like any other.
  The round's line says which, `tier rebased
  (disjoint)` or `tier rebased (overlap: <paths>)`, with `a generator change: <paths>` after the shared paths, or in their place. What
  the recheck wrote again (a generator's file, the rows its spec cases recorded) is put into the tip's commit the same way (amended,
  and the files are printed), and any other tracked file the checks left changed stops the landing, so nothing is pushed after a
  failing step. The report gives the highest tier a landing ran, `none` or `rebased`.
- **The files that are written again** (`resolutionOf`, `regeneratedFile` in `tools/gate/land/tier.maxon`) are the ones a landing amends into its tip, and a rebase's conflict in them
  is resolved by tool instead of ending the landing. They are, by what the gate's own steps write: a file with `_gen.` in its name (`sys.isGeneratedFile`, the rule of the check of
  the generators, of `generatorChange` and of the landing: `gate generate` writes them), and `specs/passed.txt`. A spec file is written by hand, as any test is, and merged as one. A conflict in a `_gen.` file takes main's copy for the regeneration to overwrite,
  and one in `specs/passed.txt` is the union of the rows of the two sides (`passedrows.union`): every row that either added, none that either deleted; the list
  of passes is sorted again as the spec runner sorts it (by test), a test both sides hold having the union of their scopes ("Tests", scoped rows). A
  rebase that resolved a conflict regenerates. A conflict in any other file (`specs/README.md`, a generator's input but the release
  notes) aborts the rebase and names the files that conflicted.
- **The release notes** are merged by tool too (`unitedNotes` in `tools/gate/land/notes.maxon`), and are no file a landing amends: no
  step of the gate writes them. Every change that breaks a released program adds a bullet under `## Unreleased`, so a conflict in
  `RELEASE_NOTES.md` is united where, against the common ancestor, each side only added whole bullets (a `- ` line with its indented
  lines, its `Fix:` among them) and headings under it: under each heading the bullets of both, main's first, a heading or a bullet that
  both added once, and every other byte as it was. Anything else is a conflict by hand, which aborts the rebase and names the file: an
  edit, removal or new order of an existing line by either side, a change outside `## Unreleased`, text that is no whole bullet, one
  bullet added by both under different headings, a file that a side deleted and one that both added.
- **The rounds** (`tools/gate/land/land.maxon`) are one loop with one bound and one classifier of refusals, of the landing: a round fetches and rebases, runs what its tier calls for, holds the tip to a gated one and pushes. An accepted push ends the landing, and so does one that git says failed while main, fetched again, is the tip (origin took it); a push refused while main is no longer an ancestor of the tip (main moved) starts the next round, which rebases over the new main and runs the tier those commits call for: none when they are rows of the self compile times alone, rebased otherwise; a push refused while main is still an ancestor of the tip (main unmoved) ends the landing at once. No round is special: the last is the first's equal, and runs out as `--rounds` says. The follow's rounds (above) rebase and push through the same code (`tools/gate/land/mainpush.maxon`), with no check.
- **`--dry-run`** is how to try it on the real origin: it runs the first round up to the push and stops, pushing nothing to main.
- **The tests** of the landing's choices (the tier, what a round's recheck ran over, the resolutions, the arguments) are `tools/gate/land/land.maxtest`, the merge of the release notes in `tools/gate/land/notes.maxtest`, with what a rebase calls for and when it regenerates in `tools/gate/check/focused.maxtest`, and `tools/gate/land/landing.manual.maxtest` runs whole
  landings with real git on a bare repository as origin, a checkout that lands and another that pushes to main meanwhile, the checks scripted: a clean
  landing, a main moved by a row of the self compile times (tier none), by the compiler (the focused gate on the rebased tip over no path, a disjoint rebase) and by a generator's input (written again first), a conflict in a generated file written again, a conflict in the release notes united and one left by hand, and a failing step that pushes nothing; and the race for the push, with a pre-push hook in the landing's checkout that has the other checkout commit and push to main the first time it sees a push to main: main moved by a compiler file (round 2 runs tier rebased and pushes), main moved by a row of the self compile times alone (round 2 runs tier none and pushes), main moving before every push (the landing fails after `--rounds` rounds with the out-of-rounds message, nothing pushed, ` with --gated` exactly when the tip's pass is recorded), and an update hook of origin that refuses for another reason (the landing fails at once, with no second round); a post-receive hook of origin that never ends, so that origin takes the push and git's deadline ends it (the landing pushed, and prints its `Landed:` line). `tools/gate/land/follow.manual.maxtest` runs the follow on the same repositories with each timing scripted, so no test times the compiler: the commits it takes and skips, a pending row pushed at its start, a checkout ahead by more than rows refused, a confirmed and an unconfirmed WATCH, a failed measurement, a refused push rebased with the table's union, rounds that run out, a failed fetch, and a gate whose sources moved, which a new start gets past. Their origin refuses what the cloud session's does, a deleted ref and a move
  that is no fast-forward, and their checkouts negotiate every push (`push.negotiate`), as the cloud session's git does. The gate's step `real git tests` runs those files in every full gate and in CI,
  and in the focused gate when a source of `tools/gate/land/` or of what it merges and regenerates is changed, or a file itself (a case of `test files`).

The suites (`tools/gate/suites`) group their steps in lanes that share nothing but the compiler and the checkout: `checks` (`selftest`, `check runtime`,
`check stdlib`, `lint stdlib`, `stdlib's tests`, `check maxon-bin` and the layout), `servers` (`maxon test tests/servers`, the servers' tests, which start the compiler under test as the server), `fuzz` (the fuzz steps), `builds` (the benchmarks and `maxon-bin` for arm64, the cache), `cross` (the compiles of the corpus and of the units of the table of every target for the targets the host does not run, and the library's code generation for the others), `debug-info` (the debug info), `specs`, the
corpus of `native` and `x64-linux` (the `x64-linux` lane first runs `selftest` with the compiler built for
its target, since the host's `selftest` runs the code of the host's target alone, under WSL on Windows), and the reruns of the programs that schedule behaviours of the first two
(`*-behaviours`). `arm64-linux` has no lane of its own on an x64 host: its `selftest`, corpus and reruns run where arm64 is
native, as the `native` and `native-behaviours` lanes of CI's arm64 job, and no host runs them under an emulator. The reruns
claim timings (a ticker's grid, a backpressured sender's deadline) that only the native clock holds: 600 runs of each on arm64 passed. The gate runs the lanes one after another, in this one process: a test with a deadline failed now and then when the lanes ran at once and other work shared the machine (a program of timers run on one
worker, `async-a-cancelled-coroutine...`), and a gate that fails now and then costs more than the minutes it saves. A program whose interpreter runs would each cost seconds says so
with `// schedules: N` (the two programs that wait for four children); that keeps the gate from spending a minute and a half on twenty schedules of them.

Every command of `tools/gate/` takes the machine-wide lock for its whole run, `selftime` among them (the landing holds it only while a step runs, and `selftime --follow` only while it measures one commit; `passedrows` and `selftime union`, a merge of text that a landing's rebase runs, take none): the lock of
`minimaxon-heavy.lock` in the directory of temporary files, as the library's `FileLock` takes it (`LockFileEx` of every byte on Windows, `flock` elsewhere; `tools/gate/sys/machinelock.maxon`), so that one gate or build runs on the machine
at a time, in whichever checkout (two at once take every core each and fail the tests that have deadlines). A process started under the holder,
which inherits `MINIMAXON_HEAVY_OWNER`, does not wait for it; a lock that its holder died with is taken over; and a command that has to wait prints
`waiting for another gate/build on this machine`. A heavy command that is run by hand takes the same lock as `gate locked -- <program> [args...]`, which runs the program in the directory it is started from, with its own standard streams, and exits with its code.

Every step prints its time when it ends with the processors it used (the machine's busy time across the step, from `Process.machineCpu`, over its wall time; `n/a` where the host gives no reading), and the gate ends,
passed or failed, with its steps by time and their processor use, the total, and then the table of the lanes and phases of a concurrent run: each lane's wall time and busy time (its steps' summed), each phase's bound (the larger of its longest lane's wall time and its busy time over the processor count, the least a run of its lanes at once takes), the bounds summed with their share of the run's wall time, and the processor count. The steps that run alone (the steps before the suites, the prelude, the proof that the seed reproduces itself) are a phase of one lane each; a step of the second phase may run before the end of the first in this one process. The spec step replays instead of running when it can: a full spec run
of the gate or of `gate specs --record` with no file named keeps the result of every test in `bin\spec-results.txt`
(`spec-test specs --save-results=`) and, when it has ended and nothing it read changed while it ran, a stamp of everything the results
follow in `bin\spec-results.stamp`: the compiler executable's bytes, every file of `specs/` but `passed.txt`, of `runtime/` and of
`stdlib/`, the runner's flags and the environment its programs inherit (`MAXON_MAX_PROCS`,
`MAXON_HASH_SEED`, `MAXON_HASH_TIER`, `MAXON_RUN_CACHE_ROOT`). The gate's `spec-test specs --require-passed` whose stamp is the same takes the results from the
file (`--replay-results=`) and counts them against the current `specs/passed.txt`, but runs again every test of that list that did not pass in the kept run
(failed, lost or skipped), so a failure by chance (a timing test on a loaded machine) is never the verdict of a retry, and the run writes the results of every test again
(`--save-results=` to the same file); a test that is not on the list is replayed as it was, since its failure fails nothing. It fails exactly when a run would, and it
prints `replayed:` and the stamp's id. A missing stamp, any input that differs, a run that did not end, or a file that is not of
the same tests in the same order (the runner refuses it with code 3) runs every test. `gate specs --record` and the gate pin `MAXON_HASH_SEED` and `MAXON_HASH_TIER=software` the same way (`pinHashSeed`), since the stamp holds them, and the pins hold for every program the runner starts, since a runner builds each as `--hash-env` does: the interpreter has the software tier alone, so the pinned tier keeps a map's order the same natively and interpreted; the AES tier has its own tests (`tests/runtime/the-hash-tiers-fold-spans-as-maxons-do.maxon`, and `tests/library/a-string-keyed-map-works-under-the-best-hash-tier.maxon`, which runs itself under the best tier). **Record through the gate**: `.\tools\gate.ps1 specs --record` writes `specs/passed.txt` again from a run of `specs/` as it is, under the same pins and with `--sanitize`, as the spec step runs it, and it is what the spec step's hint names; `maxon spec-test specs --record-passed` run by hand has no pins, so under the processor's AES hash tier it can record a test that the gate's pinned software tier fails (main went red so), and no landing script records that way. The gate's run of named spec files (`--only=`) neither keeps nor replays its full-run results file.

**The memcheck of a preempted program.** The step `memcheck of a preempted program` (`tools/gate/suites/memcheck.maxon`, of the part `run`) builds
one program of the corpus for x64 Linux with `--fast-preemption` and runs it under valgrind's memcheck on one processor, on x64 Linux and under WSL on
Windows. It fails when memcheck reports or suppresses any error, and when the program's own counts (`MAXON_COUNT_PREEMPTS=on`) say that no
green thread was stopped. A machine whose Linux has no valgrind skips the step by name; in CI (`CI` set), whose x64 Linux lane installs valgrind,
its absence fails the step.

**`wasm32-wasi`'s own list.** A run for `wasm32-wasi` (`spec-test --target=wasm32-wasi`) is held to the unscoped rows of `specs/passed.wasm32-wasi.txt`, not of `specs/passed.txt` (`passedListNameFor`, `keepsOwnList` of `maxon-bin/driver/passedlist.maxon`): its programs run a part of the language that the rows recorded on the native targets are not held to. Its rows have no scope, since one target records them, and the native runs never read it. **Scoped rows of `specs/passed.txt`.** A pass that one platform saw is not a pass that every platform is held to (Windows landings once recorded five tests that fail on macOS and Linux, which CI then lost). A row is `file.md: test`, which every target is held to, and that stays the normal form: nothing is rewritten for the rows that exist. A row may carry a scope after one space and an `@`, `file.md: test @x64-windows,x64-linux`, and then only the targets it names are held to it. The grammar is defined once, in `maxon-bin/driver/passedlist.maxon` (`scopeMarker`, `scopeSeparator`, `recordingHosts`, `parsePassedRow`), which the runner enforces, and `tools/gate/passedrows` reads the same one for the landing's merge (its test `the grammar of the scopes is the runners` holds the two together). A scope names **recording hosts** only, in this order and each once: `x64-windows` (the Windows gate and its landings), `x64-linux` (the cloud agent's container and any Linux gate) and `arm64-macos` (the Mac's landings); the Windows gate runs every spec test for `x64-windows`, and under WSL the tests that another host'"'"'s pass leaves for `x64-linux` to record (the step below). `arm64-linux` runs the spec tests in CI only and never records: it holds the unscoped rows and is held to no scoped one, and `--record-passed` on it is refused. A row that is malformed, or whose scope names another target, names one twice or names them out of order, refuses the whole list loudly (the runner exits 1 and names the line; the landing's merge stops and names the side) rather than guessing. **One row to a test**: a list that holds a test twice (a three-way merge by git can leave two lines of one test, with no conflict marker, when each side gave its row other hosts) reads as one row to every reader, the runner (`withOneRowToATest` in `maxon-bin/driver/passedlist.maxon`, which `passedRowsOf` ends with) and the gate (`withOneRowToATest` in `tools/gate/passedrows`, which `parseRows` ends with): the scopes are united in the order of the hosts and a row with no scope wins, so a host's scope is never lost to the line that is read last, and the record step writes one line to the test. **Require**: a host is held only to the rows that are unscoped or name it; a scoped row outside its host's scope is kept in the list silently and is never `LOST` (as a test that the target's skip leaves out is not, `SpecRun.skippedForHost`), and one inside it is held as any row is. The count that may only go up is the host's own: each target is held to its rows. **Record**: a recording host adds a new pass scoped to itself (`file.md: test @arm64-macos`), adds itself to the scope of a scoped row it passes (in the order of the hosts), never removes another host from a scope and never scopes a row that every target holds. The suffix drops when the scope covers every recording host that runs the test, less the targets that its own markers leave out (`runTargets`: `unsupported-targets`, `skip-on`, a facility the target's system lacks), so a row for a test that only one recording host runs is never scoped. The spec step prints how many of the listed rows are scoped (`2 of the 10145 listed rows are scoped`) and the full gate (`check`, not `--focused`) also prints each scoped row with its scope, so a pass that only some platforms have seen stays in view until the others record it. **Recording x64-linux on Windows** (`recordOnLinux` in `tools/gate/specs/run.maxon`, the step `specs on x64-linux`): the Windows gate's record path (`gate specs --record`) ends, once the host's own run has recorded, with a run for `x64-linux` of the spec tests that another host'"'"'s pass leaves it to record, a row of the list scoped without `x64-linux` and a test with no row that this machine'"'"'s own target skips by its `unsupported-targets` marker and `x64-linux` runs, and of no other test: `maxon spec-test specs --target=x64-linux --record-passed --only-scoped-elsewhere`, the executables started through WSL as the corpus's `x64-linux` lane starts them (`--target` on the spec files compiles for the target and runs through `runnerFor(target)`; a target with no runner on the host is refused, as before, unless `--compile-only`). Each test that passes adds `x64-linux` to its row's scope (the scope drops when that covers every recording host that runs the test), and one that fails stays as it was, its `FAIL` line printed; a test with no row gains one scoped to `x64-linux`, the step touches no row that every target holds, and a row that already names `x64-linux` is not run, since the Linux gate holds it. The step asks the runner which tests it selects (the listing of the same run, `--list --json`, which starts no Linux program) and decides from that alone, never from the list or the markers itself. Its line says how many tests lacked `x64-linux`, the counts, how many gained it and how long it took. Without WSL or a distribution it prints one line and skips, and a run that selects no test prints that. `--only-scoped-elsewhere` leaves out every test but those of the rows that the list holds under a scope that leaves the run's target out and those with no row that the machine's own target skips by a marker and the run's target runs (counted as `not a test that another host's pass leaves for this target to record`; on a machine of the run's own target the second kind is empty), and keeps the others' rows as they are. `arm64-linux` still never records. The landing's merge of a conflict in the list (`gate passedrows union`) is the union of the rows as before, a row both sides hold having the union of their scopes in the order of the hosts, and a row that is unscoped on either side being unscoped; a row a side deleted stays deleted. Scopes are written by the runner alone: a row is never scoped, unscoped or widened by hand, except to rescope rows that a host recorded and other platforms fail (a deliberate manual change, said so in its commit message), because a pass recorded under no scope on a platform that cannot reproduce it makes CI lose it. A recording run of named files (`--only=`: the landing's `spec cases`, `gate specs --record <file.md>...`) rewrites the row of every test it ran, drops the rows of a selected file's tests that the file no longer holds and every row of a named file that is gone, and writes every other row back byte for byte, scope included; its `--require-passed` holds the host to the listed rows of its own tests alone, and the whole list is held by CI's full spec step.

**`bin\` cleans itself.** Every command of `tools/gate/` that takes the machine's lock (every one but `land`, `passedrows`, `selftime union` and `selftime --follow`)
starts with `cleanBin` (`tools/gate/bindir`), once the lock is held and not in a process that runs under its holder, which
removes from `bin\` what no tool of the repository owns and what a step left behind, one line naming each (`bin: removed t.exe: ...`); it
touches nothing outside `bin\` and never `maxon-bin\.maxon\maxon.exe` or its stamp, the compiler that `gate suites` is given, or the
cache root `MAXON_RUN_CACHE_ROOT` names. `owners` in `tools/gate/bindir` is the one list of what is owned, each name with the tool that writes
it: the compiler and its stamp, `gate` and its fingerprint, the spec results and the stamps, the caches, the benchmarks' programs and the `.staging-<digest>`
directory that every build leaves beside its output, which holds the lock of that output's builds, are kept; the compilers of a
chain (`c0` to `c3`), the seeds of a renewal, `selftest-<target>`, what a spec test writes beside the compiler and `selftime-*` belong to a step, which removes them when it passes; one
that fails leaves its compilers to be looked at, and the next command removes them. A tool that writes a new name in `bin\` adds it to the list.
A profile built to `bin\prof.exe` is scratch, and the next gate removes it.


There are three kinds of test. **Corpus tests** run whole programs through `maxon corpus`. **The compiler's own
tests** belong to the modules they test, so a change to one module is tested by compiling that module, the modules it names
and the runtime, never the whole compiler (`test maxon-bin/table` compiles `table` and the runtime). A module's tests may use only
what the module may name; a test that needs a module above its own is a layering fault, kept in the lowest module that may name
all it needs: the tests of the IR verifier on hand-built IR (`maxon-bin/interp/verify.maxtest`) and of SSA construction and the fold
pass (`maxon-bin/interp/ssa.maxtest`, `fold.maxtest`) run their IR on the interpreter and through the backend, so they are
`interp`'s; the declare's and the bodies' tests (`maxon-bin/driver/declare.maxtest`, `bodies.maxtest`) and the chain of 200000
terms (`maxon-bin/driver/codegen.maxtest`) compile source through the front end, so they are the driver's, as are its timings.
Helpers that the tests of several modules use have one home, the lowest module that may name all they need
(`maxon-bin/table/testing.maxon`, `maxon-bin/ir/testing.maxon`, `maxon-bin/backend/testing.maxon`), since a module's tests may name only
what the module may; they are exported source of that module, which the linker leaves out of every executable that does not
call them. The tests (`test` declarations in each module's `.maxtest` files, run by `maxon test maxon-bin/<module>` or all of them by `maxon selftest`) test the compiler's parts on programs and IR built by hand. The tests of `tools/gen/`
and `tools/gate/` are `.maxtest` files of their modules too (the steps `generators' tests` and `gate's tests`), and `tests/servers/`, the servers' corpus, is a project of its own run by `maxon test tests/servers` (the step `server tests`); the
encoders are proved against real bytes by `maxon-bin/backend/golden.maxtest`.

Each `tests/**/*.maxon` is one program, except under `tests/modules/`, where each directory is a project and its files,
at any depth, carry the directives: the runner reads its source files as the project loads them, then every other file of Maxon text
below it (its `.maxproj`, `.maxtasks` and `.maxtest` files, and those in a directory that discovery leaves out). A case of `tests/modules/` one of whose files has a line `// build: [words]`,
`// run: [words]`, `// test: [words]` or `// execute: [words]` is a run of that command, and runs that one command line: a second such
line, in any of its files, is refused, naming its file (`maxon-bin/driver/buildcase.maxon`): the runner copies it to a
directory of its own (a directory below one that holds no source, so that the project around it is the case alone, whatever the
temporary directory holds), runs the run's copy of its compiler (`checkout.compilerOfRun`) with `build`, `run`, `test` or `execute` with the words there, for the host only, and holds the
exit code to `// expect-exit:`, standard output to the `//>` lines (in which `<exe>` makes the rest of the line a path from the case's directory, written with `/` and no extension, that stands for the executable there as the host spells it) or, where it has any, to hold the text of each
`// expect-stdout:` line (where `<case-json>` stands for the directory the case runs in as a JSON string spells it, quotes included), standard error to hold the text of each `// expect-stderr:` line, and each `// expect-file: <path>` to name an executable the build wrote (the host's extension added). The runner (`maxon-bin/driver/test.maxon`) compiles every program to an executable, a program that
must fail included, because some errors come after type checking (lowering refuses what has no native code yet), in
the same process; the runtime is loaded, checked and compiled once per run and frozen, and each test is added to a copy of
that project and linked with its code, which every compile only reads (`SharedRuntime` in `maxon-bin/driver/compile.maxon`, which a run of many spec tests extends with the standard library, see `maxon spec-test <specs-dir>`; the
link lays the frozen units out between the program's own, `backend.LinkUnits`). The corpus and the spec tests run on
the lanes of a parallel loop, on every core (`maxon-bin/driver/runner.maxon`): a lane asks the board, a service, for work and is
given a test to compile, one execute of the task graph per test, or a compiled test whose executable it runs, and rests on a
signal the board ends when it has none to give; the board keeps a slot for each test's result, starts tests while
fewer than twice the workers are under way, lets at most a cap of executables run at once (half the workers, at least 1 and
at most 8, or `--executables=N`; a lane waits while the executable it runs runs, so the cap keeps the others
compiling, and the machine's load bounded, since each executable may start a worker per processor), and takes the results in, in the
order of the tests, as soon as every one before them is in: the lines print as the run goes and are, with the summary, the
same at any number of workers (`MAXON_MAX_PROCS`, which the executables inherit). A program under `tests/check/` is only
compiled: one that expects no error must compile clean, and none is run. Any other program that compiles is run twice, as the executable and under the tracking interpreter
(see "The interpreter"), from the IR that the native build lowered, and both must give the stdout and the exit code the
directives say; the interpreter must also find no violation of the memory model, but for a program that expects the leak exit
(`// expect-exit: 99`), whose interpreted run must report leaks and nothing else, as its run of `--sanitize` must, and the executable, built with
`--count-allocations`, must end with no heap box live (a program that traps skips that check). A program that schedules behaviours runs under 20 schedules of the interpreter
(seeds 0 to 19), and every one must give the same stdout and exit code and no violation, as must the executable, whose
workers schedule it as the machine does, so the directives of such a program must say an output that does not depend
on the schedule: print only from messages that a service puts in order, such as one chain, or messages to one service.
A program that schedules so many behaviours that 20 schedules of the interpreter would cost seconds says how many it
runs under (`// schedules: N`).

A program that runs the scheduler runs natively more than once, each run another schedule, and every run must give
what the directives say: the runner knows it does from the link, which gives the scheduler only to a program whose code
reaches it (see "Main with or without the scheduler"), a test of the runtime that runs it by hand among them. It runs 2 times in a
run of the corpus, under the worker count of the runner's environment, which every executable
it starts inherits (`MAXON_MAX_PROCS`, else the machine's processors). `--repeat=N` makes each program N jobs, `file#1` to
`file#N` in the RUN, PASS and FAIL lines, each of which runs the executable once: the first copy compiles, and the others queue a
run of its executable, so the one compile serves them all, and the runner's window of executables runs the copies side by side, as
N hand-made copies of the program would. It combines with a path (`corpus tests/runtime/x.maxon --repeat=50`), with a directory
and with `--behaviours` (then it repeats the runs of each program's behaviours, under each worker count). The summary adds
`N runs of each, F failed runs`, and a failed copy's message is listed as any failure's is. A program that says `// runs: alone`
is not run beside anything: its copies run one after another, so `--repeat` is there for repetition and not for load. The
25-copy batch of `tests/runtime/green-preempt-runtime.maxon` is what this was made for: it reproduced in minutes a failure of a
per-processor timer that the gates had seen once. `--compile-only` compiles every program and runs none, for any target (the gate holds `tests/bench/`, the corpus for the targets the host does not run and the spec tests for one of them, to the compiler with it). `--runner-records` (with `--runner=`, for the corpus) says that the runner only keeps each run for another machine to make and gives no result of it, so a run that fails does not end the runs asked for after it. `--behaviours` runs only those programs, and
only natively, which is how a program meets other worker counts: the gate runs the corpus with the machine's count,
which holds every program to the interpreter too, and then `corpus --behaviours --worker-counts=1,2,4`:
the programs are compiled once and each executable is run under each count in turn (twice each), with its `MAXON_MAX_PROCS` set for it
alone (and `WSLENV` naming it, for WSL), so the runner keeps its own width; so the gate runs each such program 8 times natively under four counts; it compiles only the
programs that have one of the words `async`, `sleep`, `Scheduler`, `parallel`, `spawn`, `post`, `notifyAfter` and `Timer` in a file, name a support file (whose text is not read for them), or are tests of the runtime, and
leaves out the rest uncounted. A soak
is the same flags with `--repeat=300`, which runs 300 copies of each program under each count. A failure names the copy and the worker count. Programs of
`tests/library/` hold one path of the runtime each to it (a frozen value shared into messages to many services, services
spawned from services to a depth, `Process.setExitCode` ordered by one service's messages).

Each run of a program's executable, whatever the mode (a run under a worker count, a rerun of `--behaviours`, the build with
`--sanitize`, a run under WSL for `--target=x64-linux`, a project of `tests/modules/`), starts in a working directory of its own, an
empty directory in the run's temporary directory that the runner removes when the run ends, and never the checkout's root. A program
that writes a file by a relative path therefore writes it there, and one that a panic, a deadline or a kill ends before it removes
its file leaves nothing in the tree. A run that leaves any entry in it fails, whatever else it gave, and the failure names each, as
`left working-directory/<name>`. The interpreter's run is in its own model of the files, which has a working directory of its own.

A program under `tests/library/` is staged in the library tier, as maxon's spec runner stages a case marked `tier: stdlib`,
so it may go through the doors of maxon's raw surface (see "Modules"), the buffer cursor of "Borrowing values" among them;
it is run as any other program is, natively and under the interpreter. A line `// tier: stdlib/<module>`, a module that `stdlib/files.txt`
lists, stages it in that module instead, which it sees as a file of the module does, the files of tests that `test` of the module compiles
without `--manual` included, whose helpers it may call (`project.addStagedTestFiles`; see "The lint tier"). Its place and that line decide
it, at its discovery (`project.tierOf`, `project.libraryStagingOf`, read from the text discovery has: the file, or an editor's
buffer), so the corpus, `maxon check <file>`, `maxon build <file>`, `fix` and the language server stage it alike; `Options.stagesInLibrary`
stages only a source at no such path (a spec case, a generated program), and every stage after discovery reads the modules' tier. A
line that names no tier of the library (neither `stdlib` nor `stdlib/` and a listed module) is `E1910` on that line, and the file is still
checked, staged in the library's root; a file with no such line is staged in the root.

A program of the corpus may share code with others through support files, the `.maxon` files below `tests/support/`. A line
`// with: <name>` names one, by its path there with `/` between its parts and without the extension (`// with: with_directive` is
`tests/support/with_directive.maxon`), one line for each, and the program is compiled with each as a further file of its own module, in the
program's tier: what a support file offers is `export`ed, and is named bare. A test of the runtime names files that go through the
runtime's doors, which are below `tests/support/runtime/` (`// with: runtime/<name>`), so that each is in the runtime's tier by itself too, and a
test of the library that shares what only the library tier may do names files below `tests/support/library/` (`// with: library/<name>`), each of
which is staged by itself where its own `// tier:` line says, as a test of the library is.
The line binds in a program of one file below the home's own `tests/`, as `// tier:` does, and in the file that is compiled alone: a
support file's own `// with:` lines are not followed. Discovery decides it (`project.supportFilesOf`, from
`project.discoverSingleFile`), so the corpus, `check`, `build`, `execute`, `fix`, `lint` and the language server compile the program with
the same files; `fmt` lays out each file by itself. The language server reads the line and an open support file from the editor's
buffers, as it reads the files of a project, a support file that the disk does not hold yet among them, and checks the program again when
a support file changes in the editor or on disk. A name of no support file, or one spelled in another case than the file, is `E1912` on its line, and the
program is still checked, without it. `fix` and a rename change the program alone and no support file. The support files are sources
of the program's build record, so a build after a change of one compiles.

A support file is no program: the corpus leaves `tests/support/` out of its walk and refuses a path of it. `check` and `lint` take one by
itself, with no `main`, and only there is it linted: what it exports counts as used, since the programs that name it use it, and an
unexported declaration that nothing live names is `E3219`. The lint of a program reports nothing in the support files it names, so a
function of one that the program does not call is no finding of it.

A test waits for an event: a line or the end of a child's output, the end of an open process (`waitExit`; opened before it is killed, so that its id is
its own), the reply of a service. These support files bring the rest to one:

| `// with:` | What it gives |
|---|---|
| `rendezvous` | A process that no pipe of the test reaches (a detached one, an orphan, one whose pipes are the subject) says a line to the test over a loopback connection and, where the test needs it there, is held until the test lets it go: `Rendezvous.open`, `met` and `told` in the test, `tellTest` and `heldByTest` in the process, and `servedAsMember`, by which a shell runs the program again for a step of its own (`"$0" await "$1" trapped`). The wait is bounded, and its failure names the step; waits in a row share one `StepsBound` (`metBy`), so that they end together inside the runner's deadline. |
| `runs` | What the tests share whose run goes in a coroutine while the test waits for the run's processes: `fedRun`, `heldRun`, `endedRun` and `exitedRun` are each told how the run is to end, and any other end, a refused start or a deadline that comes first, fails the test at once with the run's own reason and what its processes had written. |
| `holders` | What the tests of a run share whose child leaves a process that holds the child's pipes: `HolderPlaces`, where the holder and the child come to the test, `holderSet`, which returns once the holder holds the pipes and the child has written all it writes and has been let go, and `SetHolder`, the holder, opened by the identity it says (`endedByRun`, `endsOnceLetGo`). Named beside `rendezvous`, `runs` and `ends`. |
| `ends` | The end of a process that a test has done what ends, waited for with no limit of the test's own: `awaitedEnd` (a wait with no deadline, whose failure prints a line of its own), `endedByItsKill` (a kill, then that wait, printing a refused kill) and `endedOf` (the answer of a wait that had no deadline). A process that the runner's end of the test's tree may not reach is waited for under a guard instead, `endedOrKilled`, which is generous, inside the test's `deadline-ms`, says what it found and kills what is left. |
| `library/breaks` | What the tests of a console's break share: `inputEnded`, where a child waits for a signal or a break that alone ends it, `exitCodeOf`, the exit code of the middle child that a test waits for with no deadline (`noDeadline`) and the line that says why it has none, and `stepOutcome` with the codes of the steps of a middle child that failed (`spawnFailed`, `noProcessId`, `openFailed`, `breakRefused`, `waitFailed`). |
| `runtime/members` | The same for a test of the runtime, on the runtime's own sockets, with `spawnDetached`, `spawnMember` and `spawnSelf`, which start such a process, and `awaitHeld`, which waits in a blocking call until a hold of `testWatch`'s word has caught its thread; `startHeld` starts a green thread that is to be caught so, and fails the test with the step's name where the thread returns first. A state of the runtime itself is `watchUntil`'s (below). |
| `runtime/ends` | An end of the program's descendants (`endBegun`), or of an open process's tree (`treeEndBegun`), on a green thread of its own, while the test answers the hold it is stopped at; `endReturned` and what the end answered (`endAnswer`, `endIsComplete`, `endReport`, `endNames`). `namesAlone` is whether a report names one process and no other, and writes the answer and the report to the test's output where it does not; `descendantsEnded` is an end with no hold, and gives its report. With it what a test asks of the processes such an end meets: `opened`, `openHasEnded`, on Linux `parentOf`, on macOS `killedWhole`, which returns once a killed process's exit is over. Named with `runtime/members`. |
| `runtime/runs` | The runs that a test of the runtime waits for by their handle: `runStarted`, `runOutput` (a run that does not exit 0 fails the test with what it wrote to its errors), `runEnded` (the kind of a run's result and the streams it names held), `memberRun` (a run that is a member, `runtime/members`), `scriptRun` on Linux and macOS, and `shellRun`, `middleOutput` (this program again, with a console of its own) and `listedChildren` (the children of a process, as the system lists them) on Windows. Named with `runtime/members`. |
| `runtime/cancelledruns` | A green thread that collects a run and that the test cancels (`newCollector`, `startCollector`), the states of the run that the test puts the cancel at (`awaitExitWaited`, `awaitOutputWaited`), what the collect gave (`runResult`), and what became of the child it left: `leftRunning`, a member that still runs, and `reapedText`, its reap once it has exited. Named with `runtime/members`, `runtime/runs`, `runtime/looks` and `runtime/watches`. |
| `runtime/watches` | The states of the runtime that its tests wait for most, each a `watchUntil` (below): `awaitParked`, a green thread waits in a park; `awaitGreenHeld`, a green thread that a debugger holds (`holdGreen`, which writes the hold and lifts it) is off the run queues; `awaitReadWaits`, one waits for an event entry to become readable; `awaitStreamRead`, a reader waits on the pipe of a run's stream; and `awaitCount`, a count that the test's own green threads step with `countTold` has come to a value. |
| `runtime/drains` | The parties of a test of the drain's end: main holds the event queue's claim (`claimQueue`, `giveClaimBack`), so that no thread takes an event before the test says who does, also with a green thread that waits for a user event (`claimedWaiter`); `startParty` starts a green thread, `awaitPlaced` returns once every one is at its place, and `takeIsHeld` and `onlyTwoRunPastMain` are conditions of a watch (`watchUntil`, `watchOnThread`). |
| `runtime/outlasting` | A blocking call that outlasts `main`'s return and that only another green thread ends (`callUntilWoken`, `endCall`), and the test's thread that acts once the drain's end has been asked over the call (`afterAsk`, `signalsAfterAsk`). |
| `runtime/keepers` | The green threads that keep every processor busy as `main` returns, none of which parks or is preempted (`newKeepers`, `keepProcessors`), until `letKeepersGo` ends them; `outlastsMain` and `yieldUntilLetGo` are the waits of the one that shares main's processor. |
| `runtime/polls` | A socket and its peer on the loopback, registered once main holds the event queue's claim (`claimedPair`, `pairEntry`, `pairPeerEnd`, `pairClose`), with a green thread that waits to read what never comes (`pairReader`) and one that waits to write (`pairWriter`); on Windows `awaitPollStartHeld` returns once a thread is held before it makes a socket's poll, and `awaitOwedAwaited` once a take waits for the completion of a cancelled one. Named with `runtime/drains` and `runtime/members`. |
| `runtime/threads` | `startTestThread`, a thread beside the scheduler's own that holds no processor and runs the test's code with one argument (`testThreadArgument`) until `endTestThread`; `readyFromTestThread` has it queue a green thread that waits in a park. |
| `runtime/lots` | `lotStarted` and `lotAwaited`: the green threads that a test starts with one code and one argument, as many as it needs, and the end of all of them. |
| `runtime/pipes` | `pipelessWait` and `heldPipe`: the wait of a run with no child, and the pipe of one of its streams, whose write end the test holds. |
| `looks`, `runtime/looks` | `lookUntil(<state>, ...)`, for a state that nothing reports. `runtime/looks` also has `isStopped` and `isReaped`, one look each, for a test that asks where a process stands after an event. |

Where the state a test needs has no event, it calls `lookUntil`, whose states are the members of `UnsignalledState`. A member's comment says why
nothing reports it. A state gets a member only when its event was looked for on every host the test runs on. The members are the closed list of
the waits ledger (above), which holds every other loop of a test that sleeps or yields to a row with its reason; a spec case and a file of tests,
which can name no support file, have their states in `tools/waits/states.tsv`.

A `.fix` file under `tests/fix/` is a case of `maxon fix`: the program, fixed, must check clean in at most two rounds and be the text
of the `.fixed` file beside it; a program of one file whose first line is `// expect-error: <code>` must be left with that error first
instead, where its fix is a choice that `fix` leaves to the author (see "A value has one owner" in DIFFERENCES.md). A file of `// --- file: <path>` sections is a project; when its first line is `// spec test expects: <code>`
it is the program of a spec test that expects that compile error, fixed as `fix --choices specs` fixes one (the names of another directory's
declarations written with their module first, the fixes halting at the expected error), and it must be left with that error first
instead of clean; when its first line is `// tier: library`, its files
are the standard library's instead, each at its path below the library's directory, so that the first directories are modules or group directories of the library
and the fixes only a library module gets apply (the function `<module>Anchor` that names another module, which a module needs to call a member of that module's extension, is added once,
to the module's first file, whichever of its files call: `library-anchor-once`). A `.md.fix` file is a spec file, whose tests are fixed as `fix --choices specs` fixes
them, on the host's targets alone: one run must make the `.md.fixed` file beside it, and a second run over that must change nothing,
since fix fixes each test again as its fixes left it until a pass changes nothing.

A program under `tests/ir/` holds the optimized IR of its functions to claims, so that a regression in generated code fails the
gate (`maxon-bin/driver/irexpect.maxon`). It must compile clean and is never run. Its `// expect-ir:` directives each name a function by
the symbol the IR text gives it (`sum`, `Counter.bump`, `first[Count]`) and say one of `<function> has no <op>`, `<function> has some <op>`,
`<function> has <N> <op>`, `<function> calls <symbol>`, `<function> does not call <symbol>`, `<function> has no frame boxes` or
`<function> has <N> frame boxes`, where `<op>` is an IR operation as
`--emit-ir` prints it after the optimizer (`bounds`, `length.array`, `add.u`; written without its dotted ending, as `add` or `cmp`, it
is every operation that begins so), `<symbol>` a function of the program or a runtime entry (`rt.array.elem`), and the frame boxes the
count that the function's header gives (`frame boxes N`, left out when it is 0). The runner reads the text
of the IR that the program's own compile made, in memory (`Options.keepsIrText`, `ir.moduleIrText`), with no file written, and always
for the host's target, so that no result depends on the target: a run for another target leaves these programs out as unsupported on this target.
A directive that names a function that the IR does not have, an operation that the printer has no name for (`ir.printedOpNames`,
generated from the IR table), or a symbol that is neither a function of the program nor a runtime entry (`ir.rtTexts`) fails the test,
as does a program of `tests/ir/` with no directive, or a directive outside `tests/ir/`, `tests/runtime/` and the projects of `tests/modules/`. A directive reads only the names of operations and symbols, never a
register, a block, the order of the lines or their layout, so that a change in how code is generated that keeps what a test is about does not
fail it: a test says `has no`, `has some`, `calls` or `does not call` where it can, and an exact count only where the number is the property,
which a comment in the test says. The gate needs no step of its own, since `test` runs every program under `tests/`. `maxon ircount <file.ir>
(op=NAME|call=SYMBOL)...` counts operations and calls in an `--emit-ir` file by the same code, which `gate selfab` uses for its counts of `bounds` and of calls of
`rt.panicEmptySlot`. A directory under the corpus (`corpus tests/ir`, `corpus tests/modules`) runs the jobs the whole corpus has in it, under the same
names and tiers, its projects of `tests/modules/` included; only `tests/bench/`, which the corpus leaves out, and a directory under no
`tests` directory are a root of their own.

A program under `tests/runtime/` is a test of the runtime: it is
compiled as a module of its own in the runtime's tier (`compileRuntimeTest`, `ModuleTier.testsRuntime`) that sees every declaration of the runtime's module behind its own names, so a name it declares is its own where the runtime declares one too, now or later, and it may call the runtime's functions and the
`__Raw` intrinsics, and holds `main`. Its place alone makes it one (`project.tierOf`: a `.maxon` file below the `runtime`
directory of the home's own corpus, the file's physical place compared with the physical place of each tier's directory, every
link along it and the file itself followed: a link that leads into the tier makes its file a test, a link inside the tier that
leads out of it does not, and a network path to a file of the corpus, `\\localhost\c$\...` on Windows, is another place and so
ordinary; only a checkout's home has a corpus, `project.homeFrom`, and a directory called `tests` anywhere else grants no
tier), and the corpus, `maxon check <file>`, `maxon build <file>` and the language
server's check of the open document all ask that one predicate and load it the same way (`project.discoverSingleFile`), so no
command reports a call there as `E3152` that the corpus compiles. It is run natively, since the interpreter does not run the runtime's source, and, when its targets include x64-linux, a second time on the machine model by a job of its own (`name [model]`; see "The machine model"). It may
carry `// expect-ir:` directives as well, which are held, before it runs, to the host's IR of the compile, its own functions' and
the runtime's (so a claim may be about code only the runtime can write, such as a vector's); a run for another target runs it
without them. A project of `tests/modules/` carries them too, in any of its files, and its compile is held to them before the
program runs, as a test of the runtime's is.
`tests/runtime/scheduler.maxon` tests the scheduler alone: it builds behaviour records by hand.
A test of the runtime holds the runtime at a point that its timing cannot reach through the hold set, a few words of the scheduler's record from `schedTestHoldsOffset` (the `bitset` row of `maxon-bin/backend/abi.tsv`, which gives their count, `testHoldWords`). Each of its bits, a hold or the mark that its held party sets, is a `bit` row there that names its word (its slot) and its place in it, so that `tools/gen/abi` refuses two at one slot and place, a slot past the set, a place among the tag's bits, and another row of the record inside the set. A bit's value carries its word as a tag: the top `testHoldWords` bits, one set for its word, above its place. Only the doors of `runtime/sched.maxon` read and change the set: `testHeld` looks at bits of one word, `holdAt` and `holdUntil` hold a party, and `testHoldsChange` clears and sets bits. A value that names bits of two words is a panic in every door, whether a test holds it or not, whose message says to change them in two calls or put the bits in one word; `everyHold` (every bit of every word) may be given as a change's `clear:` alone, and a hold's mark or the bits it waits for may be 0, for none. So a hold and the private marks its held party sets are in one word, and the modes that hot paths read (`testWatch`, `testHoldNoPreempt` and the others) and the shared mark `testEndHeld` are in the first. A test of the runtime that waits until another party got somewhere polls nothing: it sets `testWatch` before it starts the party (`testHoldsChange`) and calls `watchUntil(condition, argument:)`, which sleeps in a blocking call until the condition, a function of one word given by its code address, gives `set`. The runtime says where a watch is to look again (`testStateChanged`, `runtime/sched.maxon`): a green thread has parked, a thread that idled its processor has stopped or waits in the event queue, the monitor's span as a running thread, in which it idles the processor it took, has ended, on Linux a child that the program started has been waited for (`descendantReaped`, `runtime/Process.maxon`), in an executable that counts its allocations the main thread has ended its drain and taken the exit claim (`drainScheduler`), and, under a test's hold alone, a waiter has published itself in its event entry and is kept from its park (`testHoldPublishedWaiter`) or a green thread holds its processor with no scheduling point (`holdProcessor`); a test's own green thread says it after its store of a word that a watch looks at. A test executable runs under a 10 second deadline (30 on every host for a spec test with a `deadline` line, see `spec-test specs`), and a program
that outlives it fails the test with `timed out`, a report that shows what the program wrote to each of its standard streams (of a long stream the first 20 lines and the last 20, each part at most 2000 bytes, with `...` between them: `shownStream`, which every report of a failed run uses, so that a panic's message, which comes before its stacks, is always shown) until its process tree was ended, so that a hang says where it stalled. The deadline asks the program for the dump of its runtime's state first (`Configuration.dumpGrace`, the runner's `dumpGraceMs`, at most 60 s, since a loaded machine may take many seconds to run the program again, and no longer than the program takes: SIGQUIT on Linux and macOS, the event `Local\maxon-dump-<pid>` on Windows) and gives it that long to write the dump and end, so the report's standard error of a program that runs the scheduler holds the dump whole, however long (`shownStream` shows a stream that holds the dump's first line from that line to its end, after what the program wrote before it, cut as any stream is): its first line `maxon: SIGQUIT: runtime state`, the scheduler's counts, a line of each made processor, of each thread and of each event entry in use, the stack of each green thread, and its last line. A run under the interpreter (each of a corpus program's schedules) has no deadline of the clock: its one bound is its step limit, 150 million instructions (`interp.defaultStepLimit`, about twice the most that any such run takes), a count the program decides, so that a run's verdict never follows the machine's load. The interpreter keeps the program's time on a clock of its own, on which sleeps and timers take no real time, a program whose threads all wait with no timer set ends in the runtime's deadlock abort, and its only real waits are on the children a program runs, under the deadlines the program gives them. A run past the limit fails as `timed out (interpreted): the interpreter ran past its step limit`, and a program of the corpus that does so is shrunk or says `// runs: manual`. The summary is `N passed, M failed, K unsupported on this target`, the
failures are listed, and the exit code is 0 when nothing failed. With `--verbose` a `RUN` line comes when a test starts, so a crash of the compiler, which ends the run, names the tests that were under way; those lines fall between the others as the timing does.

`maxon spec-test <specs-dir|file.md> [--verbose] [--skip-passed] [--record-passed] [--only=<file.md>]... [--network]` runs maxon's spec tests of `specs/` (`maxon-bin/driver/spec.maxon`; the format is that of maxon's `docs/SPECS.md`, see `specs/README.md`) in the same process, as behaviours, as the corpus runs. A test is compiled from memory (a multi-file test as a project of files held in memory, `project.loadFilesInto`) and run once, from an executable of its own in the run's directory of the temporary directory (`minimaxon-spec-<space>-<pid>`, the run's `Scratch`). Every program is built with `--poison-freed`, as maxon's runner builds it, so a read after a free reads `0x3F` bytes rather than what the box held (the runtime and every program of the run take it, a runtime switch). A case marked `<!-- AsyncTrace -->` is compiled on a third runtime, prepared with `--async-trace` as well; its ` ```stderr ` block pins the trace. With `--sanitize` each test that passes is compiled again on the twin of its runtime that is prepared with the switch (see "The sanitizer") and run once more, in `.spec-sanitized-<space>-<pid>` beside the specs directory, and fails only for a report of the sanitizer or a timeout, its output and exit code being the plain run's to judge. A compile-error test holds its `maxoncstderr` block (the one qualified for the run's target when there is one, else the unqualified one) to the compiler's diagnostics exactly, both trimmed: the lines `maxon` prints for them, sorted as it sorts them (`diagnosticsText`, the one rendering that the command line, the runner and `fix` share), after the fragment's path is made `<fragment>` (and, for a multi-file test, its lines the merged block's, any other place under its directory `<project>/<path>`, and every such path, in the place or in the message, spelled with `/`, so that a block holds on every host), so the message, the notes, the lines that continue a message, the place and the count of errors all match. `--update-errors` has the run write the compiler's text into the block of each test that fails only for that, which is a block that lists the compiler's codes in order: it rewrites the block that holds on the run's target when that block is the target's own or the target is the first one the test runs for that has no block of its own, and otherwise adds the text as a block ```` ```Maxoncstderr:<target> ```` after the unqualified one; a block that lists other codes fails and is left as it is (`errorsMint` in `maxon-bin/driver/spec.maxon`). A run test compares the exit code when a block gives one and always stdout and stderr, trimmed (a block that is not there asserts the stream is empty), as maxon's runner does, with the line number of a panic in a file that is not the program's own left out (see "Where it differs from Maxon" in DIFFERENCES.md: A panic inside the library reports this library's file, line and message). A spec file is read strictly before any test runs (`maxon-bin/driver/specread.maxon`, the closed tables of directives, case marks and kinds of block): a claim it refuses, such as an unknown directive or fence, a value a directive does not take, a comment line no directive claims or a list of targets naming none of this compiler's or every one of them, is a parse failure that refuses the run, `test: <file>:<line>: <reason>` on standard error and exit 1 (`docs/SPECS.md` lists them), and a comment line is read by `Markdown` with the white space at both ends of its body left out. It prints one line for each failed test (`FAIL file: test: what differed`; one that failed after its program ran ends with the pins it ran under, `; MAXON_HASH_SEED=<seed> MAXON_HASH_TIER=<tier>`, and a wrong exit code or a crash shows the end of each stream as a timeout does; a record whose text spans lines, such as one that holds a hung program's dump of its runtime state, has each line after its first indented four spaces, as `go test` indents a test's output under its result line, so the gate takes a record whole and no line a program wrote reads as a record of its own), the counts, and the skipped tests by reason, the most first; `--verbose` also prints a line for each test (a `RUN` line when it starts and its result in order, so a crash names the tests under way) and every reason. A test is skipped, with a reason it counts, when its source has a skip line, which names the filed issue the case waits on (`<!-- skip: ... maxon-lang/maxon#N ... -->`), or a `manual` line, or when a directive needs what the runner or the compiler lacks (`unsupported-targets` naming `x64-windows`, `network: live` in a run not given `--network`, as maxon's runner leaves those out by default, `host: ipv6` on a host that lacks IPv6). A test whose compile the run's target refuses with `E3104` (a call that lowers to a runtime entry the target has no implementation of), and that does not expect that code, is unsupported on the target, whatever its other errors: its reason is the refusal's line, `unsupported on wasm32-wasi: E3104 'Process.id' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation` (`targetRefusal`), counted with the other skips, and a listed test that falls to it is LOST under `--require-passed`; a test that expects `E3104` is judged against its block. A result block qualified for a target (`Stdout:x64-windows`, and so every kind of block: `exitcode`, `stdout`, `stderr`, `maxoncstderr`, `log-trace`) replaces the unqualified block of its kind on that target alone (`resultFence`); every other target runs the test and holds it to the unqualified block, as to any test. A test whose block has a `// --- stdlib-overlay: <file>` section, which maxon's runner writes at the top of that file of its library for the length of the test, or a `// --- runtime-file: <file>` section, which it adds to its runtime as a new file, is compiled against a copy of that tier of its own (`maxon-bin/driver/spectiers.maxon`, maxon's `SpecTestRunner.stageSourceTiers`): the copy is of the files a compile reads (the source and the ignore markers), made beside the test's executable, so tests at once share none, and removed after the compile; the compile is pointed at it by a home of the test's own (`ast.Home`), the other tier staying the run's, so a library section compiles on the run's runtime and a runtime section has its runtime compiled anew, whose errors are the test's. A copy rather than a view of the tier: every reader of a library or runtime file (the parse, the scan of the library's names and their index, the runtime's digest) reads the overlaid text where it reads any other, and the build cache, whose keys hold a module's text and never its directory, gives each unchanged module's unit as for any program and never an unchanged one for an overlaid module. A diagnostic in a staged section is reported at `<fragment>` and its line in the merged block, as maxon's runner maps it; `fix` checks the program of such a test against its staged library too and mends the program's files alone. `specs/passed.txt` lists the tests that have passed (one row per line, sorted by test: `file.md: test name`, which every target is held to, or `file.md: test name @x64-windows,x64-linux`, which only the targets it names are held to; see "Tests", scoped rows). `--require-passed` runs every test and fails the run when a listed one does not pass, printing `LOST file.md: test: what` for it (a failure, or `skipped: reason`) in place of its `FAIL` line, the count of them at the end, and `NEW file.md: test` for a test that passes and is not listed. `--skip-passed` leaves out, without compiling them, the listed tests (skipped under the reason `passed before (specs/passed.txt)`), runs the others, and prints `NEW` lines too; it cannot be given with `--require-passed`. A missing list is an error for both. `--require-passed` holds the host to the rows that are unscoped or name it, and a scoped row outside its scope is kept and never lost. `--record-passed` writes the list, and starts it when there is none (it is refused on a host that does not record, arm64-linux): the tests that passed in the run, a new one scoped to the host and a scoped one gaining it, and the listed tests that the run left out, failed or skipped for a reason of the runner, so a regression stays listed and goes on failing the gate; a listed test that carries a skip line is dropped, with a `DROPPED file.md: test: reason` line. `--only=<file.md>`, which may be repeated, takes the tests of the named files of the directory alone (a bare name, `abs.md`; one the directory does not hold is refused, except with `--record-passed`, where it is a deleted file whose rows are dropped), and `--filter=` composes with it. A recording run of part of the tests (`--only=`, `--filter=`, `--shard=`) rewrites the row of every test it ran, drops the rows of a selected file's tests that the file no longer holds, and writes every other row back byte for byte, scope included; with `--require-passed` it holds the host to the listed rows of the tests it ran alone. The gate runs `--require-passed`, and `gate specs --record [<file.md>...]` ends with a run that records, of every file or of the named ones. Every program runs in `.spec-run-<space>-<pid>` beside the specs directory, the checkout's root, as maxon's runner runs every test (`Subprocess.runInDirectory`), and its sanitized build's run does in `.spec-sanitized-<space>-<pid>`, beside it (a report ends a program before it removes what it made, so that directory is removed at the run's end without naming its entries, and only an entry it cannot remove fails the run), so that a test that writes a file by a relative path leaves nothing in the checkout: a test's relative paths are written against that depth (`../stdlib` is the checkout's library), so nothing depends on the runner's working directory or what lies beside the checkout; the run makes it empty at its start, after removing the `.spec-run-<space>-<pid>` that runs whose process has ended left (`scratch.ownAfterSweep`, the door `maxon test` makes its own scratch directories through; what it cannot remove is a line on standard error and changes no exit code), and it holds what the cases make and nothing of the run's: the executables, the tier copies and the build cache (`.build-cache`) are in the run's `Scratch` directory. After the counts the run prints each entry the cases left in it as `left .spec-run/<name>` (sorted) and removes it with `project.removeAfterRun`, the one removal of what a run made: it waits up to about 2 s for a file that another process holds (`Directory.afterRunWait`) and gives an entry that the system refuses to list or delete (a directory that a test denied itself and that its deadline ended before it restored it) its access back once (`icacls /reset`, `chmod u+rwx` elsewhere). An entry left in the directory, and one that stays when the run's own directories are removed (named in a line on standard error), make the run exit 1. A test that a directive keeps off the host's target (`unsupported on <target>`, `skipped on <target>: <reason>`), or that needs a capability the host lacks (`needs a host with IPv6 (host: ipv6), which this host lacks`), is skipped for the host (`SpecRun.skippedForHost`): a listed one was recorded on another system, and is kept in the list rather than lost. The capabilities of a host are one table, `HostCapability` (`maxon-bin/driver/hostcaps.maxon`), which gives each one's directive value, probe and reason. A run probes each capability that a test it runs names once, after it has selected its tests, and none when no such test names one, where its tests run: the capability's probe program (`HostCapability.probeSource`; `ipv6`: a listener bound to `::1` on port 0 and closed, as Go's `supportsIPv6` asks) is compiled on the run's runtime and started through the run's runner (WSL for `--target=x64-linux` on Windows), and exits 0 where the host has it and 1 where it lacks it; any other end of it (a compile error, a failed start, a crash, the deadline) stops the run with a panic that names the runner, and is never read as absent; a run that only compiles holds every capability present, since it runs nothing. What a run honours of the tests' directives (the network that `--network` includes and the capabilities found) is one value, `RunHonours`, which the spec runner, the corpus runner and `fix` read alike; `fix` holds every capability present, so it mends the tests that some host of the gate runs. `--save-results=file` writes what became of each selected test (a header, a line for each test in the run's order and a trailer that counts them, so that a file of a run that did not end is refused), and `--replay-results=file` takes the results from such a file instead of compiling and running those tests, then counts and prints them as a run does, so that `--require-passed` and `--record-passed` apply to them as to a run; both work with `--only=`, `--filter=` and `--shard=` (replay exits 3 when the kept file's tests do not match the run's in order) and are refused with `--skip-passed`, `--only-errors`, `--only-scoped-elsewhere`, `--compile-only` or an empty path, while the gate decides when its full-run file may be replayed (see "Tests"). How long a test's executable may run is the link's to say, the same for the spec tests and the corpus and for each one's run with `--sanitize` (`runDeadlineMs`): an executable whose link reaches a runtime entry that starts a process of the host (a `starts` row of `maxon-bin/ir/runtime_entries.tsv`: the start of every run and spawn, and a debuggee's launch) has `hostProcessDeadlineMs`, 30 seconds, since such a start on a machine whose cores are shared takes a large part of a second, and of seconds for Windows PowerShell, and any other executable 10 (`testRunDeadlineMs`); a program of the corpus that says `// deadline-ms: N`, and every case of a spec run given `--deadline-ms=N`, has N whatever its link. A spec run that has such a test pass ends with one line, `Host process starts: `, that gives the time of the run of each, in the order of the tests, so that the first of them, which starts its process cold, is read from a log (the gate prints it). `--list` prints the tests that a run with the same options selects, each one the run leaves out marked with why, and runs none (`--list --json` as one JSON document, CLI_REFERENCE.md); it is refused, with E1906, with `--record-passed`, `--require-passed`, `--save-results=` and `--replay-results=`, which act on the results of a run. `spec-test specs` alone reads and writes nothing. The compiled program reads the null device unless its test has a `stdin` line (`launch.maxon` gives every program of every runner its standard input in one place, so the runner's own never reaches it), and inherits the runner's environment, with what the run sets for every program it starts (`maxon-bin/driver/launch.maxon`, the one place a runner sets a program's environment, for the corpus, `fuzz` and the build cases as for the spec tests: the run's hash pins, `MAXON_HASH_SEED` and `MAXON_HASH_TIER`, and on macOS `MAXON_TRACK_DESCENDANTS=A<runner pid>-<serial>`, which has the program end the process groups it holds when it ends and name what it ended on standard error, taken out of what the test is compared on; `startedRun`, the one start of a program there, which `maxon test`'s launch of its executable of tests makes too, ends the program's process tree the moment it sees it exit (`Configuration.endsTreeAtExit`, Go's `exec.Cmd.Wait` with `WaitDelay` but with no grace), and through WSL the program's launcher ends its Linux tree once it has ended and names each process in a frame with the token (`Wsl.maxonRun`'s `endsTreeAtExit` and token, `Wsl.leftRunning`), a start that the distribution's shell or the launcher refuses is framed with it too (`WslStartFailure`) and is a program that did not start, reported as a native start's refusal is, where a program's own exit of 126 or 127 stays a run, and so is `wsl.exe`'s own failure, which exits past 255, no Linux program's status, and the run's deadline asks the Linux program for its dump and ends its tree through the launcher route that `Wsl.maxonRun` makes (`wsl.exe`'s own process reaches neither); every process those ends name, however the program ended, goes into one list, so that a case that leaves a process running fails, `the case left N process(es) running: <pid> <name>, ...; wait for the end of every process it starts before it ends, on its handle (the one its start gave, or `ProcessIdentity.open()`, then `waitExit`)`, and an end that could not end every one fails naming why, where on macOS the name of a process that executed as the end stopped it can be the image it was leaving, and what the end reaches is the tree a deadline ends (STDLIB_REFERENCE.md), on macOS the live members of the process groups the run and the program hold, so a process that left its group and whose parent has ended is not named) and what a directive sets for it alone, as maxon's runner does: `procs: N` sets `MAXON_MAX_PROCS=N`, `preempt: off` sets `MAXON_PREEMPT=off` and `env: NAME=VALUE` sets the variable as written, the three in the one list of assignments that the launch is given, which replace the run's pins and, through WSL, are named in `WSLENV`, so nothing sets a variable twice (an `env` line that names `MAXON_MAX_PROCS`, `MAXON_PREEMPT` or `MAXON_TRACK_DESCENDANTS` is a parse failure, as maxon's runner refuses it). `Args: ...` gives the program its arguments, split as maxon's runner splits them (a space separates, a double-quoted run is one argument and may be empty). `stdin: after "<line>"` has the launch (`fedRun`, the library's `runChildFedAfterLine` with `endsTreeAtExit`) give the program a pipe for its standard input, write maxon's line `hello` to it once a line of the program's standard output is `<line>`, and close it. `runs: alone` runs the test's program after every other test's, with nothing else under way, as a corpus program that says `// runs: alone` runs. `process: own` needs nothing, since every test's program is a process of its own. On macOS every test's program is signed as it is linked with the `com.apple.security.get-task-allow` entitlement, as every executable the compiler builds to run itself is (`Options.buildsToRun`, `backend.RuntimeOptions.attachable`: a plain ad-hoc signature with the entitlement's plist and DER blobs in special slots 5 and 7, see "Targets" in CLI_REFERENCE.md), since `task_for_pid` gives the task of a process only for such an image; a child case runs the program itself as the child, so one signature serves both. Each test is compiled alone, so there is no batch for such a test to be kept out of, as maxon's `SpecBatch` keeps a `SampledProcess` case apart. The macOS lanes of CI enable the developer tools first (`DevToolsSecurity -enable`), as maxon's do. A test marked `<!-- tier: stdlib -->` is compiled with its modules in the library tier (`ast.ModuleTier.stagedInLibrary`), as maxon's runner compiles it as a file of `stdlib/`: it may name maxon's raw surface (see "Modules"). A test marked `<!-- tier: stdlib/<module> -->`, a module that `stdlib/files.txt` lists (`stdlib/net/tls`; `isLibraryModule` of `maxon-bin/project/librarydirs_gen.maxon`, which `tools/gen/library` writes from the listing), is compiled in the library tier as a file of that module (`ast.ModuleTier.stagedModule`), as maxon's runner compiles it as a file of that directory: it sees the module's unmarked declarations and the unexported members its extensions add, and compiles with the module's files of tests that `test` compiles without `--manual`, whose helpers it may call (`project.addStagedTestFiles`; the replay seams of `net/tls` are such helpers, which no program outside it can name); a `tier` naming any other directory is a parse failure. **The library is compiled once for a run of many tests.** A run that names at least `sharedLibraryFromTests` (100) tests has the standard library compiled once, after the runtime (`SharedRuntime.prepare`, `LibraryBuild.prepare`): its modules are added to the runtime's project, checked and compiled to their units , and the project and the units are frozen. Each test is added to a copy of that project (`Options.sharesLibrary`) and linked with those units, so no test adds, parses, resolves, declares or checks a library module, which is nearly all of what a compile of a spec test did. A module that the run's tests are staged in and that has files of tests gets the library compiled once more, with those files (`SharedRuntime.staged`), which every test staged there shares, so such a test costs what any other does. What a library module's stages read is the library's source, the runtime, the target and `--count-allocations` (which the build cache's key of a module holds too, `cacheSetupOf`), and never a program, so what they make is one value for every program of the run: there is no entry to key, and no test can read a stale or foreign one. A test whose compile cannot use that project is compiled as before, on the run's own build cache (`compileSpecSource`): one with `<!-- DebugInfo -->`, whose library would need the spans it keeps, and one that stages a library or runtime of its own (above). A run that verifies the IR (`--verify-ir`) shares the library too: the runtime's and the library's functions pass the verifier once, as they are compiled for the run (`SharedRuntime.verifiesIr`; the program stage verifies the optimized IR of units as of an executable), and each test verifies its own. A library that does not compile leaves the run with none shared, and a test that names the broken module meets its error as it would without it.

**The spec tests on a library of their own each.** A run of 100 spec tests or more (`sharedLibraryFromTests` in `maxon-bin/driver/spec.maxon`) compiles
the standard library once, fully parsed, and every test on it, since that saves some fifteen milliseconds a test; so the reach that a
program's compile gives the library's scan (which library modules the words of the program reach, `maxon-bin/project/libscan.maxon`,
`reachedLibrary` in `maxon-bin/driver/tasks.maxon`) never applied to a test of a full run, and a change of it that left a program without a
module it needs passed the gate and CI, and failed the same spec file run alone (fewer than 100 tests) and the programs of a user.
`--no-shared-library` has the runner compile each test on the library its own reach scans however many tests the run has (one decision, `SpecOptions.sharesLibraryFor`), as a user's
program is, and `--only-errors` leaves out, as `--skip-passed` leaves out the passed ones (skipped under `expects no compile error`), the tests with no
`maxoncstderr` block: a module the reach lacks shows in a test that expects errors as an error that is missing or another, and the tests
that expect one are a sixth of the tests. On this 12-core machine the full run on the shared library takes 69 s, the errors alone on a library each 39 s and every test on a library each 234 s.
The step `specs unshared` of the spec lane, in every gate and in CI's full gate, is `spec-test specs --require-passed --no-shared-library --only-errors`: about 39 s here, and about 70 s on Linux, 150 s on Windows and 140 s on macOS added to CI's spec step,
which takes 2 to 4.5 minutes on the shared library. The focused gate runs neither: its `spec cases` compile each test of the spec files the change touches on a library of its own (`--no-shared-library`).
CI never runs the full unshared run, which would add about 7, 15 and 14 minutes on Linux, Windows and macOS. It is that narrow since the ordinary programs that a wrong reach would break are
compiled on a library of their own by the corpus already (`tests/errors`, `tests/run`), so the errors-only step and the corpus cover the class, and the full run guards the two files that decide the reach. The step keeps and replays no results, which are of the shared run. The corpus compiles
every program on a library of its own already (`tests/errors`, `tests/run`).

`tests/bench/` holds the benchmarks: a counted loop, nested loops over an array, string building, records and unions, P-256 key agreement and signatures, P-384 signatures and a
recursive function, each deterministic and ending in the checksum it prints (its `//>` line). The corpus runner leaves
the directory out, since the programs run long enough to time. Each times its work with `Clock.nowNanos` and prints it last,
as a `work ns` line. `.\tools\bench.ps1 [-Compiler maxon-bin\.maxon\maxon.exe] [-Target x64-windows|x64-linux] [-Runs 7]` builds each with
the compiler and prints a table of the executable's code size (`.text` bytes, read from the PE section header, or the ELF
code segment, by `tools/textsize.ps1`), the best time of its work and of its process over the runs, each with the spread of the
runs, and reports a program whose output is not its checksum; it is how a change to the code generator is measured. The
process is started with `CreateProcessW` from a fresh copy of the program for each run (`tools/freshcopy.ps1`, as `gate selfab`
and `gate selftime` run a fresh copy of the compiler), its output going to a file, and for `x64-linux` from a copy in WSL's `/tmp` by a
shell there, so neither PowerShell nor the start of WSL is in the time. `.\tools\gate.ps1 selftime` records the `.text` bytes of the compiler it built in `docs/self-compile-times.md`.

Each program also prints the time of its phases as `<phase> ns <nanoseconds>` lines before its `work ns` line, and has a Go counterpart in `tests/bench/go/<name>/main.go` that does the same work and prints the same lines. `tools/benchrun/`, a Maxon program (`bin\benchrun.exe`, which the gate builds), builds both for any target into a batch that a script runs, on arm64 hardware too, the Go counterparts with the `go` command where Go is installed, and reports minimaxon against Go as Markdown tables (`benchrun report --cpu=<name>` names the CPU of a results file that has none, as a Linux VM on a Mac writes it); `docs/benchmarks.md` has how to run it and the latest tables.

Directives in comments say what the program must do:

| Directive | Meaning |
|---|---|
| `// with: name` | the program is compiled with the support file `tests/support/<name>.maxon` as a further file of its module, one line for each (above) |
| `//> text` | one expected line of stdout, in order (none means stdout must be empty) |
| `// expect-exit: N` | expected exit code (default 0; a panic exits 2) |
| `// expect-stderr: text` | the native run's standard error must hold the text (a part of it, as a command case's); the interpreter's run is not held to it |
| `// expect-deadlock: line` | one line of the wait-for chain that a deadlock writes: the program must end in the deadlock of the scheduler (exit 2) in its native run and in the interpreter's, each writing `fatal error: all green threads are asleep - deadlock!`, a blank line and then the case's `expect-deadlock` lines as consecutive lines, in the order the directives stand (what follows them is not held). A run that lacks one fails naming the run and the line. The line is compared whole, with the spaces around it left out |
| `// expect-left-running: N` | the native run leaves N processes running at its exit, which the end of its tree at its exit ends and names (`MAXON_TRACK_DESCENDANTS`'s gate on macOS, the runner's end elsewhere): a run that names another count fails naming them, as a run of a case without the directive fails naming any, and a run that names N is held to the other directives. For a program whose point needs a process it started to outlive main, as an event that comes after main's end does; the default is 0. A command case is held to it alike |
| `// expect-error: E3102` | compiling must fail with this code; `E3102 at 7:5` also pins the line and column. A program may have several, and each is satisfied by an error of its own: an error satisfies one directive, so two directives need two errors. A directive with a position takes an error of its code there, and one without takes any error of its code that no directive has taken, the positioned ones first. An error that no directive names does not fail the program |
| `// expect-free: label` | the program is built with `--sanitize` on every run and run with `MAXON_SANITIZE=frees=1`; the lines of its free log (`sanitizer free: <label>`, standard error) must be these lines, in order, one free each: a String freed by its drop is named by its text as `Strconv.quote` writes it (`String "a1-held-on-the-heap"`), any other box by its type or kind (`array buffer`, `Item`); a String of 15 bytes or fewer owns no box and is never in the log, though a room the runtime wrote such a text into before it held it in the String's words (an argument of `CommandLine.args`) is freed as a `string` |
| `// memory-limit: N` | the native run may use at most N megabytes; the runner does not enforce it yet |
| `// deadline-ms: N` | the native run may last N milliseconds before the runner ends its process tree and fails the test, naming it with the deadline, the machine's processors and the worker count it hung under (default 10000, `testRunDeadlineMs`, or 30000, `hostProcessDeadlineMs`, for an executable whose link starts a process of the host: `runDeadlineMs`, which the corpus, its behaviours and the spec tests share); for a test of that deadline, whose program never ends |
| `// native-only` | do not run the program under the interpreter. Written `// native-only: <word>` and optionally ` on <system>[, <system>]` (`windows`, `linux`, `macos`); several lines for different systems are allowed, none naming a system twice, and a line without `on` stands alone. The word is a halt reason of the interpreter (`streams`, `manages`, `hostProcesses`, `crossProcessWait`, `foreignProgram`, `depth`, `debugger`, `sharedMemory`, `instructions`, `rawMemory`, `sanitizer`, `outsideMachine`, `executable`, `directorySize`, `pathRules`, `signal`, `scheduler`, `heapCounts`: the program reaches a row the interpreter halts at) or one of the runner's own: `steps` (the program runs past the step limit and the run times out) and `platform` (it depends on the system's own trust answer), each of which the runner requires to show as a different exit code or standard output, a timeout for `steps`. A bare `// native-only`, an unknown word and a marker in a runtime test are refused. Wherever the host holds the target's path rules the runner interprets a marked program after its native run and fails the test where the first schedule that does not pass is not what the marker names, saying what it saw and the line to write instead (see "The interpreter"). A program of files, sockets on the loopback, a child run to its end, the environment, the hostname or a signal it sends itself needs none: the interpreter runs a file system of its own, a loopback network of its own, a calendar that starts at 2027-01-01T00:00:00Z, the one machine name `maxon-interpreted` and the target's name resolution |
| `// runs: alone` | the program's executable runs with the machine to itself, as a spec test of maxon's with `runs: alone` does: the runner starts it once every other test has ended (no executable and no compile of another test goes on beside it), and each program that says so after the one before it, so that the run drains once for all of them and not once for each. For a program that holds every processor, as the preemption tests of `tests/runtime/` do: beside it a program whose run is a chain of short waits on the system, such as `green-events-children.maxon`, which starts a hundred children one after another, waits a scheduling slice at each and outlives its deadline |
| `// runs: manual` | a test that is run by hand: it runs for longer than the gate may spend on one test (over 2 seconds a run on a quiet machine, on any target, which `--slowest=N` finds: it ends a run of the corpus or of the spec tests with the N tests that passed and took longest, the milliseconds of a run of each one's executable, the runs it had, and, for a program of the corpus, the interpreter's milliseconds, so that each machine finds its own list by measuring), so no run of a directory runs it unless it is given `--manual`, and the gate gives none. The run names what it left out in its summary, `1477 passed, 0 failed, 16 unsupported on this target, 4 manual, left out: runtime/a.maxon, ...`, so that a test that is never run is never one that nobody knows is not. A run of its own path (`maxon corpus tests/runtime/a.maxon`) runs it, in the corpus that holds it, and so does `corpus --compile-only`, which runs nothing. Run them when a change touches what they test (the subprocess rows, the process tree, the runtime's timers) |
| `// stdin: <text>` | a line of the program's standard input, which ends after the last: each directive is one more line, its text after the one space as `//>`'s is. A program without one reads the end of its input at once. The runner gives each executable its input as maxon's `Configuration` with an `InputSource.bytes` does (the library's `MxSubprocess`), and the interpreter reads the same text |
| `// host: ipv6` | the program needs a capability of the host it runs on, which no run chooses (`HostCapability`, as a spec test's `host:` line): on a host that lacks it the program is skipped, before any other skip, and the summary names it with its reason apart from the programs unsupported on the target, `1 passed, 0 failed, 0 unsupported on this target, 1 skipped for this host: run/a.maxon (needs a host with IPv6 (host: ipv6), which this host lacks)`. The run probes once, and only when a program it runs names a capability; a run that only compiles compiles the program everywhere. `ipv6` is the only value, and any other fails the read of the program |
| `// unsupported-targets: t1, t2` | the program does not run on the named targets (`x64-windows`, `arm64-macos`, ...; comma-separated), for a facility they lack: a run for one leaves it out as `unsupported on <target>`, and a line that names a target twice, a name that is no target or every target fails the read of the program, since a case that runs nowhere pins nothing. The lines of a project's files are read in order and the last one binds. A program of the corpus is checked by `lint` and `fix` for the other targets alone, whether it is a file or a project (CLI_REFERENCE.md), so that the lint of a case agrees with `corpus --target=<t>` of it. The runner's skips by the host it runs on (`host:`, a command case, an `expect-ir` of tests/ir) are not part of it |
| `// schedules: N` | run the program under N schedules of the interpreter (seeds 0 to N - 1) instead of 20; for a program of thousands of behaviours |
| `// model-gap: <kind>` | a test of the runtime whose run on the machine model ends in a gap the model has no meaning for: `files` (a file, a directory or a mapping of a file), `processes` (a process or a processor affinity), `residue` (the register or stack residue of the machine, which the program inspects and the IR model has no machine state for: the vector registers and the stack that its code leaves behind) or `memory` (more of the host than a run of the model may hold, `model.heldBound`: see "The machine model"). The model job passes only if the run ends in exactly that gap, having written a prefix of the program's standard output; so a directive that a run no longer needs, or that names another kind, fails the test; a program that ends in a gap with no directive fails naming the one that would excuse it, and a gap that no directive excuses (`unmodelled`) fails until the model gains it. The directive is refused outside `tests/runtime/` |
| `// expect-scheduler: used` or `none` | the link must give the program the scheduler, or must not (see "Main with or without the scheduler"); what a program does cannot show it |

**Manual tests.** The gate has no test that runs for long: a test that takes over 2 seconds a run on a quiet machine, on any target, is
a manual test, which the default runs and the gate leave out, and which is run by name or with `--manual` where a change touches what it tests.
Where a manual test runs, it runs with the machine to itself, as a test that says `runs: alone` does: a program of the corpus and a spec test
after every other test has ended, a file of tests after the other files, one process at a time. Its time is a quiet machine's, so beside a
run's other tests it would outlive the deadline that each run has.
One mechanism marks them for every kind of test. A program of the corpus says `// runs: manual` (table above). A file of a module's tests
(`.maxtest`) is named `<name>.manual.maxtest`, and `selftest` and `test <module dir>` leave it out unless they are given `--manual`; the
report ends with a line of minimaxon's own under maxon's summary, ` 1 manual files, left out: <file>` (maxon has no manual files of tests). A spec test is named by
a `<!-- manual: reason -->` line after the test's marker in its spec file: the test is fixed as any, a run of the spec files leaves it out unless it
is given `--manual`, and the summary names it (`9436 passed, 0 failed, 5906 skipped, 2 manual, left out: sha2.md: sha2.a-million-letters, ...`).
A manual spec test that `specs/passed.txt` lists is left out, listed and not lost: `--require-passed` does not count it among the tests that did
not pass, and `--record-passed` keeps it in the list. A run that leaves a manual test out never leaves it out silently, so a test that nothing runs
is always one that the output names. `test --compile-only` and `check maxon-bin --tests` still compile every manual test, which costs no run. Run the
manual tests when a change touches what they test; the manual tests of the timers' latency (a ticker's ticks on their grid, a late handler's
skipped ticks) are the ones to run on Windows, and on every target, whenever the event wait or the timed wait of the runtime is touched, since the
tests that stay in the gate hold only what does not depend on how late a wake comes.

### Errors

A diagnostic is `error E….: file:line:col: message`, the layout of the current Maxon compiler, and compiling stops at the
first error in each function. An error raised at a node is located, given its file, line and column, when the compile
reports it. A diagnostic is a property of the program; any other failure of the compiler is a `panic` in `maxon-bin/`, a
bug in minimaxon and not in the program.

## Philosophy: assume the source is correct

The compiler assumes the program it compiles is correct, so a phase never waits on another module for a check. A check that
needs another module's results is deferred to the latest point where the compiler actually needs the answer, and done there
quickly. For example, a module that calls a function its own module does not declare assumes the function exists in another
module; when the call is finally needed and no matching function is found, that is the error. Correct programs pay nothing for
the checks, and an incorrect one is still refused before it produces an executable.

The compiler is single-threaded today, and the principle decides where each check sits. Name resolution reads only the module's
own declarations, the standard library and the declarations of the modules the module names, because another module's names are
always qualified. A call into another module is typed from the callee's declared return type and recorded (`check.PendingCall`);
the verify stage binds its arguments to the callee's parameters (`check.verifyCalls`), and the bounds of a type argument wait the
same way (`check.verifyBounds`). The range analysis and the ownership pass run in the verify stage, after those, on each function
whose body the check found sound and that reaches nothing an error refused (see "Errors" below). Each stage of a module is a task that waits only for the module's stage before it and for the
stages of the modules it names (see "The modules phase"); the deferral is what lets a module go on to its next stage as soon as
the modules it names have finished theirs, which is what parallel compilation, planned, will use.

## Modules

A module is a directory. The project root is the root module, and every directory under it that holds source, at any
depth, is a module of its own. `main` may be declared in any module: a project has one, in whatever directory, and a
second `main` anywhere is `E3006`, reported at the later one in the byte order of the files' paths, as maxon reports two. The program's link name for it
is that of its module (`app::main`), and a project with no `main` in any module is `E3001`, unless the compile makes no executable
and reads a file of tests (`check --tests`, `fix`, a check of a `.maxtest` file): a project of tests has no program to start.
Nor is it reported where a module that may hold `main` has lost names to a syntax error (see the parse step under "The
pipeline"), since `main` may be one of them. The
library's files of tests are read only where the project is the library (`project.addEveryTestFile`): a program's tests are its own, and
the library's would make a program that holds no test one that does.

- **The path given to `build`, `execute` or `check` is the project's root**, as maxon's: only what lies beneath it is compiled, and
  no project file above it changes that. A file of tests is the exception: given to `test`, `check`, `fix`, `qualify` or `rename`,
  it is read from the root of the project it is in, as a directory given to `test` is (`driver.projectOfPath`; see "Which project
  a path is in" in CLI_REFERENCE.md). A path in the library, the runtime or the compiler's `maxon-bin/` is rooted at that tier,
  and a path below `scriptlib/` at its package, `scriptlib/<package>` (`project.tierHolding`). `test` stages the whole library
  so a module's tests see its siblings. The generated entry has its own module so its calls to the test runners cannot
  introduce a dependency between the modules under test. Given to any command that takes a
  program, a path in the library, the runtime or the scriptlib is no program, under every spelling (`driver.programPathOf`):
  `build`, `execute`, `interp`, `debug` and `profile` refuse it before any load, naming the tier, and `check`, `lint`, `fix`,
  `qualify`, `rename` and `rewrite` take its tier as a whole, as `check runtime` does; `maxon-bin/` is a program. A `.maxproj` file marks a project and is a program of its own, which `build` with no
  path runs (see "Project files"). A directory of the walk,
  the root included, that holds a `.maxproj` file is `E2074` when the directory above it, or one higher, holds another
  `.maxproj` file, whichever of the two projects is built; it is reported at the nested file with maxon's message. A directory
  that holds a `.maxonignore` file is left out of the walk, with everything below it, unless it is the root of the compile or on
  the way from the root to the path the command named, as `maxon test` of a directory or a file of tests below its root names
  one (`DirectoryListing.isWalked`). The walk claims each place once, by its identity: its physical path, every symbolic link
  and junction along it followed (`project.Places`). A directory or file reached a second time, as a link to a sibling or to a
  directory above it reaches it, is `E1907` at the spelling that passed through the link, and nothing below it is walked; a
  link to a directory outside the project is a module under the link's name. The library's walk claims in the same claims, after
  the program's: a place that both reach through no link, as the root of a program written in an install's directory holds
  the install's `stdlib/`, is `E1911` at the program's spelling, naming the tier, since a tier is part of every program and
  never one program's source. A directory that cannot be listed, or a link in it
  that cannot be followed (one whose target is gone), is `E1908`, naming it and the system's reason, since the walk would
  otherwise compile less than the directory holds; a link whose name the walk leaves out is never followed. `fmt`, `corpus` and the
  commands that rewrite source walk the same way (`project.listedUnder`). A
  project held in memory (the spec runner) has no `.maxproj`: its files are the project. The compiler finds `runtime/` and
  `stdlib/` from its own executable, so none of this changes where they are looked for.

- <a id="project-files"></a>**Project files.** `build` with no path builds a target of the one `.maxproj` file of the working
  directory, as maxon's does (`maxon-bin/projectfile`, after maxon's `Run/ProjectDescription.maxon`); two in one directory
  are refused, naming both. A project file that cannot be read is refused as any source that cannot be read is (`E1904`), and
  one that does not lex, or whose `#if` directives do not resolve, with the compile's diagnostic. Its targets are its functions marked `export` or `public` at the top level,
  but those whose name starts with `__`, read without compiling it off the tokens its compile reads: lexed, and its `#if` directives
  resolved for that compile (`syntax.buildTokens`), so a function in a branch the compile leaves out is no target and one in a
  branch it keeps is one. With no word a project file of one target builds it, and one of
  several lists them, one word a line on standard output, and is refused; a lone word that names a target builds it, a `-` in it
  read as `_`, and any other word is a path. The project file is compiled for this host whatever `--target` says, with the
  target as the function it starts in (`ast.ProgramEntry`): every exported function of it is then held to the shape of an
  entry, no parameters, an `ExitCode` and no `throws` (`E3225`, `E3002`, `E3054`), with maxon's message that names the fix of a
  helper. It runs in the working directory with `MAXON_BUILD_DESCRIPTION`, the file the library's `Build` describes the build
  to, and `MAXON_COMPILER`, this compiler, set, after a line `Compiled the build runner (<file>)` on standard output, and the
  build is read back as JSON with the library's `Json`. The description's refusals are maxon's plain `error:` lines with exit 1:
  more than one build described, a missing `output` or `sources`, a field of the wrong kind, a stated empty `directory` or
  `target`, `inputs` that name a directory, a `directory` beside `sources` or `rebuild_with_output`, and a delegation more than 8
  deep; a target that exits other than 0 says so and exits with its code. A `directory` is built as `maxon build <directory>`
  builds it, both through `projectfile.directoryBuildStep`: where it holds a `.maxproj` file, by that project file, run there, its
  `target` or its one target, and its relative paths read against it; where it holds none, as its own root (`Step.rooted`), to
  `<directory>/<directory name>` unless `--output=` names the output, and a `target` there is refused. The build compiles the
  one source root (see "Where it differs from Maxon" in DIFFERENCES.md) to `--output=`, or the stated `output`, or `.maxon/<project file's name>`, with
  the target's executable extension where it does not end in it; `debug_info: false` writes no debug info whatever the command
  line says. A stated `version` is maxon's `ProductVersion`: dotted decimal components, refused on every target where one is no
  number, and where the target's executable has a version field, refused where it has more components or a larger one than the
  field holds (a Windows version resource four of 16 bits, a macOS `LC_SOURCE_VERSION` a24.b10.c10.d10.e10; a Linux ELF has
  none), each refusal maxon's sentence. As maxon's `PeWriter`, every Windows executable carries a `.rsrc` section, last, of a
  `VS_VERSIONINFO` (its version fields the stated version's components, 0 where none is stated; `ProductName`, `InternalName`
  and `FileDescription` the stem of the executable's file and `OriginalFilename` its name, empty where the stem is not ASCII;
  `Comments` `Built with minimaxon`) and an application manifest whose one statement is `requestedExecutionLevel
  level="asInvoker"`, the IDs ascending (`maxon-bin/backend/peresources.maxon`), and every macOS executable an `LC_SOURCE_VERSION`
  after its `LC_BUILD_VERSION`, 0.0.0 until a version is stated. A described build's `defines` are `--define`s (see "Use"), applied before those of the command
line, so the command line's win; an entry that is not a `NAME=VALUE` pair is refused with maxon's sentence. A build
  that states `rebuild_with_output: true` is its first stage: once it has written its program, it says `Repeating this build
  with the program it just wrote, <path>` and runs that program with this compiler's own arguments and `MAXON_SECOND_STAGE=1`,
  its streams the compiler's, and exits with its code; a build for a target this host does not run says `Not repeating this
  build with the program it wrote: ...` instead, and a build that `MAXON_SECOND_STAGE` marks already as a second stage repeats
  nothing, as maxon's `repeatedWithOutput`. `run <task> [args...]` runs a task of the one `.maxtasks` file of the working
  directory, maxon's `TaskCommand`: its tasks are read off its tokens as a project file's targets are, the task is compiled as a
  target is and run with the words after its name as its arguments (after a `--` where one starts with `-`), and with no
  `Compiled the build runner` line; a task that describes no build exits with its own code, and one that does is built as
  `build` builds a target's. `run` with no word lists the tasks, one a line on standard output; a word that names no task
  lists them and is refused, and a directory with no `.maxtasks` file is refused with maxon's usage. `test [target]
  [dir|file.maxtest]` reads the project file of the directory as maxon's `projectInputs` does: with no word, a directory with
  no project file, or one whose project file declares no target, has the tests of its modules run; one target is run (silently)
  and the tests under the source root it describes are run; several are listed and refused. A lone word that names a target of
  the working directory's project file is that target, any other is a path (a project file below another project's directory names
  no target, so there a word that names a file or a directory is a path, and any other is refused with its `E2074`); a target word with a `.maxtest` file, a path that
  is neither a directory nor a `.maxtest` file, and a third word are refused with exit 2, and a `.maxtest` file runs its own
  tests alone. A directory or a `.maxtest` file named as the path is compiled from the first source root, among those the
  targets of the outermost project file above it describe in their order, that holds it (the project file's directory where it
  declares no target; where there is no project file, a path in a tier of the compiler's home is rooted at the tier and any
  other is its own root, a file of tests being rooted at the directory that holds it); a path that no root
  holds is refused with `E1905`, which names them, and a project file that fails refuses the run with its own error. `check <file>.maxproj` checks the project file as a build of its first target compiles it, and `check <file>.maxtasks` checks
  a file of tasks as a run of its first task compiles it (that target or task the entry, every other exported function held to
  the shape of one: `projectfile.checkedEntryOf`), so a file that compiles as a build or a run reports no `E3001` for want of a
  `main`; one that declares none is checked with `main` as its entry. `lint` and `fix` read such a path the same way. The language server reads the same roster, runs the targets of a trusted workspace's project file
  and takes the sources each describes (see "The language server"). The corpus holds the project-manifest, `run`, and `test` cases that apply as
  `tests/modules` cases whose files say `// build: [words]`, `// run: [words]` or `// test: [words]` (see "Tests").
- **Another module's names are always qualified**, by the module's path read from the root: `geometry.area()`,
  `7 as geometry.Length`, `net.http.parse()`, `geometry.Shape.circle(2)`. The root module's own declarations are
  `export.X` (`export` is a name only as the start of a qualified name), and `stdlib.X` is a built-in. A value cannot qualify a type, so a
  module's name before a type of the module names the module where a local, a parameter or a field of that name is in scope,
  in a type, in a static member of the type (`url.URL.parse(url)` with a parameter `url String`) and in the head of a spawn
  (`spawn sub.Calc.create()` beside a local `sub`); where that name's own
  type has a member of the type's name too, the name is refused as ambiguous (`E3964`). A chain is read longest first, as
  maxon's: where the module `sub` declares a type `Calc` and has a module `sub.Calc` too, `sub.Calc.Inner` names the
  declaration `Inner` of the module `sub.Calc` unless `Calc` has a member `Inner` (`resolve.passesDeclToModule`).
- **A bare name** is a local, a field, a type parameter, the module's own declaration, a built-in or, last, a public
  declaration of any module of the standard library (below), and nothing else; a built-in or a library declaration of a
  name that another module of the program declares where the module sees it gives way to that declaration, which is written
  qualified (see "The standard library" below), so a name the library has never captures one the program declares, and
  resolving a module reads of the others only the names they declare. A bare name that only
  another module declares is unknown (`E3004` for a call, `E3011` for a type, `E2004` for a value), and the message names
  the qualified spellings; where the visibility of each such declaration keeps it from the module, it is `E3008` at the
  name instead, as maxon refuses a declaration it may not name, except for a module-level `let` or `var`, which stays
  unknown (`E2004`) as in maxon.
- **The standard library** is Maxon source in `stdlib/`, found as `runtime/` is (the `stdlib` directory of the nearest
  directory, from the compiler's executable's upward, that has one). Every program gets it but the runtime's source and the
  library's own, the compiler's `maxon-bin/` among them (see "Packages"). It is laid out by what a programmer uses, which maxon's
  `stdlib/` is not, in modules and group directories, and the root holds no file, nor does a group directory (a `.maxon` file in
  either is `E3928`, which for the root names the module to move it to), so they list only modules. The modules are
  `core` and `_helpers` and `math` and `services` (the overload policies, minimaxon's own) and `testing` (`TestFailure`) at the
  root, and in five group
  directories:
  - `crypto`: `aead`, `aes`, `chacha`, `poly1305`, `sha2`, `curves`, `rsa`, `der`, `pem`, `x509`, `random`;
  - `net`: `net`, `http` (`HttpClient` and `HttpServer`), `tls`, `url`, `urlsyntax` (a URL's parse into parts, its hosts and its percent-encoding, which `URL` and `FilePath`'s file URLs share, so a program that resolves a path compiles no `URL`, `CharacterSet` or `Set`);
  - `text`: `string`, `character`, `characterset`, `generalcategory` (the general category of a code point, and the whitespace and newlines that `CharacterSet` and a URL's parse trim), `unicode`, `ascii`, `parsable`, `base64`, `hex`, `strconv`, `json`, `markdown` (`Markdown`, `MarkdownComment` and `MarkdownDocument.scan`: the structure of a Markdown document, its fenced blocks, the cases of a spec file and its comment lines, and the white space around a line's content, minimaxon's own, the one answer to what a fence is that the formatter, the spec runner, the gate's samples step and the converter read alike), `lineif` (`writeLineIfs`: Maxon text in `fmt`'s layout with its block ifs in the single-line form where that says the same, minimaxon's own, for the programs that write Maxon as text, `tools/convert/` and `tools/gen/`);
  - `collections`: `array` (the methods of `Array` and its sorts), `list`, `map`, `set`, `range`, `slotmap`, `cell`;
  - `system`: `file`, `filepath`, `directory`, `process`, `environment` (`Process.setEnvironmentVariable` and `removeEnvironmentVariable`, minimaxon's own, a module apart from `process` because no program that the pinned seed builds may reach their floors), `machinecpu` (`Process.machineCpu` and `MachineCpu`, minimaxon's own, apart from `process` for the same reason), `subprocess`, `console`, `clock`, `sleep`, `heap`, `stream`, `log`, `build` (maxon's `Build` and `BuildConfig`, which describe a build as JSON to the file `MAXON_BUILD_DESCRIPTION` names, or to standard output when it is unset), `commandline` (maxon's option helpers of `CommandLine`: `readOptionalIntArgument`, `optionValue`, `getOptionValue`), `pidspace` (minimaxon's own: the names a process gives what it leaves in a shared directory, the judge of whether their owner has ended, and the whole-file replacement beside a name; see "Build cache").

  Files of maxon's library with no module of their own here: `Print.maxon` and `PrintError.maxon`, since `print` and
  `printError` are built in (see "The subset" in SUBSET.md); `helpers/string/views.maxon`, since `ByteView`, `CodepointView` and `UTF16View`
  are built-in records (`maxon-bin/ast/builtins_types.tsv`); and `OwnerLatch.maxon`, a close flag over a `SharedValue`, which goes with
  it (see "There is no `SharedValue`").

  The Content-Length framing of a stream, which the language server reads and writes, is the library's
  `stdlib/system/stream/contentLengthFrame.maxon`.

  **A group directory is a namespace for naming and nothing else.** A module of the library is named, by the library's own
  code, by the last name of its path (`chacha` for `stdlib/crypto/chacha`: `chacha.Key`) wherever no other module of the
  library ends its path with it, and by its whole path below the library's root (`crypto.chacha.Key`) anywhere; the library
  has no other qualified names (a program names the library's declarations bare). The last name comes first: `net` is the
  module `net/net` and not the group, and `net.http` is the module `http` of the group where `net` declares no `http`. A last
  name that two modules have is `E3970` where it is written, which lists the whole paths, and only the whole path names one
  of them. The library's modules are named the way they were when the directory was flat, so moving a module into a group
  rewrote no reference: `fix` writes the last name, or the whole path where the last name is ambiguous, and the function that
  names a module for a call of a method of its extension is `<last name>Anchor`, never dotted. A static member that a module's
  extension adds to a type it does not declare (`Clock.elapsedNanos`, `Process.namespace`) needs no anchor: another module of
  the library that writes it after the type's name depends on that module as a program does (`resolve.noteLibraryMember`),
  as maxon's library, one program, reaches it, and the scan reaches the module by that `Type.member` (`project.staticWord`). A module's identity is its
  whole path: it is what the link names, the build cache's keys and the sidecars of debug info hold
  (`stdlib.crypto.chacha::...`), so two modules with one last name stay two. And `export` in a library module reaches the
  whole library, as it did when the directory was flat: a group is no parent for visibility, since the modules of one
  group use what the modules of others export (`der` of `crypto` uses `character` of `text`), and `ast.isVisibleFrom` reads
  the library's root as the tree of an `export`. `stdlib/files.txt` and `stdlib/split.txt` name a module by its whole directory under `stdlib/` in slashes
  (`crypto/chacha`). The `core` holds the
  interfaces, the conformances that the built-in types need to meet them and the hashing: a module sees an `extension
  <built-in> implements I` only when the module that writes it declares `I` (see "Extensions" in SUBSET.md), so each conformance of
  `Array`, `String`, `Character`, `FilePath`, the integers and the floats is written in the module that declares the
  interfaces, and what a type has beside them is in its own module (the core also holds the two iterators that those
  conformances return, `ArrayIterator` and `StringIterator`, and `FilePath`'s `comparisonSpelling`, which
  its `equals` and `hash` read). The `core` is the one module that every program reaches, and every other module of the
  library depends on it (`resolve.noteCoreDependency`), but for `_helpers`, which is the library's own: the helpers that the
  core names (`slotScan`, `ByteOrder`), whose every declaration is `export`, so no program names one. The names of the modules
  that the compiler itself looks for are constants in one place (`ast.libraryCoreModule`, `libraryMapModule`,
  `libraryRangeModule`, `libraryHelpersModule`), and `ast.libraryModuleNamed` finds each by its last name: the core holds the interfaces that a
  payload-free enum is a key by, the `map` the type that a map literal makes and the `range` those that a range value makes.
  The library is converted from maxon's `stdlib/` by the converter but for the files that have graduated (below) and the files that are minimaxon's own, which
  `stdlib/files.txt` has no line for and no conversion touches: `collections/` `List.maxon`, `Map.maxon`, `Set.maxon`, `SlotMap.maxon` and `Slots.maxon`; the core's
  `Character.maxon`, `InitableFromArrayLiteral.maxon`, `Option.maxon`, `Reading.maxon` and `Timestamp.maxon`; `crypto/curves/P256.maxon`, P-256's own arithmetic of 64-bit words, where
  maxon's `NistCurves.maxon` has the generic field alone (see "Where it differs from Maxon" in DIFFERENCES.md), and `SlotField.maxon`, with `crypto/sha2/Sha1.maxon` and
  `crypto/x509error/X509VerifyError.maxon`; every file of `services/` and of `net/tlserror`; in `net`, `net/http`'s `acceptor`, `answer`, `chunked`, `conn`,
  `exchange`, `HttpServer`, `httpTransport` and `requestHead`, `net/net`'s `managedSocket`, `resolver` and `tcpStreamReader`, `net/tls`'s `RootCertificates`, `TlsConnection`, `TlsPlatformTrust`,
  `tlsStreamReader`, `tlsSuiteOrder` and `TlsSystemRoots`, and `net/urlsyntax`'s `urlSyntax`; in `system/`, `console/Console.maxon`, `debuggee/`'s `Mach`, `managedExceptionClaim`, `managedHandle`, `managedHeldThreads` and `managedPages`,
  `environment/ProcessEnvironment.maxon`, `file/`'s `fileStamp`, `fileStreamReader` and `managedFile`, every file of `filelock/`, `machinecpu/` and `machinepin/`,
  `filepath/managedDirectory.maxon`, every file of `pidspace/`, `process/`'s `InterruptAlarm`, `InterruptWatch`, `ProcessEntry`, `ProcessHandle`, `ProcessUse` and `Signal`, `sharedmemory/managedSegment.maxon`, every file of `stream/`, and `subprocess/`'s
  `cappedRetention`, `childOutputReader`, `childPump`, `childRun`, `childUsage`, `stdinFeed`, `streamCapture` and `Wsl`, and the log library `system/log` (see "The log library" in SUBSET.md); in `text/`, `character/Character.maxon`,
  `generalcategory/whitespace.maxon`, `hex/Hex.maxon`, `lineif/LineIf.maxon`, `markdown/Markdown.maxon`, `strconv/Strconv.maxon` and the five files of `parsable/` (`Parsable.maxon`, `IntText.maxon`, `FloatText.maxon`, `BoolText.maxon` and
  `CharacterText.maxon`). The conformance halves of the core that the conversion split off (`Array.maxon`, `FilePath.maxon` and `String.maxon`, below) and the two generated files, `core/BuiltinCoroutines_gen.maxon` and
  `crypto/curves/CombTables.maxon`, are no file of this kind. Maxon's `StringBuilder.maxon` is left out, since an interpolation builds a String here.
  `stdlib/files.txt` lists the files converted so far, each with the library module it goes to (its directory under
  `stdlib/`, group included) and, where two files of one module would share a name, the name it takes (`StringHash.maxon`), and the word `graduated` last on the line of a file that has graduated; `stdlib/split.txt`
  is the record of the declarations of a converted file that went to another module than the file's, which the converter's `--split`
  moved while a file with such a line was converted (the conformance halves of `String.maxon` and `Array.maxon` are the core's, the methods stay): each of those files has graduated, so no run reads
  the table and the flag is gone. Its lines stay as the record of the layout the conversions gave (the conformance halves are
  `stdlib/core/String.maxon` and `stdlib/core/Array.maxon`, the methods
  `stdlib/text/string/String.maxon` and `stdlib/collections/array/Array.maxon`). The conversion of maxon's library ended when its last file graduated (below): every file of `stdlib/` is edited by hand, and
  nothing converts one again. `tools/convert/` stays, for porting code of the old compiler from git history: it walks `.maxon`
  and `.maxtest` files, and converts the Maxon source a string literal of them holds as it converts a file, to the current
  syntax and layout, with a warning beside the literal where it moved lines or left the literal as written (one that does
  not parse, a piece joined to another at run time, one built by interpolation, one that holds a carriage return). Inside a
  literal a rewrite is made only where the current language refuses the form as written for every program, and the names
  of a file's literals are read from all of them together, as a program's files are. It makes the rewrites the tokens of one
  file decide; one that needs a type is `maxon fix`'s, which runs after `maxon qualify` on what it wrote.
  **Graduation.** Conversion is part of implementing a file, not an ongoing process: a converted file that is complete
  (every name of maxon's file that minimaxon can have is there, and the specs that fail do so for what is outside the
  file) graduates, one group directory of `stdlib/` at a time. The word `graduated` ends its line of `stdlib/files.txt`,
  and from then on the file is minimaxon's own and edited by hand: the regeneration of the library neither converted it nor wrote it nor
  compared it again, and a conversion rule that is keyed to a type or a function
  name is deleted once the last file it acts on has graduated, its effect being the file's text from then on. The line
  stays in the listing, because the rule for `export` (`tools/convert/library.maxon`) reads the listing as the files that
  are converted and present, and a file that left it would count as not converted yet, so the files still converted would
  export what only it names. The compiler's `fix` still compiles the whole library, graduated files among it, and the
  regeneration puts a graduated file back as it was if `fix` would change it. The group `crypto/` has graduated (`aead`,
  `aes`, `chacha`, `curves`, `der`, `pem`, `poly1305`, `random`, `rsa`, `sha2`, `x509`: 22 files) but for
  `crypto/curves/CombTables.maxon`, which stays generated (`gate stdlib`, `tools/gate/library/combtables.maxon`: it runs the build
  code of the graduated `NistCurves.maxon` and `Curve25519.maxon` and of minimaxon's own `P256.maxon` and writes the limbs as data), and the gate's step `curve tables`
  (`gate stdlib --check`) fails when that differs from what is committed. The group `text/`
  has graduated too (`ascii`, `base64`, `characterset`, `json`, `string`, `unicode`: the 8 files `Ascii.maxon`,
  `Base64.maxon`, `CharacterSet.maxon`, `Json.maxon` with its `utf8.maxon` and `utf16.maxon`, `String.maxon` and
  `Unicode.maxon`) and maxon's `helpers/string/unicodeCategory.maxon` (in `text/generalcategory`) and
  `helpers/string/grapheme.maxon` (in `text/unicode`), each with the names of maxon's file (`unicodeGeneralCategory`, its
  `GeneralCategory` and `GC_MASK_*`; `graphemeBreakProperty`, whose values are the enum `GraphemeBreak`,
  `isExtendedPictographic`, `findGraphemeEnd`, `findGraphemeStart`, `byteIndexToGraphemeIndex`, `graphemeOffsetToBytePos`
  and the state of the break rules); the generated
  `unicodeCategory_gen.maxon` that `unicodeCategory.maxon` replaced is gone, and its tables are the ones `tools/gen/unicode`
  writes to `runtime/ucdtables_gen.maxon` for `__Builtins.ucdByteAt` and `ucdI64At` (see "Text" in SUBSET.md). What the group holds besides (`character`, `parsable`) was never converted.
  `String.maxon` is a pair, since its conversion was split: `text/string/String.maxon`
  and the conformance half `core/String.maxon` graduate together, and what only survived the regeneration as files of its
  own is in the file of the type it extends: `String`'s `Comparable` and its iterator in `core/String.maxon`, `split` in
  `text/string/String.maxon` and `trim` by a `CharacterSet` in `text/characterset/CharacterSet.maxon`. The group
  `collections/` has graduated as well (`array`, `cell`, `range`: the 9 files `Array.maxon` with the six sort files of
  maxon's `helpers/sort/` that it calls (`insertionSort`, `smallSort`, `mergeSort`, `driftQuicksort`, `driftsort`,
  `pdqsort`), `Range.maxon` and `Slot.maxon`, which is `Cell`), and with it `_helpers/slotScan.maxon`, whose only users are
  `map` and `set`; what the group holds besides (`list`, `map`, `set`, `slotmap`) was never converted. `Array.maxon` is a pair as `String.maxon`
  is: `collections/array/Array.maxon` and the conformance half `core/Array.maxon` graduate together, and the two files that
  only survived the regeneration are in the half they extend: `Array`'s `Cloneable` conformance (`ArrayCloneable.maxon`)
  and its element-wise `equals`, `contains` and `containsSequence` (`ArrayEquals.maxon`) are in `core/Array.maxon`.
  The files at the library's root have graduated too: the `core`'s `Interfaces.maxon`, `Hash.maxon` (maxon's
  `helpers/hash/Hash.maxon`), `Hasher.maxon`, `PrimitiveExtensions.maxon` and `StringHash.maxon` (maxon's
  `helpers/string/hash.maxon`), `_helpers/ByteOrder.maxon` (which `Hasher` and the crypto use) and `math/Math.maxon`: 7
  files, with `_helpers/slotScan.maxon`, the whole of `_helpers/`. What the root holds besides (`core/Character.maxon`,
  `core/InitableFromArrayLiteral.maxon`, `services/`) was never converted. The group `system/` has graduated, the files
  that were complete first (`clock/Clock.maxon`, `sleep/Sleep.maxon`, `directory/Directory.maxon`, `process/Process.maxon`,
  `subprocess/Subprocess.maxon`, `file/fileWriter.maxon`, which is maxon's `helpers/file/fileWriter.maxon`, and
  `subprocess/osErrorCodes.maxon`, which is maxon's `helpers/file/osErrorCodes.maxon`: 7 files); what it holds besides (`console`, `stream`, `file/managedFile.maxon`,
  `file/fileStreamReader.maxon`, `subprocess/childOutputReader.maxon`) was never converted. `FileWriter`'s `close` that
  throws and its `sync` are in the file as the conversion left them. `Process.maxon` has every name of maxon's file that
  minimaxon can have, or has it built in (`ExitCode`, `ProcessIntrospectionError` and its three cases, and `Process`'s
  `executablePath`, `id` and `environmentVariable`, which the file leaves to the built-in record);
  it is an extension of the built-in `Process` and holds `namespace`, `endDescendants` with `descendantsAnswered`,
  `descendantsIn` and `descendantOf`, `DescendantProcess`, `DescendantProcessArray` and `DescendantsEndError`, the environment walk (`currentEnvironmentEntries`,
  `envEntryName`, `envEntryValue`, `envNameKey`) and its constants. Its `endDescendants` passes its report to
  `__Builtins.processEndDescendants` as `report.managed`, where maxon's file writes `report.managed.toCString()`.
  `Subprocess.maxon` has every name of maxon's file that minimaxon can have, or has it built in (`RunProcessError`, the
  error of `__Builtins.runProcess`, is the compiler's own), and its `Pid`, which maxon's file declares, is built in, as `Process.id()` gives one. Its `Executable` is the one there is, and
  the three types that the compiler also builds in are written with the prefix `Mx` in the file (`MxSubprocess`,
  `MxCollectedOutput`, `MxSubprocessError`), a field and parameters of maxon's file that are named `stream` are `which` (a module's name is not read
  past a name of that spelling), its `for (iter, argument) in arguments.withIterator()` is `for (iter, argument) in
  arguments.enumerated()`, its `path.toString().cstr()` is `path.path.cstr()`, and the declarations that the conversion
  made `export` (`StreamingHandle`, `BlockedPasses`, `StdinWatch`, `ChildOutput`'s and `ChildInput`'s members, `queueStdin`,
  `stdinWatch`, `pushQueuedStdin`) are as it left them. The group `net/` has graduated but for
  `http/HttpClient.maxon`: `urlsyntax/urlHelpers.maxon` (maxon's `helpers/url/urlHelpers.maxon`), `url/URL.maxon` (whose parse, hosts and origin forms are in `urlsyntax/urlSyntax.maxon`, which throws its own `UrlSyntaxError` that `URL` throws as the `URLError` of the same name),
  `net/TcpClient.maxon`, `net/TcpListener.maxon` and `http/httpHelpers.maxon` (maxon's `helpers/http/httpHelpers.maxon`),
  5 files, each with every name of maxon's file but `httpHelpers.maxon`'s `TokenMarkBytes`, whose bytes are those of the server
  parser's `isTokenByte`, which `isToken` calls. `httpHelpers.maxon` is the HTTP codec: its names that nothing outside
  the library names are unexported, and `httpBuildResponseHead`, which `bench/http` calls, is `public`. The files that existed only because those were
  regenerated are folded into them, every declaration and comment kept: `net/keepalive.maxon` (`setKeepAlivePeriod`) and
  `net/sending.maxon` (the read into a lent buffer, the vectored send and `sendFile`) are in `TcpClient.maxon`, and
  `net/readiness.maxon` is split between `TcpClient.maxon` (`notifyReadable`, `notifyWritable`, `readAvailable`, `trySend` and
  `ReadAttempt`) and `TcpListener.maxon` (`notifyAcceptable`, `tryAccept` and `AcceptAttempt`). What `net/` holds besides
  (`net/managedSocket.maxon`, `net/resolver.maxon`, `tls/Tls.maxon`, and the files of `http/` but `httpHelpers.maxon` and
  `HttpClient.maxon`) was never converted.
  The last three files of `system/` have graduated as well, and each has every name of maxon's file that minimaxon can have,
  or has it built in. `file/File.maxon` has maxon's `FileSource` (whose `close` is a destructor that throws), `openForWriting`,
  `FileFailure`, the failure mappers and `File`'s `openRead` and `createText`; the five errors, `FileInfo`, `FileSize`,
  `Timestamp`, `ByteArray`, `FilePermission` and `File`'s `readText`, `readBinary`, `writeText`, `writeBinary`, `exists`,
  `delete`, `rename`, `renameNew` and `info` are the compiler's, so the file is an extension of each (the errors' `failure()`,
  `FileInfo.create`, which takes a `FileCreatedTime`). `filepath/FilePath.maxon` declares `FilePath`, the record of a path's
  text `path`, whole: `from` over the raw row `__Builtins.pathFrom`, `init`, `spelledAs` and maxon's methods; `resolvedPhysically` calls the library's `__ManagedDirectory`
  (`filepath/managedDirectory.maxon`). `heap/HeapStats.maxon` has every reading of the heap's counters, and leaves out what has
  no counterpart (see "Where it differs from Maxon" in DIFFERENCES.md): `HeapCensusMode`, `SlabUsage`, `SlabCensus`, `slab()`, `census(mode)` and the raw
  allocations. The rules of the converter that acted on them went with them (`extendedBuiltinRecords`, `extendedBuiltinEnums`,
  `builtinParamTypes`, `fileEndings`, `localsHidingModules`, `dropUnprovidedMembers` and the split machinery, `--split`). `http/HttpClient.maxon` graduated last of the
  HTTP files, written by hand from maxon's (its `send` folded in from the `clientSend.maxon` that held it, and its https
  path, `secureTransportOver` and `clientHandshakeFault`, with it), and the rules that only it needed went with it
  (`handWrittenMembers`, the converter's narrowing of the status numbers, the merge and open-range rules of `tools/convert/tls.maxon`). The
  TLS helpers of `net/tls` graduated after it, the seventeen files of maxon's `helpers/tls` at once, and the rules that only
  they needed went with them (the trust store's `dropTlsSessions`, `requireServiceOfTlsInterfaces`,
  `orderSuitesByHardware`, `addHandshakeEntropy` and `addLibraryVerifyErrors`); `tools/convert/tls.maxon` keeps the spec conversion's
  `pinMaxonSuites`. `testing/Testing.maxon` graduated last: it keeps `TestFailure`, `AssertedReal`, `Tolerance` and `Expect`, which minimaxon's tests use, and `TestScratch`, `TestCompiler` and `TestScratchError`, which `maxon test` gives its directories and its own executable to, and has none of `__TestReport` and the cown torture, which speak to `maxon test`'s runner, where minimaxon's writes its protocol itself; `providedDeclarations` went with it, and with it every file of `stdlib/files.txt` has graduated. `SharedMemory.maxon` (`system/sharedmemory`) came in graduated, converted and finished by hand in one change (a segment has no `close()` and is released by its drop, see "The OS" in SUBSET.md), and so did `Build.maxon` (`system/build`), converted and finished by hand in one change (its text is built by interpolation, as a String has no `append`), and so did `CommandLine.maxon` (`system/commandline`), which the conversion leaves empty since `CommandLine` is a built-in record: its option helpers are an `extension CommandLine` written from it. The conversion of a `StringBuilder` that only gathers text into a String (`tools/convert/builders.maxon`) stays
  for the spec conversion.
  `Debuggee.maxon` (`system/debuggee`) and `Sampler.maxon` (`system/sampler`) graduated last, so every file of the listing
  has: `Debuggee.maxon` is maxon's debugger surface, `ScratchPages`, `RegisterBlock`, `DebugPort` (the Win32 debug API), `ProcessTrace`
  (ptrace) and `signalProcess`, `continueProcess` and `stopProcess` (POSIX signals), over the rows of `runtime/profile.maxon`
  and the library's own `managedPages.maxon` and `managedHandle.maxon` beside it, which minimaxon declares where maxon's
  compiler does; its `DebuggeeError` and `DebugDisposition` are the built-in ones the compiler's debugger uses, and
  `Sampler.maxon` is maxon's sampler (`SampledProcess`, `SampleTimer`), over the same rows and, on Linux, `MachinePin`. Both are
  edited by hand from then on.
  What the spec conversion still uses of what the graduated files needed: the three
  types written with `Mx` where a program runs a child through the library (`libraryBesideBuiltins`, `besideBuiltinPrefix`,
  `libraryOnlySubprocessTypeNames`), a `Subprocess.run` that passes `deadline: WaitDeadline.within(ms)` as one that passes
  `deadline: ms` (`rewriteSubprocessDeadline`; `WaitDeadlineMs` and `WaitDeadline` are built in, so every other use of them is
  left as written), maxon's `withIterator()` loop as
  `enumerated()` (`rewriteWithIterator`), a spawned type as a `service` (`spawnedTypeAfter`), a buffer of bytes and the label of a
  `readAppending` argument where a program names `__ManagedFile` or `__ManagedSocket`, or declares a field of the bare buffer
  and fills one with bytes (`toByteArray()`, `bytes()`, `__ManagedDirectory`, a create of the element size 1) (`rewriteFileBuffers`;
  a bare field of a program that says nothing of what it holds is skipped, since a raw buffer has an element type here) and the cast
  of a raw buffer, never a declaration's `as` (`dropRawBufferCasts`).
  `Aes` and `AesGcm` take maxon's hardware backing (`AesHardware.maxon`,
  `AesGcmHardware.maxon`, on runtime/aes.maxon) where `__Builtins.cpuHasAes()` says the processor has the instructions, and
  `AesBitsliced` otherwise and in the interpreter; `Sha2`'s SHA-256 compresses its blocks by `__Builtins.sha256Blocks`
  (runtime/sha.maxon: the SHA instructions, or on x64 without them the schedule on vectors, 222 to 304 MB/s on an i7-8700 at 16 KiB, and
  short messages and HMAC 27 to 42% faster) where `__Builtins.cpuHasSha()` says the processor has a tier, and by its software rounds otherwise; its SHA-512 and SHA-384 by `__Builtins.sha512Blocks` (runtime/sha512.maxon, arm64's SHA-512 instructions, as Go's arm64 routine does it) where `__Builtins.cpuHasSha512()` says the processor has them (macOS's `hw.optional.arm.FEAT_SHA512`, Linux's HWCAP_SHA512; never x64), and by their software rounds otherwise; its SHA-1 (`sha1`, `Digest.createSha1()`) by `__Builtins.sha1Blocks` (runtime/sha1.maxon, minimaxon's own: x64's SHA extensions as Go's blockSHANI does it, with sha1rnds4, sha1nexte, sha1msg1 and sha1msg2, and arm64's SHA1 instructions as Go's sha1block_arm64.s does, sha1c, sha1p, sha1m, sha1h, sha1su0 and sha1su1; a block's twenty groups of four rounds written out) where `__Builtins.cpuHasSha1()` says the processor has them (x64's SHA-NI bit, the one of SHA-256's; macOS always; Linux's HWCAP_SHA1, which the runtime's probe keeps as `featureSha1` apart from SHA2's), and by its software rounds otherwise and in the interpreter; `ChaCha20.xorKeyStream`
  XORs the key stream of a group of blocks at once (four on arm64, two on x64) on the processor's vectors by `__Builtins.chacha20Xor` (runtime/chacha.maxon,
  minimaxon's own: NEON on arm64, SSSE3 and SSE4.1 on x64) where `__Builtins.cpuHasChaCha()` says so, and by its portable
  rounds otherwise and in the interpreter (`ChaCha20.xorKeyStreamPortable`, library-internal, is those alone). The graduated crypto files are written for values that have one owner: AEAD's `aeadSharesOutput` is the constant `false`
  (maxon's `nonce is output`), since a call cannot borrow an array it writes as another of its arguments here, and for the same reason the limb chains of the curves and of RSA (`limbBorrowChain`, `limbMultiplyAccumulate` and `limbMultiplyInto`) read every operand from the one workspace the call writes, each operand named by its base (`limbMultiplyAccumulate(ws, dstBase: d, accBase: x, srcBase: y, ...)`), as maxon's shared array does, with no copy of the workspace, and panic unless each word of the destination is written after the last read of the operand words it overwrites (`stdlib/crypto/curves/LimbWorkspace.maxon`). maxon's `CombCache` keeps the curves' fixed-base tables and Montgomery moduli in its program-wide registry, built at the first use; here they are constants of the module `curves` (`stdlib/crypto/curves/CombTables.maxon`, about 86 KB of limbs as data: 12 KB for P-256, in its four 64-bit words, 54 KB for P-384, 20 KB for ed25519, in its five 51-bit limbs), and so is each NIST curve whole, its two moduli, their squares, its parameters and its comb, a constant made of literal factories alone, which is laid out as data, so that a signature or a verification builds no curve. The library's regeneration computes them once by running maxon's own build code, which the generator holds, over the library (`tools/gate/library/combtables.maxon`), and the curves call `combTable(curve)` and `nistCurve(curve)` where maxon calls the cache. The ciphers of
  maxon's `helpers/crypto/` (`Aes`, `ChaCha20`, `Poly1305`, `Aead` and their errors) stay public, as programs name them. `Poly1305`'s `mac` keeps the accumulator and the key in limbs of 64 bits with `__Builtins.mulHigh`, as Go's `sum_generic.go` does, where maxon's five limbs of 26 bits hold 16 words at once in the loop, more than x64 has registers for (`E5001`). Maxon's driftsort grows its merge scratch with `resize`, which no tier may do to an array of a type parameter
  here, and then writes it as a prefix from slot 0 before it reads it; the graduated sort files (`stdlib/collections/array/`)
  make the resize a `reserve`, and a function that stores to the scratch by index empties it first (`truncate(0)`) and
  pushes each element instead, as the conversion did. The conversion still does the same for an array that a program resizes and then fills from 0 in a loop over a counter, as some of maxon's
  spec tests of the library tier do: the resize is a `truncate(0)` and a `reserve`, and each store a push. maxon's `x.managed.toCString()`, the address of a byte array's own buffer
  that a row writes into (a spec test of the managed buffer writes one), is `x.managed`, which the row takes `mutates` (`dropBufferCStrings`). The modules are layers, as a program's are: maxon's library names any of its declarations from any file, so
  the layout puts files that name each other in one module and each other module above the ones it names. Every program is
  compiled with it (`project.addLibrary`): its directories are modules after the program's, flagged `ast.ModuleTier.isLibrary`, the root's
  path being `stdlib` and each one under it `stdlib.<path>`, so no program module shares one, and `Project.library` names the
  root. A program names the public declarations of every library module bare (`Unicode.isWhitespace(32)`), after its own
  names and the built-ins, so the layering is the library's own, unless another module of the program declares the name
  where the module sees it: then, as in maxon, the name is the program's, written qualified (`lib.CivilMonth`), so a name the
  library adds never captures one the program declares. A built-in is a declaration of maxon's library (`Builtins.maxon`)
  and gives way the same: beside a program module's export of `Byte`, `FullRangeInt` or `StringArray`, the bare name is
  unknown in the modules that see the export, which write it qualified (`lib.Byte`, as `fix` and `qualify` do), and the
  built-in is still `stdlib.Byte`; a public name is declared by one library module only (`E3006` at the
  later one). A library module names the library's other modules qualified from the library's root (`_helpers.X`, `core.X`),
  as any module names another, and its `export` reaches the tree rooted at its parent within the library, which for a
  top-level module is the whole library and never a program. A program sees nothing of the library short of `public`. A
  module is the unit that a program reaches and pays for whole (its check and its lower), and an extension or a conformance is
  seen only from the modules that name the one that declares it, so a library module that calls a member of another module's
  extension names that module. Each helper directory under `stdlib/_helpers/` is a module of the library
  (`files.txt` maps each file to it) and a helper's `public` is `export` (the conversion made it so, before the helper files
  graduated), so a helper is the whole library's and no program's, but for the names that a program calls (the HTTP codec's,
  in `stdlib/net/http/httpHelpers.maxon`), and but for maxon's `helpers/tls`, whose record layer and codecs keep maxon's
  `public` (spec tests name them); a `public` member of another converted library file whose parameters or typealias
  target name a helper's type of another directory is made `export` by the conversion (its result may name one). Where maxon's unmarked declaration is visible to the
  library's tree, here it is the declaring module's, so the conversion makes an unmarked declaration `export` when a file
  of another module of `files.txt`, or a file of maxon's library that is not converted yet, writes its name, within the
  directory maxon makes it visible to (`convert --listing`, `library.maxon`), together with the types of the file that
  its signature names (`E3167`); it reads names as words, so a word that such a file writes for something else exports a
  declaration that nothing names, which reaches no program. A program the spec runner stages in the library is
  compiled as a file of the core, so it sees the library's `export` declarations too, bare. Only the library modules a program
  names, directly or through others, are compiled past their resolve (`reachedModules`), so a program pays for no other, and
  resolves only those it reaches: in a program's compile the library's resolves wait for the program's, and a library module
  resolves only when a module of the program names it or names a library module whose source may name it, directly or
  through others (`resolvesModule`). A library module that the program does not reach is not parsed either, with the build
  cache or without it: what reaches a module is read from the text of its files by a scan of their lines that lexes and parses
  nothing (`project.scanModule`, `libscan.maxon`; the layout says what a line declares, since a declaration starts a line, its
  members are the lines one tab deeper and a branch of a `#if` is one tab deeper than its directives). The scan is a stage of
  each library module (`scan`), which waits for nothing and so runs beside the program's parses, and it gives the module the
  words that reach it: its top-level names that it marks `public` or `export`, which is how a program names a type, a
  function or a constant of it (a name with no mark is the module's own, so a program's local or a built-in that shares it,
  `exchange`, `Waiting`, reaches nothing; a program that names one is told it is hidden, E3008, as maxon tells it, by a scan
  of the library's unparsed modules for the names they hide, which only a compile with an error of an undeclared name makes,
  on the way to its diagnostics, and which never decides the reach of a compile that succeeds; a name marked `export`
  reaches the module only from a program compiled in the library tier, `tests/library` or a spec case staged there, since
  only such a program can name it, and a program of its own tier that names one is told so the same way: a compile that
  fails with an undeclared name that a module it did not reach hides, in an error of any stage, is done once more with
  every such module added to its reach, `Options.reachesAlso`, from the project as it was before the first, and the
  retry's errors, which are maxon's, are the compile's, `driver.hiddenModules`; the modules the retry reaches change no key
  of the build cache, and the failed compile writes no entry), and the exported members of its extensions of a type that the module does not declare (a
  built-in type, or a type of another module), which a program calls without naming the module: a method by its name, and a
  static function, a static let or a typealias by the name of the type it extends, which a program writes to name it
  (`FilePath.create`, where `create` would reach the module from every call of a create), but for a primitive's, which a
  program names after an alias of the primitive (`Integer.fromString`). The members of a type that the module declares are no words: a
  program that has a value of the type got it from a module that names this one, or wrote the type's name. The lines of every
  branch of a `#if` count, whatever the target. The scan also gives the modules its source may name (each module whose
  qualifier's first name it writes before a dot and a name, comments included, and the core, a superset of what its resolve
  records), and keeps the text it read for the module's parse. The
  library's names index (`libindex.maxon`) is a cache of these scans, kept under the digest of the compiler and the path, size and time of last write of every file of
  the library (a stat, not a read; the index holds the file system's time when its compile began and is taken only when every file was last written two seconds before it, since a file system's time has a coarse resolution): a compile that finds it takes each module's words and names from it in place of reading the files, and one that
  scanned them all writes it. It is read and written through the build cache's one door (see "Build cache"), its stamp the one
  count of its head that no digest covers, so an index whose words changed on disk is a miss: the compile scans the library and
  writes the index whole. A program's parse gives the names its code writes, its interpolations' included and its comments
  and the text of its strings not (`ast.Tree.nameUses`, from the tokens it parsed, which `Tree.writes` asks), and the module's words of the
  library are read from those (`programWords`, with the name of the type that a map literal or a range value makes), for which
  its parse waits on the scans. A library module's parse
  waits for the program's parses and for the scans of every library module, and runs only when a word the program's code
  writes reaches it, closed over what those name (`reachedLibrary`, the one rule of reach, the same whether the scans read the
  files or the index), the core being reached always (its parse waits for its own scan only), a superset of what the resolves
  name (a known over-reach: a word is of a module whatever type the program writes it for, so `FilePath`'s member words `join`,
  `parent`, `isEmpty`, `empty`, `resolve`, `startsWith` and `separator`
  still reach the `filepath` module in a program that uses no `FilePath`). A library file that nothing reaches is no error
  of a build, even with a syntax error in it, since the scan reads the first words of its declaration lines only; a file the
  scan cannot read is reached always, so that its parse reports it. Each parsed module is a module of the build cache like
  any other, with its own key, and is compiled for the compile's target. A project that is the runtime's source or `stdlib/`
  itself is compiled without a second library, and the compiler's
  own source, `maxon-bin/` (found as `runtime/` is, `project.tierOf`), without any: it names nothing of the library, so
  its build never reads `stdlib/` and a library file may use syntax that the compiler building `maxon-bin/` (the seed) does not
  parse once that compiler has this rule; a seed from before it still parses every library module when it builds `maxon-bin/`. A
  compile of `stdlib/` compiles every module of it, which is how the gate checks the library.
- **The raw surface is the library tiers'.** Maxon's library is written on a raw surface that reads and writes memory past the
  ownership model's bookkeeping: the static functions of `__Builtins`, the type `__ManagedMemory` and its methods, an
  array's `.managed` (see "Primitives" in SUBSET.md) and a promise's `.inner` (see "Coroutines: async and await" in SUBSET.md). Only a module of the runtime, of the library or of the compiler's own `maxon-bin/` that the running compiler
  finds above its executable, or a program the spec runner stages in the library, may go through one of these doors (the compiler reads its standard input with
  `__Builtins.readStdin`); anywhere else each is `E3185` at the door, in maxon's words, with
  what a program uses instead (`Process.id()` for `__Builtins.currentProcessId()`, the `Array` methods for `.managed`),
  as a table of the built-ins says. An array's `.managed` and a promise's `.inner` are rows of that table's `view` kind
  (`maxon-bin/ast/builtins_types.tsv`), whose `read` column says how the member is read: `asType` is the same value as an
  instance of another type at the owner's type arguments (`.managed`), and `promiseHandle` is a handle the runtime reads out of
  the value (`.inner`); the checker and the language server's completion read the one table, so a view is offered, and refused,
  where the table says. A refused type stops the declaration that names it, so its body reports nothing
  more of it. `__Raw` is narrower still: the runtime's alone (`E3152`). A raw buffer has an element type here, so the
  library's `__ManagedMemory.create(capacity, elementSize:)`, maxon's empty buffer with room for `capacity`, takes it from
  the call, a typealias of the instance or where the result goes, where maxon's buffer has none and is laid out by
  `elementSize`; an `elementSize` other than the bytes an element takes in the buffer (1 for a byte, a word for a word, a
  String's two words) fails `__ManagedMemoryError.invalidAllocation`, and it may be given by its place, as maxon's library
  writes `create(most, 1)`. A static is called through a typealias of an instance, so the converter writes maxon's bare
  buffer in a file over `__ManagedFile`, whose rows read and write bytes, as `__ManagedMemory with Byte`, and its create of
  the element size 1 through `ByteMemory`, the alias the library declares beside `__ManagedFile`.
- **Visibility has three levels**, for a declaration, a field or a method:
  - no modifier: the declaring module only;
  - `export`: the tree rooted at the declaring module's parent, as Go's `internal/`. An `export` in `app/net/http` is
    visible to `app/net` and every module under it (`app/net/tcp` too), not to `app` or `app/ui`. In a top-level
    module or the root module that tree is the whole project. It never reaches past the project;
  - `public`: everyone, programs that use the project as a library included.

  Naming a declaration from a module its visibility does not reach is `E3008` (`E3014` for a field), and the message
  says which modifier would reach: `export` for a module outside the declaring module's directory, `public` for one
  under it, where an `export` that only such modules name is `E3092`. A bare name that no declaration reachable from the
  module carries (`E2004`, `E3004`) says the same for each declaration of another module that is hidden from it, and
  offers a qualified spelling only for those that are not.
- **A signature may not name a less visible type, except in a result** (`E3167`), in a program: the standard library's
  own signatures are held to no such rule, as maxon's are not (`declaredByTheCorpus` in `maxon-bin/resolve`, maxon's predicate),
  so a library module's public type may implement an unmarked interface of its module. The exemption covers every
  signature of the library, which is broader than maxon's (its type declarations, conformance clauses and generic
  constraints), since the conversion's export by words exports members such as `TlsRecordState.create`, whose signatures
  name unmarked helper types such as `TlsAeadKind`. In a program, each type that the parameters,
  `throws` clause, `where` clause or `implements` clause of an `export` or `public` declaration name, the type of a
  field (at the narrower of the field's and its type's visibility), a payload (at its union's), a typealias's target
  (the result of a function type too) and the type of an `export` or `public` constant, whether written or inferred
  from its value (`export let BIG = Status.big`), must be at least as visible. A method is held to its own visibility, a requirement of
  an interface to the interface's. The result of a function, a method or a requirement is not held to it, as a function
  of Go may return a type that is not exported, and neither is a type nested in the result (`returns Array with
  Hidden`, `returns (Hidden, Count)`, `returns borrowed Hidden`, `Promise with Hidden`). A module that the type's
  visibility does not reach holds such a value like any other: it binds it by inference, passes it on to a generic
  function or to a function whose bound it meets, and uses the members of the type that are visible to it (a member that
  is not is `E3008` or `E3014`). It cannot write the type's name (`E3008`), so no declaration of its own can name it in
  a signature or a field.
- **One namespace per module:** a name declared twice across the module's files is `E3006`, and `E3061` where both are
  typealiases. Two typealiases of one name in two files are each its file's own type to the file's code, as in maxon, so the
  check goes on past `E3061` and a value of one at a place of the other is `E3005`, whose message names each with the file
  that declares it (`'Small (declared in b.maxon)'`) and offers no cast.
- **No import cycles:** module A depends on B when A names one of B's declarations. A cycle is `E2012`, reported at
  where the last module of the cycle names the first, the one that closes it, as maxon reports a cycle of constants. A module that the root names therefore cannot name `export.X`.
- A directory whose name is not an identifier, or a top-level one named `export`, `stdlib`, `runtime` or
  `scriptlib`, is `E3182`.
- **The scriptlib tier:** `ast.Home.scriptlib` is the `scriptlib/` place beside the library, whether or not a directory is there.
  `project.seesScriptlib` is the one decision of whether a compile sees it: yes for a program that is one source file on disk (a
  `build`, `run`, `execute`, `check` or `lint` of a file, and the language server on one) that is no test of the runtime or the library and
  no file of the scriptlib; no for a directory or a project, and for a program held in memory (a spec case). Each subdirectory of it
  is a package, the module path `scriptlib.<package>` (`ast.scriptlibQualifier`), added after the library and marked
  `ModuleTier.isScriptlib`; a `.maxon` file directly in it belongs to no package and is never read. A package's module sees the
  library and the other packages; the program's layer (`ModuleTier.sharesLayer`) is the one that `lint`, `rename`, `rewrite` and
  `qualify` edit. The presence of the directory is read as the one entry of its parent that holds exactly its name
  (`EntryNames.named`, read by its own kind, never through a listing of the parent), so the build record, which holds listings,
  recompiles a program once a scriptlib appears or goes, no sibling of it changes the record, and every file a build read, a
  package's included, is in it.
  `check scriptlib` (`project.tierOf`) checks every package as one project, whether a program reaches it or not.

A module is named by a handle, `diag.ModuleID`, its index in `ast.Project.modules`: the root, then each module's children in
name order, depth first (`project.loadProjectInto`; a directory with no source and no module below it is no module). A single
`.maxon` file is a project of one root module. In a `build` or `execute` the runtime (see "The runtime") is module 0 and the
project's root follows it.

## Packages

The compiler is `maxon-bin/`, a project of Maxon modules, one directory each, and each a phase or a layer, so each can be changed
and tested on its own. Dependencies only point down the list, and the compiler refuses an import cycle (`E2012`), so the
layering cannot erode. `maxon-bin/` is compiled with the standard library as any program is (`project.getsLibrary`), and is a
library tier besides (`ast.ModuleTier.isCompiler`): a module may name a library module, and only the library modules it names,
and what they name, are parsed and compiled into the compiler, so a `maxon-bin/` that names none builds the bytes it built
without the library. Such a module must compile with the seed, which builds C1 from `maxon-bin/` with the library too:

| Module | Holds | Imports |
|---|---|---|
| `host` | the system and the architecture the compiler was built for (`host.maxon`: `System`, `Arch`, `system()`, `arch()`), the one module of `maxon-bin/` that tells them apart with `#if os(...)` and `#if arch(...)` (but for the spelling kept for the seed under `#if bootstrap(true)`), so that a check for another target remakes it alone; every other site asks it as an ordinary `if` (`ast.Target.host()` for the target the compiler runs on, `table.onWindows()` in a test) | — |
| `table` | `StringMap` and `IntMap` (open addressing, their values in a `__SlotArray`, placed by the process-seeded hash of `seeded.maxon`) (the compiler's `Option` is the library's core one); `WordHash` and `WideHash` (`seeded.maxon`), the one door that every index of the compiler that lives in one process hashes through; `arrange` (`arrange.maxon`), which puts a list in a new order by swaps; the checked item reads and writes, `reverse` and the steps of a count, `successor` and `predecessor` (`items.maxon`), which every module's flat lists go through; `Digest`, `Hasher` and `digestOfBytes` (the first 16 bytes of a SHA-256), `ByteWriter` and `ByteReader` (`digest.maxon`), which the build cache names its entries by and stores them with, and `CacheWriter` and `CacheReader` (`cache.maxon`), which the generated functions store a module's checked state with | `host` |
| `diag` | `CompileError` (a code, a message and a place: a `Site`, a module handle and an offset, until the error is located, then file, line and column), `ErrorList`, `sortErrors`, the error codes (generated from `codes.tsv`) and the message functions (from `messages.tsv`) | `table` |
| `mxdbg` | the `.mxdbg` sidecar's format, maxon's (`format.maxon`), its writer (`MxdbgWriter`), its reader (`MxdbgReader`), the one pair that names a file of the program or of a tier of the library and reads it back, over the one directory a root's names are from (`names.maxon`: `MxdbgSourcePlaces`, `rootDirectory`), the `.mxcov` counts of a coverage build (`mxcov.maxon`) and the `.mxheap` file of a heap profile, read by the layout its build's sidecar carries (`mxheap.maxon`), and the figures of the runtime's records that a debugger reads (`contract_gen.maxon`, generated from `maxon-bin/backend/abi.tsv`), which the backend writes and the `debug` command reads (see "Debug info") | `table` |
| `ast` | the program model: `Tree`, a module's nodes as flat `Record`s, the generated node kinds, accessors and declaration structs, `Module` and `Project`, the project's `TypeTable` and `FuncTable` of per-module slots and the accessors every read of an entry goes through (`typeEntry`, `funcEntry`), the `ModuleState` a module's task writes, which holds its module's slots (`state.maxon`), the built-in types and functions (generated), `Resolution` and `Typing`, the per-module tables the phases fill in (see "The AST"), link names, locating an error, `I128`, the forms of values that the layout table builds on and the argument words of an async call (`holding.maxon`, see "The layout table"), what a type's kind and declaration say of `Copyable` and `Droppable`, which the checker and the lowering both read (`capabilities.maxon`), the ABI table's rows those need (`layout_gen.maxon`), and the door that places a build's executable and the files beside it (`delivery.maxon`, `Delivery`, `deliver`) with the whole-file writes it shares (`outputs.maxon`) | `diag`, `host`, `mxdbg`, `table`; the library's `crypto/sha2` |
| `syntax` | the grammar (`Maxon.g4`), the generated tokens and parser, the lexer loop, the layout rules, the formatter (the parser in a mode that writes the layout), the edits that rename a keyword, the callables of a parsed file with the name each is reported by (`callables.maxon`), and the formatter's view of a Markdown document (`markdown.maxon`, `scanMarkdown`: the Maxon of its fenced blocks and inline code spans, over the blocks that the library's `MarkdownDocument.scan` finds, which the spec runner reads too) | `ast`, `diag`, `table`; the library's `text/markdown` |
| `project` | loading a project: discovery, finding the runtime's source (see "The runtime") and the standard library's (see "Modules"), reading and parsing each module, the declaration tables, the module graph and its import-cycle check, and the removal of what a program that has just ended may have run from (`removeAfterRun`, which waits for a file Windows still holds as the ended process's image, and gives an entry that a test denied itself its access back once) | `ast`, `diag`, `syntax`, `table` |
| `resolve` | name resolution, into the module's `Resolution`: which declaration each name and type reference names, which type parameter each constraint binds, which modules the module depends on, visibility | `ast`, `diag`, `table` |
| `check` | the stages of the type checker (`stages.maxon`), the generic bounds, the range analysis that decides what arithmetic can fail, the ownership pass, and what a behaviour may capture, into the module's `Typing` | `ast`, `diag`, `table` |
| `ir` | the IR (fixed-size records, with the printer and the visitors generated from the IR table), the graph algorithms (reverse postorder, dominators, natural loops) that its flow and the machine IR share, what its arithmetic computes (`evaluate_gen.maxon`, generated from the IR table: `evalBin`, `evalCmp`, `evalGuard` and the rest, one per operation that computes a word from its operands, which the interpreter and the fold pass both call, and the evaluators of the vector operations over their lanes, which a model of the machine calls; `evaluate.maxon` has the algorithms the table names: the 64-bit wraps, the wide product, the shifts, the overflow tests, the float conversions and the lanes' operations), its builder, finding the generic instances a module needs, lowering (the primitives' operations, where each value is dropped, the body of each behaviour), which reads the `Typing` of every module it follows a call, a constant or a field's default into, and the runtime's symbol names | `ast`, `diag`, `table` |
| `opt` | the optimizer: leaf and body inlining (`Leaves`, `InlinePlan`, `Inliner`, `maxon-bin/opt/inline.maxon`), its analyses (`Analysis`: over `ir.Flow`, the dominator tree, dominance frontiers, loop nesting depth and use counts per register), the rewrite rules' matcher generated from `maxon-bin/opt/generic.rules` by `tools/gen/rule` (`rewriteInstr`, reading the definitions of `ir.Defs`) and the helpers the rules call; SSA construction (`Ssa`, `maxon-bin/opt/ssa.maxon`: the slots nothing takes the address of become registers and block parameters, and the slots that only copies of helpers took the address of, made loads and stores first by `SlotAddrs`, `slotaddrs.maxon`) and the fold pass (`Fold`, `maxon-bin/opt/fold.maxon`), which `optimizeModule` (`maxon-bin/opt/optimizer.maxon`) runs in that order on every function a native build compiles; after leaf inlining, loop rotation (`Rotator`, `rotate.maxon`), loop-invariant code motion (`Licm`, `licm.maxon`) and common subexpression elimination (`Cse`, `cse.maxon`), over what may be merged or moved of each operation (`motionOf`, `motion.maxon`), the loops' facts (`LoopFacts`, `loops.maxon`) and the edits they share (`Editor`, `edit.maxon`) | `ast`, `ir`, `table` |
| `target` | the facts of a target that both the code generator and the debugger read, one source of each: the register files (`registers_gen.maxon`, generated from the target table: `RegNum`, `X64Register` and `Arm64Register` with `x64RegisterOf` and `arm64RegisterOf`, each file's size and first vector register, the stack, frame and link registers, and the host conventions' argument registers by number), the ABI table's rows of the target (`layout_gen.maxon`: macOS's thread context, the frame of an asynchronous preemption, the TEB's slots of thread-local storage), the faults the runtime's handlers name, the Windows exception codes they convert and how they judge a stack overflow (`faults.maxon`), how a program that the compiler ran ended and whose end it was, judged once from its status (`exits.maxon`: `endedBy`, the exit code and the words of an end, `exitCodeText`), the words a switch and a signal's delivery put on the stack (`frames.maxon`), the trap's bytes (`trap.maxon`), the little-endian reads and writes of a file's fields (`bytes.maxon`), the fields of the executable formats (`elf.maxon`, `pe.maxon`, and `macho.maxon` with the load commands of a Mach-O file) and the ad-hoc code signature of a Mach-O executable (`codesign.maxon`, which hashes with the library's `sha256`) | `ast`, `project`, `table`; the library's `crypto/sha2` |
| `timeline` | the trace that `--trace=` writes (`timeline.maxon`): the layout of a compile's trace, made before its tasks start, its modules' names and each task's stage, module and arguments (`TraceLayout`), the drain of the run log once it is stopped, and the laying of each task as one slice for each run of its green thread on that run's processor's lane (`slicesOf`) | `ast`, `table`, `target` |
| `scratch` | a process's scratch directories (`scratch.maxon`), and the trace of the process's compile, which the compile's own end or else an order's exit writes (`Registry.registerTrace`, `takeTrace`), named by a prefix, the tag of the process's pid space and the process's id, and a tail where its maker gives one (the library's `ownEntryAfterSweep`), which every name the compiler makes from its id spells in ten digits, zero-filled (`ast.processTag`), so that a compile's allocations do not depend on the id, in the system's directory of temporary files (`Directory.temporary`; `ast.noTemporaryDirectoryProblem` says the fix where the system names none, for its caller to report) or a project's: making one empty (`fresh`), and the door to a directory of the process (`ownAfterSweep`), which removes those of a prefix, with any tail, whose process, of this pid space, has ended, through `ownEntryAfterSweep` with `project.removeAfterRun` as its removal, then makes the process's own; `Registry`, the service that holds every scratch directory and temporary executable the process has made and not removed, which a maker registers before it makes one and withdraws once it has removed it, and which decides how the process exits: an order closes it (`close`) before it ends what the process started, after which no register and no command's own end (`finish`, `finished`) is answered, and its last message removes what it holds and exits (`removeAllThenExit`, `toolchild.exitOnOrder`), while a command that finished first exits by its own end; each process creates one at its entry point and the driver passes its handle down in `Options`, which `test`, `mcp` and the runners of the corpus and the spec tests all use: a runner's executables, tier copies and build cache are one directory of the temporary area, `minimaxon-<kind>-<space>-<process id>` (`Scratch`, `scratch.maxon` of `driver`), which the run removes when it ends | `ast`, `project`, `timeline` |
| `backend` | the line table of the code it writes and the sidecar of an executable (`lines.maxon`, `sidecar.maxon`; see "Debug info"), the x64 and arm64 encoders (generated), the assembler and code unit (`unit.maxon`: labels, fixups of a kind, sections; x64's instructions in `asm_x64.maxon`, arm64's and the patching of their fields in `asm_arm64.maxon`), instruction selection (`isel.maxon`: the module's functions into machine IR by the rules of each instruction set, `x64.rules` generated into `lower_x64_gen.maxon` and `arm64.rules` into `lower_arm64_gen.maxon`, the helpers every architecture shares, and the primitives of the machine they call, which `isel_x64.maxon` writes for x64 and `isel_arm64.maxon` for arm64, each with its half of the calls and the helpers only its rules name; `rules.maxon`), the machine IR (`mir.maxon`: forms by `FormID`, conditions by `MCond`), what the allocator asks of every architecture and form (`machine.maxon`, over `machine_gen.maxon`), x64's register file and conventions (`regs_x64.maxon`, over the target table's `regs_x64_gen.maxon` and `target`'s register files) and arm64's (`regs_arm64.maxon`, over `regs_arm64_gen.maxon`), liveness, register pressure and spilling with the E5001 test (`liveness.maxon`, `pressure.maxon`, `spill.maxon`), block parameters in memory (`params_memory.maxon`), colouring, SSA destruction and the colouring's checker (`regalloc.maxon`, `ssa_destruction.maxon`, `colour_check.maxon`) and each architecture's encoder of the machine IR (`encode_x64.maxon`, `encode_arm64.maxon`, which writes maxon's arm64 frame), the drop and copy routine of each type (`routines.maxon`, written in the steps of `routine_asm.maxon`, `RoutineOp`, which each architecture's assembler writes, naming its registers by their roles, and which the unit keeps beside the code of each routine), the call that the selector lowers an instruction to where it makes one and the routines make alike, and the shape of each call of the runtime that the selector writes in place or calls (`lowered.maxon`: `runtimeShape`; a message's behaviour record and a coroutine's start are `whenLowering` and `asyncLowering`, the calls and stores that the selector and the machine model both make), the entry stub of each system (`entry.maxon`, `entry_linux.maxon`, and arm64's `entry_arm64.maxon`) with the green threads' code (`green.maxon`, `green_arm64.maxon`) and the two ways it starts main (`start.maxon`), the linker, which decides between them by what the program reaches, and which describes the image it made in memory for a model of the machine (`linked.maxon`: where each symbol is, what each live part of the image came from, its segments, the symbols the units gave the routines and the names of types, and the words of the stack depths), and the writers of the executable's formats behind one image (`image.maxon`: the PE writer `pe.maxon`, the ELF writer `elf.maxon`, of either machine, and the Mach-O writer `macho.maxon`, signed by `target`'s ad-hoc code signature), and, for `wasm32-wasi`, which has no registers and so no selection, allocation or encoder, the emitter that stands in their place (`wasm_emit.maxon`: each function's IR into a complete wasm function body, one local for each register of the IR, over the facts of `model/machine.maxon` and the calls of `lowered.maxon`; `wasm_ops.maxon` the meaning of each operation; `wasm_routines.maxon` the drop and copy routines and the other `RoutineOp` code, translated at the link from the steps the unit recorded, so that the routines have the one writer), the encoder of the binary format (`wasm_binary.maxon`: opcodes, LEB128, function bodies and the sections of a core module), the link (`wasm_link.maxon`: the function index of each live function after the 12 imports, the address of each piece of data, the shadow stack, the one funcref table and the module's exports `memory`, `cabi_realloc` and `run`) and the component around the module (`wasm_component.maxon`: the constant envelope of WASI 0.2.6 types, lowers, shim and fixup that a runtime runs, written by the compiler with no external tool) | `ast`, `diag`, `ir`, `mxdbg`, `project`, `table`, `target`; the library's `crypto/sha2` |
| `cells` | `Words` (`cells.maxon`), the value of every cell of the interpreter's heap (two words and whether the cell lends what it names), in a module of its own so that its one `set` is the only write of a column: another module's write of a field is `E3014` | `ir` |
| `interp` | the tracking interpreter: runs the IR of a whole program with the primitives written in Maxon and a simulated scheduler of behaviours, and reports a violation of the memory model | `ast`, `backend`, `cells`, `ir`, `project`, `table`, `target` |
| `model` | the machine model that runs the linked x64-linux image of a program of the runtime tier (`maxon-bin/model`, `model.run`, which gives a `ModelOutcome`: how the run ended (`ModelEnd`: its exit, the signal whose default action ended it, a gap, or an oracle's finding, a livelock among them: the steps it was given taken and the run not over) with the output it wrote by then): `Memory` (a sparse 64-bit space of 4096-byte pages that exist at their first touch inside a mapped range, with `map`, `unmap`, `protect`, `discard`, loads and stores of each `ir.RawWidth` through `widthBytes`, and a `Fault` that names the access and the address), `Kernel.syscall` (the system calls of x86-64 Linux that such a program makes, answered by number from the `linuxSys` rows of `abi.tsv` with the kernel's results and negative errnos, the output it writes kept, its input given, its entropy from the interpreter's `Rng` of a seed), the fixed processor of `cpuid` and `xgetbv` (`cpu.maxon`), the `MachineClock`, and the `SyscallOutcome` of a call, whose `Gap` names a call or a kind of request the model has no answer for (`GapKind`: files, processes, residue and memory, which a directive can excuse, and unmodelled); the loader, which maps the image's segments and lays out the initial stack with its auxiliary vector (`loader.maxon`); the executor (`machine.maxon`), which gives every IR operation of the lowered functions its meaning through `ir`'s evaluators and makes each call the backend lowers an instruction to by the backend's own description of it, with the steps of the routines (`routineexec.maxon`) and the intrinsic code (`intrinsics.maxon`: the Linux entry stub, the stack wipe, the store of the vector registers, the switch of stacks, the start of a green thread's stack and of a thread) run where the link put them; the process's threads, their futex waits, sleeps and deadlines, and the frames of the stacks no thread runs on (`threads.maxon`), the process's fds and the eventfds, timerfds and event queues among them (`fds.maxon`, `events.maxon`, `eventcalls.maxon`), and the scheduler that picks the thread that runs at a switch point (`scheduler.maxon`) with its search by a seed (`search.maxon`); the signals: their actions, masks and alternate stacks (`signals.maxon`), the x86-64 signal frame a handler runs on and rt_sigreturn reads back (`sigframe.maxon`), their delivery (`delivery.maxon`) and the runtime's handlers of them run as their stubs are (`handlers.maxon`); `layout_gen.maxon` is generated | `ast`, `backend`, `interp`, `ir`, `opt`, `project`, `table`, `target` |
| `fuzz` | the random program generators the `fuzz` command runs: the main generator's (`generator.maxon`), `--proofs`'s (`proofs.maxon`), `--concurrent`'s (`concurrent.maxon`), `--waits`'s (`waits.maxon`) and `--ownership`'s (`ownership.maxon`, over the library `ownership.txt`: cases through each door of the borrow rules, each with the verdict and the codes the rules as `docs/SUBSET.md` states them give it and the interpreter's violations where it breaks), and the interface of a unit of truth that the lanes whose programs carry their truth share (`truth.maxon`) | `diag`, `ir`, `project`, `table` |
| `commandline` | the command line's surface, maxon's (`maxon-bin/Main.maxon`): the roster of the commands, the roster of the options with the commands that take each, their spellings, the refusals of a command line before its command runs and the list of the commands they print; the reference that `help` prints, each command's description and each option's, and `version` (`reference.maxon`) | `ir` |
| `toolchild` | the compiler's own `maxon <command>` children (`toolchild.maxon`): `ToolChild`, a child started with `--exit-on-stdin-eof` and its standard input held by the parent, ended by closing that input, a wait for its exit bounded by the end bound of `abi.tsv` (`treeEndBoundMs`, its generated `layout_gen.maxon`) and an exit allowance, and the end of what is left of its tree; several children are ended against one shared deadline (`closeInput`, then `settle`); `endOf`, the one mapping of what the wait and the end answered to how the end went (an exit code, a lost exit, or a tree that could not be ended); `exitOnOrder`, the exit an order makes: the close of the process's `scratch.Registry`, the end of the descendants, and the registry's removal of what it holds and exit with the order's code; `OrderWatch` (`watchOrder`), the green thread of its own that reads a command's standard input to its end, which the driver starts for every command given the flag but those that read their input as their own (`debug`, `lsp`, `mcp` and `dap`, which take `exitOnOrder` when they end) | `commandline`, `scratch` |
| `jsonrpc` | JSON-RPC 2.0 messages and their errors, and the identity of a request's id (`message.maxon`); the registry of methods (`registry.maxon`): one table of each method's name, kind (request or notification), the capability it advertises and its handler, which both builds the `initialize` answer's capabilities and dispatches a call into `Handled` (`reply`, `deferred(id)`, `silent`, or `peerResponse`), so a method cannot be answered without being advertised or advertised without being answered, opened by the handshake every session shares (`initialize` and the notification that follows its answer), plus `take`/`receive` for `lsp`'s stdio loop; and the session's transport (`session.maxon`): the framing (a Content-Length header for `lsp`, one message to a line for `mcp`), the client's messages read from standard input on a thread of their own (`ClientInput`, including `forward` and `forwardEof`), and the generic single-waiter `InboxQueue` behind `ClientInbox` (and `mcp`'s `HttpInbox`), which decouples a waiting session loop from a blocking producer so a signal can fail the wait on shutdown. It names no module of the compiler | — |
| `debugger` | the debugger (`maxon-bin/debugger`): how the program is launched (`launch.maxon`: `ProgramLaunch`, its environment additions and working directory, and `debuggeeBuild`, the one build of a program to debug that MCP runs), the Windows host over the debug port (`host_windows.maxon`), the macOS host over the program's Mach task, which launches a copy beside the program signed to let a debugger take its task (`host_macos.maxon`), the Linux host over `ptrace`, through the library's `ProcessTrace`, which starts the program traced and holds its threads while one is stopped (`host_linux.maxon`), the program child every host launches and reads the output of, started traced for a session and untraced for a profile (`host_child.maxon`), the start of a program a profile samples: the same child, untraced on Windows and Linux and on macOS from the attachable copy, resumed once its task is taken (`profile_launch.maxon`), the rest of the profiler, a second reader of the debugger's walk, launch and sidecar: the memory a walk reads while a thread is held, a window of the thread's stack copied once per hold, which answers every read inside it with no system call (`profile_memory.maxon`), each thread charged one sample per period of its own CPU time (a ledger that starts a random part of a period below the thread's first reading) and a walked stack named from the sidecar as the debugger's backtrace names it (`profile_sample.maxon`), the report's model, a count for each named column with the weight first (samples for a CPU profile, bytes and objects for a heap profile), and its text, JSON and folded renderings (`profile_report.maxon`), and the run that `maxon profile run` makes of them: the program launched, a `SampledProcess` opened on it, a tick that holds each thread whose reading owes a sample and each thread the host reports running, whose reading may lag (Linux, macOS), charges it from its clock read while it is held, and walks it with `FrameWalk` only when that reading owes one (resumed and then named) or lets it go unwalked, the CPU time the system billed the program, the program's output forwarded to standard error, and the report written to standard output, `PARTIAL` with exit code 1 where the deadline ended the program (`profile_run.maxon`), the engine that plants traps, runs, steps and walks lines (`engine.maxon`), the one walk of a thread's frames, `FrameWalk`, over a memory of the program, a source of its code and sidecar (`CodeSource`) and the thread's base, which finds the thread's context by its route (`ContextRoute`) and the system record itself (`walk.maxon`), where the sidecar places code and the frames a backtrace shows of a walk, inlined bodies among them (`symbols.maxon`), where x64 instructions start (`decode.maxon`), every decision an instruction set makes, by the program's architecture: the trap, where instructions start, a call, a return and the top frame's return (`isa.maxon`), a stopped thread's registers numbered as `target` numbers its register file (`registers.maxon`), where an executable's headers place an address, in a PE, ELF or Mach-O image (`image.maxon`), the debug stream's reader and its log decoder, which `maxon monitor` runs too (`stream.maxon`), values (`values.maxon`), the commands, parsed once into a `DebugCommand` and answered by one interpreter (`commands.maxon`), the completions of a partial command line, from the command table and the sidecar (`completion.maxon`), the answers, their JSON events and ready lines (`replies.maxon`), their text (`text.maxon`) and the one session driver of the batch and the conversation (`session.maxon`) | `ast`, `commandline`, `ir`, `jsonrpc`, `mxdbg`, `project`, `scratch`, `table`, `target` |
| `dupescan` | finding duplicated and near-duplicated code for the `dupescan` command: the corpus of every file's tokens laid end to end, each with its kind and whether the parse makes it a name (a called name, a label or the case a pattern that binds its payload destructures), and the one rule by which two tokens are alike, of one kind and, at a name, written alike, in statements whose names are written alike (`corpus.maxon`); each file's syntax table, from its recovering parse with every `#if` branch kept: the callables (the functions, methods and tests whose bodies hold a statement, each with the name a place in it is reported with), the statements of their blocks with their shapes, each token's statement by the alike rule, the innermost statement or arm of a `match` that holds it, the stretches of sibling statements that repeat one shape, and the chains of two or more operands — those of one binary operator at one level of a statement's parse, the arms of a `match`, and the `or`-joined patterns of a `match` arm (`scopes.maxon`); the seeds, two statements whose first 12 tokens are alike within their block, written alike where those tokens hold a statement of a stretch of one shape (`seeds.maxon`); the seeds chained into region pairs across the gap a changed statement makes, each seeded statement taken whole, and grown at both ends through alike tokens (`regions.maxon`); the alignment of two regions, the longest common subsequence of their alike tokens in a band around the diagonal, ties going to tokens written alike and in the same place on their lines (`align.maxon`), the band unbounded where the statements it pairs cut a region pair; the region pairs cut into the runs of whole statements that each lie in one callable and verified for size and likeness, a cut that does not verify split into the longest spans of its statement pairs, across the statements a copy inserted, deleted or changed, that its alignment makes alike enough, a repeating stretch counted one period, each kept copy with the matches of the alignment that verified it, its correspondence (an attempt whose two regions a kept copy of the same two callables maps onto each other is not verified again), and the groups: the copies but those another copy of the same two units (a callable, or a sequence of callables for a run of them) holds, its ends inside that copy's and mapped onto each other by its correspondence, and of the rest, the copies of the same two units that overlap at both ends joined, closed transitively, into one copy spanning their ends, with the first member's correspondence where it has those ends and a fresh alignment otherwise (a set whose joined ends would overlap each other, a stretch that repeats within one unit, stays as it is), each a group of its two runs whole; each unit's sites, the maximal sets of its copies' runs that share `--min-tokens` tokens, found in one sweep of the runs shrunk by that size; the sites a copy joins when its correspondence maps their shared parts onto each other at that size; and the maximal cliques of three or more joined sites (Bron–Kerbosch with Tomita's pivot, in a degeneracy order), each member's place narrowed by the joining copies' correspondences until every two places map onto each other, a clique that falls under the size or `--similarity` tried again a member fewer, the figures taken from the copies' alignments cut to the places, a group dropped where another holds it place by place or its saving is under `--min-tokens`, with the lines and the texts each place writes differently (`groups.maxon`); the stretches that repeat alike rather than in one shape, decided per block from the pairs of sibling statements that seeds join and those bridged between them, the cuts of their periods, the pairs of runs of two blocks of the callable that an overlapping chain's seeds join, and the two statements of each such seed of two blocks, verified as any pair, the stretches of each chain's operands alike the operand a period after them, and the families, the classes of whole callables of fewer than `--min-tokens` tokens whose bodies hold 12 tokens and whose alike keys, header to `end`, are equal, each confirmed token for token against its first (`repeats.maxon`); the runs of callables: each callable's sequence, the chain of whole callables of one file or type with only layout between them, the pairs of callables a seed joins, the stretches of a sequence's callables alike the one a period after, and the runs along a diagonal of two sequences whose callables' bodies are alike, kept where an upper bound on their size reaches `--min-tokens` and then their size does, and the two runs, headers included, are `--similarity` alike (`runs.maxon`); the work spread over `--workers` threads in parallel loops: the chains, the diagonals and the verification split into about 512 chunks of fixed pieces, the verification's by the pair of callables each piece lies in, since its verdicts, kept copies and queued seeds are those of one pair, each chunk's pieces taken in their order and the chunks' results in the chunks' order, so that the report is the same at every count of workers and in every order the chunks run in (`spread.maxon`); and the scan from a corpus to its groups (`scan.maxon`) | `ast`, `diag`, `syntax`, `table` |
| `waitscan` | finding the loops that wait for the `waitscan` command (`waits.maxon`): the calls that sleep or yield, as a program writes them or through a callable of the same file, and each loop of a file's callables that holds one, with the errors of a text that does not parse, from its recovering parse with every `#if` branch kept | `ast`, `diag`, `syntax`, `table` |
| `checkout` | which compiler answers for a checkout (`checkout.maxon`): whether a directory is a checkout (`isCheckout`), its slot, the executable its own build writes (`slotOf`), and the `Answerer`, that slot unless it is the running image (`answererOf`), and the running image's own executable (`runningImage`); the compiler that the children of a run of `test`, `corpus` or `fuzz` run (`compilerOfRun`), as Go's tests run their own copy `testgo`: one copy of the running image, made once, before the first child, in the run's scratch directory and removed with it, so that a build of the compiler while the run goes on, which writes its slot again or moves the running image aside, changes none of them, and no lock keeps such a build out. Nothing of the home is copied: as Go names `GOROOT` to `testgo`, the copy is given the directory its home is found from, in the file `<executable>.home` beside it (`project.homeStart`), inside a checkout or out of one, and a copy of the copy that a test places elsewhere has no such file and finds the home around it; the wait for a compiler still being written into a slot (`SlotWait`, and which failures of a spawn or a read of the slot mean that), and the texts that tell a request no compiler answers yet | `ast`, `project` |
| `projectfile` | a project's `.maxproj` file, maxon's `Run/ProjectDescription.maxon`, `init`, which makes a project (`init.maxon`), and the defines of a build (`defines.maxon`): the project file of a directory, the targets its tokens declare and the one a build names, running a target's program (which the driver compiles) under `MAXON_BUILD_DESCRIPTION` and `MAXON_COMPILER` through the library's `Configuration`, and reading the build it describes with the library's `Json`, delegations and the refusals included, into the source root, output and settings the driver compiles, and the second stage of a build that asks to build again with its output (`repeatedWithOutput`); the tasks of a `.maxtasks` file that `run` runs (`directoryStep`) and the sources a `test` of a project tests (`testPlan`). A build of a project file is a series of `Step`s: a run of a target or a task, which the driver compiles and hands back, until one is the described build or a `Refusal`, a value that carries its sentences, its listed target words, its exit code and the compiler's diagnostics, which the driver prints in one place (`printRefusal`), with what the resolution rested on (the project files run and the inputs declared). A program runs through one function (`runProgram`) whose caller says where its streams go: forwarded, the compiler's own, or captured, its standard input none, its standard output dropped and its standard error retained up to a cap for the refusal; a captured run can be stopped, by the `StopRequest` service its caller holds (`isRequested` asks it), which the language server uses to end a run that a newer change made stale. A runner that something else ended (`target.endedBy`) is a refusal of the host, run again at the next change, and any other end that describes no build is the project's. What a driver file declares is read off the tokens its compile reads, its directives resolved for that compile (`syntax.buildTokens`), with no run: `rosterOf` lists its targets in order, each with the offset of its name (`DeclaredTarget`, so a refusal can be placed at the name), `checkedEntryOf` is the entry a check of a project file holds it to (its first target, as a build compiles it, with every other exported function held to the shape of one; `main` where none is declared), and `sourcesStep` is the step that resolves the one source root a target describes, which `test` and the language server both take | `ast`, `checkout`, `commandline`, `diag`, `project`, `syntax`, `table`, `target` |
| `lsp` | the language server, `maxon lsp` (see "The language server"): the session and its lifecycle (`server.maxon`, its frames read through `jsonrpc`'s `ClientInput`), the workspace and where each document's project is (`workspace.maxon`), what a check gives and what the server asks of the compiler (`Snapshot`, `Checker`, `Compiler`, `Resolver`, `checker.maxon`), the diagnostics and their positions (`diagnostics.maxon`, `positions.maxon`, UTF-16 as the protocol counts), the quick fixes (`actions.maxon`), the capabilities and the answers of the language (`language.maxon`, `hover.maxon`, `definition.maxon`, `completion.maxon`, `rename.maxon`, `tokens.maxon`, `blocks.maxon`), and the relay a trusted checkout's session runs through (`relay.maxon`, `relayRoute.maxon`), whose compiler is a `toolchild.ToolChild` | `ast`, `check`, `checkout`, `commandline`, `diag`, `jsonrpc`, `project`, `projectfile`, `syntax`, `table`, `target`, `toolchild` |
| `specresults` | the file format of `maxon spec-test --save-results=` and `--replay-results=` (`specresults.maxon`), shared by the spec runner and the MCP server's `spec_test` tool: the header and trailer, the four outcomes (`Outcome`), escaping and unescaping, the key format `file.md: test` (both parts non-empty, spec file name cannot contain `: `), building and byte-based splitting of keys (`keyOf`, `splitKey`), formatting a line and a file, and parsing a file's text into rows or the reason it is not whole | — |
| `mcp` | the Model Context Protocol server, `maxon mcp` (CLI_REFERENCE.md, "The MCP server"): per-client state (`Client`, holding HTTP session token, in-flight count and idle timestamp) and `(client, id)` call ownership (`CallOwner`, `client.maxon`); the transport (`Transport`, `StdioTransport`, `transport.maxon`), serving stdio via `jsonrpc`'s `ClientInput`/`ClientInbox` (also reused for HTTP's `--exit-on-stdin-eof` watch) or loopback HTTP via `HttpEndpoint`, holding deferred HTTP responders keyed by `CallOwner` and sending every reply through one `deliver` door; the loopback Streamable HTTP transport (`http.maxon`: CLI option parsing, `HttpEndpoint`, a limit of four connections per configured session slot, `McpHttpHandler` checking the head before any body read and deferring admitted exchanges into `HttpInbox`, which also owns the `Timer` for earliest idle expiry without traffic, session-loop checks of the message and session, `Random.bytes(16)` session ids, and one JSON-RPC `"id": null` refusal builder); the session loop (`server.maxon`), dispatching messages through one core (`receive`/`receiveParsed`), running calls at once as child `maxon <command>` processes (`toolchild.ToolChild`) ended by the order at a deadline, a cancel, `DELETE`, idle expiry or the end of the server, every child an event ends closed before the first is waited for, watching `interrupt` and `terminate` through `InterruptAlarm` into one orderly-end path, choosing each call's compiler through `checkout`, and managing the scratch directories of the server and each call; the one roster of the tools and their input schemas (`tools.maxon`); the refusal of a call's arguments and the child's command line (`arguments.maxon`); the debug session (`debug.maxon`): one `maxon debug --batch --commands=-` child per client, a `RunningCall` in the same list whose stdout is read one line at a time, its commands built as `debugger.DebugCommand`s and written one after each `ready`, its events and the program's output gathered into the next answer; `lookup_error_code`, answered from `diag`'s table of codes (`lookup.maxon`); and the agent instructions, generated from `docs/WRITING_MAXON_CODE.md` (`instructions_gen.maxon`) | `ast`, `checkout`, `commandline`, `debugger`, `diag`, `jsonrpc`, `project`, `scratch`, `specresults`, `toolchild` |
| `driver` | the commands (`driver.maxon` reads the command line and dispatches it); `compile.maxon` runs the pipeline as the task graph of `graph.maxon`; `cache.maxon` is the build cache, `store.maxon` the checked-state store and `serve.maxon` the compiler a language server session runs in (`LspCompiler`, which implements `lsp.Compiler`, `LspResolver`, which runs a project file's target for it, and `RecordReader`, which reads a project's record of the compiler release for it), `releases.maxon` that record, the breaking changes since the release it names and the `breaking-changes` command (CLI_REFERENCE.md, "Breaking changes since the last build"), over `releases_gen.maxon`, which `tools/gen/releases/` writes from `RELEASE_NOTES.md`, `unittests.maxon` the compile of a module's tests, `dap.maxon` the Debug Adapter Protocol server of `maxon dap` (a `debugger.SessionClient`, with `dapRender.maxon` its bodies and `dapLaunch.maxon` its `launch`: the arguments read as `maxon debug` reads its options, a source built by a child `maxon build` into the adapter's scratch directory); the corpus and spec runners (`launch.maxon` is the one start of a program by a runner: its environment, standard input, deadline, left-running verdict and the end of each stream a failure reports; `specread.maxon` the strict read of a spec file), `interp`, `fuzz`, `fmt`, `dupescan`, `waitscan`, `rewrite`, `qualify`, `rename` and `update_positions` | all of the above |

`main.maxon`, in the root module, runs `driver.run`. Each module's tests are its own, in its `.maxtest` files (see "Tests"). The generators are a Maxon program of their own, `tools/gen/`, the gate is another, `tools/gate/`, and the converter is a Maxon program of its own, `tools/convert/` (see
"Use"); so is `tools/fuzzshards/`, which the nightly fuzz workflow runs (see "Continuous integration") and
the gate builds in the same way (step `nightly fuzz runner`); and so is `tools/benchrun/`, the comparison with Go (`docs/benchmarks.md`), which the gate builds in the same way (step `bench runner`); nothing in `maxon-bin/` depends on them. A module exports only what another module uses.

### Generated code

Code that only restates a fact is generated from the one place that fact is written, so it cannot drift from it or be
written wrong. Each generator reads its table and writes Maxon files that are checked in and carry a `DO NOT EDIT` header.
The generators were ported from Go to Maxon, so that no Go is left at the cutover: each is a module of `tools/gen/`, one Maxon program
(`tools/gen/README.md` has its layout and the pattern of a port). `.\tools\gate.ps1 generate` runs them: `gen`, built by
the copy of the seed staged beside its release's library, so that it uses only what the seed and its library have (see "Use"). `maxon-bin/.maxon/maxon` is built from the generated files the generators write
again, so it cannot build them: a rebase that kept main's copy of a generated file in conflict leaves `maxon-bin/` naming what only
the merged tables give. The gate's step `generators` hashes every `*_gen.*` file, and the generated files whose readers name them without the marker (`sys.unmarkedGeneratedFiles`: the editor's grammar),
before and after the generators run and fails when one changed. A port is proved byte for byte against its Go generator before
the Go is deleted (`tools/gen/README.md`). The tests of `tools/gen/` run in the step `generators'
tests`.

| Generator | Source of truth | Writes |
|---|---|---|
| `tools/gen/grammar` | `maxon-bin/syntax/Maxon.g4`; `maxon-bin/syntax/keywords.tsv`, the class of each keyword of the grammar and of each name that is a word only in a place of it, whose header says what each kind of row holds, and `tools/gen/grammar/maxon.tmLanguage.template.json` | `maxon-bin/syntax/parser_gen.maxon`, `maxon-bin/syntax/tokens_gen.maxon`, `maxon-bin/ast/nodes_gen.maxon`, the keywords the converter reserves, with those an operand may be (`tools/convert/reserved_gen.maxon`), and the editor's grammar, `vscode-extension/syntaxes/maxon.tmLanguage.json`, whose keyword patterns the table gives; generation fails on a keyword the table does not classify and on a row whose word or place the grammar does not have |
| `tools/gen/builtin` | `maxon-bin/ast/builtins_types.tsv` (the built-in types), `maxon-bin/ast/builtins_functions.tsv`, `builtins_library.tsv` and `builtins_raw.tsv` (the built-in functions and methods, each with its intrinsic), `maxon-bin/ir/runtime_entries.tsv` (the runtime's units, entries, the functions of `runtime/` that define them and the globals a debugger reads), whose headers say what each kind of row holds, which it reads and checks (the types each row names, a row's receiver, columns, spans, entry and twin, the rows of one intrinsic agreeing, each entry's unit, role and effect on arrays, each runtime function's signature, each entry's `proven` column (what a proven call of it was proved to keep, of arguments its function takes), each native drop of a library type and an internal entry, each readable row and a global entry, each `interp` row's family and what its entry gives, each host failure of an enum row, once, each library file declaring what its rows name), the headers of the interpreter's functions (`maxon-bin/interp/*.maxon`: whether each entry function throws, and the parameters of each family's handler), and the runtime's files the interpreter and the lexer share | `maxon-bin/ast/builtins_gen.maxon`, `maxon-bin/ast/builtins_record_gen.maxon` (the `Builtins` record, its `empty()` and `isCapability`: a field for each type row, function handle and primitive of the table, and the few fields the `extraField` rows list), `maxon-bin/ir/runtime_gen.maxon`, `maxon-bin/ir/intrinsics_gen.maxon`, `maxon-bin/check/builtins_gen.maxon`, `maxon-bin/interp/builtins_gen.maxon`, `maxon-bin/interp/failures_gen.maxon` (the error word of each enum the table's `hostFailure` rows name: the program's case of the host failure's own name), the top-level names of the built-ins, which the converter leaves out of a converted library file (`tools/convert/builtins_gen.maxon`), and `maxon-bin/interp/textops_gen.maxon` and `maxon-bin/syntax/textops_gen.maxon` (each ending in the host of the text operations for a module with no runtime, `tools/gen/builtin/textops_host.template`), `maxon-bin/interp/ucd_gen.maxon`, `maxon-bin/interp/hashfold_gen.maxon` |
| `tools/gen/diag` | `maxon-bin/diag/codes.tsv`, `maxon-bin/diag/messages.tsv` | `maxon-bin/diag/codes_gen.maxon`, `maxon-bin/diag/descriptions_gen.maxon` (what each code refuses, a line a code, which `diag.describeCode` reads), `maxon-bin/diag/messages_gen.maxon` |
| `tools/gen/instructions` | `docs/WRITING_MAXON_CODE.md` (its preamble: the text between the title and the first `##` heading, without the closing `---`) | `maxon-bin/mcp/instructions_gen.maxon` (`AgentInstructions`, what `maxon mcp` answers `initialize` with) |
| `tools/gen/library` | `stdlib/files.txt` | `maxon-bin/project/librarydirs_gen.maxon` (`isLibraryModule`, the modules a `tier: stdlib/<module>` line may stage a case in) |
| `tools/gen/ir` | `maxon-bin/ir/ops.tsv`, the IR table, whose header says what each kind of row holds (the effects, the enums and what their cases compute, the flags, each instruction and terminator with its operands and what it computes); `tools/gen/rule` checks the rewrite rules against it | `maxon-bin/ir/ir_gen.maxon`, `maxon-bin/ir/evaluate_gen.maxon` |
| `tools/gen/x64` | `maxon-bin/backend/x64.tsv` | `maxon-bin/backend/x64_gen.maxon`: the encoders over `target`'s `X64Register`, `X64Form` and `x64FormID` (the form's FormID), the `choose` functions and `encodeMachineForm`; `maxon-bin/backend/x64_golden_gen.maxtest`: what the golden test asks of the table |
| `tools/gen/arm64` | `maxon-bin/backend/arm64.tsv` | `maxon-bin/backend/arm64_gen.maxon`: the encoders (`encodeArm64<Form>`) over `target`'s `Arm64Register`, `Arm64Form` and `arm64FormID`, `arm64LogicalImmediate` and `arm64IsLogicalImmediate`, the `arm64<Form>Holds` predicates of the offsets, `encodeArm64MovImm` and `encodeArm64MachineForm`; `maxon-bin/backend/arm64_golden_gen.maxtest`: what the golden test asks of the table |
| `tools/gen/target` | `maxon-bin/backend/targets.tsv`, the target table, whose header says what each kind of row holds: each operating system (an `os` row: its name, its format of executable, its reach, its executable suffix and the variables of its directories), which `ast.TargetSystem` has a case for whether or not a target runs it; the parts of the library a system lacks (`facility`, none now); each processor (`target`: whether instruction selection is written for it, its stack alignment, its stack, frame and link registers and its reserved registers), its register file (`registers`, by class in the order of their numbers), named lists of its registers (`list`, which a convention names as `@name`), the systems it runs (`system`: the thread's read of its context there, and whether the backend compiles for it, so that a system held pending has its declarations written and `knownTargets` leaves it out), and its conventions (`convention`: the internal one, and each system's host convention and, for a system whose programs call the kernel themselves, its system call convention): argument registers in order, result, error flag, a system call's number, callee-saved and caller-saved, checked to split the register file; arm64 (maxon's register roles and internal convention, AAPCS64 hosts, Apple's passing every variadic argument on the stack) on Linux and on macOS. A target that is not compiled has its declarations written, when it has a register file, and no architecture of the target model names it until instruction selection is written for it (its instruction set is to be added to `tools/gen/machine` beside the others). A target with no register file (`wasm32`: its code is written by an emitter of its own) has `-` for its stack alignment, stack, frame, link and reserved cells and no `registers`, `list` or `convention` rows, and the generator writes no declarations file and no machine table for it; the functions of `registers_gen.maxon` that match on `TargetArch` give a panic for it. Its system's `os` row has the image format `wasm` and the reach `components`, the way a program reaches a system through the interfaces of a component | `maxon-bin/ast/targets_gen.maxon` (`TargetArch`, `TargetSystem`, `ImageFormat`, `SystemReach`, what each system is asked, `knownTargets`); `maxon-bin/backend/regs_x64_gen.maxon` (`x64Reserved`, `x64InternalArg`, `x64InternalResult`, `x64InternalError`, `x64InternalCalleeSaved`, the `x64WindowsHost...` ones for Win64, the `x64LinuxHost...` ones for System V and the `x64LinuxSyscall...` ones for a Linux system call, `x64Host...(system)` and `x64Syscall...(system)` by the system compiled for, `x64ThreadContext`, `x64StackAlignment`, and `...VariadicOnStack` of each convention); `maxon-bin/backend/regs_arm64_gen.maxon`, the same of arm64; `maxon-bin/target/registers_gen.maxon` (`RegNum`, `X64Register` and `Arm64Register` with `x64RegisterOf` and `arm64RegisterOf`, `x64FirstVector`, `x64RegisterFileSize` and arm64's, `registerFileSize`, `firstVectorOf`, `stackPointerNumber`, `framePointerNumber`, `linkRegisterNumber`, and `...ArgNumber` of each host convention) |
| `tools/gen/machine` | the instruction tables, `maxon-bin/backend/x64.tsv` and `arm64.tsv` (their forms and their `named` rows, the forms the target-neutral passes write), and the register files of the target table | `maxon-bin/backend/machine_gen.maxon` (`MCond`, the constraints of every form by FormID, each architecture's register file and the forms the target-neutral passes write: `jumpForm`, `exclusiveOrForm`, `classMoveForm`) |
| `tools/gen/rule` | `maxon-bin/opt/generic.rules`, `maxon-bin/opt/pressure.rules` and the selection rules of each instruction set (`maxon-bin/backend/x64.rules`, `arm64.rules`), checked against the IR table, the commutative cases of `maxon-bin/ir/commutative.tsv` and a selection rule against its instruction set (`tools/gen/x64`, `tools/gen/arm64`) | `maxon-bin/opt/rewrite_gen.maxon`, `maxon-bin/backend/lower_x64_gen.maxon`, `maxon-bin/backend/lower_arm64_gen.maxon` |
| `tools/gen/abi` | `maxon-bin/backend/abi.tsv`, the ABI table, whose header says what each kind of row holds: the named numbers (a `const` row: its value, in words or plain, the files that get it, `debugger` among them for a figure of every sidecar and `target` for a fact the backend and the debugger both read, which has one value on every target, and for a Linux row the arm64 kernel's value or its lack of the call: the runtime's file has those under `#if arch(arm64)`, and the backend's by their names after `arm64`), the arm64 kernel's calls x64's lacks (`arm64`), the event entry's words on Windows and elsewhere (`entry`), and the library functions an executable may call, a row of macOS's libSystem or Windows' kernel32 with the words each variadic libSystem one fixes (`import`: `maxon-bin/ast/imports_gen.maxon` is the one table the checker, the backend and the link read, the enum `HostImport` with each case's system, C name and fixed words, `hostImportNamed` and `rtDll`; the generator refuses a Windows row with fixed words, a name twice in a system, two rows of one case and a system whose programs import nothing, `systemReach`; a PE imports the functions its live code calls, which the link collects from the calls' names), and the kinds of violation the interpreter and `--sanitize` report, with the text a report of each ends with (`violation`), the accesses a report names (`access`: `AccessKind` and `accessName` of `maxon-bin/ir`), and the pieces of text between a report's parts that the interpreter and the sanitizer write alike (`detail`), the environment variables the runtime reads and the words of their values that both sides of the process boundary spell (`variable`, `variableWord`: each a `let` of the runtime's file and, where its row says so, an exported one of `maxon-bin/ir`, so that no name or word is spelled twice; `website/scripts/sync-docs.mjs` holds the `variable` rows that go to the runtime to the table of CLI_REFERENCE.md's "Read by a compiled program at run time"), the kinds of box with their numbers and the count offset of each counted kind (`kind`: `boxKindName` of `maxon-bin/ir` and of the runtime), and the reasons a green thread parks for, each a word and the text that follows the thread's name in a line of the report of a deadlock (`waitReason`: `<name>WaitReason` and `waitReasonText` of the runtime's file, and `ParkKind` and `parkKindText` of `maxon-bin/interp/park_gen.maxon`, so that the runtime's park and the interpreter's name a wait alike; the `detail` rows `wait...` and the `const` rows `wait...` are the pieces of a clause that both sides write) | `runtime/layout_gen.maxon`, `maxon-bin/ast/layout_gen.maxon`, `maxon-bin/ir/layout_gen.maxon`, `maxon-bin/backend/layout_gen.maxon`, `maxon-bin/target/layout_gen.maxon` (each `target` row, one value on every target: what the backend and the debugger both read), `maxon-bin/mxdbg/contract_gen.maxon` (the name of each `debugger` row's figure and `contractFigures`), `maxon-bin/toolchild/layout_gen.maxon` (each `toolchild` row, one value on every target), `maxon-bin/model/layout_gen.maxon` (each `model` row, the machine model's x64 Linux figures, and `linuxSyscallName`, which names each `linuxSys` row's call), `stdlib/system/sampler/layout_gen.maxon` (each `sampler` row, one value on every target: the record the library's Sampler shares with the runtime's sample routine and the size of the trampoline it spans), `maxon-bin/interp/park_gen.maxon` (`ParkKind` and `parkKindText`, its `waitReason` rows), `maxon-bin/ast/imports_gen.maxon` (`rtDll`, `HostImport` and its functions) |
| `tools/gen/unicode` | `runtime/ucd/*.txt` (Unicode 16.0.0) and `runtime/unicode.tsv`, the grapheme cluster classes and maxon's numbers of the General_Category values | `runtime/unicode_gen.maxon`, `maxon-bin/interp/unicode_gen.maxon`, `maxon-bin/syntax/unicode_gen.maxon` (the grapheme table), `runtime/ucdtables_gen.maxon` and `maxon-bin/interp/ucdtables_gen.maxon` (the two tables `__Builtins.ucdByteAt` and `ucdI64At` read, which the parser does not) |
| `tools/gen/cache` | the `type`, `union`, `enum` and `typealias` declarations of `table`, `ast`, `ir`, `opt` and `check` themselves, from the types the build cache stores of a module's checked state (`ast.TypeSlot`, `FuncSlot`, `ModuleTables`, `Tree`, `Typing`, `ir.IrFunction`, `opt.Leaves`, `check.ModuleChecked`) through every type their fields reach; a field of a type it cannot store fails generation, naming it | `maxon-bin/<module>/cache_gen.maxon` of each of those modules (the stored types and the fields they leave out are `maxon-bin/driver/cache.tsv`): `store<T>` and, for a record, a `cacheLoad` that an extension adds (only a record's own methods make one), for a union or an array `load<T>` |

**The grammar.** `Maxon.g4` is a subset of ANTLR 4 notation that its header explains. It says how each construct is written
and which AST node it builds: a label such as `cond=expr` is a field of the node, `@ast::Node { ... }` adds the fields later
phases fill in, `@ast::Structs { ... }` names the nodes that are declarations (a struct each) and says by leaving the rest out that
every other node is a record in the module's tree, and a rule whose alternatives are nodes, such as `stmt` or `expr`, is a
closed set of them. From it:

| File | Holds |
|---|---|
| `maxon-bin/syntax/parser_gen.maxon` | a recursive-descent parser with one function per rule, and a stack for each kind of list the parser builds; operator precedence comes from the order of `expr`'s alternatives. A parse function takes the parser and fails with `SyntaxError` after recording the error; every choice is an `if` chain |
| `maxon-bin/syntax/tokens_gen.maxon` | the token kinds and the lexer's DFA: every token rule and keyword compiled into one table over byte classes, its tables held as strings (a string literal is in the executable's data, so reading one allocates nothing) |
| `maxon-bin/ast/nodes_gen.maxon` | the kind of every node, a constructor, a getter and a setter for each field of each record (`newIfStmt`, `ifStmtCond`, `setIfStmtCond`), the struct of each declaration with its constructor (a field named by a keyword takes what it holds as a suffix: `typeRef`, `whereList`, `isNoncopyable`), `numberSlots` for the `Slot[Counter]` fields (nothing calls it yet; see "The AST"), and the reserved words |

The parser decides with one token of lookahead, or two where one is not enough. Where two alternatives start with the same
rule, as an assignment and an expression statement both start with an expression, it parses that rule once and the token
after it decides. A syntax error names what the grammar allows at that point, such as `Expected newline but got ')'`; where it
allows an expression and finds none, the error is maxon's `E2004`, `Expected expression but got ')'`.
The loop that runs the DFA, the scanner for a string literal (`-> scan`, since interpolations nest), the loop over a module's
declarations and the conversion of a token to a field that is not its text are hand-written in `maxon-bin/syntax` (`lexer.maxon`,
`parser.maxon`, `lists.maxon`, `source.maxon`).

The lexer takes the longest token at each position: a keyword wins over a name of the same length, and an earlier token rule
over a later one. It never backs off to a shorter match, so input that stops partway through a token, such as `0x` or an
unclosed `/*`, is an error naming the token from its `/** */` description ("incomplete integer"). The generator rejects a
token rule that matches the empty string or that an earlier token always beats.

Code that handles every member of an IR instruction or terminator implements a generated visitor (`ir.InstrVisitor`,
`ir.TermVisitor`, below), so a row added to the IR table fails the build wherever it is not handled. The tree's node sets
(`Stmt`, `Expr`) have no generated visitor; the code that handles them dispatches on `NodeKind` and ends in a `panic`.

**The built-ins** have their tables: `maxon-bin/ast/builtins_types.tsv` (the built-in types), `maxon-bin/ir/runtime_entries.tsv` (the
runtime entries with the unit that defines each, and the functions of `runtime/` that define the entries, its `function` rows),
and the functions and methods on the types with their signatures and the intrinsic each lowers to, in three tables by subject:
`maxon-bin/ast/builtins_functions.tsv` (the methods of the built-in types and the free functions, whose header describes every
column), `builtins_library.tsv` (the static functions of `__Builtins` that the library's wrappers call) and `builtins_raw.tsv`
(the `__Raw` intrinsics). From them `tools/gen/builtin` writes the declarations
(`maxon-bin/ast/builtins_gen.maxon`), the `Intrinsic` and `Rt` enums, and the dispatch from each intrinsic and entry to its
hand-written body: `checkIntrinsicArgs` in `maxon-bin/check` calls `check<Intrinsic>Args` for an intrinsic the table marks checked,
`ir.intrinsicCall` calls `lower<Intrinsic>`, and `interp`'s `runtimeEntry` calls `entry<Entry>`. A dispatch names a function
for every row, so a row added to the table fails the build wherever its body is missing. A row whose call is one call of a
runtime entry names it (`entry=`) and has no `lower<Intrinsic>`: `ir.intrinsicCall` calls `ir.rowEntry`, which the generator
tells from the row how to make the call: the receiver's word first for a method, a
`spans=` row's arrays as spans, the error word last for a row that throws, and the entry's word in the kind of the call's type,
or the `FilePath` of the String it gives. A row of a family whose rows differ only in data names the family (`lower=`) and says a word of each of the family's
parameters (`bytes=8 of=string access=proven`), which the table's `family` and `parameter` rows declare with their Maxon types
and the expression of each word: `ir.intrinsicCall` passes the expressions to the family's one handler, `lower<Family>`, as
typed arguments (a word's read, write, append and byte swap, a raw load and store, a wrapping operation, a carry, a vector's
lane operation, shift, load, store, shuffle, align, AES and SHA steps at 128 or 256 bits, the debug stream's members, min and
max, and the element an array or a view lends, sets, removes or pops, checked or proven). The generator refuses an unknown
family, a parameter left out, said twice or unknown, a word the parameter does not list, and `access=` that disagrees with
the twins of the Proven column. The runtime entries' table has families of the interpreter's own, read and checked by the same
code: an entry that the interpreter runs by one call of a shared handler, with arguments the table fixes, has an `interp` row
and no `entry<Entry>`. It names its family (`run=`) and a word of each parameter, and `runtimeEntry` calls the family's
handler, a function of `maxon-bin/interp` whose header the generator reads, passing `vm`, `f` and `x` as the dispatch has them,
the entry's symbol as `row` and each parameter's expression: an answer (`giveNum`), a flag (`giveFlag`), a text (`giveText`), a
removal of a cell (`removeCell`), nothing, a reserve, a read of a file, an appended text, a child's run, a parallel loop, the
halt at a row the interpreter does not run (`haltRow`, or the reason of a sampler's or a shared section's row), a refused call of the processor's instructions, and a drop routine's call that
the IR never makes. A family says what its entries give (a Bool, a value, nothing, or anything for a handler that never
returns), and each entry's runtime function is held to it. `same=` runs an entry as another call entry of the same result
that a function of the interpreter runs. The generator refuses an entry with both an `interp` row and an `entry<Entry>`, and a
handler that takes a parameter it cannot pass. Three columns say what a call needs
and does to a count, per intrinsic (the rows of one intrinsic that say it agree): `Requires` (argument 0 below the count, or
the receiver not empty), `Count` (kept, grown, shrunk, by one or by an unknown amount; a method that mutates its receiver
and says nothing changes it), and `Measure` (a method that reads the count, or whether it is 0). `Proven` on a row names the
row that does the same where the call has proved `Requires`, with no failure exit: `Array` and `FixedArray` each have one for
`get` and `set`, which share an intrinsic each, `Array` one for `first`, `last`, `pop`, `remove` and `swapRemove`, and `ast.provenTwin` finds
it. The generator holds a twin to its row; a twin may say its row's `shrink` exactly, `shrinkOne`, since the row's failure
exit changes nothing and the twin has none.

**The error codes** are a table, `maxon-bin/diag/codes.tsv`: each row is a constant, its code, the case of maxon's
`ErrorCodeRegistry.maxon` that has that number (or `-` for a code of minimaxon's own, numbered from `E3900`) and what it
refuses. The text of a diagnostic that carries a maxon code is maxon's, so that a spec's expected stderr matches byte for
byte: `maxon-bin/diag/messages.tsv` holds it, one row per situation maxon words alone (a function name, the code constant and
maxon's message with `{placeholders}`), and `gen diag` writes a function per row (`diag.typeReferenceCycle(name, path:)`)
that returns the text while the raise site still chooses where the error is. A situation that only minimaxon refuses, or
that maxon words for a rule minimaxon changed, keeps its own text at the place that raises it.
`bin/gen diag --maxon=<maxon repository>`, run at the repository's root with `tools/gen/` built (`maxon-bin/.maxon/maxon build tools/gen --output=bin/gen`), checks
every row against maxon's registry instead of writing.

**The IR** has one table, `maxon-bin/ir/ops.tsv` (its header says what each kind of row holds): a row per instruction and terminator with its operands (each a name, a
kind such as register, slot, block, flag or pool index, and the field of the record that holds it), what it gives (a register,
an optional one or nothing), its effects (reads or writes memory, calls, allocates, frees, leaves the function, counts for
coverage (`tally`); one with a failure block may also fail) and the template the printer writes it by, plus the small enums (`BinOp`, `CmpOp`, `GuardKind`,
`RawWidth`) and the flags. A row also says what the operation computes from its operands' words (its `computes` cell, in the closed forms the header lists, each of which `tools/gen/ir/eval.maxon` writes the code of): nothing (`none`: memory, calls, addresses, control), a hand-written function (`call`), or what the case of its enum operand says, each case stating its own (wrapping with the functions that say whether the exact result fits, a quotient or a remainder, a bit operation, a shift, the orders a comparison holds for, a function of doubles, a range of a bound); a row that says nothing fails the generator, and a case of an enum that an operation computes by without semantics does too. The generator, `tools/gen/ir`, writes `maxon-bin/ir/evaluate_gen.maxon` from it, and `maxon-bin/ir/ir_gen.maxon`: the `Opcode` and `TermKind` enums, the `Instr`
and `Term` records, a constructor and a getter per operand (`binLeft(x)`), the printer (`instrText`, `termText`) and the
visitors. The pools and the texts of a function's parts stay hand-written (`maxon-bin/ir/function.maxon`).

**The ABI layouts** (what a box of each kind holds, at which offset) have one table, `maxon-bin/backend/abi.tsv`, so the
runtime, the backend and the lowering cannot disagree. Each row is a name, its value and which of the files below get it:

| File | Holds |
|---|---|
| `runtime/layout_gen.maxon` | the word, the empty box, the string, array and byte array boxes, and the first capacity of each buffer, as `Count` constants |
| `maxon-bin/ast/layout_gen.maxon` | `wordBytes` and the size of a String, which an async call's argument words are counted with |
| `maxon-bin/ir/layout_gen.maxon` | `wordBytes` and `tagOffset`, which lowering sizes records and unions with, the names and words of the environment variables the compiler's code sets or reads for a program (`variable` and `variableWord` rows), the kinds of box (`kind` rows: the numbers and `boxKindName`), and the texts of the violations a report names |
| `maxon-bin/backend/layout_gen.maxon` | `wordBytes`, the string length offset and the array box, which the drop and copy routines read |
| `maxon-bin/model/layout_gen.maxon` | the Linux system calls' numbers, errnos, flags and records that the machine model answers with (each `model` row), and `linuxSyscallName`, the name of the call of a number |
| `stdlib/system/sampler/layout_gen.maxon` | THREAD_BASIC_INFO's flavor and size in words, which the Sampler's macOS `cycles` reads a thread's times with |
| `maxon-bin/mxdbg/contract_gen.maxon` | the figures of the runtime's records that a debugger reads (the green threads' list, ids, statuses and holds, the context's, the system record's and the switch record's words) and the layout of the `.mxheap` file that `heap report` reads, each a constant of its name and a figure `contractFigures` gives, which the backend writes into every sidecar |

A byte array's box is an array's box (length, capacity, buffer address), so one set of offsets serves both.

**The x64 encoder** is generated from an instruction table, `maxon-bin/backend/x64.tsv` (its header describes its rows). A row is a form, one instruction with
one shape of operands, named as maxon's `X64Backend.maxon` names its encoders (`MovRegReg`, `LoadRegBaseDisp`, `PushReg`):

| Column | Holds |
|---|---|
| `name`, `mnemonic` | the encoder is `encode<name>`, and the case of the `X64Form` enum is the name with its first letter lowered |
| `operands` | in assembly order, each a register, a memory operand `[base + disp]` or, through a SIB byte, `[base + index*scale + disp]` (an element of a buffer: a word at `index*8`, a byte at `index`), a `[rip + disp]` operand, an immediate (`imm8`, `imm32`, `imm32U`, `imm64`), a `rel32` or a condition code, and the part of the encoding that holds it: the reg or r/m field of the ModRM byte, or the low three bits of the opcode (`+r`) |
| `prefix`, `rexW`, `opcode` | the mandatory prefix (`rep`), REX.W, and the opcode with its `0F` escape; a condition code is added to the last opcode byte |
| `vex` (`pp`, `mmmmm`, `L`) | a VEX form: its prefix is a VEX prefix, which holds what the mandatory prefix, REX and the escape bytes hold (`pp` the implied prefix 0, 66, F3 or F2, `mmmmm` the map, 1 for `0F`, 2 for `0F 38` and 3 for `0F 3A`, `L` the vector length), `rexW` is its W bit and `opcode` the one byte after it; an operand in the field `vvvv` is the register a three-operand form reads beside its r/m operand (`andn`, `shlx`, `vpxor`), at most one, a register only, and a form with none writes the field as 1111, or, for `mergesDest`, as its destination's register (a scalar form whose upper lanes come from vvvv). The generated helper `emitVex` writes the two-byte form (`C5`: R, vvvv, L, pp, for the map `0F` with W clear and no X or B bit) or the three-byte one (`C4`) by the registers the call has, as `emitRex` chooses its byte, and writes R, X, B and vvvv inverted; a memory operand goes through `writeMem` and `writeMemIndex` as it does for any form, VEX having no alignment rule |
| `modrm`, `digit` | no ModRM byte, one the operands fill, or one whose reg field is the form's `/digit` |
| `setsFlags`, `readsFlags`, `readsMemory`, `writesMemory` | the effects of a form, which a form and its twin agree in; `setsFlags`, `readsFlags` and `writesMemory` are what instruction selection asks of a form, columns of the machine IR's tables (`machine_gen.maxon`) of the same names |
| `access` of each register operand | read, written, or both (a two-address form, whose definition reuses the operand's register); the base and the index of a memory operand are read |
| `fixedUses`, `fixedDefs`, `clobbers` | the registers a form reads, writes a result to, or leaves holding nothing, that no operand names (`idiv`: rdx:rax in, rax and rdx out; `mul` and `imul` of one operand: rax in, rdx:rax out; a shift by `cl`: rcx; `rep movsb`: rsi, rdi and rcx) |
| `vector` of a register operand | the register is an xmm one: the SSE2 forms name xmm registers in their ModRM fields as the general forms name general ones, the encoder takes one as the general register of its encoding number, and `vectorOperands` says which of a form's machine operands are xmm registers |
| `call`, `ret` | a call clobbers what its calling convention does not keep, and a return reads the convention's result registers |

A register that is used as an 8-bit register is marked, and its encoder writes a REX prefix whenever the register is `rsp` or
above in number, since `spl` to `dil` exist only under one. The displacement of a memory operand is none, a byte or a
doubleword (a base of `rbp` or `r13` takes at least a byte; one of `rsp` or `r12` takes a SIB byte), and `rip` and `rel32`
operands take a displacement that the backend writes as 0 and patches (`lastField32`, `rel32To`, `patch32`, `patchRel32`). A
choice picks the first of several forms whose immediate holds the value (`AddRegImm`: a byte, else a doubleword;
`MovRegImm`: an unsigned doubleword, a sign-extended doubleword, else a quadword), and a sequence is forms the backend always
emits together (`SetccRax`). The generated file holds the register enum (`X64Register`); a condition is the machine IR's `MCond`, whose cases are in the order of x64's condition codes, which the generator checks,
the immediate types, the helpers the encoders share and one encoder per form, choice and sequence, taking a `mutates code
ByteArray` first. `maxon-bin/backend/golden.maxtest` holds the shipped encoders to real bytes (see "The golden test" below):
every form, choice and sequence that the Go compiler's x64 assembler wrote, at registers `rax` to `r15`, displacements from
none to 32 bits, bases of `rsp`, `rbp`, `r12` and `r13`, immediates at the limits of each kind and every condition code
(`maxon-bin/backend/testdata/x64.golden`), and the forms added after that assembler was removed (the indexed and atomic forms, a
word load and store at a base plus an index, `or` and `xor` with an immediate, the three-address `imul` with an immediate, the
shifts by a constant, `cmp` of a register with memory, the 32-bit zeroing `xor`, `leave`, and the forms of the VEX prefix,
BMI2 and the search of bytes: `rorx`, `shlx`, `shrx`, `sarx` and `andn` of 64 and of 32 bits, `vzeroupper`, the VEX twins of
the xmm forms (below), `pcmpeqb`, `pmovmskb` and `xgetbv`) at encodings written from the Intel manual and read back with
LLVM's disassembler, the VEX, BMI2 and search forms at the bytes LLVM's assembler, clang 22, wrote for them
(`maxon-bin/backend/testdata/x64.literal`); `maxon-bin/backend/pe.maxtest` holds some of them as well. A rule picks among its immediate
sizes by a condition (`fitsImm8`), since a choice is compared with the golden file at every value.

**The VEX twins** (`tools/gen/x64/forms.maxon`) are made of the legacy xmm forms and never written by hand: every form with an xmm operand but the
SHA extensions' (`legacyOnly`: SHA-NI has no VEX encoding) has a twin named `V` and the form's name (`VpxorRegRegReg` for `PxorRegReg`, a register more where the
twin takes the old destination as an operand), whose prefix is the legacy form's mandatory prefix as `pp`, whose map is its `0F`, `0F 38` or `0F 3A` escape, whose W bit is
its REX.W and whose `L` is 0 (128 bits, or a scalar). A twin has the machine operands of its legacy form in the same order, so that a machine instruction becomes
its twin by changing its form alone: a two-address form (`paddd`, `xorps`, `addsd`, `pshufb`, `palignr`, `pinsrq`, the AES rounds, `pclmulqdq`: a destination that is read and
written) becomes a three-operand one with a result of its own and the old destination as the vvvv operand, which the machine IR reads where it read the reused register
and so reuses none; a shift by an immediate takes its source in r/m and its result in vvvv, as the VEX forms do; a scalar form that keeps the lanes above its result
(`sqrtsd`, `roundsd`, `cvtsi2sd`, marked `merges`) names its destination in vvvv (`vexSpec.mergesDest`), as the legacy form keeps the destination's lanes; every other form, a
move, a load, a store, a conversion to a general register, `pmovmskb`, is the plain VEX encoding with vvvv written as 1111. `checkTwins` refuses a table whose twin has
other register operands, classes, effects or fixed registers than its legacy form, or reuses a register. The machine IR's tables carry the pairing (`isa.Form.VexTwin`;
`tools/gen/machine`): `hasVexTwin(form)` and `vexTwin(form)` of `machine_gen.maxon`, the second a match over the forms that have one, and `isExclusiveOr` holds the twin of
`xorps`, whose three exchange two registers as the legacy one's do. `maxon-bin/backend/golden.maxtest` holds every twin to the bytes LLVM's assembler wrote for it
(at least one line of each in `x64.literal`, and lines that cover both prefix lengths, each map, each `pp`, W, each register field, memory, indexed and rip operands, and immediates), and all of them, over every
register, index, displacement and immediate of their spreads, to their legacy form field by field on the shipped encoders (`'the x64 VEX twins encode as their legacy forms'`: pp, map, W, R, X and B, the opcode, the vvvv
register, and the ModRM, SIB, displacement and immediate bytes, which are the same). tools/gen/x64 refuses a `legacyOnly` form that is no SHA form and a SHA form with a twin.

*The 256-bit forms.* The forms that the SHA-256 and SHA-512 routines of AVX2 are written with (read from Go's `crypto/internal/fips140/sha256` and `sha512` for amd64; a form is added with its first user): the twins of
the moves, `vxorps`, `vpxor`, `vpor`, `vpand`, `vpaddd`, `vpaddq`, the shifts of 32-bit and 64-bit lanes, `vpshufb`, `vpshufd` and `vpalignr` (the `wide` rows of the table) have a counterpart with `vexSpec.long` set, named
with `Ymm` after the mnemonic (`VpxorYmmRegRegReg`, `VmovupsYmmRegBaseDisp`), which the generator makes of the twin as the twin is made of the legacy form (`wideTwins`): the same operands in the same order, so a form and its
counterpart differ in the length bit alone, which `'the x64 256-bit forms encode as their twins with the length bit'` of `golden.maxtest` holds them to over every register, displacement and immediate of their spreads. Four forms of AVX2 have no legacy form to be
a counterpart of and are rows of their own: `Vperm2i128YmmRegRegRegImm8`, `Vinserti128YmmRegRegRegImm8`, `VpblenddYmmRegRegRegImm8` and `Vbroadcasti128YmmRegRip`. No form reads a 32-byte constant: the
constants are 16 bytes, a 256-bit one is made of its halves (`vbroadcasti128` of the 16 bytes in both). Every one is compared with the bytes of LLVM's assembler (clang 22, read back with `llvm-objdump`) in
`maxon-bin/backend/testdata/x64.literal` (at least one line of each, and both prefix lengths), and some are in `maxon-bin/backend/pe.maxtest`. The machine IR's tables know a twin's counterpart (`isa.Form.WideTwin`: `wideTwin` of
`machine_gen.maxon`), which the exchange of two registers in a function that holds a 256-bit vector uses, and `isExclusiveOr` holds `vxorps`'s on ymm registers too. x64 has 258 forms and `isa.FormRange`, the FormIDs each
instruction set has, is 512 (arm64's range starts there).

The allocation columns are what the machine IR asks of a form (see "The machine IR"), and the generator refuses a table in
which they contradict the operands: a register operand with no access, two written operands, more than three register operands
in machine order, a fixed register that `targets.tsv` reserves (`rsp` and `rbp`), a register both a result and a clobber, an immediate after a field a reference
patches, or a form marked commutative that is not two-address with two uses. The table gives them to the other generators as
an instruction set (`tools/gen/x64`'s `instructionSet`, an `isa.InstructionSet`): its forms' constraints, the shapes a selection rule names, and the forms
the target-neutral passes write (its jump, its trap, its system call, the exclusive or of each class and the moves between
the classes). `tools/gen/machine` writes from every instruction set (`tools/gen/x64`, `tools/gen/arm64`) one table per column indexed by
`FormID` (`machine_gen.maxon`: `machineOperandCount`, `definesOperand`, `reusesOperand`, `commutesOperands` (add, and,
or, xor and imul, whose uses the allocator may swap), `isCall`, `isReturn`, `hasPatchField`, `isJump`, `isTrap`,
`isKernelCall`, `isExclusiveOr`, the effects, `vectorOperands` and the masks `fixedUses`, `fixedDefs` and `clobbers`, a
`RegMask` over the register file: the general registers, then xmm0 to xmm15 from `x64FirstVector`), each instruction set's
forms in a range of FormIDs of its own (x64's from 0), so that no question of a form names its architecture. tools/gen/x64
writes `x64FormID` (`x64RegisterOf`, a register from its number, is `target`'s, which tools/gen/target writes), a `choose` function per choice that names the form an immediate selects
(`chooseAddRegImm`), and `encodeMachineForm`, which encodes an x64 form, by its FormID, from the fields of a machine
instruction.

**The arm64 encoder** is generated the same way from an instruction table, `maxon-bin/backend/arm64.tsv` (its header describes its rows), whose opcodes are maxon's
(`Arm64Backend.maxon`'s `Arm64Op` words). Every form is one 32-bit word: its `opcode` with each operand's field added at its
bit, a register (whose 31 is `sp` where the operand names the stack, `stack`, and the zero register elsewhere), an unsigned
field given as its value (`Arm64Imm12`, `Arm64Imm16`), an offset in bytes that its field holds in units of the access
(scaled `imm12`, unscaled `simm9`, a pair's `imm7`), a logical immediate given as the word (`arm64LogicalImmediate`, maxon's
algorithm), a condition (the machine IR's `MCond` mapped to arm64's codes: `below` is `lo`, `parity`, the unordered of a
float comparison, is `vs`; `cset`'s field holds the opposite), and the fields a reference patches: a branch's distance in
words (`imm19`, `imm26`), adr's and adrp's split `immhi:immlo`, and the low 12 bits of an address after an adrp. The forms
are the integer, logical, move-wide, bitfield and conditional-select instructions, loads and stores of 8 to 64 bits and of
d registers at a scaled, an unscaled and a register offset, adrp and the page offsets, the branches, the scalar double
operations and conversions, `ldar`, `stlr`, `ldaxr`, `stlxr`, `casal` (of x0, as x64's `cmpxchg` is of rax), `ldaddal` and
`swpal`, the barriers, `brk`, `svc`, and the reads and writes of `tpidr_el0`, `tpidrro_el0` and `nzcv`. A direct form (the
pairs `ldp` and `stp` at an offset, pre-index and post-index, `madd` and `msub` of four registers) is one only hand-written
code writes: it has an encoder and is no case of `Arm64Form`. `encodeArm64MovImm` (and its steps, `arm64LadderInverted`, `arm64LadderSkips`, `arm64LadderFirst`) sets a register to any word in the fewest
`movz` or `movn` and `movk`; it is the encoder of `MovRegWord`, the one form of more than one word, which the machine IR holds
as one instruction that makes its result from its immediate alone, so the allocator writes it again before a use rather than
spill it. arm64's forms are the FormIDs from 512. `maxon-bin/backend/golden.maxtest` holds every form's shipped encoder,
at the registers 0, 1, 30 and `sp`, the limits of each field and every condition, to the words that the Go toolchain's arm64
assembler wrote (`maxon-bin/backend/testdata/arm64.golden`); the words no assembler syntax gives (adrp, adr, a write of `sp`) are
written from the Arm manual and the search of bytes is LLVM's (`arm64.literal`), and `arm64IsLogicalImmediate` is held to
logical immediates of every element size and to words that are none. `selftest` runs the generated Maxon on a set of them
by name as well (`maxon-bin/backend/arm64.maxtest`).

**The golden test**, `maxon-bin/backend/golden.maxtest`, is the one proof that the encodings are right and not only consistent
with the tables: it compares the shipped encoders, `x64_gen.maxon` and `arm64_gen.maxon`, with bytes that no part of this
repository computed. A line of `maxon-bin/backend/testdata/*.golden` and `*.literal` is a key, ` = ` and the bytes in hex: `form
<name> [<values>]` (or `choice`, `sequence`) with the values of the form's parameters in the table's order, or `branch <name>
pad <n> cc <c>` for a branch back over a pad to its label. What the test asks of a table (the encoder of a form by its name,
the forms with the kinds of their parameters, the twins and the 256-bit forms) is generated with the encoder
(`x64_golden_gen.maxtest`, `arm64_golden_gen.maxtest`), so the test names no form. Its check that every form is compared
with something fails a form added to a table without a golden or literal line, so a new form comes with its bytes:

- write the instruction in Intel or Arm syntax and take its bytes from LLVM's assembler, the version named with the other
  lines (clang 22: `clang -cc1as -triple x86_64-pc-linux-gnu -show-encoding`, or `llvm-mc -show-encoding` with
  `-triple=aarch64`), and read them back with its disassembler (`llvm-objdump -d`); the Intel manual (vol. 2) and the Arm
  Architecture Reference Manual are the reference where they disagree or where no syntax gives the encoding (adrp, adr);
- add a line of each shape that matters (both VEX prefix lengths, a register of r8 and up in each field, memory, an index and
  rip operands, an immediate at its limits) to `x64.literal` or `arm64.literal`, the values in the order of the form's
  operand rows, an imm8 written as the signed byte;
- the `.golden` files are not written again: the x64 one was captured from the Go compiler's own assembler, deleted with that
  compiler (commit 750979c2), and the arm64 one from the Go toolchain's arm64 assembler, by a capture that commit 20d3cb9b
  is the last to hold, with the Go syntax of every form.

The test also holds every VEX twin to its legacy form and every 256-bit form to its twin, field by field over the spreads, on
the shipped encoders. It adds about half a second to `maxon test maxon-bin/backend`.

**The rewrite rules** are written in a small language after the Go compiler's `_gen/*.rules`, one file per target:
`maxon-bin/opt/generic.rules` rewrites IR to IR, and an instruction selection file (`maxon-bin/backend/x64.rules`) rewrites IR
to x64 forms. A rule is a pattern, a condition after `&&` if it has one, and after `=>` what the instruction is rewritten to;
a line that starts with `&&` or `=>` goes on with the rule before it, and `//` starts a comment:

```
(bin.add x (const [0]))                                   => x
(bin.mul.!checked x (const [c])) && isPowerOfTwo(c)       => (bin.shl x (const [log2(c)]))
(bin.div.!unsigned.checked x (const [-1]) [fail])         => (neg x [fail])
(loadField obj [off])                                     => (LoadRegBaseDisp r obj [off])     // x64.rules
(bin.add.unsigned.checked x y [f])                        => (AddRegReg x y) (JccRel32 [MCond.below] [f])
(branch c [yes] [no])                                     => (TestRegReg c c) (JccRel32 [MCond.equal] [no]) (JmpRel32 [yes])
(bin.mul.unsigned.checked x y [f])                        => (Copy rax x) (MulReg y) (Copy r rax) (JccRel32 [MCond.below] [f])
(call)                                                    => (emitCall)
```

- An operation is its name in the IR table with the first letter lowered (`bin`, `loadField`), then suffixes: the case of
  its enum operand as the printer writes it (`.add`, `.lt`), and each flag it must have (`.unsigned`, `.borrow`, and
  `.checked` and `.throws` for the flags that say a failure block or an error register is there) or must not have
  (`.!checked`). A flag the pattern does not name may be either.
- The operands follow in the table's order, leaving out the enum and the flags. A register is a variable, `_`, or the
  operation that defines it, which `name:` binds the register of; every other operand is in brackets: `[_]`, a variable or a
  number in a pattern, a Maxon expression of the rule's variables in a result. Operands left off the end of a pattern match
  anything; a result leaves off only an optional one (a failure block, an error register, a routine), which is then absent.
  A terminator's pattern names its targets and never its edge arguments (`jump`'s `Args`, `branch`'s `TrueArgs` and
  `FalseArgs`, `switch`'s `FallbackArgs`): they are no operands of a rule, and follow the edge that the rule keeps.
- A variable that the pattern names once is read by the condition or a result, or the generator refuses the rule: `_` matches
  what nothing reads. A variable named twice matches only the same register or value. A condition is a Maxon expression of the variables that
  calls the helpers in `maxon-bin/opt/rules.maxon` and `maxon-bin/opt/division.maxon`, which may read `fn` and `defs`, the function and where it
  defines each register. A variable named twice of a generic rule matches two reads of one parameter too (`opt.sameValue`),
  since lowering reads a parameter again at each use and only common subexpression elimination, after the fold, merges them.
- `bin` with add, mul, and, or or xor and `cmp` with eq or ne are commutative: each rule over them is also tried with the
  two register operands swapped.
- A generic rule rewrites to a register of its pattern, which then replaces the instruction's register, or to one
  instruction, whose nested operations become new instructions before it, each defining a new register. A nested
  operation that `name:` binds may be read again by the operands built after it (operands before their operation, left
  to right), as `(bin.sub x h:(bin.mulhi ...))` and then `h` do. The instructions
  the pattern matched below the root stay for dead code removal, so a check they make still runs; `generic.rules` states the
  invariant its rules keep (a rewritten program fails exactly where and as it did).
- An instruction selection rule rewrites to a sequence of x64 forms and choices of the instruction table, each with its
  operands in the order of its encoder's parameters, and `(Copy dst src)`, the machine IR's copy; or to one name in
  lowercase, a hand-written helper of `maxon-bin/backend/isel.maxon` called with the selector, the function and the instruction
  (the calls and their argument passing, the operations whose code branches, the boxes). A register operand is a variable or
  a register's name (`rax`, `rbp`): a form defines a new register for the variable it writes, and a two-address form one
  for the variable it reads and writes, which the variable names from there on; the operation's result is the last
  definition, or the last definition of the variable that `d:` binds the result to. A `rel32` given a block of the pattern
  goes along that edge, with the arguments the IR passes it; any other bracket is a Maxon expression, which may name the
  selector (`sel`), the function (`fn`), the instruction (`ins`) and the backend's constants and the helpers of
  `maxon-bin/backend/rules.maxon`. A sequence of forms that fixes registers (`SetccRax`) is none a rule names: it writes the
  copies to and from them. The rules of a target must match every IR operation with every case of its enum and every
  value of its flags: for each, some rule with no condition matches any operands. The instructions a selection pattern
  matched below the root are selected at their own place all the same; a rule that makes one's value itself, as a branch
  does a comparison it alone reads right before it (`sel.fuses`), leaves that one's code with no reader, which the machine
  IR's dead code removal takes out (see "The machine IR"). So `x64.rules` fuses a comparison into the branch on it (`cmp`
  and `jcc`, `test` against 0, a constant as an immediate), takes a constant as an immediate where a form has one (`add`,
  `sub`, `and`, `or`, `xor`, `cmp`, the three-address `imul`, the shifts), makes an address that a load or a store alone
  reads, a base plus a constant or plus a register, the access's own `[base + disp]` or `[base + index + disp]`, an element of a word at a constant index (an `elemat`, or an access of an `elemaddrat`) the displacement of the access with no register for the constant, an element access at an index that is a register plus or less a constant (`generic.rules` made the constant the access's displacement, in elements) the access's own displacement beside the index on x64, as `a[i - 3]` is `[base + 8*i - 24]` (arm64's register-offset access takes no displacement beside the index, so arm64 adds or subtracts the constant from the index first, one instruction, as before the constant moved into the access), and
  `emitBounds` compares an index with the length in the box where the check alone reads it.

`tools/gen/rule` refuses, naming the rule and its line, a rule that names an operation, a case, a flag or an x64 form the tables do
not have, gives an operation the wrong number or kind of operands, names a variable that its pattern does not bind, or can
never fire because an earlier rule with no condition matches everything it matches (with the swaps of commutative
operations). It writes `maxon-bin/opt/rewrite_gen.maxon`: `rewriteInstr(fn, at, defs, out)` dispatches on the opcode to a
function per operation that has rules, which tries them in the order of the file, each a function of flat `if`s that
returns at the first thing that does not match. It reads the operands in place through the generated getters and the
defining instruction of a register from `defs` (the `ir.Defs` of the function's `ir.Flow`), allocates nothing until a rule fires, and leaves the result
in a reused `opt.Rewrite`; the fold pass (`opt.Fold`) applies it to each instruction it visits. `selftest` runs it on instructions built by
hand (`maxon-bin/opt/opt.maxtest`).

It writes, for each instruction set (x64's and arm64's), `maxon-bin/backend/lower_<isa>_gen.maxon` from `<isa>.rules`
(`lower_x64_gen.maxon` from `x64.rules`), every name of it after the instruction set's, so that two share the module:
`x64SelectInstr(sel, fn, ins)` and `x64SelectTerm(sel, fn, ins)`, which the selector calls for the architecture compiled
for, dispatch on the opcode to `x64Select<Op>`, which tries the operation's rules in the order of the file and ends in a panic
that the rule with no condition never lets it reach; each rule is a function of flat `if`s over the instruction and the
instructions that define its operands (`Selector.definedBy`, `defOf`) that returns false at the first thing that does not
match, and otherwise writes the machine instructions (`newTarget`, `newCopy`, a `choose` function for a choice) into the
selector's function, its own register for every IR register (`vregOf`) and a new one for every other definition.

`arm64.rules` selects arm64 the same way, in its three-address forms of one word each. A physical operand `sp` in a form whose
operand names no stack is the zero register (a store of 0, a negation), `x29` is the frame pointer, and a value is the
result of a rule by being the last definition, or the definition of the variable the root binds (`r:(bin.mul.checked ...)`,
whose product comes before the high word that says it fits). The address of a symbol or of data is `adrp` and the add or
the load after it, each with its reference, which the link patches by its kind (`page21`, `pageOffset12`,
`pageOffset12Word`), and a branch's distance `branch19` or `branch26`; an immediate or an offset that no field holds goes
through a helper of `isel_arm64.maxon` (a constant by the ladder of `movz` or `movn` and `movk`, a wide addition by an `add` of its
high 12 bits and then its low ones, an access at an added address). The IR writes a constant again at each reader, which costs
nothing where the reader takes it as an immediate or one move sets it; a word that needs the ladder and is written at more than
one place, or inside a loop, is made once (`WordSharing`): at the start of the segment that dominates each place it is written
and that no loop holds, with a copy at each place. Where the registers do not allow it to be kept that far, the allocator writes
the ladder again before the reader, which is the code of a ladder at each place; x64's `mov` of any word is one instruction,
so x64 writes each constant in place. Unsigned conditions are x64's after a comparison, and an
unsigned add's carry is `aboveEqual`; after `fcmp` the negation of an ordered condition holds for an unordered pair. A
checked signed division is the one that branches, for -1, since `sdiv` does not fault; a shift by a count branches past
the word as x64's does, since `lslv` counts modulo it; `casal`, `ldaddal` and `swpal` are the atomics; and on Linux the
thread's context is `tpidr_el0`.

## Pipeline

`maxon-bin/driver/compile.maxon` runs the pipeline for `build`, `execute`, `check`, the interpreter and the test runner as the task graph
of "The modules phase" (`maxon-bin/driver/graph.maxon`): the `build`, `check`, `lint` and `fix` commands as messages of services, on every core
(`buildPath` and `driver.coresVerdict`, `maxon-bin/driver/executor.maxon`), and `execute`, the interpreter, the test runner and the tools that read the compile's
result on one thread (`execute`; the test runner runs many such compiles at once, one per test, as behaviours, and `fix` of spec files and of the corpus runs its checks so on the lanes of its own: see "Tests");
both make the same executable and the same diagnostics, whatever the number of workers. For one program, target, options and
command, a build writes the same executable and debug information, and reports the same diagnostics, under every worker count
(`MAXON_MAX_PROCS`), every hash seed and tier of the compiler's own process, every place the compiler is installed, every working
directory and every spelling of the program's path (the debug information records the program's root resolved, and the
diagnostics name it as the command spelled it), and `--reverse-modules`. `MAXON_SOURCE_ORDER=reversed` reorders the emission on
purpose and keeps the diagnostics: which of two declarations of one name is blamed is decided by their places in the source, the
module's files by path and then the offset, never by the order they were read in. The build cache's entries are the same under
every seed and worker count but for the stamp of the library's names index, the time the compile that wrote it began. A compile's
allocation figures (`--metrics=`' `compile` rows) are the same from run to run only at one worker with `MAXON_PREEMPT=off`, the
condition `gate scale` measures under, and they end before the output is delivered, so a first build to a new output and one over
an existing output count the same; with several workers or with preemption, another task's allocations fall into whichever
compile's window is open, and only the bytes and the diagnostics are held. The `build-*` cases of `tests/servers/cli` named for
these axes hold each (`build-at-one-worker-and-at-every-worker-*`, `build-under-three-hash-seeds-*`,
`build-by-one-compiler-installed-in-two-directories-*`, `build-of-one-program-from-two-working-directories-and-two-spellings-*`,
`build-reports-its-diagnostics-in-source-order-under-either-source-order`, `build-twice-at-one-worker-makes-the-same-allocations`),
through the one harness of `tests/servers/harness` that builds to one output path with one `--metrics=` path, since both paths'
spellings reach the image or the allocations. The
errors reported are those of the first stage that has any, from every module. A `check` stops short of code generation but
runs the stages that can report an error.

| Step | Module | Work |
|---|---|---|
| runtime | `driver`, `project` | for a `build`, `execute` or test, the runtime (`runtime/`, see "The runtime") is loaded as module 0, run through the steps below on one thread and emitted once (`prepareRuntime`); a test run keeps it frozen and adds each program to a copy of the project (`SharedRuntime`) |
| discover | `project` | `discoverProjectInto` scans the directory tree (names in sorted order; `E3182` for a directory that is no module name) and makes a `Module` for each directory; a single file is one root module. Then the standard library's modules follow (see "Modules"). Its errors count as the parse's |
| parse | `syntax`, `project` | `parseModule` reads a module's files into one buffer, lexes it and parses it into the module's `Tree` and `decls`. A lexical or directive error is a syntax error: the lexer makes what its line holds from the failing lexeme on, with any block comment opened there, one refused token and goes on at the next line, a directive error takes the rest of its file, and the parser reports no error that follows only from what that line held. A syntax error abandons only what it is in, as maxon's parser does: an error in a function's body refuses that body (`Tree.refusedBodies`), which the check reads nothing of, and the function keeps its signature; an error in a member of a type, an enum, a union, an interface or an extension refuses that member up to the next line at its depth that starts another, or the end of the members, and the declaration keeps its other members (`Tree.refusedMembers`, whose types `buildModuleTable` marks refused, so that a use of a member one lacks is a consequence), the member itself kept by its name, its visibility and its `static` alone (`syntax.StubWords`) where it is a method or a static let; an error anywhere else abandons its declaration, which is kept the same way (`Tree.abandoned`) so that a use of it is a consequence of the error, and the parse goes on at the next line that starts a declaration (`syntax.recoverDeclaration`). A module has lost names (`ast.lostNames`) where an error left a name it declares unread: a block comment that is never closed, or a broken `#if`, `#else` or `#endif` or another directive error, each of which takes the rest of its file; a declaration abandoned before its name was read, one that starts with a declaration's keyword or a refused line that may be one; or a member of an extension, refused without a name the extension keeps. A name that such a module does not declare, written qualified or bare, is a consequence of that error, never `E2073`, and a qualified one still records the dependency on the module it reaches into. The parse and the resolve go on past some errors (`diag.CompileError.recovered`, `TaskState.recovered`): a syntax error, a duplicate declaration, a reused block label, a name the module may not see before a `.` (`E3008`), a signature that names a less visible type (`E3167`), and a refused range or bit width of a typealias. Such an error breaks its module (`breaksModule`), and the order alone decides how far it reaches: the broken modules and every module that names one, directly or through others (`refusedModules`). Those are checked, their errors reported beside the parse's and the resolve's, and are not lowered; every other module's check runs to its end, with its instances and, in a lint, its verdicts on discarded results. A compile with such an error makes no code (see "Errors"). Then `buildModuleTable` gives the module's declarations their names (a duplicate is `E3006`, recovered from, with both declarations abandoned) and a shell type (a `TypeID` with no members yet) for each type declaration |
| resolve | `resolve` | `resolveModule` binds every name, struct literal and type reference to its declaration, and each `where` constraint to the type parameter it names (`E3916`), into the module's `Resolution`; it records the modules the module depends on, checks visibility (`E3008`, also for a name that a module of the library declares short of public, which the program cannot see, as maxon refuses it) and that no signature of a program names a less visible type (`E3167`; the library's are exempt, `declaredByTheCorpus`), and rewrites a qualified name in place (see "The AST"). It reads only the module's own declarations, the standard library and the declarations of the modules the module names |
| module graph | `project` | `newGraph` turns each module's recorded dependencies into edges; `checkAcyclic` sorts the graph (Kahn's algorithm, linear in the edges) and reports `E2012` where the last module of a cycle names the first; `topoOrder` is the order every later stage visits the modules in, and the driver adds the tasks of the stages below |
| aliases | `check` | `moduleAliases`: the bounds of each type's type parameters, the typealiases that the module's extensions declare under the types they extend, each type written `Type.name` bound to the typealias that the type's body or an extension the module sees declares, then each typealias of an instance, after the typealiases it names (a cycle is `E2012`) |
| declare | `check` | `moduleDeclare`: the module's fields, cases, function signatures, type parameters and the interfaces its types implement, into the module's slots of the `TypeTable` and `FuncTable`; the declare finds `main`, in the first module that declares it (`E3001` when none does, a task of the project: `projectEntry`, which `planEntry` leaves out for a compile that makes no executable and reads a file of tests; `E3006` for a second) |
| constants | `check` | `moduleConstantOrder`, then `moduleConstants`, two stages: types the top-level `let`s and the raw values that enums and unions write that are no literal (see "Raw values" in SUBSET.md), each after the constants and raw values of its module that it names (a cycle is `E2012`); the raw values of a type that writes any such value are then judged: where they are integers, floats, Strings or Characters, the stage folds them to the literals they hold and records them in the module's tables (`RawFold`), which every later read of the type's raw kind and raw values goes through (`ast.rawKindOf`, `ast.caseRaw`), and finds the duplicates (`E3031`) on those values |
| bodies | `check` | `moduleBodies` types every type declaration and function body, a generic one once against its bounds, and the body of a behaviour as a function of its own that captures the variables it uses. A call into another module is recorded, not bound (`PendingCall`); a call that needs an instance of a generic is recorded on its function (`callers`) |
| verify | `check` | `moduleVerify`: binds the recorded cross-module calls (`verifyCalls`) and checks every type argument against its parameter's bounds (`E3017`); then, for a module that found no error in this stage, the range analysis, which decides how each operator and cast can fail and requires a `try` around what can (`E3057`, `E3059`, `E3991`; see "Checked arithmetic" in SUBSET.md), and the ownership pass: moves, conventions, borrows, exclusivity, initialisation, frozen values and what a behaviour takes (`E3102`, `E3900` to `E3904`, `E3197`, `E2013`) |
| lower | `ir` | once the module's verify ended, which made its typing its product and waited on the verify of each module it names, `lowerModule`: it reads of other modules only the typings of those its calls, constants and instances reach, so it waits on no other module's stage. It first finds the instances of generic functions that the module needs (`findInstances`: it starts from the calls recorded by its functions that are not generic, and follows each instance's recorded calls, whichever module declares the generic, with the type arguments bound, until no new instance turns up; `E3906` if the type arguments grow without end), then lowers the module's functions that are not generic, in source order, and the instances, in the order found. A `check` only finds the instances. A module of the standard library that the program reaches is lowered whole too, with the build cache or without it, and its lower waits for its own verify alone, as a module of the program's does: what nothing calls of it is lowered, optimized and emitted, and the link drops it (`backend.markLive`). A place that needs something the backend cannot run yet is noted as a refusal, and the driver reports the first of each function (`E9000`, for example) before the backend, in a task of the project that first holds the runtime to the functions the compiler calls (`checkRuntimeFunctions`) and writes `--emit-ir` |
| optimize | `opt` | for a native build, in the task that lowers the module, right after it: `opt.optimizeModule` puts each function in SSA form and folds it (see "The IR"); then the module's inline (`inline`, a stage of its own that waits on the module's lower and on the inline of each module it names, since it reads their optimized code and leaves): `opt.inlineModule` expands the primitives of its functions, folds them and decides which are leaves, then replaces the calls of leaves, its own and those of the modules it names, by copies of their bodies and folds again what got one (see "Leaf inlining"), then turns the conditional updates of each function into unconditional ones, rotates its loops, moves what does not change out of them and merges what is computed twice (see "The passes after inlining"); `--emit-ir` and `--verify-ir` see the result. A test keeps the IR as lowered for the interpreter (`Options.keepsLowered`), which tracks borrows by the loads of slots and reports a drop of a register that holds nothing |
| emit | `backend` | `emitModule`: IR to x64 or arm64 machine code, or for `wasm32-wasi` to wasm function bodies (`wasmEmitModule`, dispatched on the target before any selection; see `backend` in "Modules"), one code unit per module, in module order, calls between units symbolic; an instance that several modules need is emitted by each, and the link keeps one. The emit then makes in the unit the drop and copy routine of every type its code asks for, and of every type those reach (a record's fields, a union's payloads, an array's elements), in the order they are first asked for (`backend.carryRoutines`), so a unit asks the link for nothing and holds no handle, which is what lets the build cache keep it; a routine that several units make is kept once, as an instance is. In the link (`linkProgram`) the entry stub and the runtime's unit come first; `emitTypeRoutines` makes there, in waves, only what units made without the driver ask for (the backend's own tests) |
| link | `backend` | `link` keeps only the sections of code and the pieces of data that the entry reaches through symbol and data references (every function is compiled; what nothing calls is dropped here), lays the units out in order, patches the references and `writePeImage` writes the executable (for `wasm32-wasi` the link is `wasm_link.maxon`'s, past the same marking of live code, and the file is a core module wrapped in a component by `wasm_component.maxon`). A symbol is its link name (see "Link names"); the one symbol that may be defined more than once is an instance of a generic function, and the table keeps the first unit's definition, so the copies are never reached and drop out like any dead section. Any other symbol defined twice is an internal error |

**Errors.** Each task's errors are kept with its stage, and the compile reports those of the earliest stage that has any, from
every module; a task one of whose inputs failed in an earlier stage, directly or through the tasks it waited on, or was
skipped, is not started (`Outcome.opens`), since its errors would not be reported. The one exception is the check: a
stage of the check (aliases to verify) runs past a failure of an earlier stage of the check, of its own module or of a module
it names, and its errors are reported beside the earliest. An error that a parse or a resolve went on past fails no stage:
it is reported beside the others, the check runs in every module, the lower of a broken module and of each that reaches one
(`Task.refused`) runs nothing, and the stages from the end of the check to the link that cover the program do not run, but for a lint's
verdicts on discarded results. A task whose errors are all consequences (below), which are never shown, does not count as
the earliest failure while another task found an error that is shown. The verify's passes that follow values, the range analysis and the
ownership pass, run on every function of a module with no error that reaches no broken one, and on any other (an error in an
earlier stage, of its own or of a module it waited on, or in the verify's own checks before them, or a broken module that it
is or reaches) only on each function whose body is sound
(`check.soundBodies`): no error of any stage of the module's check stands in it (`ast.Typing.unsoundBodies`, from the sites
of the stages' errors, `Checker.errorSites`: an error in the function's text, consequences included, or in the declaration of
its type or extension outside every method, a conformance, a field or a where clause, which refuses what the methods read),
nor did the range analysis before the ownership pass find one, neither its body nor a default of its parameters has an
expression that a refusal left with no type (a call of a function whose result an error refused) or an argument the check left
untyped for a refused parameter, its signature was not refused, and each of its locals has a type whose declaration no error
refused. A constant whose value holds such an expression, as a closure in it may, is given no value. A module with a syntax error, a body or a
declaration its parse abandoned, runs neither, as maxon runs no semantic pass on a program its parser refused. The values of
declarations and the tries the analysis finds needless are judged only in a module with no error that reaches no broken one,
and the provisional findings of any other are dropped, since what an error refused may be what they rest on; an error in a
module that it does not reach changes nothing in it. The range analysis reports
each operation or cast whose known value its type does not hold and goes on past it, with the value as any of its type's, where
another failure ends the walk of its function. A failed declaration is marked, not fatal: a parameter whose type an error refused
is a refused spec (`ast.ParamSpec.refused`), so a call of its function is still checked for its arity and its other
arguments (`ast.FuncEntry.paramsKnown`); a declaration whose name another took first is refused with it, each standing by
its name alone, and a typealias declared twice refuses the type that owns it; and an error that refuses nothing the check
reads (a duplicate, a reused block label, a refused range or bit width of a typealias) is recovered from, so the check runs past it. Within a
body the check goes on past an error, statement by statement, until an error halts the body: a code whose column `halts`
in `maxon-bin/diag/codes.tsv` says so (`diag.codeHalts`, the default for a code not judged otherwise) leaves the check no sound
state to go on from, as maxon abandons a body at a refusal it throws, and ends the check of the function body it is in
(or, in a signature, of the declaration); a code that goes on refuses nothing the rest of the body reads, as maxon goes on
past what it records. The use of what an earlier error refused (a call of a function whose signature was refused, a
member of a type whose members were, a type whose declaration was, an interface whose `extends` was refused and what implements it, a call of a function or member whose head lost its `function` word, which its stub keeps by name, a case of an enum whose case line was refused, a name that a module which lost names does not declare, and the error that a `try` handler names where its body failed before it said what it throws) is a consequence of that error (`diag.pushConsequence`):
never shown, and it halts the body. A compile whose every error is a consequence reported no refusal they follow from, which is a bug
of the compiler: `ast.locateAllErrors` keeps them then, the first begun with `fatal: a refusal was hidden`, so the compile fails with
something to read, as it never makes code past an error of any kind. The verify checks only bodies the check found no error in, so what a body with an error
left for it is dropped. The ownership pass of the verify ends what it reports of a function at the first halting
error in it, as the check ends a body; a halting error in an arm of a `match` leaves what the arms cover unknown, so the
match is not judged exhaustive or not, and a destructuring whose value an error that goes on refused declares its names
with no type, as a `let` does. An error at a site where maxon throws although it records the code's other refusals halts its body even
though its code goes on (`CompileError.halts`): an assignment of a value of another type. A type of the raw surface that a typealias
outside the library tiers names (`E3185`) is refused there and kept, so a use of the alias is not refused again and each use
of its surface is refused at its own door, as maxon keeps it; such a door halts its body. A refused member typealias
refuses the type that declares it, as a refused field does, and a cycle of types (`E4014`) is reported once, at the first
of its types. A use of a moved value (`E3102`) is all the ownership pass says of its site, as maxon says: a borrow found
there too (`E3186`) is of a value that is gone, and a value that must be ended (one with a destructor) stays moved past
such a use, so the end of its scope does not refuse to drop it (`E3919`). Some errors are provisional (`CompileError.provisional`): maxon raises them only in its semantic check, which a refusal of its
parser keeps from running. A call of a function nothing declares (`E3004`) is dropped from a body that halted, and the ownership
pass's dropped promise (`E3213`, `E3212`) and value that cannot be dropped (`E3919`, an owner of a service included) are dropped from a module whose pass found
an error that halts, as a borrowed promise moved (`E3141`), and from a module the pass runs on past an error, of its own
or of a module it reaches, since what that error refused may be what they rest on. A function or type that an end of another label closes
before its body does is refused by the parser (`E2008`), the indented lines after it being the rest of its body. A clean body pays one compare of the error count per statement. A compile for `fix`
(`Options.reportsAll`) halts nothing, recovers from a syntax error and runs the stages of the check past a failure as a compile
does, the errors found before its stages (a load's parse) counting as the parse's, failed or recovered (`Outcome.start`), so
the fixes mend what the passes that follow values find in sound bodies beside the earliest error. Fixing a spec test that
minimaxon refuses with the code it expects beside other errors mends those (every fix but of an expected place or code, and the
missing tries and ends of owners but of an expected place) and keeps the result only when the runner's own compile of it gives
what the test expects (`fixAroundExpected`, `passesAsRun`). No code is made of a program with an error. Which tasks run is decided by their
inputs alone, never by what else has run, so it is the same for every executor and number of workers. Within a stage every
module is visited, so one run reports the errors of all modules. Of the lower, only the first module in module
order that failed is reported, since an instance whose type arguments nest without end fails every module that reaches it. An error raised at a node is a `diag.Site` (module handle, offset); when the compile ends
`ast.locateAllErrors` gives each its file, line and column, and then sorts them by file, line, column, code and message, so
the output does not depend on the order the modules were visited in. A compile that finds no error never builds a line
index. The message of an error about a bare name that was not found names the other modules that declare that name, which only the
project as a whole knows, so it is written when the error is located (`ast.locateError`). A `panic` that is not a
`diag.CompileError` is an internal compiler error.

`interp` runs the same stages from the parse through lower, with the defines of its root's settings and no runtime module (`interpAt` in
`maxon-bin/driver/interp.maxon`), and
gives the IR to the interpreter instead of the backend.

### The modules phase

The driver runs each module's stages, from parse to emit, as tasks of one graph (`maxon-bin/driver/graph.maxon`), as Go's build
does. A task is a stage of one module (`Task`: the stage, the module and a range of the graph's flat list of inputs), or a
stage of the project as a whole: in a program's compile each library module's `scan` (words that reach it, modules it may name; no segment) runs beside the parses, which the library's parses wait on, `parsed` joins the parses, since resolve may read the declaration table of any module that a
qualified name passes through, and in a program's compile the resolve of each module of the standard library waits for the
program's resolves too, and runs only for a library module the program reaches (`resolvesModule`); `order` makes the module graph and refuses a cycle, and only then adds the tasks of the check
and after it, since a module's dependencies are known once it is resolved; `settle`, a stage of each module between the order and `aliases`, has tasks only in the check of a later target (see "Later targets"), where it waits for the lower of every module the module names; `entry` reports a program with no `main`;
`endCheck` waits on every module's verify and on `entry`, and the program waits on it, so that no code is made of a program
whose check failed, while no module's lower waits for the check of a module it does not reach;
`program` holds the runtime and reports refusals; `link` links the units; in a compile that uses the build cache, each module's
`keep` writes its checked state once its emit ended, which the link does not wait on, and `kept`, the last task, waits on the
link and on every keep, so the compile ends, and its process exits, with no write of the cache in flight. A task waits for its module's stage before it (or the task of the project before
it) and, from aliases to verify and for the inline, for the same stage of each module it names, which comes before it in the module order and
covers what the stage reads of those modules: resolve reads only the declaration tables of the modules a qualified name passes
through; declare needs only the type objects of other modules' types, since what it needs of their declarations is checked in
verify; a constant waits for the constants of the modules it names; a check reads the declarations and constants of the modules
it reaches; the lower of a module reads of other modules only the typings of those it reaches, which its verify waited on,
directly or through the verifies of the modules it names, so it waits for no other module's lower; the inline of a module
reads the optimized code and the leaves of the modules it names, directly or through others (`markNamedClosure`, the set the cache's order
checks and lowers for a module that is not settled, so none is a module the compile did not reach), whose calls it inlines.
A module that another names by its typealiases of instances at its top alone (`Resolution.aliasDeps`, which the resolve
records) is read by that one only for the types its aliases stage gives them, and for what the declarations their targets name
are: so the stages of the namer from the declare on wait, in place of that module's, on the stages of the modules those
declarations belong to (`ast.stageReads`, from what the named module's resolve recorded of each target, `AliasReach`), and its
key and summary take that module's shown text in place of its summary. A target that names another declaration of its own
module, or a module that extends a type or an interface it does not declare, which code in the namer would see, is waited on
whole. Naming a shared typealias of another module costs a module what naming its own does. A lower that runs while the check of
a module it does not reach fails reports nothing, since the errors of the earliest stage are the ones reported. A task
that waits for one that failed in its own stage still runs, as every module of a stage is visited; one whose inputs failed in
an earlier stage, directly or through the tasks they waited on, or were skipped, does not (a module whose dependency failed
stops; see "Errors" in "Pipeline").

**What a stage is given.** A stage of a module takes its module's state `mutates`, the project `p` read-only, and the error
list of its task: the parse (`project.parseModule`), the resolve (`resolve.resolveModule`) and the lower (`ir.lowerModule`,
`ir.findInstances`) an `ast.ModuleState`, a stage of the check (`check.moduleAliases` to `check.moduleVerify`) a
`check.ModuleState`, which holds one (`unit`) with the checker's state of the module. An `ast.ModuleState` holds what the task
writes of the model, which the driver lends it out of the module's home for the task and takes back when it ends
(`ast.lendHome`, `ast.returnHome`). A module's home (`ast.ModuleHome`) is its slots of the tables, its tables, its record and
its resolution and typing, which a compile takes out of the project for each module it compiles when it begins and gives back
when it ends (`ast.takeHome`, `ast.putHome`), and holds in the module's work meanwhile (`ModuleWork` in the driver, with the
check the module's stages carry from one to the next and what its lower and its emit make), so that the project holds no part
of a module that a task writes; `ast.lendModule` and `ast.giveBack` lend the same out of the project, for work outside the
tasks. The task is lent its module's slot of each table (`ast.TypeSlot`, `ast.FuncSlot`: the nominal types, the shapes and their
index, the functions and the cache of instances), the only slot it can make or fill an entry in, so that no stage can write
another module's types or functions; the work of the project holds slot 0 (`ast.lendProject`), the built-ins' and the
standard library's, which only it and what runs before the tasks write. While a task runs, `p` is its view of the project, one
frozen `ast.TaskView` (`taskView` in the driver, `ast.viewFrom`) that its `Project`, its tables of types and functions and its
`ast.Inputs` all read, made in constant time whatever the count of modules, which is what a behaviour that runs the task
captures. It holds a share of the compile's base (`ast.CompileBase`, made once per compile: what ran before the compile, which
nothing writes while it runs, frozen when it begins, `ast.baseOf`: the built-ins, the standard library and
the modules an earlier compile compiled, with the compiled set), the products of each module's stages it waited on, in one
array of shares, the slot it holds and the name of its reader, and the compile's index of names (`ast.ProjectNames`): what each
module declares, by name and by path, made once from the parsed records at `parsed` (into what every later task knows), or when
the compile begins for modules parsed already (`ast.CompileBase`), so that a lookup of a name among the modules is one lookup
that reads the modules that declare it, never a walk over every module; a project that owns its modules makes its own
(`Project.indexNames`). One decision says where a module, and its slot of each table,
is read from (`ast.placeOf`): a kept module from the base, the module the task holds from its products' lent record, any other
from its products. Every accessor (`moduleAt`, `moduleCount`, `resolutionAt`, `typingAt`, `TypeTable.slotAt`,
`FuncTable.slotAt`, `Inputs.of`) answers through it, and none materialises anything per module; the fields of `ast.Project`
that hold modules, resolutions and typings are private, and only a project that is no view is written. A module's products
(`ast.ModuleProducts`) are made once, when a task publishes them (`ast.publish`), frozen: its record with the tree the latest of
its stages made, its declarations and the parts of its tables that those stages wrote (`ModuleTables.viewOf`,
`ast.Module.viewOf`), its resolution and its typing, the seen slots of its types and functions (of each a share of each frozen
list of the segments made and of each later list the shell the last stage left, `ast.typeListsSeen`), and a second record whose
tables are lent out, which a task reads for the module it holds, so that `ModuleTables.requireHeld` refuses a read of its own
tables through `p`; the held module's slots of types and functions read as one shared empty slot. What a stage it did not
wait on made is not there. Every read of an entry goes through one accessor
family that takes the slot the task holds and the project's table, and finds the entry in one or the other:
`ast.typeEntry(ms.types, reads: p.types, t: t)` and `ast.funcEntry(ms.funcs, funcReads: p.funcs, f: f)`, functions that return
a borrowed place (see "Ownership" in SUBSET.md), and `ast.typeKind`; a write goes through the task's own slot,
`ms.types.openEntry(t)` or `ms.funcs.openEntry(f)`, which return the entry as a borrowed place and stop the compile with an internal
error for an entry of another slot or of a segment that is complete (below). Every function of `ast` and of the stages that
reads entries takes the pair (`tt`, `reads`; `ft`, `funcReads`), and one that makes entries takes the slot `mutates`. The task
also holds the module's `ModuleTables` (the type, function and constant of each declaration, the locals its bodies bind, the
typealiases a type written `Owner.member` names, and what its extensions add to types, each in the part of the stage that
decided it); the resolve alone holds its `Resolution`, which every later stage reads in the project as the resolve's product
(`ast.resolutionOf`, and `ast.nodeDecl` for what a name or a type is bound to); and what else of the module its stage writes
(`ast.Lent`): the module it makes for the parse (`source`, what the parse writes being an `ast.ParsedModule` in `ms.parsed`),
the tree and the resolution for the resolve (`resolution`), the tree for the check (`tree`), nothing more for the lower, the
inline and the emit (`tables`). A stage reads its module's tree through `ms.tree()`: the resolve, which rewrites qualified names, and the
bodies, which desugar, write a copy of the tree the stage before made (`ms.ownTree`, `ast.lendTree`), and every other stage
shares that tree, frozen. A stage reads its own module's lent parts in its state and every other module's in the project,
through the accessors of the module tables (`ast.declType`, `ast.declFunc`, `ast.paramType`, `ast.nodeFunc`, `ast.declConst`,
`ast.rawTypeOf`, `ast.receiverLocal`, `ast.paramLocal`), of the extensions (`ast.extensionMethod` and the rest) and of the
modules a module names (`ast.namedCount`, `ast.namedModule`), each taking the state; the tables a project holds while a task
holds them refuse a read (`ModuleTables.requireHeld`), and a setter refuses a module other than the state's (`requireOwn`).
Every function that writes takes the state `mutates` (`ms`) and the project read-only; one that only reads takes the state
read-only. What runs outside the tasks and reads the tables (the IR printer and verifier after the lower, the interpreter,
`ast.typeLinkName`) passes `ast.TypeSlot.none()` and `ast.FuncSlot.none()`, the slots of no module, with the project's
tables, which then hold every slot; work outside the tasks that makes an entry lends the slot it makes it in
(`ast.lendProject`, `ast.makeType`, `ast.makeFunc`), in a segment after every one the slot has (`ast.laterSegment`), which
`makeType` and `makeFunc` keep open for the next entry (`ast.outsideSegment`, `ast.keepTypeSlot`). The emit
(`backend.emitModule`) takes its module's state as the lower does, and the link the state of the project. The order reads its
view of the products of every module's resolve, as a task of a module does, and decides how each module's check starts
(`CheckStart`: the slots whose shapes its stages read, and what its declare does about `main`), which the module's work takes
in (`ModuleWork.startCheck`); the program and the link read the project whole, which then holds every module's home: each
module's last task before them gives them its home (and the emit its unit), and the program gives each home back to the
module's emit. The code of the stages of the project is `orderTask`, `holdProgram` and `linkUnits` in
`maxon-bin/driver/tasks.maxon`, and of the stages of a module `moduleTask`, which both executors run.

**What a stage makes.** Each stage's product is a set of values that are complete when its task ends and that no later
task writes, and each is frozen then, so that a task that waited on the stage shares it. A slot's entries are kept by segment
(`ast.Phase`: one for each stage of a module, at the phase's ordinal; in slot 0 the built-ins' and, from `Phase.project` on,
one for each task of the project that made entries): a list of the nominal types, one of the shapes and one of the functions
whose entries the stage completes, which a handle names in its bits 48-55. The lists of the segments that are complete are
frozen (`TypeSlot.sealed`, `FuncSlot.sealed`): a slot is sealed up to the segment its task writes when it is lent, and up to
the end of that segment when it is given back (`returnTypeSlot`, `returnFuncSlot`), and a compile seals slot 0, the standard
library's tables and the slots and tables of the modules an earlier compile compiled when it begins (`ast.sealProject`); the
lists after them (`lists`) are the ones the holder may still write. A stage makes its entries in its own segment, except the
parse, which makes the shell of a declared type, and of its type parameters, in the segment of the stage that fills it in
(`ast.allocShell`: the declare, or the aliases for a ranged, bits or float alias), so that no write reaches an entry of a
segment whose stage has ended (`requireOpen`, an internal error). What the parse leaves of those later segments is its
product too: at the end of each task the slot keeps a frozen copy of each later list as the task left it (`ast.Shell`,
`returnTypeSlot`), which a task that waited on the parse and not on the declare reads in its place, as the aliases of a module
read the shells of the generics of the modules it names. A module's `ModuleTables` are kept by part, one for each stage at the
phase's ordinal, which only that stage writes and which is frozen when it ends (`ModuleTables.sealed`, `sealWritten`), and a
read finds the latest part that holds the entry. The parse's product is the module's files, tree, declarations, their names
and nested typealiases (`Module.takeParsed`), the resolve's its resolution and the tree it rewrote, the bodies' the tree they
desugared, each frozen in the module's record (`ast.Module`: `files`, `tree`, `decls`, `names` and `nested` are `frozen with`);
the typing is the verify's, which its task makes its home's when the module's check ends (`check.endModule`, which also gives
the functions and the callers the lower reads, and the entry function the link reads); `p.resolutions` and `p.typings` hold
frozen values, and so does `p.builtins`, which only the making of the project writes. At the end
of each task of a module the products of its stages up to the task's are published (`ModuleWork.product`, `Product` in the
driver: the module's `ast.ModuleProducts`, its code and leaves once its inline ended, and the entry function if its check found
it), frozen. The errors are the task's own list, which the compile's list takes in task order when the compile ends
(`keepEarliestErrors`), so the diagnostics do not depend on the order the tasks ran in, and a refusal of the register
allocator that two modules' instances of one generic meet is kept once (`diag.holdsSiteError`). What a task knows (`Known` in the
driver) is, of each module the compile compiles, the product of the latest of its stages that the task waited on, directly or
through the tasks it waited on, or what the module held when the compile began (the parse's, for a compile of modules parsed
already: `Compile.begun`): each task that ends gives the tasks that wait on it what it knew, with its own product, and whether
it or a task before it failed or was skipped (`Outcome`). What a task knows is a persistent trie of 32-way frozen nodes
(`driver/known.maxon`), each stamped by the task that made it (`KnownStamps`, from the task's place in the graph): a copy
shares its root, a product put in copies the path to its slot, and a task merges what its inputs gave it at once, n-way, in the
order of their seats at its gate (`Outcome.merging`, `KnownMerge`), going down only where the inputs' nodes differ and
taking each slot's latest product, so what a task knows, and what it allocates to know it, depend on the graph alone and not
on the order the inputs arrived in or the count of workers. A task of a module pays for the slots it reads, at the trie's
depth each, and for the products it changes, never for the count of modules: the slots whose shapes a module's stages read,
which the order finds (`ast.moduleReads`), the inline's modules (`ast.closeNamed`) and the keys of the cache (`ast.reachOf`) search what a module names, directly or
through others, at the cost of what they find, and a key reads the digests of the modules it names by slot
(`NamedDigests`). The segments of each slot that it waited on follow from the
products in its view (`Inputs.of`, `TaskView.segmentsOf`); its slot's index of shapes takes in the
shapes of those segments when the task is lent its slot (`importShapes`), so a read is one probe. `--verify-reads` names the
reader of an entry of the tables of types or functions that its view does not hold, where a read past the view stops the
compile anyway, and stops a read of a declaration that its module's surface hides (see "Build cache"). A module's home is written only by its tasks;
the project tasks `order`, `endCheck`, `program`, `link` and `kept` run after every task they read (barriers), and the link's drop and
copy routines make their shapes in a segment of slot 0 of their own.

Two executors run the graph. `execute` (`maxon-bin/driver/graph.maxon`) runs the tasks on one thread, one at a time, in the order
they were added: stage by stage, and within a stage in the module order (the dependency order from the check on, module order
for parse, resolve and emit), so every task's inputs have run when it starts; the interpreter, `execute`, the test runner (whose
tests run at once, each its own execute) and the tools that read what a compile made (`frontEnd`, `lowerLoaded`) use it, since
they go on from the compile's result. The `build`,
`check`, `lint` and `fix` commands run the tasks as messages of services (`maxon-bin/driver/executor.maxon`), on every core; a `lint` or a
`fix` of programs takes the end of the compile as a verdict (`driver.CompileVerdict`: the errors located in the files, what the compile read
of the target, the timings it did not yet report, and the state that the checks of later targets keep modules of, see "Later targets"), where a build takes the errors to settle them and a check answers its state. The
`fix` of spec files and of the corpus runs each check as an `execute` on its own lane, since it runs on lanes already (`driver.CheckLanes`). The compile is
prepared first (`prepareCompile`: `compileOf`, the task graph, and each compiled module's work taken out of the project), which
blocks and never waits, so a message of a service makes it (`BuildWork.prepare` for a build, `StoreWork.prepareCheck` for the
language server's check), and then started (`PreparedCompile.start`: the services spawned, the first arrivals sent, and the
wait for the compile's end), which only the coordinator does. A build's coordinator is `buildPath` (`driver/compile.maxon`):
it sends one `prepare` (the gate, the build cache's setup, the runtime, discovery, the files of tests and the compile's
preparation), starts the compile it gets back, and prepares again for the retry and the redo. Each
module the compile compiles has a service whose state is its work and the gate of each of its tasks (`Station`), and the
project has one whose state is the project, the gates of the tasks of the project and what became of every task; a service
holds a gate for each of its own tasks only, at the task's seat (`Task.seat`, its place among its service's tasks, decided with the service when the graph adds the task: `Task.onStation`, false for a task of the project and of a kept module)
(`ProjectStation`). A task that ends sends its state and errors to the project (`taskEnded`, whose handler only keeps them),
then sends each task that waits on it its outcome (`Arrival`, with the module's home or unit where the task is the program or
the link) in a message to that task's service (`arrive`), which takes it in at the task's gate and runs the task there when
its last input arrived; so a task's counter lives in its own service and the decision is ordered by the service, not by
timing. No send is awaited: a message sent from a message runs next on the processor that sent it, and one that a station
sends itself (its module's next stage) runs in the same turn on the same green thread, so a module's next stage stays on the
core that has its data, and the report goes first so that the last send, the work, is what runs next. The messages read one
frozen context (`Context`: the compile, the graph and who waits on each task, and the services' handles), which the order
replaces by one of the graph it extended. The compile's caller owns the services (`CompileRoot`, linear for the owners it
holds), sends the first arrivals and waits. The last task of the graph, a task of the project, ends the compile
(`finishCompile`): every task reported before it, so it keeps the errors in task order and prints them; where nothing is left
to do it exits the process there, and else it keeps what the caller does next (`CompileEnd`: the exit code and the count of
tests to run, or, where a module mispredicted its summary or its entry failed its digest, to compile again) and ends a service that runs nothing
(`CompileSignal`), which is what the caller waits for, since the compiler's own source names no library module and so no
`ReplyStopped` for a deferred reply to name. The caller then asks the project for that result, shuts every service down and
waits for each. Which tasks run depends only on their inputs, and every product only on the inputs of the task that made it, so
`MAXON_MAX_PROCS=1` and every number of workers give the bytes and the diagnostics that `execute` gives.

### The lint tier

Each code of `maxon-bin/diag/codes.tsv` has a tier, `build` or `lint`, and a compile checks the tiers its `Options` name: `maxon lint`, the spec
runner and the language server check both, `build`, `check` and `fix` the first. A rule asks `Options.checksTier` with its own code's tier
before it runs, so a compile that leaves the tier out pays nothing for it, and an error of a tier the compile did not check is an internal error (a panic), never a
finding filtered out. The gate lints each tree that one of its steps compiles in a step of its own, `lint <tree>` ("Tests").

A compile that checks the lint tier has the goal `Goal.linted`. It lowers every module's bodies unoptimized only as far as the facts below, holds the runtime and makes no
code. The rules of E3064 (a discarded pure result) and E3065 (an impure result dropped by a bare call) judge each discarded result from the
program's effects, which are computed in two parts:

- **The facts of a module** (`opt/effects.maxon`, `opt.ModuleEffects`) are made from the module's own lowered functions, before any expansion
  or pass of the optimizer. A function's fact holds its effect bit, the parameters it writes, the function-typed parameters it calls and its
  call sites with what each argument is bound to; a call of a built-in holds what its lowering emitted at that call. What a value may
  reach (a parameter's record, a call's result, what came from outside, a record the function made) is a row of words
  (`opt.ReachRows`: two masks of the function's parameters per depth below the value, as many words as the parameters
  need, and a flags word), found by a fixpoint that widens the rows of the function's
  registers, slots and records in place. The facts name every
  function and type by its link name, never by a handle, so one form serves a module that was lowered, loaded from the build cache or kept by
  the language server. They are stored in the module's cache entry (`CachedEntry.effects`) and restored with it.
- **The program task joins them** (`opt/discards.maxon`, `opt.judgeDiscards`): the facts of the program's modules are joined as a least
  fixpoint over the call graph, keyed by link name, over the summaries of the earlier compiles' modules (`opt.SettledEffects`). A summary
  is a flags word and the rows of what the function writes and returns, in flat tables by node, which each step of the fixpoint widens
  in place. A run that
  shares the library settles the library's summaries once, as it prepares it (`SharedRuntime.prepare`), and those of each library it
  compiles again with a staged module's files of tests once too (`SharedRuntime.staged`), and each program's join settles only
  its own modules over them: no function of the library calls one of a program. Each discard site the checker recorded
  (`ast.DiscardSite`: a bare call statement, `_ = e`, or a tuple of nothing but `_`) gets its verdict. The callee is judged by its own
  summary, whatever the site binds its parameters to; a call through an interface value's table is an effect; a callee that no facts give
  (a body the check did not finish) gets no verdict. A call of a built-in is judged by its recorded lowering and never earns E3065.

The audits of unused declarations, E3092 (an `export` nothing outside its module's directory names) and E3219 (an unexported
declaration nothing live names, or a local `let` or `var` nothing reads), read each module's references (`check/references.maxon`,
`check.ModuleReferences`), which its lower makes beside its effect facts from every map of names its resolve and its check bound
(`Resolution.decls` and `memberRefs`, `Typing.names`, `members`, `calls`, `hooks`, `iterations`, `structLits` and `closures`): what the
module declares at its top, and each declaration of the program it names, by module path and name, from the top-level declaration the name
is written in. They are stored and restored with the effect facts and kept by the language server the same way. The program task judges
them (`check.judgeReferences`) only where the program has no other diagnostic, and E3219 only where E3092 found nothing, as maxon does,
and a check of several targets holds what it joins to the same (`check.withoutSilencedAudits`): a target's audit is silenced by what
another target's check found. `lint`'s report halts and drops findings where a build does (`FixProgram.reportsAll`), so it prints what
`check` prints with the lint tier; the compile that `lint --fix` repairs from reports all, as `fix`'s does.
An export is credited by a name written outside its module's directory, and by the visible surface of a credited or public declaration
that names it (`TopRef.demand`); a declaration is live when it is not judged (marked, an entry point, a test, a type that marks a member
visible) or a live declaration names it.

In the library an `export` is a name another directory of the library writes: the audit of `maxon lint stdlib` reads the library's own
modules with every file of tests of theirs, those run by hand too, as Go's `unused` analyses `_test.go` files (`lint --tests` reads an
application's the same way): they are parsed and checked, never lowered or run, their uses count, and a helper of theirs that nothing live
names is E3219. It also reads each spec case that a `<!-- tier: stdlib/<module> -->` line stages in one of its modules and that the
runner compiles on the target expecting no compile error (`loadStagedCases`), as a file of that module, parsed and checked and never
lowered, so that what the case names is a use of the module's declarations; no audit judges the case itself (`ast.ModuleTier.addsUsesOnly`). It reads
each program of `tests/library` that its `// tier: stdlib/<module>` line stages in a module and that the corpus compiles on the target expecting
no compile error (`loadStagedPrograms`) the same way: such a program is compiled with the module's files of tests and may call their helpers
(`project.addStagedTestFiles`), and with the support files it names, so every program that may call a helper counts as its user. A test that reaches what a module keeps to itself is staged in that module, as Go compiles an
in-package `_test.go` file in its package: its line `// tier: stdlib/<module>` (the spelling of a spec case's `tier`, read by the same
`project.tierPlaceOf`) names a module that `stdlib/files.txt` lists. A library declaration that the compiler calls in place of a built-in is
entered, never named (`ast.reachedThroughBuiltin`). A library that a program gives in place of the shipped one (a spec case's
`stdlib-overlay:` section) is audited whole: the compile takes every module of its tier, reached from `main` or not, so each module's
names are read, with every file of tests of its modules and the spec cases and tests of the library staged in them, which every compile that judges the library
tier whole reads as the library's lint does (`judgesLibraryWhole`, through `stageDiscovered`); its copy holds the library's files of
tests, and its modules name each other qualified, as any two modules do. A name in a branch of `#if` that the target leaves out
credits what it names, a qualified name and one inside a string's interpolation included, so that every target gives one verdict, and
`maxon lint` gives the program the verdict of every target that `fix` does (below) and reports what any of its checks finds. The language server publishes
E3092 and E3219 from its check of the project, which reads every file, and the uses of a library it judges whole as every compile does
(`stageDiscovered`); it checks no file alone. The repair of an unread local is chosen
by the verdict on its value as a discard of it is judged: the check records the value a `let` or a `var` binds as a site of the effect facts
(`ast.DiscardDoor.bound`), keeps those of the locals nothing reads, and `opt.judgeDiscards` gives each its verdict before the audits run.
A value that runs no call (E3067 refuses `_ = ` of it) or a call free of effects (E3064) has its statement's lines deleted, where the
statement stands alone on them and its lowering may go; a pure call whose lowering may fail gets no repair; any other value gets `_ = `
in place of its binding, as maxon's repair (`unusedLocalFixOf`) does. An assignment names its local, as a `mutates` argument and a
capture do, so a `var` that anything writes is read; an unread `var` is never named after its statement, and its repair is a `let`'s.

The lower runs past a failure of the check only in such a compile, for the facts of what is sound to lower and nothing more (`ir.lowerModule`'s
`soundOnly`): each body the check found clean (`ir.hasSoundBody`, `ast.Typing.unsoundBodies`, whichever module declares it) that
reaches no declaration an error refused (`ir.reachesRefused`, `ast.Typing.refusedTypes`) by a type, a call, or a default that one of
its calls or record literals takes and lowers in its place, takes no field's default whose check reached what an error refused
(`ast.Typing.unsoundValues`), and the instances a search from such a body reaches. The search goes one caller at a time (`ir.findSoundInstances`): a caller whose search fails, or
reaches a body or an instance of a generic whose body the check did not find clean, is not lowered, with what its search found, and the
errors of its search are consequences of an error the check reported, which are not reported. A fact that is not made gives no verdict.

The runtime's entries state their own effects: the `effects` column of `ir/runtime_entries.tsv` says whether a call is `pure`, writes only its
first operand or the arrays it is given, aborts, or does anything else, and the `result` column says whether the value a call gives is fresh or
may be an operand's own. The repair of E3064 deletes the statement's lines only where every operation it lowered is free of effects and
cannot fail; the repair of E3065 writes `_ = ` before the statement.

### Later targets

`fix` and `lint` give a program the verdict of each target it may run on by checking it for its first target, and for each of the others
only when no check already made answers alike for it: a check's reads name, for each kind of read, the known targets that answer otherwise
than the target it was made for, and a later target that none of them names is given that check's diagnostics
(`driver.checkFixing`, `driver.FixTargets.whereVerdictsDiffer`). A module's stages record each such read in one place, `ast.TargetReads`
(`ast.Module.readsOfTarget`), a set of known targets (`ast.TargetSet`, a bit for each of `ast.knownTargets`) for each kind of read, whose
union is a compile's: the targets for which an `#if` the directives evaluated is true or false otherwise than for the compiled one (an `#if`
that every known target answers alike, or that stands in a branch no target takes, records none; `syntax.Answer`, kept as
`ast.Tree.conditionalOtherwise`); the targets that judge a range otherwise (`ast.noteRangeJudged`, which `ast.rangeOutside`, `ast.rangeOf`,
`ast.packsByte` and the lowering's guards go through, the range of `ExitCode` among them); and the targets that answer a read of the target's
system otherwise, which only `ast.Project.targetReadBy` (every other target) and `ast.Project.systemAnswerBy` (the targets whose system
a table answers otherwise: an intrinsic's system, a host import, a missing facility, a type bound to its thread) give. A compile's reads
(`driver.targetReadsOf`) are those of the modules its order reached, with the lowering's own (`ir.InstanceSet.reads`) among them, and a
module of the library or of a scriptlib package among them whether checked by this compile or prepared in a library that the run shares,
noted as a kind of its own (`ast.TargetRead.reachedLibrary`) that names every target any of its reads names; the runtime's source where the compile holds it (a lint of the runtime, a test of the
runtime) is read too. The build cache keeps the reads with a module's tree, entry and checked state
(`ast.ModuleLater.targetReads`, `driver.loadedReads`), so a module it loads holds what its check read; a read is never a field the cache derives.

The check of the first target compiles every module the program reaches. The check of a later one (`driver.laterCheck`,
`maxon-bin/driver/latertarget.maxon`) is one compile that starts from what the first left (`driver.CheckedState`, in the compile's
`driver.Keeping`) and checks again only the modules that the target changes:

- **Parse and names.** A module that reads the target otherwise is parsed for it, and the parse of every other one is the first
  target's. Every module is then resolved for the target. A module whose resolve answers otherwise than it did for the first target
  (`ast.answersDigest`: what each name of it means, in the branches that no target takes too, each declaration named by its module, its
  kind and its name) is checked again. Nothing predicts which names a declaration changes the meaning of, so a lookup the resolve gains
  is compared with the rest. The references that the untaken branches of every module hold come from this resolve.
- **Settling.** The stage `settle` then takes the modules one after another, each after the modules that it names for either target
  (`settleLater`, `settleTask`). A module is checked again where it reads the target otherwise, its names or what the order decides of it
  changed, the first target's check did not check it, or a module it names *moved*. Any other is the first target's from there on, and its
  stages after `settle` do nothing.
- **What moved.** A module that is checked again moved where what it shows the others changed, or where a module it names moved. What it
  shows is its *surface*, the two digests that its summary is made of in the build cache: the text of it that another module can read,
  with the branches the target takes, and the facts its check inferred (see "Build cache"), with what its declarations read of the target
  (`ast.Module.declaredReads`), which no text shows. So a branch in the body of a function that no other module copies costs its own module,
  and a field or a signature its readers. The modules that name a moved one read it as the target has it. They read every other module as the
  first target left it, with the facts of its functions, its references and its untaken branches as this target has them (`settledLower`).

A module that is checked again is resolved once more where it names a module that the target parsed otherwise and that did not move, since
the places of that module's declarations are then those of the first target's parse (`resolvedAgain`). The words by which the program
reaches the library take in the names of the branches that a target leaves out (`programWords`), so every target parses the same modules of it.

What a module holds of another (a type, a function, the ordinal of a declaration) is a place in the version of it that the module was
checked against. A module's record says which target's compile parsed it, which made it and which versions its resolve named
(`ast.Module.parsedFor`, `madeFor`, `namedFor`), and a compile stops where a module it hands out names another version of a module than
the one its readers hold (`ast.requireNamedVersions`, `ast.requireOneVersion`). Only the tasks of the project meet two versions of one, and
they ask for the view of a module before they read across modules (`ast.requireOneView`). Under `--verify-reads` a stage past the order that
looks a name up among the modules stops the compile too (`ast.requireNaming`), since no comparison holds its answer.

The discards and the unused declarations of the later target's program are judged over the facts of every module, the first target's and
those made again, which name a function by its link name and a declaration by its module's path, never by a handle. A link name
spells a range whose bounds are the target's without them (`ExitCode=int`), so a module of either target names an instance over it alike. The
program is compiled whole for the target where the first target's check or this one found what a build refuses, since an error leaves facts
out, but not where this one found a call that the target cannot run (`E3104`, `diag.ErrorCause.targetLacksEntry`), whatever else it found,
which ends its verdict: the first target's check found nothing a build refuses, so the program runs there, and no finding of a target that cannot run it is reported
(`driver.errorsOfTargetsThatRun`). The check ends at the module whose task found the refusal, by the predicate that drops its findings
(`driver.refusesForTarget`, `driver.endsAtRefusal`): the tasks after it of that module, and those of each module that names it, are
skipped, as those of a module whose settle ends the compile are, and the check's `FixCheck` entry holds the modules that ran. Such a check answers no
other target's diagnostics (`driver.answersAlike`); where resolving a module once more gives a name another meaning; where the modules of the two targets name one another; where the target's text
breaks a module (`refusedModules`), whose lower runs nothing and so tells no module that names it whether it moved; where the program
is not made of the same modules for it; and where a module of the library that the run prepared for each target (`driver.FixLibraries`)
differs between the two. A check on its caller's own lane (`driver.CheckLanes.ownLane`) compiles the program whole for each target it checks.

`driver.FixCheck` holds, for each target checked, the modules compiled for it and the facts it judged. `latertarget.maxtest`, `laternames.maxtest` and `laterhandles.maxtest` hold, for each way that what a module shows reaches another, a small
program to the findings and the facts of a whole compile of each target and to the modules it compiles again; `fixtargets.manual.maxtest` holds to them the fix corpus,
`tests/check`, the cases of `ExitCode`'s range and the repository's trees.

### Reading a module

A module's files are read into one buffer, a string allocated once at the sum of their sizes (`syntax.parseModuleFiles`):
an offset in it is where a byte is in the module's text, and `ast.FileSpan` says where each file starts and ends. The files
are in the order of their paths, or under `MAXON_SOURCE_ORDER=reversed` in the reverse (`ast.SourceOrder`, `Project.sourceOrder`),
where the parse also reverses each file's run of top-level declarations, each with the members filed after it in their order:
the module's text, its spans and its declarations are in that order for every stage after the parse, and the debug info of a
module taken from the build cache joins its files in it again. A token is its kind,
its start offset and its length (`syntax.Token`) and carries no text, value or position; the parser reads them from the
buffer when it needs them, so lexing copies no text and needs no intern table. Offsets are 32-bit, so a module's source is
at most 4 GB (a larger one is an internal error asking to split the module); a token is at most 16 MB.

A node's place is its token's offset and its module's handle (`diag.Site`, from `Tree.posOf`). The line and column are found by
scanning the file's text from its start when something asks (`ast.locateInFile`), so a program that compiles never computes
one. The lexer works on the raw UTF-8 bytes, so a column counts bytes.

One lexer pass covers the whole buffer, file by file: at each file boundary it resets the bracket depth and the indentation,
so no token spans two files, and emits a `fileEnd` token. It reads a file line by line: it checks each line's indentation and
emits `indent` and `dedent` where it changes, passes over blank lines and comment lines, and runs the DFA over each code line,
stepping over the space between two tokens without a round of the DFA. Comments are `-> skip` token rules, so the lexer
drops them. One parser reads the module's stream, naming each file in its diagnostics. A syntax error abandons only what it is
in (the parse step of the table above), so one run reports each of a file's syntax errors (`E2007` for a declaration left open at
the end of a file). A parse that does not recover, as `fmt`'s, `rewrite`'s and a project file's do not, stops at the first
lexical or syntax error. The same parser, in a mode that writes the layout, is the formatter
(`syntax.formatSource`): the compiler checks no layout, so the formatter's normal form is the one place that decides it.

### The AST

A module's tree is its `ast.Tree`: its nodes are fixed-size `Record`s in one `Array`, and what a record does not hold itself is
in one `Array` of 32-bit list words and in the module's text. A phase never writes a node to tell another phase something:
what it finds out is a table it owns, indexed by `NodeID`. Nothing adds a node after the parse except resolution (below).

**Handles.** A reference is an index, never a shared pointer, so each part of the model has one owner:

| Type | Is |
|---|---|
| `diag.ModuleID` | a module: its index in `Project.modules`; `diag.stdlibID`, -1, is the standard library, whose declarations (the built-ins) are `Project.stdlib` |
| `ast.NodeID` | a node of one module: its index in `Tree.records`, counted from 1 in the order the parser makes them; 0 is no node |
| `diag.Site` | where a node is: its module and the byte offset of its first token |
| `ast.DeclRef` | a top-level declaration: its module and its `DeclOrdinal`, its index in `Module.decls` |
| `ast.TypeID`, `ast.FuncID` | a type or a function. A nominal type's handle and every function's is a word whose bits 32-47 name its slot of the `TypeTable` or `FuncTable`, bits 48-55 the list of the slot it is in (by segment, see "The modules phase") and bits 0-31 its index there: slot 0 holds the built-ins, the stdlib and what the stages of the project make, and slot 1 + m the types and functions module m declares, the closures and behaviours its bodies make and the instances of generic functions its stages ask for, which only m's stages make, so their handles depend on m's source alone. A structural type's handle (an instance, a range, a constant, a function type's origin, a tuple's record and its type parameters) has bit 62 set, its `TypeKind` in bits 57-61 and a 57-bit hash of its structure below (`ast/shapes.maxon`), so it is one word in every module. Each slot holds the shapes its stages made or took from another slot, and a lookup goes through the task's own slot, slot 0 and the slots of the modules it names, directly or through others, which it waited on (`TypeSlot.reads`): when a task is lent its slot, the slot's index takes in the places of the shapes of the segments of those slots that the task waited on (`ast.Inputs`, `importShapes`), so a read is one probe and what a later stage of another module makes is never seen, and a kind is read from the handle (`ast.typeKind`); a task holds only its own slot `mutates`, so it cannot write another. Two structures under one hash are an internal error that names both. 0 is none (`noType`, `noFunc`) |
| `ast.LocalID` | a local variable: its index in the module's `Typing.locals`; 0 is none |

A node's index depends only on its module's text, so a module that did not change keeps its indexes and tables. What is
project-wide is the module handle and the type and function handles.

**Records.** A node that is not a declaration is a record:

```
Record { kind NodeKind; flags Byte; aux U16; start U32; a U32; b U32 }
```

`start` is the node's offset. The grammar says everything else, and the generator lays each node out from its fields: a bool is
a bit of `flags`, a choice among literals (an operator, a convention) a value of `aux`, a name, a label or the start of a
string one word that holds its offset in the module's text plus one (a name runs as long as its identifier characters do, a
label to its closing quote, so a record holds no length), an integer of up to 64 bits two words, a child the `NodeID` of its
record, and a list or a block the index of its count in the list array, with 0 the empty list. A node with up to two such words
keeps them in `a` and `b`; a node with more keeps the first in `a` and the rest in a block of the list array that `b` points
to. The list array holds the lists in the order the parser finishes them, each its count followed by that many words, and the
blocks. A string literal's parts are pairs of words: an interpolated expression, a run of the text, or a text that an escape
made (kept in `Tree.strings`). Code reads and writes a record through the generated functions of its kind
(`ifStmtCond(tree, id)`, `setIfStmtCond(tree, id, value)`) and asks `tree.kindOf(id)` what a node is.

**Declarations are values.** The declarations (`@ast::Structs` in the grammar: functions, constants, the type declarations and
what only they hold, such as parameters, fields, cases, bounds, type parameters, constraints and interface signatures) are
structs, held in the `ast.Decl` union in `Module.decls`; each has the `NodeID` of its record, and holds `NodeID`s of the records
it has and never a pointer to one. A function that checking makes, the body of a closure, has a `FuncEntry` and no
declaration.

**Resolution rewrites in place.** `a.b.c(x)` where `a.b` is a path of modules parses as members, and resolution makes the member
that ends the path the name of the declaration, by changing its kind in place (`Tree.becomeName`): it keeps its `NodeID`, so the
member of `c` above it still holds it, and the module has no node more than the parser made. A closure that captures a variable
of the function around it reads it through a node that stands for the name where the closure is made
(`Tree.appendCaptureRefs`, one copy of the name for each closure around it, after the last record). Resolution is the only
phase that adds a node, and every phase after it finds the tree complete.

**Side tables.** A table is owned by the per-module result and filled by one phase. `Project.resolutions[m]` (`ast.Resolution`)
is what resolve decided about module `m`: which declaration each name, struct literal and type reference names, which type
parameter each type reference and constraint binds, the modules the module depends on (sorted by handle, each with the first
place it is named), the variables each closure captures and the bare names no declaration has (`unbound`, each with the declaration of the type
whose body holds it, which `qualify` reads). `Project.typings[m]` (`ast.Typing`) is what the check decided about the bodies. The type of every node is a flat array
indexed by `NodeID` (`NodeTypes`, `noType` where nothing was recorded); the facts that only some kinds of node have are
`table.IntMap`s keyed by `NodeID`:

| Table | Node | Entry |
|---|---|---|
| `arith` | a binary or unary operator, a cast | the operand and word types, and how the operation can fail, which the range analysis decides (`failOverflow`, `failDivZero`, `failShift`, `failRange`, `failBelow`, `failAbove`) |
| `names` | a name written as an expression | what it stands for: a local, a constant, or a field of `self` |
| `members` | a member access | the kind (field, enum case, union case, ...), the field, the case, the method |
| `calls` | a call | the kind, the target `FuncID`, its type arguments, the parameters with their conventions, the arguments in the order of the parameters, the union and case a constructor builds, the intrinsic |
| `structLits` | a struct literal | the record type and the field values in order |
| `patterns`, `arms` | a match pattern, a match arm | the case and a `LocalID` for each binding; the kind of arm |
| `iterations` | a `for` over a type with the iteration protocol | the calls of `createIterator()`, `current()` and `advance()`, and the cursor's type |
| `indexes` | a `for (i, x) in xs.enumerated()` | the `LocalID` of `i`, which the lowering stores each pass's index in |
| `drains` | a `for x in xs.drain()` | that the loop moves each element of the array out to its variable |
| `nodeLocals`, `locals` | a `let`, a `for`, a `try` | the `LocalID`, and the `LocalEntry` it indexes (name, type, `var` or parameter, convention, its slot in the function's IR) |
| `jumps` | a `break`, a `continue` | the `NodeID` of the loop or match |
| `consumed` | an expression | set by the ownership pass where the value changes owner; lowering reads it and nothing else |
| `funcUses`, `fieldUses` | a function, a field's default | the calls in it that need an instance of a generic, which `findInstances` follows, and the `for`s whose protocol calls do |
| `flowNotes` | a read of a local, of a field, of `self` | what the ownership pass holds of the local there, where it is without its value or takes part in a lend: a `FlowNote` for each thing to say, in the words of the diagnostics, with its kind and line; hover alone reads it |

Reading an entry that does not exist (a node of a kind with no table, or an expression that was
never typed) is an internal error and not a default.

The `Typing` of a module is read with the module of the node: lowering follows a call into another module's generic, a constant
into the module that declares it, and a field's default into the record's, and reads each through `ir`'s accessors (`exprType`,
`callInfoAt`, ...), which take the module handle. Every module a module reaches has finished its check before the module is
lowered. `consumed` is written by the ownership pass while it verifies the module, and lowering only reads it.

**Types and functions.** A type is a `TypeEntry` in the `TypeTable`: its kind (`record`, `enumTy`, `unionTy`, `intRange`, the
built-in collections, `typeParam`, ...), name, declaration, fields, cases, methods, bounds and type arguments. An instance such
as `Box with Count` is one type wherever it is written: its handle is the hash of its origin and arguments
(`instantiateType`), and it reads the declaration's fields, cases and methods and substitutes the arguments. Integer ranges
are hashed by their name and bounds. A function, a method and an instance of a generic function are `FuncEntry`s in the
`FuncTable`; an instance is interned in the slot of the module that asks for it, by its origin, arguments and conformances. Declare fills them in; every later phase reads them.

### Allocation

In compiled Maxon a record, a union held in a box and the bytes a `String` owns are heap allocations and an `Array` holds
words, so a copy allocates and the compiler's own data is laid out to keep copies down (`.claude/skills/write-self` has
the measurements):

- A module's nodes are small fixed-size `Record`s in one `Array` and its list words in another, referenced by index, and the
  text of a name or a string is a part of the module's buffer that the node points at, not a copy. A list in the grammar
  (`stmts+=stmt`, `args+=arg`) is pushed on a stack of its own as it is parsed and moved out once into the list array.
- A fact that every node has is an array indexed by `NodeID`; `table.IntMap` and `table.StringMap` are for sparse keys.
- A value is read in place where it can be: `ast.declName` and `ast.declLevel` read one field of a declaration where it is,
  and a map lends its value, since every record is a box of its own: `get(key)` lends it and throws `MapMiss.keyNotFound` for
  a key it holds none of, `getOr(key, fallback:)` lends it or the fallback, which the caller lent, and `find` and `valueAt`
  name its slot; `copied(key)` is the one copy, as an `Option`, for a caller that keeps it as one. The accessors of a list
  of records lend the record where it lies too (`IrFunction.instrAt`, `blockAt`, `caseAt`, `MirFunction.instrAt`), and a
  caller that keeps one writes `.clone()`.
  A map's slots hold no `Option`: the slots without an entry are empty, in a `__SlotArray`. A pass that writes a list of
  instructions in another order moves them in place with `table.arrange`, and one that rewrites them in order drains them
  (`for x in old.drain()`), rather than copying each. Hot paths take `mutates`
  parameters and borrow.
- A function's IR is one list of fixed-size `ir.Instr` records and a few pools, and a block is a range of that list.

### Link names

A code unit names the functions it defines and calls, the data it defines, and the routines it asks for by text, never by an
address or by a number that counts the project's modules, so a unit means the same in any compile. That text is a **link name**
(`ast.funcLinkName`, `ast.typeLinkName`). It starts with the module that declares what it names: its path, `export` for the
project root (a directory cannot be called that), `runtime` for the runtime and `stdlib` for the standard library. So two
modules may each declare a `helper` or a `Counter`, and an instance applied to one of them is not the instance applied to the
other:

| Names | Link name |
|---|---|
| a function | `geometry::area`, `export::helper`, `app::main` |
| a method | `export::Counter.inc`, `(export::Box with stdlib::Count).make` |
| an instance of a generic function | `export::swap[stdlib::Count, export::Counter]` |
| an instance given a conformance outside its type argument's module, or one that carries such a conformance | `lib::describe[shapes::Meter] using app`, the module of each conformance after `using`, each followed by those it carries |
| an instance of a method that an extension of an interface adds | `app::extension shapes::Shape.doubled[export::Square]`, by the extension's module and the interface, never the type's name |
| a member of an extension of a primitive family (every member of one of `int`, a static of one of `float` or `bool`) | `stdlib.text.parsable::extension Self of <family>.fromString`, its `Self` followed by the link name of the type that names the family |
| a lookup of an enum by raw value | `export::Op.fromRawValue(Count=int(0 to 18446744073709551615))`, with the type of its argument, as a module makes one for each |
| a type | `export::Counter`, `export::Box with (geometry::Shape, Count=int(0 to 18446744073709551615))`, `stdlib::FixedArray with 3 Int=int(...)`; a type argument at a position the generic never reads is `erased` (`export::Probe with erased`) |
| a drop or copy routine | `drop export::Counter`, `copy stdlib::Array with export::Tree` |
| the table of an interface value | `table export::Square as shapes::Shape by export`, with the module of the conformance after `by`, and after `using` the module of each conformance it carries where one is outside its type argument's module (`table stdlib::Array with shapes::Meter as Stringable by export using export`) |
| the word that names a type at run time | `type export::Square` |
| a constant of the data section | `const export::Table`, `const export::Pt.ORIGIN`, `raw export::Op.add` |
| a runtime entry or global | `runtime::alloc` (the link name of the runtime function that defines the entry), `rt.entry` and `g.heap` (what the entry stub and the linker define) |

An integer type is named by its alias and its range, since the code for it depends on nothing else. The built-in `ExitCode`, whose
range each target gives, is `ExitCode=int`, which no alias that states its range and no other type of that name is called. The kinds of symbol cannot
meet: a function's name has `::` before any space, and a routine's starts with `drop ` or `copy `, a table's with `table `,
the name of a type with `type ` and a constant's with `const ` or `raw `. The text of a function in
the IR (`--emit-ir`) and in a message is its plain symbol (`ir.funcSymbol`).

## Build cache

`build` also keeps a **build record** of each output it delivers, `<root>/builds/<hex>.mxbr`, the hexadecimal digits being of
the output's physical identity, as a project's record of the compiler release is
named (`maxon-bin/driver/buildrecord.maxon`). The record holds the digest of the build's options (`BuildKeyInputs`: the inputs of every
module's key, the options that change the link or what is written beside the output, and the roots of what the build reads: the
absolute path of the program it compiles, and the absolute path of the compiler's runtime directory and of its library directory,
`KeyedHome`, built by `keyedPlace`, so that the same compiler in another place, or another program built to the same output,
finds a key that differs), the compiler's identity, one list of every input the compile read (`RecordedInput`): each file the
build read (the runtime's, the program's and the library modules' it parsed) with the digest of the bytes it read, each directory
its discovery listed with the digest of the entries it admitted, and the files of the library's modules the program did not
name with the digest of the words they declare, which decided which of them it reached (`reachDigest`); and the digest of each
file it wrote (the executable, and its sidecar and map where it writes them). The words are checked through the library's names
index where it holds every module's files as they are, and by reading those files where it does not, so an edit of a library
module the build did not parse that gives it a word the program names compiles again. Every path the record holds is absolute (`writeRecordedPath`), so a build from another
working directory finds the files the earlier one read. Every field of the driver's `Options` has an `option` row in
`maxon-bin/driver/cache.tsv` that says whether it is a key input, a link input, changes neither the output nor which files the
build reads, or changes nothing of the output while it asks for what only the compile produces, a report, a file or a check (`observe`: `--emit-ir`, `--emit-ir-function=`,
`--explain-inline`, `--timings`, `--metrics=`, `--trace=`, `--verify-cache`, `--verify-reads`, `--reverse-modules`), or changes the
program, as only a test asks, while no key holds it (`uncached`: the defect a test of `--sanitize` plants), and `tools/gen/cache` fails on
a field with none. A `key` row also says its scope, which compiles are made with the option: `runtime`, the runtime's own compile
and every program's, or `program`, the program's alone (`--coverage`, which counts only the program's modules, and the lint tier,
a check of the program's source); every other row says `-` there, and the generator fails, naming the row, on a key row with no
scope, a scope on a row of another class, or any other word. From the `observe` rows it generates `observesCompile`, and from the
`uncached` rows `refusesCache`, each of which tests a `bool` field set, a `String` field or an `Array with` alias not empty or an
`Option with` field holding a value, and fails on a field of any other type; a compile that `refusesCache` finds set panics where
it would name or take the build cache (`usesBuildCache`); from the `runtime`
rows, `carryRuntimeKeys`, which copies each of their fields into the options of the runtime's compile (`runtimeOptionsOf`). A build whose record still holds, every file and listing by
content and never by time, prints `Up to date -> <path>` and compiles nothing; any other prints `Compiled -> <path>` once it has
written the output and the new record. `--rebuild`, and then an option `observesCompile` finds set, compiles whatever the record
says, and keeps a record where the cache allows one, since what a compile reports beside its output leaves its record as true. The
record compares the compiler's identity before the key, which holds it, so a record of another compiler reads as
`compilerChanged`; why a build compiles is the line `--log=build:info` writes (CLI_REFERENCE.md). The output's lock (the library's `FileLock` at `ast.outputLockOf`,
`.staging-<hex>/lock` beside the output) is held by every `build` of it, with a record or without, from before that decision
until its set is placed and its record written (`heldOutputLock`): a build that finds it held says `waiting for another build of
<path>` once on standard error and waits, and one that cannot open it is refused with `E6002` before it compiles. Only `build`'s
own output has a record and a lock, never a project file's runner, `run`, `test` or `check`, which build to names of their own
process; with the cache off, or with an option that observes what a cached module does not make again (`usesBuildCache`),
`build` always compiles and keeps no record. The records' directory keeps about 4,096 files, the least recently written going first, and `maxon cache clear` deletes them.

**A file the compiler delivers or keeps is replaced whole.** The build records and the compiler's cache files are each written to a
file of its own beside the name and renamed over it (`replaceWhole`, of the library's module `stdlib/system/pidspace`, which the
repository's tools write through too: the converter's layout cache, benchrun's scripts and the gate's copies of a compiler
(`copyWhole`), which may replace a compiler that runs); a refused write or rename deletes that file and leaves the
old one. Every file a process makes beside a target, its new bytes or the target moved aside, is named by one door (`besideOf`):
`<target>.tmp-<space>-<pid>-<role>-<nanoseconds>`, the pid space's grammar below with the target's name and `.tmp-` as its prefix.
The writer says who removes those that processes which have ended left (`BesideSweep`): in the cache root the trim does, so a
write of the cache lists nothing; elsewhere the write itself lists the target's directory once, before it writes, and removes the
files of the target's prefix whose process, of its pid space, has ended. A file of a process that runs, this one or another, is
never removed. A build's outputs (the executable, the debug-info sidecar and the symbol map) are one set,
`ast.Delivery`, which `linkUnits` makes once from the options and the output, which the build record digests, and which one door
places (`ast.deliver`): it writes the set into the process's entry of `.staging-<hex>/` beside the output and renames each file in, the
executable last, putting back what it placed where a later file is refused (`E6002`; CLI_REFERENCE.md, "How a build places its
output"). The staging directory and the entry are made by one maker (`ast.makeStaging`), which makes no directory above them, so an
output whose directory is not there is refused as a file the compiler cannot write. Both share one write step (`writeNewFile`) and one rename step (`renameInto`), which moves aside a file the system will not
rename over, as Windows will not an executable that runs. The backend makes the bytes and writes nothing but through the door, which
sweeps the entries that ended processes left first in every delivery, at once and with no wait for a file a running program holds,
as it names its own (`ownEntry` of `ast/delivery.maxon`). Every name a process makes where another may meet it (an entry of a staging directory, a scratch directory of
`test`, `spec-test`, the MCP or DAP server, a temporary executable of `execute`, `fuzz`, a project target's runner or the language
server, the attachable copy of the debugger on macOS, a file beside a target) is `<prefix><space>-<pid>`, optionally followed by `-<tail>`, where `<space>`
is the tag of the process's pid space, twelve hexadecimal digits of the SHA-256 of the host's system and `Process.namespace()`,
and `<pid>` the id in ten digits, zero-filled. One door makes every such name (`ownEntryAfterSweep` of `stdlib/system/pidspace`;
`scratch.ownAfterSweep` for a directory, which goes through it; `besideOf` for a file beside a target, whose sweep is its writer's
or its directory owner's, as above), and the repository's tools name through it too (the converter's scratch directories, the
gate's of `selftime`): it first removes the entries of the prefix, with any tail, that processes which have
ended left in that directory, so no maker makes a name without the sweep, and the spelling is no other module's. Every sweep
judges an entry by one predicate (`PidSpace.ownerEnded`): the owner is what stands between the space's tag and the end or the
tail, and a name is judged only where respelling that owner gives back its head, so a spelling no maker makes (`<prefix><space>-5`)
is never judged; it is ended only where its space is the sweeper's and no process runs under its id, since an id says nothing
outside the space that gave it and one directory can be shared by several (Windows and WSL in one checkout, containers on one
mount); an entry of another space is left to the sweeps of its own. A process whose `Process.namespace()` is empty judges no
entry. A shared-memory segment of the debug stream is named by the same rule (`segmentName`, `md<space>-<pid>-<serial>`), its
serial a `SegmentSerial`, `int(0 to 99999)`, so that every such name fits in the 31 bytes of a segment's name that every
system takes. A file replaced whole is not rewritten in place because macOS kills (SIGKILL) a signed Mach-O whose bytes were rewritten in place at its next exec, and Linux
refuses to rewrite an executable that is running (`text file busy`), and a reader never meets half of a file. A command's edit of a user's file (`fmt`, `fix`, `rename`, `rewrite`) is made in place, which keeps the
file's mode, owner and hard links.

**An output the compiler cannot write is a refusal that goes back to whoever asked for the output, and never ends the process.**
Every write of an output (the delivery, `--emit-ir`, a trace, a row of `--metrics=`, the results and the list of a test run, a file
that `fmt`, `fix`, `rename` or `rewrite` changes) and every use of the directory of temporary files throws `ast.OutputRefusal`:
`unwritable` (a path and the system's reason), `unusable` (an environment that names no directory of temporary files) or `delivery`
(what the door left as it was). A compile makes it one of its errors, with no place (`OutputRefusal.diagnostic`: `E6002` for a
delivery, an error with no code otherwise), so the language server publishes it with the compile's other errors (an answer to
`maxon/generateIR` carries it as an error, and a check of a document is published as before) and goes on, and a project file's run
that cannot place its program's runner is refused with it. The MCP server and the debug adapter run each compile as a child
command, which prints the refusal and exits 1: the MCP call answers it as an error with the child's exit code and standard error,
the adapter's `launch` is refused with it, and both go on. A trace
refused after the build's errors were settled is one more of them, or is printed and fails the code (`PathBuild.refusedBy`). A
board that ends a run as a service (`spec-test`, `fix`) prints it and fails the run, and a corpus case whose directory or file
cannot be written fails. The command entry (`driver.run`, through `dispatch`) prints what reaches it, `error: <message>`, and
returns 1, which `main` returns. Two other places end the process, both only in a command's own process: the plain build's exit at
once when it is done (`finishCompile`), which the options a host always sets (`keepsRunning`, `answersErrors`) never take, and the
tool child's ordered exit (`scratch.Registry`), which prints a trace that its write refused and fails a code of success.

`build` and `test <module dir>` keep each module's code unit on disk under a key that holds everything the unit is made from
(`maxon-bin/driver/cache.maxon`), so that a module whose key did not change is linked from what an earlier compile made. The cache is
the directory `compilers` of maxon's cache root, which is the first of these whose variable is set and not empty, and the only one
every read and write of the cache takes (`cacheRoot`): `<MAXON_RUN_CACHE_ROOT>/maxon`, `<USERPROFILE>\.maxon\cache` on Windows and
`<HOME>/.maxon/cache` elsewhere, `<LOCALAPPDATA>\maxon` on Windows, then `<TMP>\maxon` and `<TEMP>\maxon` on Windows and
`<TMPDIR>/maxon` elsewhere, the variables `Directory.temporary()` reads, in its order (`cacheRootRows`, with the variables of each system
from the target table, `maxon-bin/backend/targets.tsv`). Every row is a directory a variable names, never a
default such as `/tmp`, which every user of the machine can write. maxon's own caches in that root are directories named for its
commands and its library cache (`build`, `run`, `project`, `library`), so `compilers` collides with none of them, and an entry starts with
a magic of its own (`maxon module cache entry`) and its key holds the compiler's own identity, so neither compiler takes the other's files. A host where no row's
variable is set, or whose `compilers` cannot be made in the first root, compiles without the cache, as maxon's library cache does, and `maxon cache` names the variables to set.
Which commands' programs take the cache is a column of the command roster (`commandline.takesBuildCache`: `build`, `check`, `fix`,
`lsp`, `qualify`, `rename`, `run`, `selftest` and `test`), which the command's options carry to every compile it makes, a project
file's runners included (`Options.usesCache`); a compile takes the cache only where they do and it makes a program (`withCache`),
so `check`'s own compile takes none and the runners of the project file it reads do. Where the first root's `compilers` cannot be
made, a command whose options carry it says so once, as it starts (`warnOfUnmadeCache`), in one line on standard error, `warning: the build cache is off:
cannot make <directory> (from <variable>): <reason>`, the reason naming the directory of the path that could not be made: one that is
there and is not a directory, or one the system did not create. The builds, the record of the project's release and a language
server's runners that take the directory again in that process find it unmade and say nothing more, and `maxon cache` refuses with
the same words where a file is at the root or a directory above it.
`MAXON_RUN_CACHE_ROOT=off`, a value that names no root, compiles without the cache, for the compiler's development (the gate,
`selfab` and CI's cross-builds set it; `selftouch` and the cache's test name a root of their own). A frozen compiler never reads or writes a build cache: the seed is frozen at an older commit, so its keys can miss a change that a later compiler's keys cover, and a cache shared between the trees and edits it builds could then restore a checked state that does not belong to the compile, which panics or gives a wrong compiler. Every build the gate runs with the seed sets `MAXON_RUN_CACHE_ROOT=off`. One directory serves every project, since a key names what made its entry. `check`'s own compile, `execute`, the corpus runner and a compile with `--emit-ir`, which needs every module's IR, use none. A compile with `--verify-ir` has entries of its own (its key holds the flag), each written only after the verifier passed every function of the module, since the program stage, which verifies the optimized IR, runs before every emit: a module it takes from the cache was verified when it was made. The spec runner keeps a cache of its own in the run's directory (`.spec-run-<space>-<pid>/.build-cache`, emptied at the run's start and removed at its end, `MAXON_RUN_CACHE_ROOT=off` turns it off), for the compiles that the run's shared library does not serve (see "Tests").

**Each compiler's entries are a directory of their own, and a superseded compiler's are deleted** (`maxon-bin/driver/lineage.maxon`).
Every key holds the compiler's identity (its build ID, or the digest of its executable), so a compiler hits only what a compiler of
its identity wrote, and each edit of `maxon-bin/` and each landing gives new identities (the gate's C1 and C2), each writing a full
set of modules for each configuration. A compile therefore keeps its entries, checked states, summaries and names indexes, as
records of the store (below), in `compilers/<identity>/` (32 hexadecimal digits), and reads only its own compiler's directory (`takeIdentity`). A **lineage** is a
compiler's executable path: `compilers/lineages/<digest of the path>.lineage` records the identity the compiler there last ran
(`maxon compiler lineage 1`, the identity, the writer's clock in nanoseconds and the path, one a line), written again at most once
an hour while it is used, so the lineages in use are the newest. A compile that starts with an identity its lineage's record does
not name writes the record anew and sweeps: it keeps the 16 newest records, deletes the older ones, and then deletes the directory
of every identity that no kept record names and no running process holds. A process holds its identity with an entry of
`compilers/holders/`, `<identity>-<space>-<pid>-held`, made through the pid space door (`ownEntryAfterSweep`), so a sweep never
deletes the entries of a compiler another process still runs, of any lineage. The look and the deletion are one decision: a sweep
marks the identity (`<identity>-<space>-<pid>-sweep`, made only where this process has no such mark) before it looks at the holds,
and keeps the mark until the directory has left its name, by one rename to `<identity>-<space>-<pid>-swept`, which it then deletes;
a compile makes its hold before it looks for marks, and makes the directory only once none is left, so whichever looks last
sees the other, and no compile is given a directory a sweep then removes. A compile that finds a mark still there after two
seconds, one a killed process of another pid space left, compiles without the cache. The process's own end removes its entry (`scratch.Registry`'s holds:
its command's return, a build's exit as it finishes, an order's exit), and an entry a killed or crashed process left goes at the next
look; a directory the system will not rename, or a file of it another process holds open, which the deletion asks again for two
seconds, stays for the next sweep. A compiler that goes
with the run that copied it records no lineage (`goesWithItsRun`): one in the directory of temporary files, in a build directory of
`maxon test` (`.maxon/test`) or in a run's scratch directory (`maxon-test-...`), whatever directory of temporary files the compiler
is itself given. Its identity is its original's. Go keys its cache by the toolchain's content ID as well and never drops a superseded toolchain's
entries; maxon's compiler is rebuilt hundreds of times a day, so its cache drops them, as the old compiler's
`discardSupersededLibraryCaches` dropped its library caches past 16 lineages.

**The cache's directories are one table** (`cacheFolderRows`), each with the kinds of file the cache writes there and what a trim does
to each: `compilers` (`trim.txt`, the stamp of the trims, alone: no compiler writes a segment in it),
`compilers/<identity>` (the store's segments, `.seg`, and their indexes, `.idx`), `compilers/lineages`, `compilers/holders`,
`projects/v1` (each project's record of the compiler release, `<hex>.mxpv`) and `builds` (the outputs' build records, `<hex>.mxbr`,
which a build that finds its output up to date marks used), and in each the files beside another that a stopped write left
(`besideOf`). A trim deletes every file of the root unused for five days, in whatever directory, a segment with the index beside it
(the index follows its segment's time, so no fresh index is left beside a deleted segment and no segment that stays loses its
index; an index with no segment beside it and a merged index go by their own), and every file beside another
whose process, of the trim's pid space, has ended, however fresh (`endedBesideFiles`), and then each directory left empty, but the directories of the
table, which a compile makes once as it starts: the table is its list of exceptions, and the only files it always keeps are `trim.txt` and
the projects' records, which a project keeps however long it goes unbuilt. A hold and a sweep's mark in `compilers/holders` are judged by
their process, not by their age (`holderGoes`): one of the trim's pid space goes once its process has ended, however fresh, and stays
while that process runs, however old, and only one of another pid space, whose process the trim cannot judge, goes after five days. A directory that no current compiler writes (`run`, `modules`,
`library`, another compiler's) empties itself within five days. `maxon cache clear` deletes every file of every kind the table
names, but the marks of sweeps, and keeps the directories, and every file the table does not name. No lock lives in the cache: a build's lock is its output's
(`.staging-<hex>/lock`), so no trim, clear or bound of the records deletes one. Bare `maxon cache` prints a first line, the root and the
files and bytes of every kind over all the directories (`counted`), a link one file and none of the bytes of what it names, and then a
line for each compiler's directory (`compilerReports`), `<identity>: <N> files, <B> bytes: <executable path>`: the files and bytes the
cache wrote in `compilers/<identity>/`, and the executable path of every lineage that names the identity (`Lineage.executable`),
separated by `, ` in sorted order, or `no lineage` where none does. A lineage whose identity has no directory has a line of 0 files and
0 bytes. The lines go the most bytes first, then by identity. A
clear deletes an entry as Go's `os.Remove` does, as a file and then as an empty directory, so a link goes and what it names stays.
`cache trim` and `cache clear` name each file the system would not delete on standard error and exit 1 (`deleteAll` gives what it
deleted and each path it kept with the reason), as Go's `clean -cache` does. `cache trim` then holds the store to its bound
(`boundedStore`, under "Eviction" below) and counts the files that deleted in its `<N> files deleted`. `maxon cache records` lists a line for each record
the indexes of each compiler's directory name that reads whole (`recordLines`), the door by which a test compares two caches
or changes a record without naming the store's layout. None of the four makes a directory
(`foundCacheRoot`): a directory that is not there holds nothing.

- **Digests.** `table.Hasher` makes a 128-bit `table.Digest`: the first 16 bytes of the SHA-256 of what is added to it, in
  order, a count as its eight bytes (the low first) and a text or a run of bytes as its count and then its bytes, so that two
  sequences of texts that join into the same bytes differ. `table.digestOfBytes` is the first 16 bytes of the SHA-256 of bytes
  with no count before them, which `sha256sum` of a file of them gives. Every stable digest of the compiler is one of the two: the
  cache's keys, the names of its records and files, the checksums of its segments and records, and the build ID. So a digest is
  the same on every host, in every process, under every hash seed and tier, and the cache stores no digest seed. For inputs nobody
  made to collide, two of n entries share a digest with a chance of about n² / 2^129, so a digest is taken for what it stands for.
  A `Hasher` gathers what is added to it and hands it to a streaming SHA-256 in runs of 4096 bytes, takes a longer run of bytes as it is
  and a longer range of a text in chunks of 16 KiB, and answers `digest()` for what has been added so far without ending, so it can be
  added to again.
- **In-process hashes.** A hash that only places or finds the entries of an index inside one process (the slot of a `StringMap`
  or an `IntMap` key, the probe of the common subexpression table, the key of an instance of the wait inference) is never stored,
  named or sent to another process, and is no digest: it is the process-seeded fold of the library (`String.hash`, `Hasher`),
  which `MAXON_HASH_SEED` pins, and every such index takes it through `table/seeded.maxon`: `WordHash`, a 32-bit fold of words,
  which the maps hash a key with, and `WideHash`, a 64-bit fold of words and texts under a seed the caller holds, for an index
  that takes equal hashes for equal inputs. So no walk of a table's slots may reach the output: an order the output depends on
  is the key order (`inKeyOrder`), which the cache is written in.
- **A module's digests** (`ModuleDigests`) are, made by its parse, its *source* (`project.sourceDigest`, which the module keeps as
  `Module.sourceDigest`, so that a program's compile holds the runtime's source in its base after the runtime's body was
  taken), its path and each file's name and bytes; and its
  *shown text*, made by its resolve: its path and the lines of its surface (`publicDigest`).
- **A module's surface** (`ast.Surface`) is what of its source another module can read, so an edit of anything else changes the
  module's source and nothing that a module that names it is keyed by. It leaves out:
  - the comments, the directives and the branches that the build does not compile;
  - the body of each function, method or test that no other module copies, but for the preconditions the body starts with.
    A body is copied (`copiesBody`, which says of the text what `ast.readsBodyAcross` says of the declared function) where the
    function or the type it stands in has `uses`, where it stands in an `interface` or an `extension`, where it has a lazy
    parameter, and where it is one `return` of a record literal, which a constant of another module may fold;
  - each unexported constant, top-level function, static function and static `let` whose name stands nowhere in the rest of the
    shown text, taken to a fixpoint, so that a constant that only another hidden function names is hidden with it. A name in a
    comment or in the text of a string does not count, and one in an interpolation does. A module that sees another's unexported
    declarations (`ast.seesUnexported`, which `ast.isVisibleFrom` asks), as a case staged in a module of the library
    (`ModuleTier.stagedModule`) sees that module's, may name any of them and copy the body of any generic among them with every
    name the body reads, which the surface hides: its key holds the owner's whole source (`addNamedSummaries`), so an edit of
    a hidden declaration remakes it all the same.

  Everything else shows: types, fields, cases, instance methods, extensions, interfaces, tests and annotated functions. A name in
  no shown text can still lead another module to a *member* of a type, so a static function or `let` shows under any name that is
  a requirement of an interface of the compile, a member that an extension of the compile adds (`ProjectNames.metsMember`), or
  one that the language calls by a name of its own: `init`, which a literal calls, and `create`, which a range value calls. Those
  are the cases of one enum, `check.LanguageMember`, which the check's lookups take and the surface lists
  (`check.languageMembers`). The names are the whole compile's, so the surface is made after every module is parsed, and a
  module's key holds its shown text beside its source.

  Of a hidden member of a type its name shows, with its type and whether it is a function or a `let` (`shownMember`): the check of
  another module finds a member before it asks whether the module may name it, so adding, removing or renaming one can change what
  a name of that module means. In an extension of `base.Box`, a bare `helper(1)` is the extending module's own function until
  `Box` declares a `helper`, and is refused then (E3008); behind a parameter `geo` of type `base.Box`, `geo.Point.parse(4)` names
  the module `geo` until `Box` has a member `Point` (E3964). An edit of the member's signature, value or body shows nothing, since
  the module that meets it is refused. The hidden names of a module itself need not show: the resolve alone meets one, and every
  compile runs the resolve of every module.

  A line of a body that other modules copy, or of a stored value that can panic, goes in with its line number, since a copy's
  panic names it, and with its offset in the module's text in a build that keeps spans, so an edit that only moves such a body
  remakes the modules that copy it. The verify of a module stops the compile with an internal error where its surface leaves out
  a body that other modules' stages read (`holdToSurface`), and, in a compile that uses the cache, so does the lower of a module
  whose code calls a function that the surface of another module hides (`holdToSurfaces`).

  A compile with `--verify-reads`, `--verify-cache` or `--verify-ir`, and every program that the runners of the corpora and of
  the spec files compile, also holds each read (`Options.holdsReads`, `readRule`): a task of a module up to its lower that reads
  the entry of a function of another module (`ast.funcEntry`) or the value of a constant of one (`ast.declConst`,
  `ast.constValueNode`) which that module's surface hides stops the compile with an internal error that names the declaration,
  unless the reader sees the declaration (`ast.seesUnexported`), whose key holds the owner's whole source; the cached lower's
  guard (`holdToSurfaces`) excuses a reader that sees the declaration alike. A reader that is refused a name as unexported
  (E3008) meets no guard: the check reads what decides whether the module may name a function, and what the refusal says of
  it, through the listing (`ast.listedFuncEntry`), and refuses the name before it reads the function's signature, and a module
  with an error keeps no entry for an edit to leave stale. Every lookup of a method by a name the module's text writes (a call,
  through a value, a type, a handle or a service) goes through `lookedUp`, which refuses a method the module may not name before it
  hands the method on, while the lookup of a requirement's name, of a conformance or of a protocol the language defines (a log
  sink's `write`), is `requiredMethodOf` and refuses only ambiguity, since every surface shows such a member. What the reader's text writes excuses nothing. A hidden function that the check
  calls as a requirement or by a name of the language's stops the compile whatever the text writes (`ast.requireShownFunction`),
  and so does a lookup that finds any static member of another module's type by a name that the text does not write and the
  surface has no rule for (`ast.requireFoundByText`): a new name of the language is a case of `check.LanguageMember` before a
  program can use it. The resolve's binding of the static lets of an extended type finds none by a name: it takes the lists that
  the type's module and the extension's own keep of them (`ast.nestedStatics`) and binds every one, and the check refuses one
  the module may not name (`E3008`).
  A module kept from an earlier compile is held to nothing, since its surface was made among that compile's
  names.
- **The facts** of a module, made at the end of its verify (`ast.exportedFacts`), are the digest of what the check of a module
  that names it reads of it that its shown text leaves out, because its check infers them from bodies: each function's
  `FuncFacts` (whether it diverges or only throws, whether its receiver keeps its tables and stores no keys, its CPU level,
  whether it takes a count), the inferred bits of its parameters' flags (`keepsTables`, `storesNoKeys`) and its typing's
  `CallFacts` (the places its functions lend, what they wait on, their bound and parameter calls, the calls the check cannot
  see, the kinds they send that have no policy). A digest names a function or a type by its link name, never by its handle,
  which counts the modules: the functions in the byte order of their link names, and each map as its count and its entries
  in that order, so every compile of the same source makes the same digest at any place among the modules. A function that the
  surface hides is in none of it, its closures and instances with it, and an instance only where its facts differ from its
  generic's: what a hidden function does reaches another module through the facts of the shown functions that call it. Two functions of
  one module with one link name stop the compile. Each of those records is written by its generated digest (`digestFuncFacts`,
  `digestParamSpec`, `digestCallFacts`), which `tools/gen/cache` writes from their declarations and the `digest`, `only` and
  `keys` rows of `maxon-bin/driver/cache.tsv`, so a fact added to one is in the digest, or generation fails naming it. A
  `digest` row refuses a type that holds a position (a handle or a node), since its digest keys a module at any place among
  the modules; a `basis` row's digest (`basisModuleBasis`, the basis of a checked state, below) is of what the record's store
  writes, every position as its word, since it is compared only at one module's own places, which its checked key fixed.
- **The summary** of a module, made by its inline, is the digest of its shown text, of its facts, of the IR of its leaves (`opt.Leaves`; the
  IR printer's text, which names functions and types by link name, with the constants, the tables and the kinds of the registers
  that the text leaves out, `addCopied`) and of the summaries of the modules its stages wait on
  (`ast.stageReads`, below in "The modules phase"), with the shown text of each module it names by typealiases of instances alone: what another
  module copies of it, its declarations, layouts, constants, generic and extension bodies and the leaves it inlines, and,
  folded in, what those depend on, so the leaf that an instance in the module copies from a module that only a module it
  names names is in its key with nothing added to the key (the inline reads the leaves of exactly the modules the summaries
  fold in). In a build that keeps spans the leaves' part also holds what a module that copies a leaf copies with it and the IR's
  text does not print (`addLeafDebug`): the span of each instruction, the module of each of their origins by its path, and the
  debug list, a type by its debug key (below, "Debug info"), so an edit that only moves a leaf in its file changes the summary.
  A leaf of a function that the surface hides, or of an instance, is in the summary only where a leaf that another module copies
  names it, itself or through others, and such a hidden function's signature with it, which a call in the copy is made by
  (`leafDigest`). Editing any other body changes the module's key, and its summary only where the edit changes its facts.
- **The key** of a module (`unitNameOf`) is the digest of the compile's base (`CompileKeyInputs`: the compiler's identity, the
  target, the options that change what a module compiles to, whether the compile keeps spans, which a build that writes debug
  info does and whose IR and units then carry them, the order the parse reads each module's files and declarations in
  (`MAXON_SOURCE_ORDER`), which the source's digest, taken in the order of the paths, leaves out, and for a program the
  runtime's source), the module's own inputs
  (`UnitKeyInputs`: its path, its tier, which its parse and check read, and what the order decided for it, `OrderInputs`), the
  physical identity of its directory (its place, `cachePlaceOf`, as a project's record is found by, since one cache serves every project
  of a user and a module's path, as `main`, is not one per project), its source, its shown text, and the summaries and shown
  texts the summary holds of other modules, with the source of each that shows the module its unexported declarations
  (`ast.isVisibleFrom`), as a module of the library does one staged in it. Both inputs are records whose digests
  `tools/gen/cache` generates (`digest` rows), so a field added to one is in every key, and `unitNaming` is the one place a name
  of a module's unit begins. One hasher makes every key of one list of its inputs (`NameHasher`). Handles, the
  schedule and the number of workers are in no key. Every compile asks one
  predicate whether it uses the cache (`usesBuildCache`): a compile that keeps what a module taken from the cache does not make
  again (its IR, every error or every finding of the owner analysis) uses none. A module whose key found an entry
  and that reports an error sited in itself stops the compile with an internal error naming the module and the code: no
  compile that finds an error keeps an entry, so its key leaves out something its check reads.
- **A build writes nothing that no later build can hit.** One predicate makes every module's place (`cachePlaceOf`): a
  directory of a copy the compiler staged of a project (`Project.stagedFrom`, the staged tree of `test`) has its original's
  place, the path the copy was made from (`authoredPath`, which also names the files of the copy's diagnostics), so each run of
  `test`, which stages in a directory named for its process, finds what the last one kept; a unit holds no absolute path, only
  module paths and offsets, so the copy's unit is the original's. A place is *unkept* where the cache root lies outside the
  system's directory of temporary files (`Directory.temporary()`, both compared by their physical paths) and the directory lies
  in it, or lies in a build directory of `test` (`.maxon/test/`) and is no staged copy: a module there gets no name
  (`unitNameOf` gives none), so nothing is read or written for it, no entry, checked state or summary, while the library and the
  runtime it builds on are kept and hit. The library's names index is kept only where the library's place is, and `build` keeps
  no record of an output whose place is unkept (`outputUnkept`). A project's record of the compiler release follows the same
  rule (`placeByIdentity` decides it for both kinds of record): the record of a project whose place is unkept is neither
  written nor read. A cache root that lies in the directory of temporary files, as
  a test's does, keeps every place. The gate's step `cache after a rerun` (`tools/gate/cachetest/rerun.maxon`) runs `maxon test`
  of one project twice on a root of its own in the checkout's `temp/` and fails unless `maxon cache` reports the same files and
  bytes after each run.
- **The runtime is compiled and keyed with every key option that `cache.tsv` scopes to it.** Its compile's options are the
  program's `runtime` rows (`carryRuntimeKeys`), so its code and its key follow the target, the switches, the source order its
  parse reads (`MAXON_SOURCE_ORDER`), the counted builds' checks, the debug stream, the spans and the check of its IR, and a runtime
  cached for one build is never linked into a build that differs in any of them. An option of a build that changes what the
  runtime does (`--fast-preemption`, `--poison-freed`, `--async-trace`, `--heap-profile`) is a field of one record, `ast.RuntimeSwitches`, which `driver.Options`, `CompileKeyInputs` and
  `ast.Project` each hold whole, and the lowering settles every switch through one table, `ir.settledSwaps`: the runtime functions
  each set switch replaces at every call, so a build without a switch has no code, branch or call of it. A program compiled on a
  runtime that a run prepared once (`SharedRuntime`) has that runtime's switches, and one with others stops the compile with an
  internal error naming both (`projectForProgram`).
- **The runtime is not compiled where the cache holds its code.** Before any stage of the runtime's compile, `prepareRuntime`
  (`loadedRuntime`) reads the files of the runtime's directory, makes the digest of their source (`project.sourceDigest`, the one
  the parse makes) and looks for the entry under the name the runtime's own compile finds its unit under (`unitNaming` of the
  base, `runtimeProbeInputs`, the runtime directory's identity and that digest; the runtime names no module). `runtimeProbeInputs` are the runtime's module's
  inputs in its own compile: its path, the runtime's tier alone and no order inputs, and that compile's emit stops with an
  internal error if it keys the runtime's unit with any others (`holdToRuntimeProbe`), so no entry is written that the probe
  could not find. On a hit it links that unit and keeps the runtime's module as a
  shell: its flags, directory, the names of its files and the digest, which the program's keys hold, and no text, declaration,
  tree, resolution or type, since nothing after the runtime's compile reads them. The files are read and hashed on every build,
  never keyed by their size or time: what decides which code is linked is the hash of its bytes. An entry exists only for a
  compile of the same compiler whose `program` stage (`checkRuntimeFunctions`) passed, so a hit has nothing to check. On a miss
  the runtime is compiled whole, as it is for `--emit-ir`, `--verify-ir` and `--verify-cache` (which compiles it
  to hold its unit to the entry), and its entry is written. The sidecar of a build that linked the shell's unit places the
  runtime's rows in its files read again, which must still make the digest the shell holds (`ShellSources`). `tools/gate/cachetest`,
  the gate's cache step, holds a warm build's `--timings` to report no compile of the runtime and no lowering of a module, and the
  executable and the sidecar of every cached build to the uncached build's.
- **The compiler's identity** (`compilerIdentity`) is its build ID, Go's: the link writes into every image that holds the
  build ID's field (the text `maxon build id ` and 32 zeros, which only the compiler's source declares) the digest of the image
  as it is with the zeros, before Mach-O signs it (`backend.stampBuildId`): the first 16 bytes of its SHA-256, so `sha256sum` of
  the image with its 32 digits made zeros gives the build ID. The compiler reads its identity from a constant instead of hashing
  its executable, a tenth of a warm build. It is the same for the same image on every machine, so C2 == C3 holds. A compiler whose
  link wrote none, as the seeds', takes the digest of its executable, hashed whole (`table.digestOfBytes`).
- **An entry** (a record of kind `entry`) holds the module's summary, its unit (`backend.writeUnit`: its code, fixups, data, pieces,
  pointers, symbols and sections, and its rows, their origins and inline sites, its frames, its locals and their types, each
  array written straight), its lint facts and what its stages read whose answer another target may give otherwise
  (`ast.TargetReads`), which a compile that links the entry reads as its own stages' (`loadedReads`). A unit carries its drop and
  copy routines (`backend.carryRoutines`) and the types of its locals as plain records under their debug keys
  (`backend.closeUnitTypes`), and names the module of each origin of its spans by its path (`backend.UnitModules`), so it holds
  no handle and nothing is relocated when it is read back (`backend.readUnit`).
- **The store** (`maxon-bin/driver/segstore.maxon`) holds every record whose contents a compile loads: entries, checked states,
  summaries and the library's names index (`SealedKind`). A process appends its records to a segment of its own in its
  identity's directory, `<space>-<pid>-<seq>.seg`, named through the pid space door (`storeEntryName`), and after each record
  an index record of fixed size to the index beside it, `<space>-<pid>-<seq>.idx`: the record's kind, key, offset and length,
  with a check over them, so that an index record a write tore fails its check. The record goes first and its index record
  after, so a writer killed between the two loses only what it had not indexed; nothing syncs. One writer in each process
  (`SegmentStore`) takes the appends of all its tasks in turn, so no lock is held across processes; it makes no file before
  its first record, so a process that writes nothing leaves nothing, and it goes on in the next `<seq>` past 64 MiB or after a
  write that failed. Every exit of the process waits for that writer to take every record it was sent (the registry's
  `settleThenExit`, `scratch.Settler`); a panic does not, and the records it leaves unindexed are misses for a later compile.
  A run of tests whose scratch directory holds its cache (`specCacheDirectory`) removes the directory only once that writer has
  taken every record it was sent (`Scratch.finish`), and a writer makes its directory again after a trim but never the
  directory that holds it, so a cache removed with its owner's directory is written no more. `MAXON_STORE_DELAY` delays each
  record, for the test of that removal. `MAXON_STORE_HOLD` holds a writer between its records and their index records, for
  the tests of a killed writer and of the exit's wait (CLI_REFERENCE.md, "Environment"). A compile lists its identity's directory once and reads every index whole
  (`StoreIndex.load`) into a map from kind and key to the places that hold it, newest segment first: a key put more than once
  (a compile done again, a copy forward, two writers) has several, and a get takes the first that reads whole. A writer whose
  first record finds more than 16 indexes of writers that have ended folds them into one merged index (`foldEnded`), written
  whole and renamed into place, named through the door so that it counts as an ended writer's once its maker has ended, and
  then deletes the indexes it folded; no record is copied. The merged index names each record of a segment that is still on
  disk once, whatever it was folded from, so its size follows the live store and not the number of folds: two folds at once
  leave two identical copies, which the next fold makes one. A place in a segment that is gone, or shorter than its index says,
  is a miss.
- **One put and one get** (`storePut`, `storeGet`) write and read every record. A record is its head (a magic text, the version
  of its kind's layout and the key), the counts of its kind that no digest covers (the names index's stamp alone), the digest
  of its contents, and its contents. The get gives the contents only where the head is of its kind's layout and holds the key,
  the record is whole and the digest holds; any other record is a miss, and the module of a miss is compiled as though the cache
  held nothing of it, so a record changed on disk costs a compile and never a wrong executable, a false diagnostic or a stopped
  compile. A miss deletes nothing: no single record is ever deleted, and one put again under its key is found first. Contents
  that hold their digest and do not load are a fault of the compiler, which stops. The order reads the entries it finds on its
  serial path, so a compile that speculates (below) takes an entry's summary as it reads the record and holds the contents to
  their digest at their first use, by the module's emit or by the reader of its lint facts or of its reads: an entry that fails then is a miss
  and has the compile done again (`doneAgain`), as a summary it took wrongly does, and the compile done again holds every entry
  to its digest as it reads it. The runtime's entry (`loadedRuntime`) is held to its digest as it is read, and a miss compiles
  the runtime. A put appends, except of the bytes that a segment written within the hour already holds under the key (a warm
  build makes the summaries of modules whose entries it does not link again, and adds nothing, so that a rerun neither grows the
  store nor makes the next compile read more): a compile after an edit puts the module's entry and state under new keys, a revert of the
  edit finds the earlier ones while their segments last, and builds with other targets or options put under keys of their own.
- **Eviction** is Go's, of whole segments: a segment's time on the file system says when a compile last wrote it. A get that
  hits a record whose every copy lies in segments written more than an hour ago copies it into the process's own segment
  (`staleCopies`), so a use costs no write most of the time and at most one an hour; a build record and a lineage, which lie
  outside the store, are written again whole instead (`markUsed`). The end of a compile that used the cache, when `trim.txt` is
  a day old, writes `trim.txt` first and then deletes every file of the cache root unused for five days, segments, indexes,
  build records and whatever else lies there, and each directory it empties (`trimWhenDue`, which only a compile whose build
  cache is the `compilers` directory of the root does; the periods are named constants of `cache.maxon`), which takes the
  records no compile uses any more: a deleted project, options no longer built, a moved or removed module. A segment is
  deleted whole with its index, by the segment's time (`trimmedFiles`).
  A lineage, a project's record or an output's build record that no compile names any more is an orphan, as one of a deleted
  project or of a compiler whose digests were made by another function is: the trim deletes it with the other files unused for five
  days, and the records' bound (`boundRecords`) the least recently written project records.
  **The store is bounded** at 10 GiB (`storeLimitBytes`) of segments and indexes, over every compiler's directory (`compilers/<identity>`). The end of every compile that wrote to the store sends the writer a
  message, after its appends and so
  before the settle that ends the process, that checks it (`SegmentStore.checkBound`, `boundWhenWritten`, which only a compile
  whose build cache is the `compilers` directory of the root sends): the writer does nothing where no writer wrote since its last
  check, and otherwise adds the size of each segment and index, each file read once for its time and size (`StoreScan`). Over
  the bound, whole segments go with their indexes, the one last written longest ago first, until the rest hold no more than 80%
  of it (`storeTargetBytes`, 8 GiB; `boundedStore`). The process's own segments never go. A segment the system refuses to delete
  stays with its index, is not counted as freed and is tried again by the next check, and a merged index is left to the age trim
  and to the next fold. Every time is the file system's own: a compile reads "now" as the time of a file it writes and deletes, so no clock of the machine is held
  against a file's. Several compilers at once are safe: each appends to segments of its own, every other write renames a whole
  file over the name (`replaceWhole`), every read of a whole file goes through `readCacheFile`, which reads again (the library's `BusyWait`) for up to two
  seconds a file that Windows refuses for a moment (busy or denied: a rename replacing it, as robustio does), and a delete that
  meets a file another process holds open, or one that is gone, is left. `maxon cache` reports, `cache trim` trims now, to the bound too, and
  `cache clear` deletes every file the cache wrote (the table above).
- **The order decides** (`planModules`), in the modules' order: a module is *settled* when every module it names is and the
  cache holds an entry under its key, whose summary it then has. A module that is not settled, and every module it names,
  directly or not, read what one another's check, lower and inline made, since it may instantiate a generic or inline a leaf of any
  of them: one of those that is settled and whose checked state the cache holds loads it (`Reach.restored`), and the others
  run their check and lower; a settled module that none of them names runs nothing after its constants (`Reach.loaded`: its
  check ends where its constants did, which gives the entry function and the tests), and its emit links the entry's unit.
- **The checked state** of a module (a record of kind `checked`) is what its stages after its constants made, as its inline left
  them (`ast.ModuleLater`): the segments of its slots of the type and function tables from the bodies' on, with the shells
  the bodies and later stages left and the instances of generics they made, the parts of its `ModuleTables` from the bodies'
  on, its tree as the bodies desugared it, its `Typing`, its `check.ModuleChecked`, and its leaves with their IR (a function
  of its code that is no leaf is kept as its handle, since what reads the code of a module it names reads its leaves alone,
  and a stored function leaves out its lazy regions, which every stored function holds empty), with no part that no later
  compile reads: not the functions and callers of its check, the typing's discards, the instances its later stages made, nor
  the tree's lines. It is the module's export data, as Go's is (`exportBody`): of the bodies of its functions its tree and
  typing hold only those the stages of other modules read (`ast.readsBodyAcross`: a generic function, a method of a generic
  type among them, whose instances are lowered where they are called; an expanded one, which each call copies; and one of the
  shape of a literal factory, which the check and the lower of another module's constant read), with the closures inside them.
  Every other body is a hole (`ast.KeptParts`): its records, list words, strings, node types, locals and the typing's entries
  keyed by its nodes are stored as runs of the places kept, and load as empty values at every other place, so every node keeps
  its place, which is its handle. What lies outside every body (a constant's value, a parameter's or a field's default, a
  case's raw value) is always kept. A stage reads another module's body or expression only through one door
  (`ast.enterBody`, `ast.enterExpr`), which stops the compile with an internal error where the body is one the predicate
  leaves out, whether that module was compiled anew or restored, so a reader the predicate misses fails every build at once.
  The state is stored with the digest of its *basis*: what the stages up to its constants published (`ast.ModuleBasis`: those segments, shells,
  instances and parts before the bodies', and the resolve's tree), taken as its bodies begin. `publish` cuts a slot by
  segment and picks shells by stage, so the home as the inline left it gives each of those stages' products exactly. A
  restore never replaces what this compile's stages up to the constants published, which other modules' tasks may already
  have read: it appends the later segments and parts to them, and replaces the tree. A state whose basis is not the one this
  compile's stages made stops the compile with an internal error naming the module and the checked key, never a miss: the
  state belongs to its key, so its key leaves out something the module's declarations are made from. The order only finds the
  record's places (`findChecked`, which makes the copy forward a get would, so that no trim takes the state first), and a
  restored module's bodies read and load it on the module's own core (`restoreChecked`: through the store's get at those
  places (`CheckedFile`), a record of another key or one that fails it being a miss, and each value against its type), its verify gives what its check
  ended with and its lower its leaves, and none of them, nor its inline, checks or lowers anything. Every module a compile
  lowers keeps it beside its entry (`keepsChecked`), one compiled anew included, a compile with an empty cache keeping every
  module's, so the next compile in which a module that names it changes restores it rather than checking and lowering it again.
  Its inline takes the parts (`CheckedParts`: what it shares of its home, and a copy of its tree), and its `keep` task, once its
  emit gave its home to the link, makes the state of them, hashes and writes it, off the link's path: the compile joins every
  keep before it trims, delivers, exits or answers (the task `kept`). A compile that is done again (below) keeps none that it knows of,
  since a module whose entry the order found has a key made of the summaries it took; the compile done again keeps them. Its values are stored by the functions `tools/gen/cache` generates from
  the types' own declarations (`cache_gen.maxon`, over `table.CacheWriter` and `CacheReader`: each integer in the bytes its
  range takes, a string as its place in the entry's table of strings, a map as its slots' states, its counts and its occupied
  entries; an array, or a map's entries, of values that each take the same bytes (integers, flags, enums and records of only
  those) is one block that its load finds room for once and reads each value of at its place, `cacheLoadAt`, every field
  still checked against its type's range, into an array made with room for them all),
  and loaded as the same frozen values the stages publish. A handle names a module by its place, and a node of another
  module by its place in that module's tree, which an edit of a body that module's summary does not show moves, so the key
  adds to the module's key the paths of the modules before the compiled ones, the place and path of the module and of each
  module it reaches, which are its slot's with the module's slot, and the source digest of each compiled module it reaches
  (`checkedNameOf`): a state is read back only where
  every place it holds and every source it reached are the same, and it is never relocated or checked after it is read;
  adding or removing a module moves the places after it, and a module whose layout moved, or one of whose reached modules'
  source changed, runs its check again. Two fields are no
  part of the state, as their values are no function of the key: a slot's index of shapes and what it imported, which also
  hold the shapes of the slots its tasks waited on as that compile made them; the loaded slot indexes the shapes of the
  segments it restored (`ast.indexOwnShapes`). A tree's text is the module's source, which its parse read. Any other module's emit computes its key once
  the modules it names have their summaries, and links the entry if there is one, or emits and writes one. A module whose stages
  found an error never gets one, and every stage that can report an error, before the bodies, always runs.
- **Speculation.** A module whose source changed has no entry, so the modules that name it could not know their keys before its
  lower. The order takes for its summary the one it made the last time its shown text and the summaries of the modules it names
  were what they are (`unitNameOf` of `UnitKeyKind.speculation`, a `summary` record each lower puts), so they find their entries at once; if its
  lower then makes another summary (the IR of a leaf or a fact changed), the compile links nothing and is done again without
  speculating (`doneAgain`, which `finishCompile` reads, and `compileFrom` for the compiles of the test and spec runners), as it
  is when an entry fails its digest at its first use (above),
  and its output is that second compile's. A summary is taken only where the keys of a module that names it are made of it
  (`dropUntaken`): the summary of a module that no module of the compile names, as the program's own, is read by none, so its
  lower making another has nothing done again.
- **Correctness.** A unit is a function of its key, and the link lays the units out in module order whatever made them, so a
  cached build's executable and diagnostics are byte for byte an uncached build's, at any number of workers and with
  `--reverse-modules`, and the entries a build writes are the same under every hash seed of the compiler and every worker
  count but for the stamp of the library's names index (`build-under-three-hash-seeds-and-at-one-worker-writes-the-same-cache-entries`). `--verify-cache` checks every module and holds the unit and the summary it makes to the entry under its key,
  and the checked state it makes, its basis's digest included, to the one under its checked key, byte for byte, an internal
  error naming the module where they differ. `tools/gate/cachetest`, the gate's cache step, holds builds of edits and of
  both tiers (the compiler's and a program's) on one cache to the uncached builds and to `--verify-cache`.

What an edit costs (`build maxon-bin`, best of three, 16 cores): with an empty cache 1.9 s; nothing changed 0.38 s (the front of every
module and the runtime, and the link); a body edited in `diag`, which every module names, 0.39 s; a body in `check` 1.35 s, as
`check`'s check and lower need those of `ast`, `diag` and `table` again; an export added to `diag` 1.83 s, everything. `test
maxon-bin/ir` takes 1.1 s with an empty cache and 0.34 s warm. The language server does not read this cache: it keeps the
checked state of its projects in memory (see "The language server").

## The language server

`maxon lsp` serves the Language Server Protocol on standard input and output. What a client sees of it is in
CLI_REFERENCE.md ("The language server"); this is how it is built. The server is `maxon-bin/lsp/` over `maxon-bin/jsonrpc/`,
and the compiler's side of it, which the server asks for a check, is `driver/serve.maxon` over the checked-state store
`driver/store.maxon`; `lsp` is below `driver` in the layers: it asks for an `lsp.Compiler`, which `driver` implements.

- **Transport.** Messages are JSON-RPC 2.0 under the Content-Length framing of the library
  (`stdlib/system/stream/contentLengthFrame.maxon`). The client's frames are read on a green thread of their own
  (`jsonrpc.ClientInput`, which `mcp` also reads its lines through via `ClientInput.forward` and `jsonrpc.ClientInbox`), because a read of standard input blocks the thread that makes it, and the session's own strand, whose
  coroutines run the checks and read the children's pipes, asks for the next frame and awaits the reply. A position is a
  line and a UTF-16 offset, as the protocol counts, and the text a document is synchronised as is the whole of it.
- **One registry.** Every method the server answers is one entry of a `jsonrpc.Registry`, with its kind, the capability it
  advertises and its handler, and that one table makes both the capabilities of the `initialize` answer and the dispatcher,
  so no method is answered that is not advertised, nor advertised that is not answered. A request for a method that is not
  in it is answered with the error `Method not found - <method>` (-32601), and a notification of one is dropped.
- **A check is the compile `maxon check` runs.** The server never makes diagnostics of its own: a check compiles the project
  as `maxon check` does, over `project.SourceFiles` that say where each file's text is read from (`whole`: every file from
  memory; `overDisk`: the open documents' texts over the disk's; `disk`: the disk alone), so the diagnostics are `maxon check`'s
  for the same texts. A run of the store uses no build cache.
- **The store keeps what a check found.** Each module of the project is *fresh* when its reach part (the path, the index and the
  source digest of the module and of every module it reaches) is the one it was checked under, and its check ran whole. The
  next check compiles a `ast.CompiledSet` of the fresh modules, whose tasks give what each found when it last ran
  (`KeptChecks`) instead of running again, and it holds each kept module's order part (`CheckInputs.orderPart`: what the
  modules before it in the order made of it) to the one it was checked under. Whether a module is broken or reaches a broken one
  is part of that (`refusedModules`, see "Errors"), so a syntax error, or its mend, changes the order part of only the modules
  that reach the module it is in, and every other module is kept. A kept module must also write none of the names that a
  compiled one gives otherwise than when the module was checked (`ast.RenamedNames`): a declaration may take a name from another
  module that its writer never came to name, so reach does not tell. Where either fails, the compile ends at that
  order and the store checks once more with those modules, and every module that reaches them, compiled too: a re-check is
  one compile, or two. A module's tables are indexed by `NodeID`, which depends only on its text, so a kept module's results
  stay valid beside a compiled neighbour's. The modules that a check of a library it judges whole adds for the uses it reads
  (`stageDiscovered`: the files of tests, the staged spec cases and the staged tests of the library) are kept as any module is, and the spec files are listed
  through the same record of the disk as the modules' files, so a spec file added since a check makes the project due.
- **A check only waits on the session's strand.** A check is a coroutine of the session's strand that coordinates it
  (`CheckStore.check`): its file work and its compile's preparation run in a service of the store spawned for the check
  (`StoreWork`), its compile in the compile's services, and the coroutine waits for each. The load is a step machine of that service (`loadStep`): its first
  step discovers the project and lists the root's directories, each later step reads one module's stamps and source, and the
  last gives the coordinator the loaded project and what the compile keeps; the coordinator tests the check's stop before
  each step, and takes the load's state back (`release`) where the stop was asked for. What the store keeps of a whole check
  (`conclude`), and whether a file it read has moved since (`readFilesMoved`), are messages of such a service too. So a
  project's check holds up neither a request on another project nor that project's check. Every check starts through one door
(`startCheck`), which takes the texts it reads; completion's check of a copy of the buffer starts there too, its end is
neither published nor kept, and the request is answered when the loop takes that end, or with `-32801` when a change stopped it. A file no document holds has its diagnostics placed in the
text the check read of it, never in its bytes on disk now. The server's tests hold a
  project's check at each step of its load with `MAXON_LSP_GATES` (CLI_REFERENCE.md, "Environment Variables"), which
  `loadStep` reads first.
- **A snapshot is frozen.** What a check leaves is a `Snapshot`: the project with each module's tree, resolution and typing, the
  diagnostics, placed and in their order, and the modules compiled again. Every request is answered from the last
  whole check's snapshot, so a request reads one version of the texts whatever check runs next. A change to a project while
  its check runs supersedes it: the check is stopped (its `StopRequest`), what it found is dropped and the project is checked
  again, so a stale diagnostic is never published.
- **Hover reads what the check recorded.** A request names a node of the snapshot, and the answer is made from that module's
  `Resolution` and `Typing` and the sealed type and function tables (`hover.maxon`); the server keeps no index of its own. What
  the ownership pass held of the value at a read is `Typing.flowNotes`, which a kept module carries with the rest of its typing.
  Why a function may wait is `check.partyWhyOf`, worded by `check.partyWaitText`, the text of E3210. The calls that pass a
  `let` parameter its argument are found by walking every module's `calls` at the request. The capability of a value is one
  classification (`capabilityOfLocal`, `capabilityOfValue`), read from the type, the `LocalEntry` and the form of the
  expression: `mutable` only where that makes it certain, and `any` otherwise.
- **The session loop owns every wait.** A request that needs a check, or whose document is not yet placed (its project file's
  first run), is parked. After every event the loop answers each parked request again, in the order they were parked: with
  `-32801` (ContentModified) where its document changed or closed meanwhile, and otherwise with the answer, or parked again
  where its project is still not settled. `maxon/listProjects` parks until every document is placed and every held project is
  settled. At the session's end each parked request is answered `-32800`.
- **Project files run in the session.** A trusted workspace's project file is run, target by target, as `maxon test` runs it,
  its program's streams captured and its run stoppable (`projectfile.runProgram`, `sourcesStep`), through
  `lsp.Resolver` (`LspResolver` in `driver/serve.maxon`), and the source root each target describes is a project of the
  session. The roster that names the targets is read off the tokens its runs compile, with no run (`projectfile.rosterOf`), so a refusal
  is placed at the name of its target. A project file is checked before its targets run, and no target runs if that check
  finds errors: the run waits for that check as a state of the session loop, and its roster is read when the check is found
  current. A change of trust asks the runs to stop without waiting for them. The files a run rests on are entries of the session's disk record: their readings before the run (`RunBaseline`),
after it and whether one moved are read in the record's service (`DiskRecords`), never on the session's strand. The build of a target's runner is `buildPath`'s, whose blocking work runs in its service (`BuildWork`) while
  the run's coroutine waits, so a slow build holds up no other project; the run's stop ends a build its gate holds
  (`BuildHold`), which the server's tests hold with a file named as the project file's last element followed by `.build` in
  the directory `MAXON_LSP_GATES` names.
- **A request whose answer is made outside the session's state is answered later.** `maxon/generateIR` is the one such request:
  its handler places the file the request names as a document there would be placed (`Session.placementOfFile`), parks the
  request while that file's project file has no settled run, and answers `jsonrpc.Reply.deferred` and begins a generate beside the
  session, with the settings of the root it placed the file in, through `lsp.Generator`
  (`LspGenerator` in `driver/serve.maxon`), whose whole compile is one message of a build's service (`BuildWork.generateIr`);
  the session takes in its end (`SessionEvent.generated`) and writes the response by the request's id, so the answer may come
  after those of later requests. A generate's gate is the generated file's last element followed by `.build`, and the
  generate's stop ends it while its gate holds it. At the session's end every generate is stopped and answered, one stopped
  before its compile with `requestCancelled`. A request that needs its own project's check is not such a request: the
  session loop parks it.
- **A checkout is served by its own build.** A session of a server that is not the checkout's own passes the session to the
  `maxon lsp --relayed` of the compiler built in a trusted checkout (`relay.maxon`), replaying what it must know, so a
  change to the compiler is seen in the editor by the next build of it. Which compiler that is, and the wait while one is
  being written into the slot, are the `checkout` module's. A session is routed once, by its `initialize` (`SessionRoute`):
  the relay and the session's answer to `maxon/compiler` both read that route, and a later change of trust routes it again in
  neither.
- **Tests.** `tests/servers/lsp/` is a module of the project `tests/servers/`, whose tests start the compiler under test as the
  server and speak the protocol to it (`maxon test tests/servers`, the gate's step `server tests`). What a server's cases share
  and that names nothing of the language server (spawning the compiler, staging a project outside the checkout, the facts of
  the repository) is the module `harness`; the protocol client and the relay's fake slot compiler are the module `lsp`'s. The
  compiler a test starts is the one that runs
  the tests: `maxon test` names the run's copy of its own executable (`checkout.compilerOfRun`) to each test process in `MAXON_TEST_COMPILER`, which the library's
  `TestCompiler` reads, so the step runs on every CI host, arm64 Linux included, with no compiler built beside it.
- **Loading.** `maxon/projectLoading` has one owner (`Loads` in `workspace.maxon`, announced from `Session.announceLoads`),
  which sends `false` for each load that ended and then `true` for each that began, so that a project file's run and the
  first check of the project it describes are one bracket on the project file's directory.

## Debug info

The debugger is commands of the compiler, as maxon's is (`maxon debug`): it reads a sidecar that the build writes
beside the executable, maxon's `.mxdbg` format, and drives the unmodified executable from outside. What is here is its first
part: the source positions carried from the lowering to the machine code, the sidecar with its line table, its types and
where each local is, `debug --symbolize` and `--dump-info`, which read it, and the debugger's batch mode on x64 Windows, x64 and arm64 Linux and arm64 macOS.
Target facts both the code generator and the debugger read live in `target`, generated from targets.tsv and abi.tsv where a
table owns them; `debugger` never names `backend`, which keeps its inline off the build's critical path.

- **Unless `--no-debug-info`.** `build`, `run` and `test` write `<out>.mxdbg` (`foo.exe.mxdbg`, maxon's name) and an executable byte for
  byte the one a `--no-debug-info` build makes: every input of the sidecar is an observation of code already laid out, and
  nothing of it reaches the code, the data or the headers. A `--no-debug-info` build keeps no position anywhere: the columns
  below stay empty, a pass that makes or lays out instructions tests a flag of the function that is always false, and a
  cold build of `maxon-bin` takes about 4.2 s, against about 4.9 s and a sidecar of 31 MB where the sidecar is written (best of nine in three interleaved rounds). A build that writes it uses the build cache, whose units then carry their rows, frames, locals and types ("Build cache"), under keys of its own: a warm build of `maxon-bin` takes about 1.1 s, against about 0.75 s with `--no-debug-info`, and its sidecar is the cold build's byte for byte.
- **Spans in the IR.** The lowering gives every instruction the span of the statement it lowers (`positionAt` in
  `lowerStmt`), and the code of no statement (the parameters taken, the return at the end) the declaration's, through the
  builder's `pos`, which `Builder.emit`, the one place instructions are made, writes into the column. A span is one word
  (`ir.ownSpan`): the offset in its module's text and its origin, an index into the function's origins (`IrFunction.origins`),
  each a module and an inline site, 0 for the function's own body, so neither the modules nor the sites have a count a span
  cannot name. The code unit and the description of the link number their own origins the same way. The passes carry the
  column where they lay instructions out again (`ir.keepSpan`, `ir.takeSpans`): SSA construction, whose zeros of slots have
  no span; the fold, whose rewrites keep the slot and whose instructions put before another take that one's span; the
  expansion of the primitives, whose operations and trap block take the call's; leaf inlining; and the `opt.Editor` that
  rotation, code motion and elimination share, where an instruction put in place of another takes its span and one appended
  to a block takes the span of what it moves or copies. So **hoisted code keeps its own line**, a **merged** one (CSE) keeps
  the line of the one that stays, which dominates it, and a rotated test is the header's line, as maxon's observing emitter
  reports them; `--verify-ir` holds the column to the instructions' count.
- **Inline sites.** Leaf inlining makes the copy of a callee a site of the caller (`ir.inlineInto`): the callee and the
  span of the call, whose origin's site is the site the call is in. The copy's instructions keep the callee's spans, its
  origins appended to the caller's with their sites moved after it, so nested copies keep their chain, maxon's inline-site table: a row in a copy names the callee's line, and the
  site says where it was called from.
- **Spans in the machine IR.** Selection gives what it writes for an IR instruction that instruction's span
  (`MirFunction.pos`, written by `MirFunction.emit`), and the passes after it carry the column as they lay the instructions out
  again (`keepSpan`, `padSpans`): the classes' legalization, the dead code removal, the layout, block parameters in memory,
  spilling's edits and the rewrite out of SSA. What allocation adds (a spill, a reload, a copy, the parallel copy of an edge)
  has no span, so it is the code of the statement around it, maxon's rule: in a block that no code falls into, the code of the
  block's first span, or in a block with none, such as the copies on an edge, of the statement whose branch enters it.
- **Rows.** The encoders note a row where the span of the code changes (`CodeUnit.noteSpan`); the function's first row is at
  its start, so its prologue is its first statement's code. The link places each unit's rows with its live sections
  (`describeLines`), and the sidecar writer places each span in its file by the module's line starts (`sidecarBytes`). A row
  whose span is not its own code's but that of the statement whose branch enters it (the copies of an edge, or code after a
  jump table with no span) continues that statement (`CodeUnit.lineContinues`) and is no line entry, so a breakpoint on the
  line stops once each time control passes it.
- **Names in the IR.** A build that writes debug info gives a function the list of the locals and parameters of its source,
  in the one debug list that holds its inline sites too (`IrFunction.debug`, `maxon-bin/ir/bindings.maxon`), so a build without
  it makes nothing more per function: each one's name and type as the instance has it, and what holds it as the
  passes go. Lowering names the slot of each local and the place of each parameter; SSA construction names each register a
  store to a promoted slot gives it and each block parameter it places for one, and renumbers the slot of each that stays in the
  frame (each run of it, as later passes make slots and run it again); the
  fold, CSE and copy elision rename those registers with the instructions that read them. When `BoxSlots`
  (`maxon-bin/opt/boxes.maxon`) or `FrameAreas` (`maxon-bin/opt/frameareas.maxon`) splits an aggregate into per-field slots on
  a function with `f.keepsSpans`, `SplitDebug` (`opt/splitdebug.maxon`) mints one piece `debugLocal` per distinct byte offset
  (`DebugEntry.piece`, with `ir.noPiece` for a whole local) for each local bound to a promoted class, tracks the reaching
  promoted class over blocks and edges, replaces the whole-local `debugValue` with `debugEnd` and piece `debugValue` entries
  carrying a transient `slot`, emits piece updates on field stores, moves and drops, and watches block entries for block
  parameters. In the SSA construction that follows (`maxon-bin/opt/ssa.maxon`), `Ssa.slotValues` resolves each transient `slot`,
  and each definition of a variable declared with no value, directly from `cur` without calling `valueOf` (so debug info mints
  no instructions or registers, turning empty slots into `debugEnd`), and `Ssa.nameValues` defines watched pieces on placed
  block parameters. `ir.carryLocals` copies
  `DebugEntry.piece` into inlined copies, and `--verify-ir` checks piece alignment and that no `debugValue` leaves optimization
  with a transient `slot`. A register of a value that a
  pass removes names nothing, but for one made from constants alone: a pass that takes such an instruction out of the blocks
  keeps it where a definition names its register (`ir.keepConstants`, in `IrFunction.removedConstants`, which inlining
  carries with the callee's locals). In an inlined copy each of the callee's parameters holds the argument the call passes
  for it, whether the callee reads it or not. Selection makes the registers the virtual registers (a String's two, a parameter's the copy
  its prologue takes or its place on the stack), and the dead code removal follows the copies it propagates.
- **Locals** (`maxon-bin/backend/locals.maxon`) are read after allocation from what it decided, and change nothing of it.
  A local holds a value only where one of its definitions reaches: a definition (its declaration, an assignment, a
  parameter's entry) is anchored where the source puts it, as a place among its block's instructions that no pass moves
  with an instruction (`ir.AnchorMoves`), or on one edge of the block's terminator alone, named by its slot among the
  terminator's edges, which `ir.replaceTerm` renames whenever a pass rewrites a terminator and `--verify-ir` holds to an
  edge the terminator has. A lowered switch puts what its chain of tests defined on each lowered edge, exactly where only
  the paths that ran it take that edge and as an end of the value where some others do; a jump table's block takes it on
  every path. A definition holds up to the next one, an end of the value, or the end of its scope (`debugEnd`: where its
  block closes and where a `break`, `continue` or `return` leaves it; it ends the locals of its own body alone, the function
  or the inlined callee, so the code of a caller that runs inside a copy, the argument of a lazy parameter, ends none of the
  copy's). Where definitions that give different values meet,
  the local is optimized out rather than shown with an older value, and a value live before its local's definition, or
  after its scope ends, names no local there. Within that reach a
  value is in the register colouring gave it (or a window's) wherever it is live, from its definition to its last use or
  over a block it is live through, and in its spill slot where no register holds it and a reload or a restore of it is
  still ahead; a reload is the value it reloads, and a bracket has the value out of its register. A copy of a value into
  another virtual register of its class is the value too, wherever the copy is live, and so is the parameter of a block
  that one edge alone enters, which that edge passes the value to: each is defined once. A value whose last use
  is a copy into a fixed register is in that register after it, up to the last instruction that reads the register before
  one writes it: a call that takes it as an argument, or a return that gives it back, reads it at its own address. A
  parameter is defined at the function's entry: each word passed in a register is in that register from the prologue's
  start, through each block that one jump alone enters after it, up to the code that writes the register, or, where the
  function reads the word, past the prologue's copy of it out of that register, after which the copy's register holds it.
  Every word of a parameter is optimized out wherever no record of its name holds it: one whose value the prologue's jump
  passes to a block that other edges enter, in the register that block's parameter takes, is not its own at that block's
  start. A spill slot that more than one value is spilled to
  holds, at each reload, the value that the spills reaching it store. Where two values of one local are live, it is the
  one defined last. A slot that stays in the frame holds its local over the reach of its definitions, and on x64 a
  parameter on the stack holds it from the frame setup's end to the function's; arm64 loads a parameter on the
  stack in its prologue, and its place there holds it from the frame setup's end up to past that load, or, where the
  function never reads it, as far as an argument register would. A local that is nowhere is optimized out over the whole function.
  A register made from constants alone is known wherever a definition giving it reaches (`ir.constantDefinitions`): a `Const`,
  but a String register's, which is what a read of an empty slot gives; a `Datum`; a `Str` or a `StrNiche`, the two words of a
  String; and the `TagWord` of a case with no payload, whose word is its key. Where a definition of a local gives such a
  register, each word of the local is that constant wherever it has a record, and over the reach of its definitions where it
  has none and no other local has its name: a `constant`, its value in the record's figure where it fits it and else in two
  constant words, or a `folded aggregate`, the words of the datum's box, only where every word is free of addresses
  (`plainBits`). The first word of a String literal whose words do not hold its bytes, and which is not empty, is the address
  the link gives, which only a register or a slot holds; its second word is a constant all the same. The constant words are the
  unit's (`CodeUnit.debugConstWords`), which the link copies to the executable's and the locals' figures with them
  (`keptWords`). A local of a constant type (`const(7)`, a float literal's) is its type's value, by the same rules, wherever it
  would be optimized out and no other local of its name holds there (`foldConstantTypes`, as its unit closes its types). A
  split-aggregate piece binding (`DebugLocal.piece != ir.noPiece`) emits
  uniform 64-bit word records (a two-word String piece at offset `off` emits its first word at `off` and its second word at
  `off + 8`, both without the `secondWord` flag), runs constant and datum folding for unplaced pieces so constant-folded fields
  are captured, and suppresses the whole-local `optimizedOut` record whenever any record of that `(body, name)` is placed. The encoder
  notes where each
  instruction's code starts, and where two instructions are written as one (an `ldp` or `stp`, a `lea`, a branch over a
  jump) puts the second where that one ends, so a record that starts or stops between them does so there. The link
  places each unit's records with its live sections (`describeLines`), with each function's frame: its size below the
  caller's stack pointer, its parameters, and where its prologue ends (`prologueEndOf`): at the end of its frame setup, before
  the copies of its parameters out of their argument registers, where each parameter is still where its caller passed it,
  since a copy may write over the register of a parameter the function never reads; where the frame setup is the entry's
  last code, at the jump to the body, or where the layout leaves that jump out, at the body's first instruction, past the
  padding before a loop's head. Where the jump left
  out writes no code and the entry would fall into a block that another branch enters too, such as a loop's head, a nop
  ends the entry (`BlockLayout.entryMark`) and the prologue ends at it, so the address is one only a call runs, once per
  call, on every target. A breakpoint on the function, which stands there, finds every parameter described, and the debug
  info step holds every parameter word of the compiler's own build, and of its params program on every target, to a record
  there, a word passed on the stack among them, which a record that it is optimized out from the function's entry names as
  a parameter; on arm64 it checks that no branch of the params program's loop goes to that address, and on x64-windows that a
  breakpoint on the loop's function stops once. The code after a jump table opens a row of its own (`CodeUnit.noteTableEnd`).
- **Types** (`maxon-bin/backend/debugtypes.maxon`, maxon's `MxdbgTypeTable`) are every type a local has, closed over their
  fields, cases and elements, numbered in the order of their names. Each unit closes the types of its locals at its emit, while
  its module's tables hold every type its code names (`closeUnitTypes`), into plain records under their debug keys
  (`ast.debugTypeKeyIn`): the link name, which fixes a value's layout, with what tells apart the types the debug info names
  apart under one link name, a function type's brand and capture mark and an interface's module and type arguments. The link
  merges the units' records by those keys (`DebugTypeMerge`), and two that differ under one key stop the build with an
  internal error. A value is a word and a String two in place (`stringValueBytes`,
  kind `string`, no fields: a reader takes its words by the layout's constants), a record, a union held in a box and an array the address of a box (`struct` with its fields at their
  offsets, `union` with a field per case at its case index typed by its payload, `array` with its element type), a union held as a word
  that word (`unionWord`, its cases without a payload at the word that stands for each: the case index, or the niche), a union
  held as its payload's String words those words (`unionString`, minimaxon's, its cases at their case indexes, which a reader
  tells apart by the String niche), a union held as a tagged word that word (`unionTagged`, minimaxon's, each case at its key, the
  low bits of the word, as its offset: a reader reads the payload of a case that carries one from the word less its key), an enum
  its case index (its cases' offsets), an integer alias 8 bytes and signed when its range is, a bool one byte. **The layout
  table is the source of how every holder keeps a value, for the code generator and for the debug info alike**: the type
  table asks `ir.holding` (`maxon-bin/ir/layouts.maxon`) for a value of a type in a holder (`ir.Holder`: a variable, a field, an
  element, a payload, a capture) and matches on every `ir.Holding` it answers (a word, a String's two words, the address of
  a box, the address of the words of a record held in place, the words of one inline among the holder's, a packed byte), with
  no default arm, so a new way of holding fails the build of the debug info until it is described. Offsets and sizes come
  from the table's own functions (`ir.recordFieldOffset`, `ir.recordBoxBytes`, `ir.caseBoxBytes`, `ir.holdingBytes`). A
  record held in place inline (a field of an in-place record type, an element of an array of them) has an entry of its own
  beside the struct's, kind `inPlaceStruct` (shown as `Struct`, and `(in place)` in the dump): its fields are the bytes at its
  place, where a struct's place holds the address of its box, which is what a variable of it holds as well. An array's size is
  its elements' stride in its buffer (`ir.holdingBytes` of how the buffer holds an element: a word, a String's two words, the
  words of a record held in place, one byte for a packed byte or small enum). A local is `indirect` when `ir.holding` says a
  variable of its type holds an address, and `byRef` (minimaxon's flag) when it is a parameter taken by `mutates` or `sets`,
  whose location holds the address of the caller's place that holds the value.
- **The sidecar** has maxon's layout (`maxon-bin/mxdbg/format.maxon`), format version 15: a 160-byte header (the target, the
  build id, the root as an absolute path whatever its spelling on the command line, the image base, the compiler), the files (each named by `mxdbg.MxdbgSourcePlaces.recordedName` and read back by its
  `sourcePath`, one pair over `mxdbg.rootDirectory`: a file of a tier of the library by the tier's directory and its path below it,
  `runtime/<file>`, `stdlib/<path>` or `scriptlib/<path>` as maxon names them, read from that tier of the compiler that reads the
  sidecar; a file of the program by its path, `/` between its names, from the directory of the root, which is the root itself or,
  for a root that is one `.maxon` or `.maxtest` file, the directory that holds it; a file of a staged copy by the file it was copied
  from; and any other by its absolute path), the functions with their code ranges, frames, windows of rows and of
  locals, origin (`authored`, `library`, `runtime`, `synthesized`) and display name (the name every surface shows a user for it: its link name, and for a test its module and its declaration, `export::test 'zero is zero'`, since the symbol its prose compiles to cannot be read back; a reader identifies a function by its link name and names it by this; an inline site holds its callee's display name), the line table (20-byte rows with the `statement`,
  `coverage`, `line-entry` and `call-entry` flags: where an inline site's copy begins, before the row of the body there, each
  site that begins at that offset has a `call-entry` row at the place of its call, outermost first, one in no file and on line
  0 for a call with no place, and the writer holds each to the start of an inline range; `--dump-info` tags them `call-entry`),
  the types and their fields, the locals (40-byte records with `MxdbgLocalPieceOffset`: a register by its number in the target's register file, a slot by its
  displacement from the frame pointer, `indirect` for the address of a box, a constant by its value or, with the flag
  `constantWords` (8, minimaxon's), by its first constant word, a folded aggregate by its first constant word, and
  `MxdbgWholeLocal` for a whole local or the 8-byte-aligned byte offset of one 64-bit word of a split aggregate—including a
  split String field's two words at `off` and `off + 8`, with none of `indirect`, `secondWord` or `byRef` set), the inline
  sites and the disjoint code ranges under each, the constant words (4 bytes each, a value's bytes as its box or its word
  lays them out, a word's low half first), the coverage points of a `--coverage` build (one 36-byte record each, in the order
  of the `.mxcov` counters: the code offset of the first live row that carries its span, or 0 when none does, its file, line
  and column, its branch's line and column, its owner's name, and flags for its kind and for Eliminated; a row of the line
  table whose span is a point's has the `coverage` flag; see "Coverage"), the globals and the layout figures: `ImageTextRva` and `ImageTextBytes`, and the
  figures of the runtime's records that a debugger reads, each `const` row of `maxon-bin/backend/abi.tsv` whose files name
  `debugger`, under the row's name and in bytes (`mxdbg.contractFigures`, generated): a debugger reads them by name
  (`MxdbgReader.figureCountNamed`) from the sidecar of the program it debugs and never from its own build, so it reads the
  layout of the runtime that program was built with (see "Green threads"). The
  globals are the runtime's words a debugger reads, the `readable` rows of `maxon-bin/ir/runtime_entries.tsv`
  (`ir.rtReadables`: `g.mainContext`, through which the scheduler is found, `g.tlsSlot`, `g.tlsOffset`, `g.processStart`,
  `g.pinDepth`, `g.exitCode` and `g.exitSet`), each with where the link put it from the image's base and its bytes: one the
  target's stub and start data do not define has no record, nor does one no live code refers to, which the link leaves
  out of the image (`describeGlobals`); a reader finds one by its name (`MxdbgReader.globalNamed`). The build id is the
  first eight bytes of the SHA-256 of the code, maxon's, which `debug` takes again of the executable's code (in a PE image
  the section at `ImageTextRva`, in an ELF or Mach-O image the file at that offset) and refuses a sidecar of another build.
  "Where it differs from Maxon" lists what v1 leaves empty.
- **`debug --dump-info`** prints the sections as maxon's does: each function with its frame, `  as <display name>` where that is not its link name, and its locals (a register by
  its name, a slot as `[rbp-0x18]` or `[x29+0x20]`, an indirect value marked `*`, a String's second word as such, a
  constant as `constant 7`, and with the constant words that hold it, `words [first, end) = ...`, one past its figure and a
  folded aggregate, its window as many words as its type's bytes, and a split piece marked `+<hex>` before any inline-site mark by `localLine`), the types with their fields, the line table (`lines`, with each row's code offset; `statements`, the same rows without it), the constant words
  (`consts`, each `[i] word=<n>`) and the globals (`globals`, each `[i] <name>  imageOffset=0x<hex>  slotBytes=<n>`). A spec test with `<!-- DebugInfo -->` is built with debug info and its sidecar walked as
  maxon's runner walks it: it loads, names some type, and gives the functions windows of locals with no gap or overlap.
- **`debug --symbolize`** takes code offsets, the `image=0x<offset>` of a sampler that counts from the image's start (macOS's
  `sample` prints `load address ... + 0x720`, and the code starts after the Mach-O header, 0x400 in: the sidecar records where),
  or the `rip=0x<address> diag_base=0x<address>` of a fault line, pasted as the line prints them (every `rip=` of the call
  less its one `diag_base=`, the runtime address of the code's start, which the linker's `rt.codeStart` names: macOS slides
  every image, and a PE with `DYNAMIC_BASE` may be moved, so the sidecar's image base says nothing of where a fault was; a
  `rip=` with no `diag_base=`, a `diag_base=` with no `rip=`, two `diag_base=` and a `rip=` below its base are refused,
  exit 1) and prints maxon's line
  for each, `0x1290  main.maxon:6:2  (in export::down)`, the function by its display name, and under it each inlined call the code is in, innermost first,
  `  inlined export::square called at main.maxon:12:3`.
- **The debugger** (`maxon-bin/debugger`) drives an executable that a build without `--no-debug-info` made
  from outside it, on x64 Windows, x64 and arm64 Linux and arm64 macOS: `debug --batch --commands=<cmd;cmd;...|@file|-> [--stop-timeout=<seconds>] [--env=NAME=VALUE]... [--cwd=<dir>] <exe> [-- <args>...]`
  launches the program under the debug port (the library's `DebugPort`) from a green thread pinned to its machine, parks it at its image's
  entry, the first instruction of its own, before any of its code runs (at the loader's stop, wherever the system makes it, the
  engine plants a trap at the entry, runs the program to it and lifts it), answers the commands in order with one JSON object per line, maxon's events
  (`breakpoint`, `stop`, `backtrace`, `locals`, `value`, `exit`, `crash`, `timeout`, `error`, with maxon's keys and their order,
  and `help`, `{"event":"help","commands":[...]}`), and ends the program with the session. The program starts as a
  `ProgramLaunch` says (`launch.maxon`): the debugger's environment with the `--env=` additions on top, where `environmentOf` is
  the one place that they meet the debug stream's variable (an addition naming it is refused), and in the `--cwd=` directory;
  a relative executable is read against the debugger's own working directory. The commands are the `;`-separated
  words, the lines of `@file`, or with `-` the lines of standard input (a blank line is skipped, and the end of the input ends
  the session). The launch and each command's events are followed by `{"event":"ready","state":"parked|stopped|running|ended"}`,
  the state of the program, which tells a reader that the next command may be sent; `quit` writes no event and no `ready`.
  Every front end is one session driver over one command interpreter: a command line is parsed once into a `DebugCommand`
  (`parseCommand`; `commandLine` writes it back) and `DebugSession.perform` is the only place that answers one. `runSession` drives a front end (`SessionFront`): `maxon debug`'s batch and conversation (`FrontEnd`), or a client (`SessionClient`), which hands the session its asks (`SessionAsk`) and is handed their replies, the program's output and how each motion settled; `maxon dap` is a client, turning each request into asks and their replies into the protocol's responses and events. The program
  is the debugger's traced child, started by `StreamingSubprocess.spawnTraceable(..., traced: true)` (a profile's launch starts the same child with `traced: false`): the debug port
  (`DebugPort`, whose table of held threads lets every thread the host held go when the host is dropped) owns its stops, its end and its exit code, and the `StreamingSubprocess` owns its process handle, its pipe and
  its job (`WindowsHost.abandon` ends the tree only after the program's exit or the stop budget, and releases the child
  exactly once). A batch session starts it with the null device as standard input, a pipe as standard output and standard
  error a duplicate of that pipe (`StreamingErrorOutput.ontoOutput`: one handle, so the order written is the order read); a
  conversation starts it with all three the debugger's own. `WindowsHost` holds the `ChildPump` of the pipe (lines capped at
  64 KiB, a longer one handed out in pieces) and is its one turner: it turns it between the 5 ms slices of every wait for a
  debug event, in every idle turn and in each take of the output, taking at most 64 KiB a turn so that a program that floods
  its output cannot hold the debugger out of the wait. The host prints nothing: its `OutputSink` (`host.maxon`) appends each
  line to a queue on the host face, and `DebugSession.takeOutput` is the only way out of it. A batch takes the queue after each slice of a command's motion, after each command and at the
  session's end and writes each line as an `output` event (`{"event":"output","text":"..."}`, a byte that starts no
  well-formed UTF-8 sequence as U+FFFD) ahead of that answer's events, so nothing is written between a `ready` and the next
  command; a conversation's queue stays empty. Windows holds every thread of a debugged program at each debug event until it
  is answered, so a session that waits for its next command from standard input reads it through `jsonrpc`'s `ClientInput`
  (`Framing.line`, asked by `askNext`: on a green thread of its own, a CR before the line feed dropped, a last line with no
  line feed delivered, a line of nothing but blanks skipped), and while it waits `DebugSession.awaitClient` advances the pending motion in 5 ms slices, each answering the host's own bookkeeping (a thread made or ended, a
  library loaded) and pumping the output into the queue, which past about 4 MiB stops turning until a front end takes it, so the program blocks on its pipe and nothing is lost (the drain at its exit and the wait for a detached program's end ignore that cap, the drain ending at the pipe's end, and the wait bounded in time); a stop or end it comes to is held and written at the head of the next command's answer, after the program's output and before that command's events. The engine holds the one motion that is pending (`PendingMotion`: a `RunTo` of every thread to the next stop, which `run`, `continue`, `finish` and `until` with a target begin, or a `Walk` of a line, which `step`, `next` and `until` begin), and `DebugEngine.advance` is the debugger's one wait on the program: a step of one instruction keeps the other threads held across its slices, plants its trap again only where one still stands, and is undone by `abandonStep` when a pause, a detach or the session's end cuts it off; `pause` asks the pending motion to settle at the pause, a run at the stop the break-in makes and a walk at its own thread's place. A batch or conversation command that begins a motion, or `pause`, advances it until it settles or `--stop-timeout` passes, which answers `timeout` and leaves the motion pending; another motion is refused while one is. When the program exits (`EXIT_PROCESS`) the host ends the child's tree if the session ended it, drains the
  pipe's end (`ChildPump.drainAndRelease`: when the program ends, also by itself, the session ends its process tree first (`ProgramChild.finish`), so a process it left running, which would hold the pipe open, is ended, and that end is the run's end, at which every read of the program's output returns; a `PumpEvent.held` is kept on the queue as a broken read is, `OutputSink.held`) and
  releases the child, so every `output` event comes before the `exit` event and the `ready` with state `ended`. A read of
  the pipe that breaks closes the pipe and is kept on the queue (`OutputSink.broken`); the session then writes `debug:
  reading the program's output failed: <reason>` to standard error, ends the program and exits 1. A read of standard input
  that fails (a line over 64 MiB) ends the session with `debug: <reason>` and exit 1. The session exits 0
  when it completed, the program's exit code being data of its `exit` event, and 1 when it ended with a motion pending (a
  motion that waits past `--stop-timeout`, 10 seconds by default, leaves it pending, and its settlement, a `pause`'s among
  them, clears that), saw a crash, failed to detach, outlived a detached program's bound, or could
  not start: its own steps, the program's creation, its loader's stop and the breakpoint at its entry at the launch and its exit at the end, wait up to 10 seconds whatever the stop timeout. A session runs on the hosts `debugger.hostChoice` serves, and it refuses every session on a compiler that
  runs on no host it serves (`debug: a debug session runs on x64-windows, x64-linux, arm64-linux and arm64-macos, and this compiler runs on <host target>`,
  exit 1), before the sidecar is read and after the arguments are checked; a file of tests (`.maxtest`) given as the executable
  is refused naming `maxon test <path>`, as `build` refuses one as the path to build.
  - **Commands**, maxon's names and aliases: `break` (`b`) and `clear` of `file.maxon:LINE` (`SourceFiles.filesNamed`: the
    file by its full path, compared as the host compares paths, or by its path from the program's root or an end of that after
    a separator; files that several such ends name are `ambiguous`), a bare `LINE` in the file of
    `main`, `*0x<offset>` or a function's name (its symbol, the symbol past its module such as `Pair.make`, its last name, or a
    prefix, the first that answers; several are `ambiguous` with the candidates, none `no-match`); a line arms its
    `line-entry` rows, past the prologue of a function whose first row it is, and a function the inliner copied into its
    callers every copy's start; code of the runtime or that the compiler synthesized is refused `inside-runtime-symbol`.
    Every refused breakpoint is a `breakpoint` event with `action` `refused` and a `reason`. An address outside the code is
    `out-of-text`; one that does not start an instruction is `not-an-instruction-start`, one in the jump table after an
    indexed jump `inside-jump-table`, and one whose instruction cannot be decoded `unclassified`, each with the
    `instructionStart` of the instruction it names
    (`{"event":"breakpoint","action":"refused",...,"offset":"0x4282","reason":"not-an-instruction-start","instructionStart":"0x4281"}`;
    a conversation prints `breakpoint at 0x4282 refused (not-an-instruction-start, the instruction at 0x4281)`). The
    lengths of the x64 instructions are decoded (`decode.maxon`) from the row of the line table at or before the address.
    `break <target> if <path> <op> <literal>` (split at the last ` if `, as a condition holds none) stops only at a hit where
    its condition holds (`condition.maxon`): the path a
    local or a dotted path of fields from one, as `print` names it, `<op>` one of `==`, `!=`, `<`, `<=`, `>` and `>=`, and
    the literal an integer (decimal, `0x` or `0b`, with an optional `-`), `true`, `false` or a character in single quotes
    (`'é'`, with `\n`, `\t`, `\\` and `\'`). The path is resolved against the sidecar's types when the breakpoint is set, with
    no frame (`resolvePath`, which `print` walks too), and its leaf must be an integer, a bool, a `Byte` or a `Character`:
    otherwise the breakpoint is refused at every offset, arming none, with `action` `condition-unsupported` (`no-such-local`,
    `no-such-field`, `steps-into-a-union-case`, `steps-into-an-array-element`, `not-comparable`) or `condition-invalid`
    (`literal-of-another-kind`, `literal-out-of-range`, a literal the leaf's size and sign cannot hold, and `not-ordered`, an
    ordering of a bool). A breakpoint has an owner (`BreakOwner`): the console, whose `break` and `clear` every command line
    (batch, the conversation and MCP) spells, or an editor, whose breakpoints DAP alone sets (`commandLine` refuses to spell
    one). Each owner keeps its own breakpoint, and its own condition, at an offset they share: the trap there is lifted only
    when no owner's breakpoint and no motion's purpose holds it, and a `clear` lifts its own owner's breakpoint alone. A
    condition at an offset where the same owner's breakpoint stands under another condition, or under none, is refused
    `condition-differs-at-a-shared-offset`, since it would drop the hits that one stops at; a `break` with no condition
    replaces that owner's. The `breakpoint` event names its condition last (`"condition":"wide == 3"`). At each hit every
    owner's condition is read in the stopped thread's frame: the program stops where any owner's breakpoint has no condition
    or a condition that holds, and where a value cannot be read (its local not live there, or its memory unreadable) it stops
    too, as gdb and Delve do; where every one fails it runs on. The stop names the breakpoints that fired (`StopReport.fired`),
    and a console breakpoint that fired on a condition it could not read writes `"condition":"unreadable"` after the `stop`'s
    reason.
    `run` (`r`) and `continue` (`c`) run to the next stop; `step` (`s`) and `next` (`n`) walk a line one instruction at a
    time, every other thread held, until control enters another line of the frame, `step` also stopping past the prologue
    of a function of the program's it calls and `next` running every call to its return; a step that returns from its
    frame stops where it lands in the program's code, or runs on when it lands in the runtime's. `finish` finishes the frame `frame` selected (frame 0 with none selected), as gdb's does: a function's own body runs to
    its physical frame's return (the return point with its stack pointer), refused in the outermost frame; an inlined body,
    which has no return of its own, is walked out of from the depth it is inlined at, until control leaves the body, the walk
    beginning, for a body inlined into an outer physical frame, in the phase that runs a call over, at the return into that
    frame. A motion clears the selection, and DAP's `stepOut`, which names a thread, selects frame 0 before its `finish`. A stop where inlined copies begin may hide their frames: it carries how many it hides (`hidden`), and
    shows the call line, in the frame of the caller, of the innermost copy it does not hide; the backtrace, `frame` numbering,
    `locals`, `print`, a condition's scope and a walk's start all go by the frames it shows. A breakpoint on a line hides the
    copies that its row's call begins (the fewest of those that fired), a function breakpoint, a pause and a fault none, and a
    walk that lands in its own frame hides the copies deeper than its start, one that lands in another frame every copy that
    begins there. `step` where frames are hidden shows the innermost of them without running the program, a stop of reason
    `step` (gdb's way into an inlined call), or, where that copy is the runtime's, runs over it as `next`; `next` and `until`
    walk from the depth the stop shows, so they run over a whole inlined call, and a walk out of an inlined body (`finish`)
    ends when the depth shown falls below its start. `until` (`u`) with no target walks as `next` does, but only a later line of the file it started in, at the
    inline depth it started at or out of it, ends the walk, so a loop's jump back to its head runs on (gdb's `until`). With a
    target, named as `break` names one, it runs the program until a thread reaches one of the target's places or the frame
    returns to the program's code, a stop of reason `step` (gdb's `advance`); a breakpoint met first, or standing on the
    place, answers as itself, and the places are lifted however the run ends, a timeout included. `pause` breaks into the
    running program (`DebugBreakProcess`, which starts a thread of the system's that traps outside the program's code) and
    stops in the first of the program's threads, in the order the host learned of them, that holds a frame of the program's
    own code (a thread in the system's code holds those that its system record walks on to: "Green threads" below); where none does, it stops in the first thread, and its `stop` carries `"location":"paused-in-no-program-code"`,
    from which `step`, `next`, `until` and `finish` are refused with that reason. A stop that comes before the break-in's
    trap answers the `pause` as itself, and the trap is passed by the run it comes in. `pause` of a stopped program is
    refused (`the program is already stopped`). A fault stops the program with a `stop` of reason `fault` whose `fault`
    names it as the program's own fault handler would (the host's `FaultClass`): the Windows host by the exception code,
    through the table the handler is written from (`target.windowsFaults`), and the macOS host by the handler's rule for a
    bad access (`target.isStackOverflow`), walking the paths to the guards of the faulting thread's stacks
    (`target.stackGuardPaths`) with the figures of the program's sidecar; a sidecar that lacks them is refused at the
    launch, naming the rebuild. `detach` writes back the byte of every trap, answers every event
    the system holds for the session (a running program is broken into first, so that a trap a thread took before its byte
    was written back is reported, and put back on that byte, ahead of the break-in), holds every thread from the last
    event on, and lets the program go (`DbgUiStopDebugging`) and then its threads, so that it runs on from where it stood,
    answering `{"event":"detached"}`. The state is then `detached`, and every command but `help`, `trace`
    and `quit` is refused; the end of the commands waits for the program's own end, writing its output and its `exit`
    event, for as many stop waits as a program let finish may make (64), past which its tree is ended and a `timeout` is
    written. A detach the system refuses answers `error`, and the state is `detach-failed`. `backtrace` (`bt`, `where`),
    `locals`, `print` (`p`) of a local or a dotted path of fields, `trace` (below), `help` (`?`, `commands`) and `quit` (`q`, `exit`). The
    commands are one table, the enum `CommandName`: a command's spelling, its
    aliases, the state of the program it needs, the argument it takes and whether that argument completes a function's
    name are each one match over it, which the parser walks and `help`, `commandLine` (the line a front end that builds
    commands sends, the MCP server's included) and the completion read. `debug --complete=<partial line> <exe>` reads the
    sidecar alone and prints the completions of the line (`completionsOf`, which gives each word with the bytes of the line it
    replaces, for a front end that splices it): the words of the commands for its first word, and after a command whose
    argument completes a function's name (`break`, `clear`, `until`) the functions a target names, by the spellings
    `functionTarget` matches whole (`targetSpellings`), of which the partial word starts one. A break target names no code
    of the runtime or that the compiler synthesized, neither a function's body nor an inlined copy of it (`isRuntimeSite`). A word that names no command answers `error`
    (`'<word>' is not a debugger command`); a
    command given an argument not of the shape it takes (none, a target, a target with a condition after `if`, a path, or a
    count of lines) answers `error` (`'<word>' takes <the shape>, and was given '<argument>'`) and runs nothing.
  - **Green threads.** `threads.maxon` reads the runtime's list of green threads through the contract the sidecar carries
    (`mxdbg/contract_gen.maxon`): an OS thread's green thread is the context its base, which the host gives, reaches by its route
    (`ContextRoute`): the slot that the base (its TEB on Windows, its TSD array on macOS) and `g.tlsOffset` place, the slot
    an x64 Linux thread's fs points at, or an arm64 Linux thread's tpidr_el0 itself; then the context's
    `contextGreenOffset`. `FrameWalk.frames` walks from a frame seed (pc, sp, fp, top), an OS thread's registers for a green thread
    it runs, and otherwise the record's switch record (sp at `switchSpOffset`, the return address there, fp at `switchRbpOffset`);
    `rt.asyncPreempt` keeps a frame record on every target, so a preempted thread's walk passes through it into its program
    frames; before the stub has its record (the sidecar's `asyncPreemptX64PrologueBytes` and `asyncPreemptArm64PrologueBytes`), and once
    arm64's has loaded the stopped code's frame pointer back (`asyncPreemptArm64EpilogueBytes`), the walk finds the stopped
    stack pointer by the stub's frame (`asyncPreemptX64FrameBytes`, `asyncPreemptArm64FrameBytes`) and the stopped code at the
    word below it, which the stop wrote. Past that prologue
    the frame below arm64's stub carries the stopped code's link register, which the stub saved `asyncPreemptArm64LinkBelowRecordBytes`
    below its frame record, so that a stopped leaf, which keeps its return in it, is walked to its caller. A frame in the signal
    trampoline `rt.sigreturn` goes on at the registers the kernel saved of the code the signal stopped, found by the system:
    on macOS the ucontext the trampoline was delivered, on Linux the `rt_sigframe` at the stack pointer, where the handler's
    return, which lands on the trampoline's first instruction (a return address at that instruction is a top frame, the
    trampoline's, never the function before it), has left it (the `linux*Sigframe`, `linux*Ucontext` and `linuxX64Fpstate`
    rows of `abi.tsv`); a signal delivered at the trampoline is walked through every delivery to the first code outside it,
    and where that code is in the system, to the frame the thread's system record holds. A selection (`gt <id>`) reads its thread's innermost program frame from that frame's fp, and a register local is
    `unavailable` (`in-register`) unless the frame is the top of a stopped OS thread. A hold writes `greenHeld` into the record
    and counts it in `schedHoldsOffset` ("Green threads" of the runtime); the engine lets every hold go (`liftHolds`) before a
    detach, a kill and the session's end. Every walk ends at its entry, `rt.entry` (the main thread), `rt.threadStart` (a
    worker) or `rt.greenStart` (a green thread's stack): on Windows the entry's frame record returns into the system and on
    arm64-macos into dyld, outside the image, where no frame is walked; on Linux the entry and a new thread, and on every system a
    green thread's stack, run their first frame with a frame pointer of 0, which no frame record returns from. A backtrace
    therefore shows the `rt.entry` and `rt.mainGreen` frames.
  - **The debug stream.** `--trace` runs the program with the debug stream on, as `maxon monitor` does ("The debug stream"
    in SUBSET.md): the session publishes the segment (`stream.maxon`, the one reader of the ring and decoder of the log
    family, the monitor's) and launches the program with `MAXON_DEBUGSTREAM` naming it, the debugger's own environment
    otherwise. It drains the ring wherever the host pumps the program's output, in each turn of an event wait, each idle turn
    and after each command, and at the program's end, so a running program never fills it: the producer drops the newest
    events of a full ring. The lines it decodes, the monitor's `[+SSSS.mmm] <event>` of the log family, go to a store of the
    latest 4096 (`TraceLines`, `traceLinesKept`), and `trace [n]` answers the latest `n`, 20 by default and at most the
    store's bound, oldest first, as `{"event":"trace","lines":[...],"dropped":<n>}`, the dropped count the ring's header's.
    A conversation prints the lines, `the debug stream holds no line yet` for none, and the dropped count where it is not 0.
    `trace` in a session started without `--trace` is refused `not-traced`. Whether the program writes the stream is decided
    before the launch, from its image, by the predicate the monitor uses (`traceNamesIn`): a build with `--debugstream` carries
    the table of its names in the entry unit's data, and the entry's first instruction takes its address (`lea rax,
    [rip+disp32]` on x64, `adrp` and `add` of one register on arm64, `keepDebugStreamNames`), which the image's headers place
    in the file (`image.maxon`). The table is found there and nowhere else, so a program whose own data holds the table's
    magic is no traced build. A program with no table is refused before its launch, naming
    `program-not-built-with-debugstream` and `maxon build --debugstream`, with exit 1.
  - **A conversation**, maxon's `DebugRepl`: `debug <exe>` without `--batch` launches the program the same way, its input, output and
    error the debugger's own, prints maxon's prompt `(maxon debug) ` and reads one command a line from standard input (through
    `jsonrpc`'s `ClientInput`, as a batch reads its own), answering each through the same session driver and interpreter in maxon's text (`DebugText`, `textLines`):
    `breakpoint set at locals.maxon:32 in export::named (1 site(s))`, `stopped (breakpoint) at ...` with the source around
    the line (`->` at the current one), frames as `  #0 export::named at locals.maxon:32`, locals and values as
    `name : Type = display` indented by their depth, `error: <message>` for a command that fails. A line of nothing but blanks
    is skipped with no new prompt. When the input ends, or after `quit` (which prints nothing itself), it prints a newline, clears every breakpoint and lets the program run to its
    end (64 stops at most, maxon's), printing what it still answers (`the program exited with code 0`), and exits as a batch
    does.
  - **Traps.** A breakpoint is int3 written over the code; resuming from one restores the byte, steps the thread with every
    other thread suspended and writes it again, and a stop of another thread at a trap meanwhile is put back on it for later.
    A call that a step runs over goes to a trap at its return address that holds only for the frame that returns there: the
    stack pointer the return leaves, so a recursive call, or another green thread through the same code, runs on; the green
    thread may return on another thread, which the step then follows.
  - **Frames** are unwound by the frame pointer: the top frame by the code of its function (`push rbp; mov rbp, rsp`, or
    the pushes of a leaf with no frame counted from its prologue or epilogue), the callers through rbp, each with the inline
    sites at its code as frames of their own, innermost first. The code that decoding and unwinding read is
    `DebugEngine.codeOf`'s: the program's bytes with the byte each breakpoint covers put back, so an int3 on a function's
    first byte or on a leaf's push or return does not change the answer. A stop carries the source around its line (two
    lines either side, read from the sidecar's root) and its backtrace.
  - **Values** are read by the sidecar's locals and types (`maxon-bin/debugger/values.maxon`): a local in a register of the stopped thread (an xmm register for a
    double) or a frame slot, one of a name with no record at the stop `not-live-here` and an optimized-out one
    `optimized-out`; a String from its two words, as `"text" (len=N)`; a record's box, or its words held in place, with its
    fields as children, an enum's case, a union's case with its payload, an array's count with its first 32 elements each
    at the array's stride, a double from its bits; a `byRef` parameter from the address its location holds. When a local has
    live piece records instead of a whole-local record, the debugger assembles a `SplitBox` (`Source.split`) from the live
    word pieces and reconstructs split records, nested in-place structs, two-word Strings, boxed unions, dotted paths and
    breakpoint conditions, reporting per-field unavailability (`optimized-out` for a dead or missing piece, `in-register` for
    a register piece in an outer or parked frame) without hiding the other fields.
- **Verified.** `--verify-ir` on a build with the flag holds every span of every function to the source of the function it is
  in, from its header's line to its end, and a span in an inline site to its callee's (`verifySpans`). The gate's
  `debug info` step builds programs on the four native targets with and without the flag, compares the executables, verifies the
  spans of `maxon-bin` and those programs, walks the sidecar of `maxon-bin`, holds every parameter word of `maxon-bin`, and
  on each target of the params program (`tests/check/debug-info-params.maxon`), to a record where a breakpoint on its
  function stops, holds the dump of a program's locals to a register, a frame
  slot, a String's second word and a record's fields on each target, holds the dump of that program on each target to where
  its sessions stop (a breakpoint on a function inside it on its first statement's line, and a local held where control
  enters the line its session breaks on and prints it; each line found in the program's source by its statement), on x64 Windows holds a batch session of that program
  to its events (a breakpoint on a line and on a function, the backtrace, a local in a register and one in a slot, a step
  over a line, a String local, a record's fields, a step out and the run to the exit; and, for a program that writes both streams and reads its input, an `output` event for each line in the order written, all before the `ready` of the ended program, and, with its commands written on standard input while the session runs, no line between the `ready` of `detach` and the end of the input, which brings the detached program's last lines and its exit) and a conversation, fed from a file, to maxon's text of a breakpoint, a stop, its locals, a field, the frames, an unknown command and the program's end, and symbolizes the `rip=` of a stack overflow on x64
  Windows, x64 Linux and arm64 Linux to its line. A second program (the holdings program, `tests/check/debug-info-holdings.maxon`, which `tools/gate/suites/debuginfo.maxon` builds)
  has one value of each way `ir.holding` keeps a value in each holder: its dump on each target holds the in-place marks, the
  offsets and the strides the table gives, and on x64 Windows the debugger reads back what a local, a field (two levels
  deep), an array's element (a record held in place, a word, a String, a box, a packed enum), a union's payload, and a
  parameter taken by value, `mutates`, `sets` and `consumes` and a result hold. The values are asserted, so a change of how a
  holder keeps a value that the debug info does not follow fails the step. The debugger drives x64 Windows alone; the sidecar
  of the other three targets is held by the dump alone. The sidecar is the only debug info any target writes (no PDB or
  CodeView, no DWARF); a closure's capture is not described. The parameters and locals of a function copied into its
  caller are described at each copy, each naming the inline site whose body declares it (`ir.carryLocals`), so a stop
  in a copy reads the callee's and the frame of the function it was copied into reads that one's. A record whose box `BoxSlots`
  made a slot per field, or a frame area `FrameAreas` made a slot per word, is described by its per-word piece records
  (`SplitDebug`) and reconstructed by the debugger as a `SplitBox`. A `byRef` parameter whose `addr` `SlotAddrs` folded away
  after copying a `mutates` helper has no memory location once the caller's slot moves into registers.

## Coverage

`maxon build --coverage` builds an executable that counts the statements and the branch arms of the program's own modules that it
runs, and writes the counts to `<out>.mxcov` as it ends; `maxon coverage run` and `coverage report` join them to the sidecar
(`maxon-bin/driver/coverage.maxon`). The library's and the runtime's modules have no points. The flag needs the sidecar, which
says where each point is, so it is refused with `--no-debug-info` and with `debug_info = false` in the project file, and only
`build` takes it. A coverage build accepts and refuses exactly the programs a plain build does, and the program prints and exits
what the plain build's does (the lowering and the passes see to this, below); a build without the flag is byte for byte what it
was and writes no `.mxcov`, and every build deletes the `<out>.mxcov` of an earlier one, whose counters its points would
misread. The flag is part of the build cache's key (`Project.coverage`, `CompileKeyInputs.coverage`).

- **Points are minted from the tree.** `ast.mintPoints` (`maxon-bin/ast/points.maxon`) lists the points of a module's function
  bodies in tree order, from the tree as its declarations are read, so a node that the checker makes after (an expansion's
  step) has none. A statement is a point (every entry of a block's statement list but a `requires` line: the bodies of loops,
  `try` and handler blocks, closures and match arms); so is each arm of a branch: an `if`'s (and an `if try`'s) then arm, its
  written `else`, and, when it has none, its implicit else; an `else if` is the outer `if`'s else arm, and the nested `if` a
  branch of its own, not a statement; and each arm of a `match`, `default` included, in a statement or an expression,
  which counts dispatches alone: a fall-through into it is not one. A point's counter carries a span of its own (`Point.span`),
  which no other point of the module holds (`mintPoints` panics on one that does): a statement's start, the token that opens a
  then arm (its block's label, or the `then` of the single-line form), the `else` of a written else or an `else if`, the
  byte after the first of its `if` for an implicit else (inside a keyword, where no node starts), and a match arm's first
  pattern or its `default`. No statement or declaration starts at an arm's (the lowering panics on a declaration that would), so
  a live row of an arm's span is that arm's code alone. The report names a point at its place:
  a statement's first token, the `if` of a then arm and of an implicit else, the `else` of an else arm, a match arm's first
  pattern or its `default`. A conditional expression, `and`, `or` and a loop have no arm
  (a loop's own point counts entries to the loop), so they have line coverage only. A statement after one that ends its block is
  a point that no code has. The classification is a closed match over every `NodeKind` with no default arm, so a new kind of node
  fails the build until it says what it is, and the walk's child enumeration is generated from the grammar (`tools/gen/grammar`,
  `ast/nodes_gen.maxon`). A module's table is a dense array from a node's id to its points (`noPoint` past the end).
- **A point belongs to an owner**: a top-level function of its module, or a method of one of its types, named by its stable
  declaration symbol (a name declared again takes the ordinal of its declaration after a `#`), whose closures' points are its
  own. A point is its owner's counter at an index local to the owner, and a module's points are its owners' runs one after
  another, in tree order, so the index in the module is the owner's first plus the local one. The increments of an owner name
  its own array, `cov.<module>.<owner>` (`ast.coverageSymbol`), and never an index of the whole program or of the module: an
  edit elsewhere in the module, a copy of the owner's body made by an importer (a generic's instance, an inlined leaf) and a
  unit kept by the build cache all name the same array, so a cached unit stays valid.
- **The `tally` operation** counts a point: `tally "<counter>"[<index>]` (`maxon-bin/ir/ops.tsv`) adds one to the word at the
  index of the symbol's words, as one indivisible step, and gives nothing. Its counter is a string of the function, so inlining
  and the unit files relocate it as any string. It has the effect bit `Counts` (what no program reads, which no pass may
  remove: `opt.removable` keeps it) and the `OpEffect` `none`, so the facts and the verdicts of the lint tier are the plain
  build's; it is not a `Writes`, so instruction selection's reads of the length of a string do not take it for a barrier. The
  helper that makes it (`tally` in `ir/primitives.maxon`) is also the one `--count-bounds-tests`'s counter goes through, as
  `tally "rt.boundsTests"[0]`. `lowerOwnedStmt` counts each statement at its span, each arm's block starts with its arm's
  tally, and a coverage build gives an `if` with no `else` a block of its own on its false edge for the implicit else's. Each
  target writes it as one instruction of the machine IR (`MKind.counter`), whose registers allocation does not assign and
  inside which it inserts nothing: x64 `lock inc qword [rip+symbol+offset]` (a `SymbolFixup` has an addend, which the rel32
  patch and the arm64 page patches honour, and the unit file serialises), arm64 `adrp` and `add` of the address into `x17`,
  `movz x16, #1` and `ldaddal x16, xzr, [x17]`. The interpreter refuses it (`a coverage build is never interpreted`), and
  nothing before it runs the interpreter.
- **The motion class `counts`** keeps every decision of the optimizer the plain build's, so a build that counts is neither
  slower to refuse nor quicker to accept than one that does not, E5001 included. Rule A: each test of the shape of a block or
  of the next instruction passes over a counter as it passes over a constant: jump threading's forwarder, test and pass shapes,
  rotation's `copyable`, the elements' `fits`, LICM's must-run prefix, if-conversion's side, a switch's `isPure`, and
  instruction selection's fusion of an instruction with the one before it (x64's `inc` leaves the carry flag alone and arm64's
  sequence writes none). A counter is never merged (no key), is no clobber, is never moved by LICM or lifted as a carry, and
  costs nothing in the inliner's `instrOps` and the unroller's `blockSize`. Rule B: where honouring a decision would drop a
  counter from a path that ran it, the pass copies the counters onto the path, each dynamic path running each once: an edge
  threaded past a block takes that block's counters (in its predecessor when that has no other edge, else in an edge block; a
  block that holds only counters is not threaded through on one edge of a branch), a branch that is copied into its predecessor
  (`hoist`) takes the counters before it along, and a switch chain's arm reached through counted compare blocks is written through a block that holds the
  copies. Where the decision cannot be the plain build's, it is made the safe way: an `if`-conversion's side that counts keeps
  its branch, a switch's arm shared by values that reach it through different counts is several arms, and an arm whose path
  counts is no yield.
- **The image** is the `.mxcov` file of the run, laid out by the start unit (`emitCoverageImage`) in one piece of the data: a
  40-byte header (`MXCOV`, the version 1, the build id, the point count, the status, which starts as aborted so a process that
  never reaches the door leaves no file that claims a finished run), one 64-bit counter per point of the program, the modules in
  order, each one's owners' runs in tree order (the order of the sidecar's records), and the path the dump writes, the absolute
  `<out>.mxcov`, NUL-terminated UTF-8 (UTF-16 on Windows). Each `cov.<module>.<owner>` symbol is defined at its run's offset
  (`CodeUnit.defineDataAt`, a symbol at an offset of a piece, which starts none: the link keeps or drops a piece whole, and the
  exit door's reference to the head of the image keeps it). The link stamps the code's build id in the header, the first eight
  bytes of the SHA-256 of the code that the sidecar names too (`stampBuildIds`), so that a report joins the counts only to
  the points of the build that counted them. The format is `maxon-bin/mxdbg/mxcov.maxon`, with `MxcovData.parse` to read it.
- **The exit door** is `exitProgram(code, ending)` in `runtime/output.maxon`, which every end of the program but one by a signal
  goes through: it takes the exit claim (on every system), calls `boundsTestsAtExit` when the end is `exited`, then
  `coverageAtExit(status)`, then ends the process. `ProgramEnd` is `returned` (main's return, the stub's end after main, and the
  leak exits), `exited` (`Process.exit`) or `aborted` (a panic, a runtime fatal error or abort, a refused hash variable, the
  stub's fault exit after its panic line); the first two store the status COMPLETED and the last ABORTED. `dieOfSignal`, the
  Windows Ctrl handler, the scheduler's dump, the reaper and a failed child before its `exec` (the helper processes), a fault
  on a thread with no context and the testing stubs end the process without it. A build without `--coverage` settles
  `coverageAtExit` to nothing, and one with it to the stub's routine that passes the image and its path to `dumpCoverage`
  (`runtime/coverage.maxon`), which stores the status and writes the image to the path by the system's own open, write and
  close: it allocates nothing, takes no lock, keeps to a few words of stack and fails silently, since it runs on a fault's
  signal stack and before the scheduler exists. A program that ends by a signal, or whose dump fails, leaves no file, and
  the report refuses it. A panic leaves counts that stop where the program died, which the report marks PARTIAL.
- **The sidecar's coverage records** are made by `sidecarBytes` (`backend/sidecar.maxon`): one for each point, in the
  image's order, each placed by `SourcePlace` as the line rows are, and a row of the line table whose span is a point's
  has the flag `coverage`. An arm's row has that flag alone, neither `statement` nor `line-entry`, and the row after it
  is a line entry or not as it would be without it, so an arm's counter adds no step or stop for a debugger. A point is Eliminated (`eliminatedPoints`) when no live row carries its span while a row carries a
  span of another point of its owner: its code was optimized away. An owner none of whose points has code (a function never
  called, one the link dropped, a generic never instantiated) is gone whole, and its points are not Eliminated, so the report
  reads them as never run. `MxdbgReader.coveragePoint` reads a record, and a record whose kind, file or table is out of range
  is refused.
- **`coverage run <exe> [args]` and `coverage report <exe>`** (`maxon-bin/driver/coverage.maxon`; see CLI_REFERENCE.md). `run`
  deletes `<exe>.mxcov`, runs the program through the launcher of `maxon test` with a deadline in milliseconds
  (`--timeout=`), its output on standard error, and reports; a program that outlives it is ended and the command refuses, naming
  the deadline. A report holds the sidecar (present and of this executable's build), the points (at least one), the counters
  (present, readable, of the sidecar's build and one for each point) to one another, and every disagreement is a refusal, since
  a counter is an anonymous index and a join that is not exact would name lines with other lines' counts. A line is the state of
  its busiest point: a count (greater than 0), `#####` (never run: every point of the line at 0) or `-----` (Eliminated, which
  reads no count); an arm is listed under its branch's place with its own line. The summary counts the lines covered of
  those with code, the arms taken of those not eliminated and the eliminated lines. Standard output is the report alone
  (`--json` for a document); the exit code is 0 for a completed run, 1 for a partial one or a refusal and 2 for a command line
  refused, and the program's own exit code is data in the report.

## Heap profile

`maxon build --heap-profile` builds an executable that samples the boxes its heap allocates and writes the profile to
`<out>.mxheap` at its exit door; `maxon heap run` and `heap report` join it to the sidecar (`maxon-bin/driver/heap.maxon`,
`maxon-bin/debugger/profile_heap.maxon`). Like coverage, the flag needs the sidecar, and both are refused without it by one rule
(`OptionEntry.needsSidecar`, which `commandline.sidecarFlagIn` reads and the driver's `refusedWithoutSidecar` words), so a new
option of that kind is one row of the roster.

- **A program is known to be built with `--heap-profile` by its sidecar**: only such a build links the runtime's function that
  takes a sampled box's stack, `heapProfileSample`, which the allocation hook's profiled form `rt.heapProfileSampleAlloc` calls
  past its countdown. The form is copied into the heap's door, but the function it calls holds the frame pointer
  (`__Raw.framePointer`), so it is never inlined and is listed among the sidecar's functions, and every program reaches the door.
  `heap` refuses an executable whose sidecar lists no such function, before it runs anything, naming `maxon build --heap-profile`.
- **A stack is trimmed offline.** The profile holds the return addresses above the sampled allocation's own frame record, the
  allocator's and the array growth's frames among them. The report drops the runtime's frames at the leaf, so the first frame
  of a stack is the code that allocated, and keeps a stack of nothing but runtime frames whole. Stacks that trim to the same
  frames are one stack of the report, their figures summed. A return address that is no address inside a function of the sidecar
  is refused, not named.
- **The figures of a sampled stack are scaled as Go's heap profile scales them** (`scaleHeapSample`, a pure function over a
  stack's objects, bytes and the rate): a stack of `count` boxes and `size` bytes stands for `1 / (1 - e^(-(size/count)/rate))`
  times as many, truncated to whole numbers. At rate 1 every allocation is sampled and nothing is scaled; above it the report
  marks its figures `ESTIMATED` and never asserts one exact. Of the three views, `allocated`, whose bytes the heap counts
  itself, is checked against that count (`self-check`); `peak` and `exit` have no such counter.
- **The report is `maxon profile run`'s** (`ProfileAccumulator.heap()`, `ProfileReport`): the same hot functions, call tree and
  stacks, `--json` and `--folded`, with bytes as the figure and objects beside it.

## The IR

The checker works on the AST, which mirrors what the author wrote. Everything after it works on the IR in `maxon-bin/ir`, which is
what a later pass such as reference counting or an optimization changes.

- A function (`ir.IrFunction`) is a list of basic blocks, each a run of instructions ending in one terminator (`jump`,
  `branch`, `switch`, `ret`, `trap`, `throw`). The instructions of every block are one list (`instrs`), block after block, and
  a block is the range of it that it holds (`Block.first`, `endAt`) with its terminator beside the range.
- Instructions read and write virtual registers (`%3`), each defined once: by one instruction, or as a parameter of a block.
  A block's parameters are a range of the function's `blockParams` pool (`Block.params`, `paramCount`), printed after its
  label (`b1(%2, %3):`); every edge into the block passes one argument for each, of the same kind, and sets them all at once,
  so an edge that passes `(%3, %2)` to `b1(%2, %3)` swaps them. An edge's arguments are a range of `args`: a `jump`'s
  (`jump b1(%0)`), a `branch`'s two (the true edge's `targetArgs` from `args` on, then the false edge's `otherArgs` right
  after), a `switch`'s fallback in the terminator's record and each case's in its `SwitchCase`; `newJump`, `newBranch` and
  `newSwitch` make edges that pass none, and `Builder.jumpWith`, `branchWith` and `switchWith` edges that pass some (a `switch` that
  the `Indexed` flag of its terminator is on is printed `switch.table` and has a case for each value from its first case's on:
  native code makes an indexed jump of it, and the interpreter, which runs the IR as lowered, an equality search as of any
  `switch`). Lowering puts locals, and
  every value that it carries from one block to another, in numbered slots (`s0`), and makes no block parameters. For a
  native build, SSA construction (`opt.Ssa`) then promotes every slot that no `addr` names and that each instruction naming
  it loads, stores, moves or drops whole, of its own kind: pruned SSA, a parameter at each join of the iterated dominance
  frontier of the slot's writes where the slot is live, then renaming along the dominator tree, linear in the function plus
  the live range and frontiers of each slot, on arrays kept from one function to the next. A slot holds nothing until its
  first store and after a `move` or a `dropslot`; a read of such a slot is a register that holds 0 (a `const 0` at the
  entry), its `dropslot` is removed, and the `dropslot` of a slot that holds a value is a `drop` of that value, so a value
  that is empty only on some paths reaches its drop as a 0, which drops as nothing. An entry block that a back edge enters
  gets a new entry that jumps to it, since the entry takes no parameters. The slots that stay are numbered again from 0,
  so selection reserves and zeroes only those. On `maxon-bin`, 17,784 of 17,923 slots are promoted.
- **Jump threading** (`maxon-bin/opt/thread.maxon`, maxon's `threadConstantBranches`) runs next, and again with the fold after leaf
  inlining: an edge that passes a constant to a block that holds nothing but a branch on its own parameter goes to the side
  the constant takes, as does an edge of a branch on a register that passes that register, whose value the branch decided
  (the short circuit of `a or b` and `a and b`, which becomes the branches on its operands alone), an edge into a block that holds nothing but a jump goes where it jumps, and a block whose jump goes to a
  block that holds nothing, takes no parameters and branches takes that branch. A `match` that gives a bool which
  an `if` tests, and an inlined predicate, become one compare and one branch. A `match` on an enum, a union or a bool with no
  `default` arm takes its last arm untested, since the checker holds it to name every value.
- The fold pass (`opt.Fold`, `maxon-bin/opt/fold.maxon`) runs next, on every function of a native build: one worklist that
  folds constants (by the IR's own meaning, `ir.evalBin` and the rest in `maxon-bin/ir/evaluate_gen.maxon`, which the interpreter
  runs too), makes what a literal String says a constant (`opt.Fold.foldLiteralLength` and `foldLiteralByte`, the one place
  that reads it: its length, and its byte at an index the fold knows below that length, read by a call of the runtime's entry,
  by the expanded read or by the `byteat` at the address of its bytes with the displacement added, while a read past the
  end is left to the check that fails before it), propagates copies, applies the rules of `generic.rules` (among them one
  shape for sums with constants: an unchecked `(x + a) + b` is `x + (a + b)` modulo the word, as unsigned as the outer sum, unless `x` is itself such a sum,
  which ends the rewrites at a counter added to itself in code nothing reaches, and `(x + y) - x` is `y` where the difference
  is unchecked, or checked of a checked sum of its sign, which cannot fail; and, run again past a function's source form, those of
  `pressure.rules`, which may make an instruction hold more values at once than the one it replaces: maxon's
  `strengthReduceDivision`, where a division or a remainder by a constant other than 0, 1 and -1 is a shift for a power of
  two, with the bias that makes a signed one truncate, and otherwise the high word of a product with a multiplier that
  `maxon-bin/opt/division.maxon` derives, shifted: `bin.mulhi`, `mul` or `imul` of one operand on x64; an unsigned divisor of
  2^63 or more is a comparison), turns a `branch` or a `switch` on a constant, and one whose edges all land in one block, past
  the blocks that run nothing, with the same arguments for each parameter something reads (`ir.Landings`: once the marking below has found what is read, and again until a round turns none), into a `jump`, makes a `branch` on a `not` that is the `not`'s only reader the branch on
  its operand with its two sides swapped, makes a test of a bool (a `not`, or an `xor`, `==` or `!=` of 0 or 1) of a comparison the
  opposite comparison where one holds exactly where it fails (every comparison of words, and of floats only `==` and `!=`)
  and a test that it holds the bool itself (`opt.negationOf` is the one test of a negation that both make), decides the guards and checked operations whose operands are
  constants, removes the `drop` of a register that holds 0, and makes a block parameter that every edge passes one value
  (or itself) that value, and one that every edge passes the same constant a `const`; then it removes the blocks nothing
  reaches, the parameters nothing reads and every instruction whose value nothing reads that has no effect in the IR table
  and cannot fail, and lays out a block whose one edge in is the jump of another block at the end of that block, as one
  block in its place (an edge counts whatever it is, an instruction's failure and each side of a branch, and the entry
  counts one more, so the entry, a loop's header and a failure's block stay blocks of their own). Its invariant is that a folded program fails exactly where and as it failed before: a check goes only
  where its constants pass it, an instruction whose constants fail its check becomes the jump to its failure block (and
  what followed it in its block goes), an operation with no meaning on its constants (a division by 0, a negative shift
  count) is left to its guard, and nothing that can fail or has an effect is removed, moved or merged. It is linear in the
  function plus its rewrites: a register is learnt constant or a copy at most once, only its readers are visited again,
  through use lists that a copy splices into its value's, and an edge is dropped at most once. On `maxon-bin` it takes 287,030
  instructions to 269,402, folds 816 branches and removes 786 parameters; it decides no check there, since the range
  analysis leaves none whose operands are constants.
- **The expansion of the primitives** (`maxon-bin/opt/expand.maxon`) runs after the fold, on each module, before leaf
  inlining and on every function first, so every copy of a leaf is expanded alike: the calls that read a length or an
  element become the operations of their common case (see "The primitives in the IR"). Right after it, each function that
  holds a division or a remainder (`opt.mayRaise`) is folded again with the rules of `pressure.rules`.
- **Leaf inlining** (`maxon-bin/opt/inline.maxon`) runs after the expansion, on each module: a call of a leaf is replaced by a copy
  of its body. The policy is maxon's leaf rule (`InlineLeaves`): a leaf calls no code of the program on its hot path (its
  blocks that do not end in a `trap`); a call of a runtime entry, a `drop` and a `copy` stay one call in the copy; it has at most `maxLeafOps` (24) instructions and
  terminators on its hot path, a parameter's read aside, or `maxColdArmLeafOps` (28) when it has cold blocks, which hold
  at most `maxLeafColdOps` (12); a slot it keeps after SSA construction is renewed on every pass through it, holds no closure or behaviour body and
  no refusal. A frame zeroes its slots once, at its entry, so a copy in a loop of its caller would meet what the last pass left
  in a slot; a slot is therefore renewed (`opt.slotsRenewed`, `maxon-bin/opt/slotcopies.maxon`) when, on every path from the
  function's entry, it is stored before anything reads it (a load, its address, a move, a drop), and, where a store gave it
  a value it owns, it is moved out or dropped, which leaves it empty, on every `ret` and `throw`; its address goes only to
  the arguments of the function's calls (of the program or of the runtime), never to another instruction or an edge. The
  proof is a scan of each slot's stores, reads and exits to a fixpoint over the edges, back edges among them, and any slot
  it cannot show renewed keeps the copy refused. The copy's slots are appended to the caller's frame (`ir.relocationInto`
  shifts their numbers), a set for each call site copied, so a site in a loop reuses one set on every iteration, and the
  frame grows by at most the slots of what `maxCopiedOps` (2000) lets a function copy. SHA-2's digest readout, which fills
  a local through `appendOrderedWord`'s `mutates` parameter in a loop of words, is copied where its width is a constant, so
  the dispatch on the width folds away. Calling nothing, it is never recursive. Each function is decided once as the
  expansion and the fold left it, and again each time a copy into it changes it, in one unit: instructions, terminators and
  constants, a parameter's read aside. A function that is no leaf as it is and calls no code of the program is held to a
  leaf's budgets in the form the passes after inlining give its copy in a caller, measured on a copy of it: its element
  accesses split and displaced (`splitAccesses`, the prefix of `refine`), so an index that is a sum with a constant is the
  access's displacement and no instruction of its own, then what it computes twice merged (`mergeCommon`, common
  subexpression elimination), so a reader that tests an array's place once and reads five words of it is measured with one
  read of the array's length and buffer. The function itself stays as it is, and is copied so. A function with a loop is
  measured as it is: those passes rotate a loop before they merge, and a value merged out of its header would keep rotation
  from turning it. The curves' readers and writers of limbs, `feLoad`, `feStore` and `p256Load`, are leaves so
  (`tests/ir/a-guarded-reader-and-writer-of-limbs-is-a-leaf.maxon`). `--explain-inline` (see `docs/CLI_REFERENCE.md`) prints the last verdict on each function: `leaf (hot H of B, cold C of 12)`,
  `stays a call: hot H over B` (or `cold C over B`), `calls <callee>`, `calls through <operation>`, `linked`, `elevated` or `a shape no copy may have`. A call
  is replaced only outside a cold block; a function whose calls were all copies is a leaf from then on (maxon's
  `followPromotedLeaves`), so a module's functions are inlined into callees first (`opt.calleesFirst`), and a predicate over
  a helper, or `String.hash` over the fold of its bytes, is copied whole. A copy is blocks of
  its own after the function's (`ir.relocationInto` appends the callee's pools, and the generated `relocateInstr` and
  `relocateTerm` move each operation's registers, blocks and pool indexes), entered by a jump that ends the call's
  block, and its `ret` and `throw` jump to a new block holding the rest of it, passing the call's value and error (0
  for the one that is not there), so a throwing callee joins the caller's failure handling where the call did; the fold of
  the round then lays the copy's entry and the block after it out in the blocks whose jumps alone enter them, so a callee of
  one block, or one whose constants left one way through it, joins the caller's block. A module's
  calls of the leaves of the modules it names, directly or through others, are inlined as its own: its inline task waited for theirs (see "The modules
  phase"), which a generic's instance in the module needs, since its code calls into the module that declares the generic and what that names. On `maxon-bin`, 7,226 calls are inlined, and the build of `maxon-bin` by itself takes about 6% less time.
- **Inlining of bodies** goes beyond the leaves, in the same pass, where the call makes the copy cheap. A *body* is a
  function of a leaf's shape (no slot that is not renewed, no closure, behaviour body or refusal, and no `CalleeStackDepth` or `FramePointer`, whose meaning is its
  own frame) over a leaf's size or with calls of its own, with at most `maxBodyOps` (300) on its hot path, a call of code
  of the program counted `callOps` (4) more, and `maxBodyColdOps` (128) in its cold blocks; another module copies a body
  only where every function it names has the same handle in every compile its module's summary gives (a built-in, one of
  the library's, or one that the module's stages up to its constants made from its declarations), so that the build cache
  keeps the IR of the leaves and those bodies and restores them naming the functions they named; any other body is copied
  by its own module's code alone. A call of a body is copied where a loop holds it and the copies *flatten* the loop: every call that the
  loop's own blocks make outside a cold block is of a leaf or of a body whose calls are in turn, down to the rounds that are
  left, the copies add at most `maxLoopOps` (1600), and nothing in it calls a runtime entry or drops (an allocation, whose
  box the copies leave to be made slots, aside), so the loop calls nothing and its values stay in
  registers. The copies that flatten a loop bring each body whose copied tree is a loop nest into it at most once, counted
  over every copy down every call the loop makes (`bringsLoopOnce`). A tree is as deep as the larger of its body's own
  nest (the loop forest of its blocks, `ir.GraphLoops`, built where a cycle of its blocks is real) and, for each call it
  copies, the loops of the body that hold the call plus that call's tree. A loop that the copy runs a known number of
  times, at most the unroller's `maxUnrolledTrips` (16), is no level of it, since the unroller copies such a loop in full:
  the count is the unroller's own (`TripCounter`, which finds the test at the header before rotation and at the latch
  after it), run on the body's constants and those its call passes, down the tree (`seedKnown`, what `prunedCost` knows of
  a body), and on sums of the body's registers, with no passed sums, since the plan has no dominators of the tree, so a body that copies each of a point's three coordinates in a loop is one loop deep. A nest does a nest's work per call, so its call
  costs little beside it and a second copy only doubles the loop's code: a loop that calls `MontgomeryModulus.power`'s `multiply` twice per
  bit is left calling it. A body one loop deep, whose loops are innermost, is copied at every call: its call, and the spills
  of the loop's values around it, are paid on every run of its loop, and the copies leave a nest that calls nothing. So a
  loop that calls a map's lookup twice has both lookups and their probes copied in, and so has a word loop that calls a
  row of multiplies and adds for the product and another for the reduction. Each round counts the calls the loop holds
  then, so the nest that a round's copy of a helper brings is copied by the next, which finds it once. A call in a loop is also copied where its constant arguments decide something in the body (a comparison, a
  guard, a branch or a switch on the parameter they are passed to), so they decide it on every iteration, measured by
  walking the body with the branches and switches that those constants decide taken (`prunedCost`), and the walk's hot
  path is at most `siteOps` (80, Go's budget) and a leaf's size or a quarter smaller than the body; the fold after the copy
  removes what the constants decided. Where the constants of a call in a loop decide at least `minDispatchTests` (3) of the
  body's branches and switches, a body that picks its code by them (a width and an order) is copied up to `maxDispatchOps`
  (160) when the walk leaves it smaller. A body that itself loops is copied at a call that no loop holds where the constants
  it is passed make a dispatch of a function it calls in a loop of its own (`forwardsToDispatch`: the call is in a cycle of the
  body's blocks, not only after an edge back, which `mayLoop` takes for a sign of one, and the walk of the callee with the
  constants that the walk of the body knows of the arguments of that call decides at least `minDispatchTests` branches and
  leaves at most `maxDispatchOps`), so that the next round copies that call, within `siteOps`. A call is copied too where the body returns only boxes it allocates and the caller
  only reads the fields of what it gives, or moves them out, and drops it, within `siteOps`: the copy's box is then made slots (below).
  The inliner follows the result through the block arguments it is passed as (`opt.BoxJoins`): the result's class must hold
  only fresh boxes (allocations, 0, or calls of bodies that return only boxes they allocate), none live where another is
  made, and be read only as a box, as boxes made slots requires, so a select of two factories' results is copied at both calls. A
  function is planned and copied into again after each fold while its copies bring calls, up to
  `maxInlineRounds` (4) times, and its copies of bodies add at most `maxCopiedOps` (2000). A *thin* body is copied at every call
  outside a cold block, in a loop or not and whatever the arguments: a body with at most `thinBodyOps` (24) on its hot path and
  `maxLeafColdOps` in its cold blocks, with no loop of its own, whose every call
  (of the program, a runtime entry, a drop) is the last thing on its path before it returns the call's result, so that it is a
  wrapper over one call, a dispatch of two, or a reader that makes an argument of what it loads (`callsEndPaths`). The copy is
  no larger than the call, and holds no value across a call that the caller did not hold across the call it replaces: a body that
  tests or stores a call's result first, such as a probe that runs on its first ask, is no thin body (the processor's features are probed as the process starts, so `cpuFeatures` is a plain load and its readers are thin), since every caller of a copy
  would save the registers for that call on every path. The 24 is what a dispatch of two tests and two calls costs as `measure`
  counts it: two calls of `callOps` + 1 each (10), the four blocks (two that test and two that call and return) of 1 each for the
  terminator (4), a size test of 4 instructions (a constant, the length, the subtraction, the comparison) and a test of a flag of 6 (the
  address of the word, its load, the constant of its mask, the `and`, the constant zero and the comparison); a third test or a third call is over it.
  On `maxon-bin` 36,437 calls are inlined, 31 more than the 36,406 at a budget of 20. The bodies are published with
  the leaves (`Leaves.bodies`), and a module's summary covers their IR. An address in the frame is never 0
  (`generic.rules`), so a copy of a function that returns a tuple in place, whose caller lends it its frame's area, loses
  the path that boxes the tuple. A call that passes an address of its caller's frame (`framearea`) is copied where the
  callee, with the comparisons of that address with 0 decided (`prunedCost`: it is never 0), is a leaf's size and calls
  nothing, in a loop or not: a helper that returns a pair is as cheap to call as one that returns a word, though the
  fallback that boxes the pair, which a caller that lends no area (an `async` call) takes, counts as a call of its body.
  A call that passes a constant is also copied into a function with no loop that runs once per trip of a loop of its own
  module (`isCalledFromLoop`): the loop calls it, or calls a function that calls it, at any depth, since how hot straight code
  is follows from the loops above it, whether or not a loop names it. It is copied only where the copies leave nothing below the call: every call down the callee's tree is of a leaf or of
  a body in turn, down to the rounds that are left (`copiedCost`, the test of a loop's flattening), so the function calls
  nothing out of what the call brings, no body whose copied tree is a loop nest is one that another tree the round copies
  into the function brings or one whose call an earlier round copied into it (`bringsLoopOnce`, the function counted as a
  loop's flattening counts the loop, and kept over its rounds), and the copies into it add at most `maxStraightOps` (8000).
  Whether the function has no loop is decided on it as it entered inlining, and a call qualifies where no loop of the
  function holds its block: a loop that one round's copy brings leaves the code around it straight, so the three copies of
  a slot that a helper's copy brings after a product's copy are copied by the next round. The function runs once
  for each trip of that loop, so a kernel of field operations that passes slots as constants is the case: each slot's
  offset folds into the reads and writes of the copy. Which functions a loop calls is found when a function asks, from the
  loops (`Analysis` and `LoopFacts`) of the functions of its module that name it and of no others, since a call is copied
  before the function that holds it is (`calleesFirst`) and analyzing the loops of every function of a module for
  the answer cost about 1% of a build of `maxon-bin`. X25519's ladder step (18 field operations) goes from 444 to 247 ns and
  P-256's complete addition from 940 to 798 ns on x64 Windows, where the same functions written out by hand take 233 and
  735 ns (the addition is what `p256PointTimes` times, the manual bench of
  the test `the points of P-256 take their time per addition and doubling` of `stdlib/crypto/curves/Benches.manual.maxtest`; `tests/ir/a-straight-function-a-loop-calls-copies-the-field-operations-it-calls.maxon` and
  `tests/ir/a-straight-addition-a-loop-calls-copies-its-wrappers-and-word-helpers.maxon`), and the compiler is 1% smaller
  (8,161,280 to 8,082,944 bytes). A kernel that a loop of another module calls keeps its calls, and bodies over `maxBodyOps` stay calls (#439).
- **Frame areas made slots** (`maxon-bin/opt/frameareas.maxon`): after the copies into a function, each frame area (the
  words a caller lends a function that returns a tuple in place) that nothing but reads and writes of its words names,
  whose words are each of one kind and no vector, and whose frame boxes no other area and no instruction of another kind
  (string bytes, an interface value, a frame buffer's wipe: `ir.instrFrameBoxes`) names, becomes a slot for each word, and
  SSA construction runs again and makes them registers; so the elements of a
  tuple that a copy returns are registers, not a store and a load each. ChaCha20's block loop, whose quarter round returns
  four words, goes from 9.8 to 5.9 ns/B at 64 KiB.
- **Slot addresses made slots** (`maxon-bin/opt/slotaddrs.maxon`): after the copies into a function, each scalar slot whose
  address (`addr`) only word and byte reads and writes of the slot's own kind name, and each managed slot (a local array that
  a helper reads or writes the elements of) whose address only `loadat`s name (`loadat`, `storeat`, `loadbyteat`,
  `storebyteat`: the places of a local that a `mutates` parameter lent, now read and written by the copy of the callee
  alone) becomes loads and stores of the slot, the `addr` a constant for the fold to remove, and SSA construction runs again
  and makes the slot registers, so a `var` that an inlined helper updates is a register as one the caller updated itself
  (`tests/ir/a-local-an-inlined-helper-mutates-stays-in-a-register.maxon`). A slot whose address goes to a call that stays,
  a store, a block's argument, a return or a field address stays in the frame. P-256's field multiply written with `mutates`
  word helpers went from 56 to 38 ns on x64 Windows, and X25519, whose field multiply accumulates through `mutates`
  helpers, from 6,557 to 7,782 operations a second. A pair returned by a call that stays is written to the caller's frame area, and closures and message handlers are not promoted (#440).
- **Boxes made slots** (`maxon-bin/opt/boxes.maxon`): after the copies into a function, each box it allocates (a record's,
  once the copy of its factory is in the caller) that nothing but reads, writes and moves out of its fields (a `moveat` of a
  `fieldaddr` that nothing else reads, which becomes a `moveslot`) and its drops names,
  directly or through the block parameters that edges pass it to, becomes a slot for each field. The boxes that edges join
  are one class (`maxon-bin/opt/boxjoins.maxon`: a union over each edge's argument and parameter, as out-of-SSA joins a phi's
  operands; an argument that is 0, the join after the copy of a function that throws, joins any class), made slots or kept
  together: one set of slots, where every definition in the class is an allocation of the function and no value of it is
  live, by SSA liveness over `ir.Flow`, where another of its boxes is made, so the two arms of a select share one set; a loop
  whose old box is read or dropped after its next one is made keeps its box
  (`tests/ir/a-record-chosen-between-two-fresh-records-has-no-box.maxon`, `tests/ir/a-record-chosen-between-two-records-both-live-keeps-their-boxes.maxon`). Each drop becomes the drop of each field that holds something to drop,
  as the record's drop routine does (`ir.recordDrops`: no destructor, no promise, no field that is an instance over the
  record's parameters); SSA construction runs again and makes the slots registers. A caller of a factory that throws
  (`Label.checked("abc")`, `tests/ir/a-record-a-caller-only-reads-has-no-box.maxon`) that reads the record allocates
  nothing, and a `for` over `text.bytes()` walks the String in place: the view and the iterator are such boxes, and so is
  the box a record held in place is passed in to a `consumes` parameter, once the call is copied.
- **Arrays made frame areas** (`maxon-bin/opt/arrayframes.maxon`): after the boxes, each array or byte array that a function
  makes (`rt.array.new`, `rt.bytes.new`) with a room of one constant count (the `reserve` that `create(n)` and a
  `FixedArray`'s `create()` lower to) of at most `maxFrameArrayBytes` (1024) bytes of elements, that nothing but element
  reads and writes, its length, a call of an entry that only reads, the one `fill` of at most the room and its drop name,
  and whose elements have nothing to drop, is a frame area (`framearea`) of its three words and its buffer: the words are
  written where the allocation was, the drop and the reserve go, and the fill, which finds its room, never moves the
  buffer. An array that is passed to a call that stays (which may free it or replace it through the place it was lent),
  stored, returned, pushed to or passed on as a block's argument stays on the heap. A SHA-2 digest's message schedule, whose
  helpers are copied into `Digest.compress`, no longer allocates a box and a buffer for each compression
  (`tests/ir/a-fixed-array-that-only-its-elements-name-is-a-frame-area.maxon`). The exception is a call of a function
  whose parameter there leaves the array where it is (`maxon-bin/opt/paramframes.maxon`): its body only reads the array's
  length and elements, writes its elements, calls entries that leave the box alone, and passes it on only to parameters
  with the same fact. The fact is found on the IR of a module's functions once they are expanded and before any copy, in
  arrayframes' own terms, for each array that a declared function takes `let` or `mutates`: the box, or for `mutates` the
  address of the caller's place and the boxes loaded from it, may be named by nothing else, so an assignment, a push, a
  resize, a move, a drop, a store anywhere, a return, a block's argument, a closure's or a behaviour's capture, a spawn, a
  send, or a call through an interface value, a function value or a generic instance refuses it. A function's facts come
  from those of the module's other functions round by round from none (so one that passes the array to itself is never
  proven), and from those of the modules it names that the compile lowers; they are kept in the module's leaves
  (`opt.Leaves.framed`), which the build cache keeps and the module's summary digests, not in the function's entry, whose
  segment is sealed when the declare ends, before any body is lowered. A local array passed `mutates` is held in a slot
  whose address goes to the call: a slot stored to once with the array, which nothing but its loads, its address passed
  to such parameters and its drop names, is the array as its allocation is, and its drop goes. A view parameter
  (`ArrayView`, taken `let`) has the same fact, as every read-only byte parameter of the library is a view: the body
  reads the view's words (its source box, its start, its count) and the elements through the box, and passes the view,
  or a view it makes of the same array (a frame area whose first word, lent, is the box: a `slice` of it), only to such
  parameters; a view stored in a record, returned, captured or written to refuses it. On the caller's side the view an
  argument makes of a frame array, a frame area holding the box as its first word, may be read, have its start and count
  written and be passed to such parameters, and a read of its first word is the array again. A ChaCha20-Poly1305
  record's one-time key, which the seal or the open makes, whose stream `ChaCha20.xorKeyStreamInPlace` writes and which
  `Poly1305Aead.start` reads as a view, is a frame area
  (`tests/ir/an-array-lent-through-two-calls-that-stay-that-only-write-its-elements-is-a-frame-area.maxon`; a helper that
  pushes keeps it on the heap: `tests/ir/an-array-lent-to-a-call-whose-helper-pushes-to-it-stays-on-the-heap.maxon`; as
  a view, `tests/ir/an-array-lent-as-a-view-through-calls-that-stay-that-only-read-it-is-a-frame-area.maxon`, and kept by a
  callee that returns it in a record,
  `tests/ir/an-array-lent-as-a-view-to-a-call-that-keeps-it-in-a-record-stays-on-the-heap.maxon`).
- **The passes after inlining** run on each function of a module once every call of a leaf in it is replaced, in this
  order. What each may do with an operation is decided in one place, `opt.motionOf` (`maxon-bin/opt/motion.maxon`), which names
  every operation: a constant, an element's address (`elemaddrat`: like a constant never merged or moved, since every target
  folds it into the memory operand of the access that reads it and a register kept for a second access costs more than
  making it again; `opt.foldsIntoAccess`, which follows instruction selection's `Selector.fuses`, also holds for a sum of a
  register and a constant that only the access right after it reads), a pure operation, a division (pure but faulting on 0), a check, a read of memory that only
  the function's own writes and calls change, a read of memory another thread may write (a runtime global, a raw word, the
  thread's context: never merged or moved), an operation that changes nothing a read sees (an allocation, a copy, a box, a
  closure, a drop of a register, whose boxes unique ownership gives to the dropped value alone), a counter (`tally`, the class
  `counts`: never merged, moved or lifted, no clobber, and passed over by every test of a block's or a branch's shape as a
  constant is, so that a build that counts decides as a build that does not; see "Coverage"), and a clobber (a store, a
  move out of a place, a `dropslot` or `dropat`, an atomic operation, a frame box, and every call but of a runtime entry that only
  reads, such as `rt.streq`, which is quiet: a `mutates` argument is
  the address of the caller's place and a push or an insert is a runtime call that changes its array's length and buffer,
  and the IR keeps no types or conventions to say which box a call may change, so a call ends every read).
  - **If-conversion of conditional updates** (`maxon-bin/opt/select.maxon`) turns a branch one side of which only adds,
    subtracts, ors or xors constants into values it passes on to the block the other side goes to (`if c 'x' n = n + 1
    end 'x'`) into the updates made on both ways with an amount of the constant where the condition holds and 0 where
    it does not (the comparison's 0 or 1 itself for a constant of 1, else the constant and'ed with its negation), and a
    jump. A branch on data the processor cannot predict costs mispredictions and a taken branch per iteration; on
    arm64 the scan of `tests/bench/array-indexing.maxon` went from twice Go's time to Go's. A checked update keeps its
    check, which an amount of 0 cannot fail, so it fails exactly when the side it came from would have. A side that counts
    (a `tally`, see "Coverage") keeps its branch, to a block that holds its counters alone, since a count runs only where the
    side ran; the updates are made on both ways as above.
  - **The split of the element accesses** (`maxon-bin/opt/buffers.maxon`) makes each element read, element address, byte
    read and word read of a byte array the read of the array's buffer (`buffer`) and the access at the index of it (`elemat`,
    `elemaddrat`, `byteat`, `wordat`, each with a displacement in elements, which a rule of `generic.rules` (`displaces`: as far as x64's 32-bit field holds it, and never of a sum that is itself a sum of a constant, so that a rule rewrites an access once) makes of the
    constant that the index is the sum or difference of, applied to the accesses the split made once the flow says where each index is
    defined, so that `a.get(i - 3)` is `elemat %buf, %i shl 3 disp -3` and the sum that was is left to nothing; no rule displaces a `wordat`, whose displacement stays 0), so the buffer is a value that the passes below merge and move as any read: in
    `a.set(i, value: a.get(i) + x)` the buffer is read once for the read and the store, and a loop that writes no memory reads it in its
    preheader. A byte read of a String, and a word read of one, is split the same way, the read of the address of its
    bytes being `strbytes`, which writes a String that holds its bytes in its two words to a frame box of the function.
    Every address of the bytes of one String, of one register or of one parameter (which lowering reads again at each use),
    is written to one frame box, so the reads of one String at any number of indexes merge into one address and cost the
    frame one box; `strbytes` has no effect in the IR table, since only a read through its address reads the box, so the
    fold removes one that nothing reads. A store of an element changes no array's box, length or buffer (`opt.storesElement`), so
    the passes below keep those reads across the stores of elements: in nbody's inner loop, which writes only elements,
    each array's box, length and buffer are read once an iteration for its two elements' reads and stores.
  - **Loop rotation** (`maxon-bin/opt/rotate.maxon`) turns a loop whose header tests whether to leave, as a `while` is lowered,
    into the test once before the loop and a copy of it at the end of each iteration, so an iteration ends in one
    conditional branch instead of a jump back to the test. It copies only a header of one segment and at most
    `maxRotatedTest` (8) operations that can be computed again, entered from the loop only by jumps, so a loop grows by at
    most `maxRotationCopies` (16) operations; the header's parameters become parameters of the block it entered the loop by
    and, where the code after the loop reads them, of the exit, each read renamed by the region of the dominator tree it
    is in, and a loop with a read anywhere else is left as it is. `for` loops are lowered rotated already.
  - **Loop unrolling** (`maxon-bin/opt/unroll.maxon`) copies an innermost loop that runs a known number of times, at most
    `maxUnrolledTrips` (16), once for each time before the loop. The copies keep no test of the loop's: each copy's latch
    jumps to the next copy and the last one's leaves the loop, so nothing reaches the loop: `for i in 0 upto 4` that pushes
    the bytes of a word keeps no counter and shifts by constants, and `for pos in at upto at + 3` reads at `at`, `at + 1`
    and `at + 2` with no test between. The count is found by running the test of the one block that goes back on the values
    the header's parameters enter with (`TripCounter`), and the copies rest on it being exact. A value there is a constant or
    a register from outside the loop plus a constant (the reads of one of the function's parameters are one register): a
    sum or a difference with a constant moves the constant, by the word's arithmetic, and anything else is unknown. Two
    values of one register are compared by their constants only where the larger, `K`, is that of a sum of the register and
    `K` that cannot wrap, and the smaller is at least 0 in the comparison's signedness (`orderedByWords`): a checked sum,
    which the loop reads only past its check, or one that a checked sum which passed on every path into the loop covers
    (`PassedSums.covers`, the rule common subexpression elimination unchecks such a sum by, so a bound whose check it took
    off in the module that inlines it still counts). Then no sum from 0 to `K` wraps and the words order as the values do;
    otherwise the count is unknown. The count bounds the growth, at most `maxUnrolledInstrs` (384) operations a loop. What is copied is the loop's region: its blocks and the
    blocks outside it that only its failing instructions enter (a bounds check's failure block). A failure is the one way
    into its block, so each copy gets its own copy of them, whose operations count toward the growth, and what they go on
    to is shared. A value the code after the loop reads goes through a
    slot from each copy's definition, a block parameter's from the top of its block; a loop whose such value owns what it holds (a word or a vector does not), that holds a switch or a loop,
    or that may fail to a block that anything outside its region enters, is left as it is. Unrolling goes in rounds: a round decides
    every innermost loop against one analysis of the function, in the order of the loops, and copies those it takes in one edit of
    the function, after which SSA construction, the fold and the analyses run once; a loop whose rewrite would read or edit what the
    rewrite of a loop the round already copies edits waits for the next round, and the rounds stop at one that copies nothing, so
    their number goes with how deeply the loops nest. The loops of a function that are unrolled in full add at most
    `maxUnrolledFunctionInstrs` (1536, four times `maxUnrolledInstrs`) operations in all, and those that are split or peeled (below)
    at most `maxRepeatedInstrs` (2048), whatever their number: a loop whose copies would pass what is left is left as it is and a
    later one that adds less is still copied. (A cap of 4 on the loops of any kind left the round loops of SHA-1 as written in `hashBlocks`, where the other hash functions' loops, inlined beside them, had used it up: SHA-1 went from 104, 254 and 287 MB/s at 64 B, 1 KiB and 64 KiB to 121, 307 and 347 on an i7-8700, where Go's portable code runs 181, 369 and 395.)
    A loop whose count is known (up to `maxCountedTrips`, 256) but too large to unroll, and whose header parameters move along (each takes
    the one before it on the way back, as the working words `b = a, c = b, ...` of a hash round do, which moves in registers every trip
    however they are coloured), has its body repeated in it instead (`splits`): by the length of the chains together where several chains each start with a
    word the body makes (a hash round's `a` and `e` take each other's registers, so the registers go round both and 8 copies leave no move,
    where 4 leave a shuffle of every word), or else by the least factor of at least the longest such chain
    (at most `maxSplitFactor`, 8) that divides the count and keeps the copies within `maxUnrolledInstrs`. The copies are chained after
    the loop's blocks, each test of the latch but the last copy's becomes a jump (the count says it never leaves there), and each copy
    reads what the one before made, so that the way back moves nothing: SHA-512's 80 rounds are 10 trips of 8, and SHA-256's 64, whose 8 copies pass `maxUnrolledInstrs`, 16 trips of 4.
    A loop it does not unroll, of at most `maxPeeledInstrs` (256) operations and with a logical shift right, has its first iteration peeled (one copy)
    where a parameter of its header that enters with a word not known to fit in 32 bits gets one that fits on the way back:
    after the copy it fits on every edge, which a rule asks of a turn of 32 bits (`fitsLowWord`). That fact of a block
    parameter is the greatest set of parameters that every edge in gives a fitting value (`findLowWordParams`), sound over
    loops as an invariant: the first value of each fits, and each next one fits while the others do.
  - **Loop-invariant code motion** (`maxon-bin/opt/licm.maxon`, maxon's `LoopInvariantCodeMotion`) leaves in place a sum of a register and a constant that only the access right after it reads as its address, which selection makes the access's displacement, and moves to a loop's preheader
    (the block that enters it, or one made on the edges that enter its header) a pure operation whose operands do not
    change in the loop; a read, when the loop holds no clobber, or holds only stores of elements and the read reads no
    element (a length, a buffer, a slot, a word of a box: `opt.readsBeyondElements`), and the first iteration runs it anyway (its segment
    dominates every exit and every edge back), when a read of the same array's box moved before it, or when it reads one
    of the function's slots or the place a parameter lends, which are always there to read; the read of a place moves too
    from a loop whose only writes are pushes, inserts and reservations of room to the array that place holds
    (`opt.boxWritePlace`): they write the array's box and buffer, never the place, since a box never holds itself; and a check or a
    division only from the prefix, the operations from the header on before the first that stays and has an effect or can
    fail, through the blocks a jump or a guard goes on to, so it fails in the preheader exactly when it would have at the
    start of the first iteration, and only when its failure path reads nothing the loop defines (and, after a store of an
    element, only fails, since no read sees the store once the program stops). A guard, a branch in the prefix on a
    condition the loop does not change whose other edge only fails (the check of 	ry a.get(0) otherwise panic(...)),
    moves too: the preheader becomes a chain of blocks, each ending in a guard, what moved before a guard in the block
    before it and the rest after it, and the loop goes on by a jump. Loops are taken innermost first, so a value leaves a
    whole nest; a constant is copied, not moved, and so is an element's address whose operands the loop does not change.
  - **Common subexpression elimination** (`maxon-bin/opt/cse.maxon`, maxon's `CommonSubexpressionElimination`) walks the
    dominator tree with a scoped hash table: an operation that computes what an operation dominating it computed goes, a
    check that an identical dominating one passed goes with its failure block, and a read is merged only with one that
    sees the same version of memory, a number that changes at each clobber, at a join whose ways in disagree and at the
    header of a loop that holds a clobber, so no read is merged across a write on any path; the memory outside the
    elements of arrays has versions of its own, which a store of an element does not change, and a read of no element is
    keyed by those. An operand that a constant
    gives is keyed by its number, since constants are never merged and two uses of one number read two registers, and an
    operand that an address folding into its access gives is keyed by the address's computation, since such an address is
    never merged either: the reads through two equal addresses are one. A block that only one side of a branch enters knows the branch's condition everywhere it dominates, so a branch below it
    on the same condition becomes a jump to the side it takes, and the blocks only the other side reached go. What the
    walk knows also proves an index below a length, as unsigned words: a branch's comparison on the side that says so,
    and a block parameter that every edge into it gives a value so proven below one length defined above the block, as a
    counted loop's index is at its header (below the length at the guard and at each iteration's test); a bounds check
    of a proven index against its length goes with its failure block. A branch on `index <= length - n` (`n` a constant,
    no wrap) where the path also holds `length >= n` proves the index below the length by `n`, so `index + c` is below it for
    each `c` under `n`. A checked `x + C` (`C` a constant) that passed says that `x + C` does not wrap, everywhere the path
    past its check dominates: a checked `x + c` of the same signedness there, with `c` from 0 to `C`, cannot fail either and
    loses its check (a `c` past `C` keeps it), and a branch that says an unsigned `x + C` that does not wrap is at most a
    length (`x + C <= length`, or `x + C > length` on its false side; `<` proves one more) proves `x` below the length by
    `C`, as the subtraction's form does, so `if (try at + 3 otherwise return 0) > s.byteLength() then return` leaves the
    reads at `at`, `at + 1` and `at + 2` with no check. A comparison of two sums of one register and constants (the register
    alone adds 0) is decided as the unroller's count decides one (`orderedByWords`), where the larger sum is checked or such
    a passed sum covers it: the guard that rotation leaves before `for pos in at upto at + 3`, `at >= at + 3`, is false. A branch that compares a value with a constant `n` of 0 or more and says it is at least `n` (`>=`, `>`
    and `==`, `!=` with 0 where unsigned, each in either order and on either side of the branch) puts the value at least `n` on
    the path, whatever the test's form, so a constant index below `n` is proven below that value
    (`if needle.byteLength() == 0 then return 0` proves `needle.byteAt(0)`); an unsigned `<` of such an index and the length is decided, and a fold after the pass removes the
    branches it decided and the joins of constants they leave. A read of an ordered word that the library's fit test
    (`readOrderedWord`) has passed is then one load and a byte swap with no second test: SHA-2's block read goes from 31 to 21
    instructions a word.
  - **Elements kept in registers** (maxon-bin/opt/elements.maxon): an innermost loop that holds nothing that can fail, no
    call and no store but of words to elements of one array at constant indices, which it reads only there, reads each
    such element once before the loop into a slot, works on the slots, and writes each element it wrote back on every way
    out; SSA construction then makes the slots registers, so ChaCha20's sixteen words of state stay in registers across its
    rounds. Each element is read or written in a segment that runs on every iteration before any way out, so the read
    before the loop reads an address the first iteration reads anyway; at most maxPromotedElements (32) per loop.

  - **Frame boxes laid out again** (`maxon-bin/opt/frameboxes.maxon`) run last, after carry pairs, on each function and on the
    bodies of its closures and behaviours: the frame keeps the boxes that its instructions name (`ir.instrFrameBoxes`,
    generated from the `frameBox` operands of the IR table, a `framewipe` among them), in their order, so a run that one
    instruction names or that two share stays one run, and drops the rest: the boxes of the frame areas made slots and of
    every instruction the passes before deleted, which each copy and each area still counted. P-256's `completeAdd` goes
    from 232 frame boxes and a frame of 0x1698 bytes, which probed the stack twice in its prologue, to none and 0xd8 bytes
    on x64 Windows.
  - **Carry pairs** (`maxon-bin/opt/carries.maxon`) run after copy elision: each carry or borrow out is put just after its
    word, the carry instruction of the same three words or, for an in of 0, an add (either order) or a subtract of its two
    words that cannot fail, which becomes the word; the later of the two moves beside the earlier and reads its words. An out
    and a word that no pair of their own block took, in two blocks where one dominates the other, pair too: the later goes up
    into the earlier's block, so a borrow before a guard's branch pairs with its difference after it, and the blocks are
    arranged again; the moved value is lengthened (`IrFunction.lengthen`). Then what stands between the links of a chain (a constant, or a pure operation that is no carry instruction) goes above the
    chain where it reads nothing the chain defines, so the backend's pairs and chains (`carry.sum` below) are found in a
    source that writes the out first, as P-256's arithmetic does, or the word as `a + b`.
  - **The checks of `--sanitize`** (`maxon-bin/opt/sanitize.maxon`) are no pass of the optimizer: once a module's inline is
    done, a module outside the runtime's tier gets them in a copy of its code (`opt.sanitizedCode`), which its emit,
    `--emit-ir` and `--verify-ir` read, while the inline of every module and the build cache read its code without them; carry
    pairs and frame boxes then run again on each function that got a check, since one may stand between the two of a pair.
  - **Copy elision** (`maxon-bin/opt/copies.maxon`) runs before it: a copy that is only lent (to an operation that `ir.operandUse` says reads or
    projects it, a runtime entry that only reads included) and dropped on every path, with no clobber and no drop of anything
    else between, is the value it copied, as a `let` bound to `Array.get` that is only compared is; and a copy of a field
    that the field's assignment then drops is a move, as `let old = field.clone()` before `field = new` is. Until the assignment's store the field and the copy name one value, so the copy stays where anything from the read of the field on could change that value, where the copy is dropped or given away before the drop, and where a check after it fails to a path other than one that ends the program without changing the value. A copy of frozen data, a module constant's datum or what is projected out of one (`ir.derivedRegs` of the data, which the verifier asks too), is decided with its web as one value: the copies and the block parameters it reaches through edges, and every value those parameters take. Where every value such a parameter takes is such a copy or another parameter of the web, and the web is only lent (to an operation that `ir.operandUse` says reads or projects it, so a call that changes its argument, a `mutates` receiver for one, keeps the copies; and what a use projects out of it is only read in turn), dropped, or passed on to its own parameters, the copies are the data, across clobbers and loops, since nothing writes or frees it and no call took it: a `let` bound to a function that returns a module constant reads the constant where it is, and so does one that an `if` or a `match` chooses among constants, or a loop chooses again. A join that also takes any other value, a heap value, a parameter or a call's result, keeps its copies. A web's parameters are data once its copies go, so the webs are decided again until none goes, before the other copies.
  - **Switch lowering** (`maxon-bin/opt/switches.maxon`) runs after the elements of arrays, so that the loads of one parameter or
    one field that the tests of a chain each made are one register: a chain of blocks that hold nothing but constants and the
    equality of one register with one of them, and a branch on it, with the false edge the one edge into the next, however it
    was lowered (an `if` and `else if` chain, a `match` of integers, characters, enum cases or a union's tags), and a `switch`
    that lowering made (`selectStart`), are read as a switch of at least `minChainTests` (3) cases, grouped by where they go
    (an edge and what it passes: an arm), the cases that go where none does left out, and the rest made runs of consecutive
    values that one arm takes. The runs decide the code, in this order. **Constants** (`emitYielding`, from `minValueRuns` (3)
    runs): where every arm and the fallback is a block that only gives a constant, to the one block they go on to or from the
    function, the constant is computed, `(value - first) * step + base`, where they are a progression of the values (`rtOf`'s
    ordinal for its code), and otherwise read at the value less the first from a datum of the span (a value table, `elemat`,
    named by its values so that equal tables are one), behind the test that the value is in the span, which goes to the fallback.
    **Ranges**: up to `maxRangeRuns` (5) runs are tested in turn, `value - first` below the run's length as an unsigned number for
    a run of more than one value (`sub`, `cmp.lt.u`, `branch`), the last one's false edge the fallback: a hundred-case union
    that three arms share in three runs has two compares. **Masks**: more runs over at most `bitTestSpan` (64) values that at most
    `maxBitTestArms` (3) arms take are the test of the span, and for each arm, but the last when the runs leave no gap, a bit of
    its mask (`shr`, `and 1`). **Table**: `minTableRuns` (6) runs or more with at most `tableSpanPerRun` (4) values for each
    run (and `maxTableSpan` of them) are a `switch.table`: a `switch` whose case values are consecutive from the first one's
    (the verifier holds it to that), the gaps the fallback's edge, which native code makes of an indexed jump (see "The machine
    IR"). **Tree**: the rest are halves of the runs, `cmp.lt` at the first value of the middle run, down to chains of
    `maxRangeRuns`. A chain's tests keep the order of the source, an arm's runs together; a chain of at most `maxRangeRuns`
    tests of one value each that none of the above serves is left as it is, and the pass looks for chains only in a function
    with as many small blocks that end in a test for equality as a chain has beyond its first (`mayHoldSwitch`). The pass cleans up
    after itself: the comparison that the branch of a lowered chain's first block was on, and the constants only it read, are removed
    by the pass (`dropTest`), and the blocks no edge goes to any more are left out by the edit that writes the function. A jump
    threading and a fold follow it, and the passes before it since the last fold, only in a function that they left with a block
    whose one edge in is the jump of another, or with a `branch` or `switch` whose edges all land in one block with the same arguments past blocks that hold nothing (`ir.LoneJumps`), which the fold lays out in that block or makes a `jump`. (A
    fold and a jump threading after each function that the pass changed, and the rewrite of chains that it left the same, made
    a self-build, `selfab --full` with 21 runs, 1.024 times as long, of which the pass's own phase was 28 ms of 9.7 s of task time, the
    threading 53 ms and the fold 46 ms: the compilers that `selfab` times are built by the seed, so the forms are not in
    their code, and what it measures is the pass's work on `maxon-bin/`; now it is 1.008 times as long, pairs 0.981-1.028. A
    compiler that holds the forms in its own code, with the pass off, builds `maxon-bin/` 2.7% faster in wall time than one that does not.)
    The thresholds are measured on an
    i7-8700 (x64 Windows), 20 million calls of a function of dense arms through a function value, `random` for values of an LCG,
    `cycle` for `i mod (n + 1)`, in nanoseconds a call: a chain at 3, 5, 8, 16 and 32 arms 15.7, 16.7, 17.6, 19.0, 21.1
    random and 8.9, 9.5, 10.0, 11.2 to 11.8, 13.5 cycle; a table 17.2 at 5, 18.0 at 8, 18.5 at 16 and 19.1 at 32 random and 9.0, 9.0, 9.1,
    9.3 cycle, so a chain wins on values that no pattern predicts up to about 14 arms and a table on a cycle from 5, and the
    two are level on an even mix at 5; a tree of halves (leaves of 3) is 24.7 at 32 random and 10.0 cycle, worse than the chain on
    random values, and is used only where the values are too far apart for a table. Two arms of 8, 16 and 40 consecutive values
    taken alternately cost 14.6 to 15.3 random as a table and 14.6 to 14.9 as masks, and 9.1 to 11.6 cycle as a table and 9.3 to
    10.6 as masks (the same, within the noise of the runs). A
    progression of 3 values is 10.7 random and 7.2 cycle computed against 15.2 and 8.1 tested, 5 values 10.0 and 7.2 against
    16.2 and 8.7, and a table of 6 and 16 constants 9.8 and 9.3 random and 7.3 cycle against 17.4 and 18.4 random and 7.7 as an
    indexed jump. `tools/gen/ir`'s own dispatches (`instrDef`, `instrReads` and the others) stay the tree of halves of c9c3c3e9: as flat
    chains the pass makes each one indexed jump, and a self-build (`selfab --full`, 21 runs) is 1.036 times as long (pairs
    1.013-1.068) as with the tree.

  They share one analysis, found again only after a pass that changed the function, and an edit that only removes
  instructions moves the rest down in place. On `maxon-bin` they rotate 598 loops, move 13,032 operations out of loops (once
  for each loop an operation leaves) and remove 62,900, for about 150 ms of the build's task time (the analyses 50, rotation
  20, code motion 45, elimination 40), which the emit stage of the compiler they build gives back
  in part; the instruction selection's push also reads an array's length once when the index is that length.
- **E5001 and the optimizations.** E5001 is a property of the program as written: a hot loop that needs more registers
  than the target has with its calls as calls. A function compiles in one of two ways, optimized or refused with E5001,
  and an optimization never makes a loop fail: with a call, the values live across it were in memory across it (the call
  tier of spilling), across a copy of a leaf or an expanded primitive they are not, a value moved out of a loop or merged
  with one before it lives across the loop, and a rule of `pressure.rules` holds one more value than the division it
  replaces. Maxon checks a pressure budget only for its wrapper and called-once rules and none for leaves. Here two steps
  keep the optimizations within the registers:
  - Code motion and elimination record each value they make live where the program did not hold it
    (`ir.IrFunction.lengthened`: one moved out of a loop, one that a later computation of it was merged into), and
    spilling reloads those first in a hot loop over its pool, before its E5001 test (tier 4 of "Liveness, spilling and
    E5001"). A reload stands where the program computed the value, as one load in place of the program's own read or the
    operation it took out, so a hoist or a merge that does not fit is undone in that loop alone, and the other loops and
    the straight-line code keep theirs. That decision is the allocator's own count of the machine code, so no estimate
    at the IR can disagree with it.
  - Where a hot loop is still over its pool, its function's source form decides: the IR it had before the expansion,
    the rules of `pressure.rules`, the copies and the passes after them, which `opt.sourceOf` makes where the emit asks
    the driver for it (`backend.SourceForms`) by lowering the function again from its declaration and running the passes
    before it, which never make an instruction hold more values at once than the code they replace
    (`maxon-bin/opt/optimizer.maxon`) and give the IR they gave at the lower (a cache hit links a unit and runs no emit, so an
    emit always has its module's checked state). The emit selects and spills the same body of it only as far as the
    E5001 test, writing nothing (`HotLoops.test`, `selectOrRefuse`): where that refuses a loop, the refusal is the E5001
    reported, which counts the program's own variables; where it does not, the optimized function is compiled with its
    loops spilled as any other code (`HotLoops.spill`), which `--timings` counts as a function with hot loops spilled.

  So a function is refused only where its source form is refused by the same test (`refuseHotLoops`), and a program that
  compiles without the optimizations compiles with them, optimized: no other form of a function is ever compiled, and
  the invariant needs no check of its own. `tests/run/a-hot-loop-that-fits-with-its-calls-compiles-with-their-copies.maxon`
  is a loop whose copies of a leaf need more registers than the loop with its calls, and so is a loop of the `main` of
  `tests/run/array-methods.maxon`, which holds fifteen values once its element reads are expanded, and the loops of
  `tests/run/a-loop-at-the-pools-edge-divides-by-a-constant.maxon`, which fit with the division and not with its
  multiply: each is spilled where the source form fits. On `maxon-bin`, tier 4 reloads values in the loops of seven
  functions, and no function needs its source form.
- Every slot and register is `scalar` or `managed`, so a pass can find every reference to a heap object.
- Checks are explicit, and only the ones the range analysis could not rule out are there (see "Checked arithmetic" in SUBSET.md): a range
  check, a divisor that may be 0 and a shift count that may be negative are each a `guard` with its bound, an index of an
  array, a byte array or a string is a `bounds` against its length, and a `bin` or a `neg` whose result may not fit the
  word is checked. Each of them names the block it goes to when the check fails, `else b4`,
  which is the only way an instruction leaves its block before its end: there the failure drops what it leaves and goes to the
  handler of its `try`, or returns the error with `throw`. A function that throws returns its error beside its value, 0 when it
  returned and the error's case plus 1 when it failed (`r10` in the executable), and a `call` of one names the register that
  receives it (`error %7`). An allocation is `alloc`, which names the size of the box and the type of the value it holds (`alloc 24 Pair`; `<invalid>` for words that no type owns), and a build given `--sanitize` names the box by it in what it reports.
- An instruction is one fixed-size record (`ir.Instr`): an opcode, three registers, a small index, an immediate and two bytes
  (`sub` and `flags`) whose meaning the opcode says (the IR table, `maxon-bin/ir/ops.tsv`, has it, and the getters of each
  opcode such as `binLeft(x)` read the fields by their operands' names), and a terminator is a record of its own (`ir.Term`).
  What does not fit a record (a type, a callee, a string, the arguments of a call, the cases of a switch) is in the function's
  pools (`args`, `types`, `callees`, `strings`, `cases`), which an instruction indexes; a block, a register, a slot and a case
  are indexes too. The opcodes are a closed set, and a pass that handles them all implements `ir.InstrVisitor` and
  `ir.TermVisitor` (`ir.visitInstr`, `ir.visitTerm`), so an opcode added to the table fails the build there.
- A function's IR is made by an `ir.Builder`, which collects the instructions in the order they are emitted, whichever block
  they are for, and `finish` lays them out block after block (a block nothing reaches is dropped and the others are numbered
  from 0). A failure edge into a block that another edge also enters, such as the two guards of a cast that share one failure,
  gets a block of its own at the end that jumps there, so the verifier's last rule holds of all lowered IR. A behaviour's body (a service's message) and a closure's body are each an `IrFunction` of its own in `bodies` of the function around it.
- `--emit-ir` prints a module's IR (`ir.moduleIrText`).
- **Spans.** A build that writes debug info (`Project.keepsSpans`) keeps the source position of each instruction in a column beside the
  instructions, `IrFunction.spans`, by instruction index, never in the record: one word, the offset in its module's text and an
  origin among `IrFunction.origins`, which names the module and the inline site (`maxon-bin/ir/spans.maxon`). Any other build leaves the column empty and no pass touches it. See "Debug info" for how
  each pass carries it.
- The verifier (`ir.verifyIr`, `maxon-bin/ir/verify.maxon`) checks the rules every pass must keep: the flow is reducible, every
  edge back going to a block that dominates its source, so a loop is entered at its header alone (`Verifier.reducible`;
  the threading never moves an edge past a loop's header for this); each register is defined once; every definition
  dominates its uses; an edge passes as many arguments as its target has parameters, each of the parameter's
  kind, and the entry has none; an edge that leaves its block before its end (an `else`) passes no arguments and is the
  only edge into its target; every frame box an instruction names is one the function's frame holds
  (`Verifier.frameBoxesInFrame`); and no address in the function's own frame (a slot's, `slotaddr`, or a frame box's, and what an
  offset, an element address or a block parameter makes of one) leaves with the return: none is returned by a function that
  lends its result or as a value that holds it, and none is stored through an address its caller gave (a parameter or what one
  leads to), such as the area a result held in place is written to (`Verifier.frameStaysHome`). A frame area is left out, being
  also what `__Raw.frameBuffer` gives the program, as is a word that a function lending nothing returns, which raw memory's
  `__Raw.addressOf` may make of a slot. On the IR the optimizer leaves it also checks that a register holding a module
  constant (`datum`), or a projection of one (a use `ir.operandUse` calls `projects`), is never written, changed or taken, and
  is not returned by a function that does not lend its result (`Verifier.datumsStayFrozen`), and, of a function the fold ran
  on (one with no refusal), that no block but the entry has as its one edge in the jump of another block, which the fold
  lays out in that block (`Verifier.noLoneJumps`), so a pass after the last fold that leaves one fails `--verify-ir`. It checks them over `ir.Flow` (`maxon-bin/ir/flow.maxon`), the analysis that the optimizer builds on
  too: the blocks cut into segments after each instruction that can fail (whose failure edge leaves from there, and whose
  result is defined only at the start of the next segment), where each register is defined (`Defs`), and the segments'
  `ir.Graph` (`maxon-bin/ir/graph.maxon`): built from an edge list, it holds the successor and predecessor lists as `table.Csr`
  rows (`maxon-bin/table/csr.maxon`, the one compressed-row type the compiler builds and walks), the reverse postorder with the
  retreating edges of the same walk, and the immediate dominators (Lengauer and Tarjan, over the walk's preorder; queried by `commonDominatorOf` and
  `dominates`). The backend's block graph (`MirGraph`) and its slot zeroing hold the same `ir.Graph`, and `ir.GraphLoops`
  finds the natural loops of any of them. Its arrays are reused from one function to the next. `opt.Analysis` adds the dominator tree, the dominance frontiers, the loop nesting depth of each
  segment (natural loops from the retreating edges, each of which must go to a segment that dominates its source: lowering
  makes no irreducible flow, having no goto) and how often each register is read. `selftest` runs the verifier on IR built by hand
  (`maxon-bin/interp/verify.maxtest`), and `--verify-ir` on everything a build lowers, before SSA construction and after the fold pass, and on the optimized IR of every function before code is generated. The interpreter and the backend read every
  argument of an edge before they set a parameter: colouring copies an edge's arguments to the target's parameters as one
  parallel copy.
- What an analysis asks of every operation is generated from the IR table: the registers it reads (`instrReads`, `termReads`,
  the edges' arguments included) and writes (`instrWrites`, a call's error register included). `SuccessorVisitor` gives a
  terminator's edges with their arguments.
- What an instruction does to one of its operands is `ir.operandUse` (`maxon-bin/ir/uses.maxon`), the one answer that the passes
  which remove, merge or move a value ask (copy elision, SSA construction, the slot addresses made slots, the slots a copy may
  keep, the arrays made frame areas, the parameters that leave an array where it is, the verifier's rule of the datums). It is one
  of `reads` (reads what the operand reaches, changes and keeps nothing), `projects` (as `reads`, and the result reaches inside
  the operand, so the asker follows the result), `observes` (the word itself, as a number), `writes` (words already there, so
  nothing grows, moves or is freed), `changes` (may grow, move, replace or free what the operand reaches, not the operand's own
  box), `keeps` (a borrow of the operand outlives the instruction), `takes` (the value moves in and its new owner frees it),
  `lent` (a call does not take it and may change it) and `unstated` (the instruction cannot say: an argument of an import, a
  system call, code or a host call). `takes`, `lent` and `unstated` are out of sight to every asker, and only `takes` and
  `unstated` count as a change of a constant. Of a slot, `writes` replaces its whole value without dropping the one it
  held, and `takes` leaves it holding nothing. The arguments of a direct call or an `async` are answered by what the callee does
  to the parameter word they pass (`ir.paramWordAccess`, which a pass reads once per function through `ir.CallUses`), those of
  a runtime entry by its row's `owns` and Arrays columns (`ir.rtTakes`, `ir.onlyReads`, `ir.writesInPlace`), and those of a
  call through a value or a witness, and those a coroutine owns, by the arguments the call says (below). A terminator's
  operand is not asked.
- **What a call takes, and who owns its result** (`maxon-bin/ir/callownership.maxon`, `maxon-bin/ir/uses.maxon`). Every
  `callvalue` and `callwitness` states the arguments it takes, a set of their places (below), which the printer writes as
  ` takes [1, 2]`, and an `async` those its coroutine owns besides what its callee consumes, ` owns [1]`. A `callwitness`
  whose result the method lends says so with its flag `Lends`, ` lends`; a function type gives its result to the caller, so
  a `callvalue` lends nothing. Lowering writes them from the function type or the requirement, whose conventions every
  function the call reaches was lowered with, and, for an `async`, from what the checker says its coroutine owns
  (`ast.Typing.asyncOwned`); `ir.callOwnership` is the one reader of the set. A call of a runtime entry states the same in
  its row's `owns` column (`ir.rtTakes`, `ir.rtResult`): the arguments it takes, and whether the caller owns what it
  gives, only where `rt.async.error` gave 0 for the same promise, or not at all.
  `ir.CallUses.result` answers for any call whether its result is owned, borrowed or owned under that condition, and
  `ir.CallUses.ownsParameter` whether a function owns a parameter word it loads. `ir.CallUses.learnFunction` reads
  what both ask of a function and its bodies, so one record answers for a whole module. The interpreter holds both
  statements to what runs: a value or witness call's against the parameters of the function it reaches, and a runtime
  entry's against what became of each object it was given and of the one it gave (`maxon-bin/interp/entryownership.maxon`).

| Group | Instructions |
|---|---|
| values | `const`, `str`, `datum` (a constant of the executable's data, see "Constants in the data section"), `load` and `store` (a slot; `store ... borrow` for a borrow), `addr` (a slot's address), `param`, `field`, `setfield` (`setfield ... borrow` for a field that borrows what it holds, a buffer cursor's, which its box neither drops nor copies), `fieldaddr`, `loadat`, `storeat`, `global` |
| arithmetic | `bin` (add, sub, mul, div, mod, and, or, xor, shl, shr; `.u` for unsigned; checked ones have an `else` block), `cmp`, `neg`, `com` (every bit inverted: an integer's `not`; `not` on x64, `mvn` on arm64), `not` (the negation of a bool, which is 0 or 1: a bool's `not`, and a String's or a Character's `!=` of the equality's answer; `xor` with 1 on x64, `eor` on arm64), `bswap` (the low 16, 32 or 64 bits of its operand, the width its second operand says, with their bytes reversed and the bits above them 0), `rotl` and `rotl32` (a word, or its low 32 bits with the rest 0, turned left by a constant: what `(x shl k) or (x shr (64 - k))` and the same of 32 bits masked to them fold to, the latter only of an `x` whose bits above 32 its definition shows are 0, and also what `(x or (x shl 32)) shr n` masked to 32 bits folds to, SHA-256's form, again of such an `x`, the mask going into the operands of an xor of such shifts and a mask of a word that fits 32 bits being the word; `rol` on x64, `extr` on arm64), `ctz` (the count of trailing zeros, 64 of 0; `tzcnt` on x64, `rbit` then `clz` on arm64), `carry.sum`, `carry.carry`, `carry.difference` and `carry.borrow` (of `left + right + carry in`, or `left - right - borrow in`, an in that is not 0 counting as 1: the word, or the carry or borrow out, 0 or 1; `__Builtins.addWithCarry`, `addCarryOut`, `subtractWithBorrow` and `subtractBorrowOut`, library tier. A word and its out of the same three words later in the block are one `add`/`adc` or `sub`/`sbb` on x64 and `adds`/`adcs` or `subs`/`sbcs` on arm64, the out taken by `setb` or `cset`; a word whose in is the out of the pair just before it, with only constants between, reads it from the carry flag, so a chain is one add and then adds with carry; an in of 0 is a plain add, and any other is put in the flag by `neg` of a copy on x64 and a compare on arm64; on arm64 a word that is the constant 0 is read from the zero register, so a row's high word plus its carry in is one `adcs` of it and `xzr`), `guard` |
| collections | `length.array`, `length.string`, `bounds`, `elemaddr`, `elem`, `byte.array`, `byte.string`, `word.array` and `word.string` (a load of 8 to 64 bits, whose width is the last operand), and in a native build's passes after inlining `buffer`, `elemat`, `elemaddrat`, `byteat`, `wordat` (see "The primitives in the IR") |
| floats | `fadd`, `fsub`, `fmul`, `fdiv`, `fcmp`, `fsqrt`, `fround`, `ffloor`, `fceil`, `itof` (`.u` for unsigned), `ftoi` (see "Floats" in SUBSET.md) |
| calls | `call`, `runtime` (a runtime entry, with the `routine` it stores to call later), `alloc`, `when` (a service's message, see "Frozen values and the engine under services in the IR"), `async` (see "Coroutines: async and await" in SUBSET.md), `callvalue` (see "Function values in the IR") |
| function values | `closure`, `funcvalue` (see "Function values in the IR") |
| interface values | `box`, `framebox`, `callwitness`, `istype` (see "Interface values in the IR") |
| ownership | `drop`, `dropslot`, `dropat`, `move`, `moveat`, `copy` (see "Drops") |
| the runtime only | `loadraw.W`, `storeraw.W`, `globaladdr`, `import` (see "The runtime") |

The printer writes the text of a `str`, the name of an `import` and the message of a call's `fails` between double quotes as
Go's `strconv.Quote` writes a string (`Strconv.quote`): a `"` and a `\` get a backslash, a tab, a return, a bell and the other
short controls are `\t`, `\r`, `\a`, `\b`, `\f`, `\n` and `\v`, any other control byte and DEL are `\xNN`, a code point that
does not print (U+0080 to U+009F, a no-break space, U+200B, U+2028) is `\uNNNN`, and a byte that is no well-formed UTF-8 is `\xNN`, so one
line of the IR is one string however its bytes run.

Native code goes from the IR, in SSA form, to machine IR (see "The machine IR") by instruction selection, which the rules of
`maxon-bin/backend/x64.rules` and the helpers of `maxon-bin/backend/isel.maxon` write; register allocation then spills where the
registers do not suffice, refusing a hot loop that needs more registers than the target has (E5001), and gives every
virtual register a register (see "The machine IR"). A frame larger than a page touches each page as it grows, as Windows
requires. Calls use the internal convention of the target table (`maxon-bin/backend/targets.tsv`, maxon's): the integer arguments
in `rcx`, `rdx`, `rax`, `r9`, `rsi` and `rdi` and the float arguments in `xmm0` to `xmm5`, each class counted apart as
maxon counts them (the third float is in `xmm2` however many integers come before it), and the arguments past their
class's registers in one run on the stack in the order of the arguments, pushed right to left, so that the first of them
is nearest the return address, which the caller pops (`placeArgs`); a String argument as two words in a row, the
address of its bytes and its word; the result in `r8`, the word of a String result in `r9`, a float result in `xmm0`, and the
error flag of a function that throws in `r10`; `rbx`, `r12` to `r15` and `xmm6` to `xmm15` are callee-saved, and a
function pushes those it uses. A function copies its parameters out of the argument registers in its prologue
(`Selector.takeParams`), and reads one passed on the stack from the frame. The Win64 ABI applies only to the DLL imports
that the runtime calls on Windows (`import`), none of which takes or returns a float, and the system call convention
(the number in `rax`, up to six words in `rdi`, `rsi`, `rdx`, `r10`, `r8` and `r9`, the result in `rax`, `rcx` and `r11` lost) only to the
system calls that it makes on Linux (`syscall`, `emitSyscall`); System V's host convention is in the table for a later call of a
shared library, which no Linux executable makes.

**Floats across calls.** Which arguments of a call and whether its result are floats is its float signature
(`ir.FloatSignature`, `maxon-bin/ir/convention.maxon`): a set of the places of the float arguments (below) and a
flag (`FloatResult`) of a `call`, a `callvalue` and a `callwitness`, which the printer writes as ` floats [0, 2] returns
float`, and `floatParams` and `floatResult` on each `IrFunction`. The set is no field of the instruction: the function's
call pool (`callStarts`, `callMasks`) holds it, beside the arguments the call takes, by where the call's arguments start in
`args`, in their order, only for a call with a set that is not empty, and `ir.callFloats(f, x)` is its one reader; inlining
and unrolling move both sets with the arguments (`relocationInto`, `IrFunction.copyArgPools`). The interpreter never reads
the floats; selection passes and takes each value in the class they say, and
`--verify-ir` holds each call to the code it reaches where the function shows that code: a `call` to its callee's
declaration, a `callvalue` of a closure or a named function that the function makes, and a `callwitness` on an interface
value that it boxes, to the method of the box's table. A call and every function it can reach read them off one static
signature: a `call` and the function it calls off the function's declaration (`ir.funcSignature`; an instance of a generic
has its types substituted there), a `callvalue` and a closure's body off the function type, with the type arguments of
the code around them applied (`ir.valueSignature`), and a `callwitness` off the requirement as the call sees it, the
interface value's types bound, which the declaration of every method that meets it matches (and the value the box holds,
never a float). A function value of a named function calls its code, whose declaration matches the function type. A
parameter passed by address (`mutates`, `sets`) and a result that `returns borrowed` lends are words. A behaviour's body
takes words, as its thunk passes the words of the behaviour's record, and so do a runtime entry (`runtime`), whose
signature `check runtime` holds to words, `callcode`, the drop and copy routines, the thread start and the entry stub.

**A set of argument places** (`table.ArgSet`, `maxon-bin/table/argset.maxon`) is what a call or a function says of its
arguments by place: which are floats, which are Strings, which are taken or owned. It holds any place of a call, so no
rule limits how many parameters a function has. A set of places below 63 is one word, a bit each. One with a higher place
is a mark and where its words begin in a `table.WideArgs` of its owner (`IrFunction.wideArgs`, `ast.Typing.asyncWide`),
as many words as the call's places need, made only for such a set. `table.withArg` adds a place, `table.hasArg` reads one,
and `table.copiedArgs` copies a set into another owner, which is how inlining and the interpreter's coroutines move one.

Records, and unions held in a box (but a case without a payload, an immortal box of the data, see "The layout table" below),
are heap boxes of 8-byte words (a union's first word is its case index), allocated by the running
thread's heap (`runtime::alloc`, see "Native freeing") and freed by it (`runtime::free`) where their owner dies (see "Drops"); a box is
zeroed when it is allocated. A String is two words (see "The IR"): a literal's bytes live in the executable's read-only data
and are never freed, and any other string's bytes are a buffer on the heap. An enum value is its case index. A constant
whose value is a box lives in the data section (see "Constants in the data section"). The image keeps what nothing writes
and holds no address, the bytes of literals and of the entry stub's texts and the words of float constants, in read-only
data: PE's `.rdata`, a read-only ELF `PT_LOAD` between the code's and the data's, and Mach-O's `__TEXT,__const`; the link
lays out each piece of a unit's data (`DataSection.readOnly`) in one or the other, so a write through a literal faults.

**The layout table** (`maxon-bin/ir/layouts.maxon`) is the one place that says how a value of a type is held and where the parts
of a box lie: a value's form (a word of nothing to drop, a managed word whose 0 is the empty place, or a String's two
words; `ast.valueForm`, `ast.unionForm` and `ast.heldInPlace` in `maxon-bin/ast/holding.maxon`, below the checker, with
the count of an async call's argument words that the back end places, `ast.coroutineWords`), how many words it takes, whether its all-zero value is no value of the type (so an empty slot can be told), its
niche (a bit pattern no value has: a managed word's 0, a ranged integer's word below its least value, an enum's past its
last case, a bool's past true, a String's String niche), and the size of a record's or a union case's box and the offset of each field and payload.
Lowering, the drop and copy routines, the datums, a map's groups, the register kinds and the debug info all ask it, and it
computes each answer from the declarations, so a change of layout is a change of its answers. The offsets of a box's fields
and payloads are walked once per type in a task, which keeps them in its module's type slot (`ast.TypeSlot.recordWords` and
`caseWords`), so a box of n members asked of each costs n, not n².

A union is held as its form says (`ast.UnionForm`): where no case carries a payload, as its case index, a word like an enum's;
where one case carries one integer, enum or bool that has a niche and the only other case carries nothing (`Option with
Count`, an Option of a slot key, `Option with bool`), as that payload, with the niche standing for the other case (a `Count`'s
-1, an enum's case count, a bool's 2; an integer's niche is the word below its least value where an immediate reaches it, so
the test of the case is one compare); where that one payload is a managed word whose 0 no value of it is (`ast.nicheOf`: a
record, an array, an interface value, a closure, a frozen value, a cursor, a map's groups, a promise or a deferred reply,
whose sender's dropped reply is a word that is no cell and not 0; not a union, whose own form may give its 0 a meaning, nor
an unbound type parameter), as in `Option with Place`, an Option of an array, `union Slot` of `held(thing Thing)` and
`lent`, or a union of `plain` and `secure(link Channel)`, as the payload's address, with 0 for the other case (the null
form, `ast.UnionForm.unionNull`): it is a managed word that
drops as its payload, whose drop skips 0, and copies as it (`copyNullUnion`, which keeps 0), so `Option.some` of a box is
the box and `Option.none` is 0, and taking such a union out of a field and putting it back allocates nothing; the interpreter
holds that 0 as one object of its own (`kindNone`, which a comparison sees as 0), since a managed register that holds 0 holds
no value there, and a constant of the data holds it as the datum part `nullNiche`, never as a number. Where that one payload
is held as a String's two words (a String, a Character or a cstring, whose words are those of the String it was made of), as
in `Option with String`, the union is those two words, with the String niche for the
other case (`ast.UnionForm.unionString`, `ast.Niche.nicheString`): a first word of 0 and a second of
`ast.stringNiche`, the bit at `stringInlineShift`, a count of 0 and the lowest bit of the bytes after the eighth, which
no String's word is (the one row `stringNiche` of `abi.tsv`, its invariant stated in `runtime/inline.maxon`: a String of
no bytes holds none in its words, and the scratch word a join builds a short String in has no byte set). Its owned and view
bits are clear, so the union drops and copies as its payload, with the String's own routines and no routine of its own
(`RoutineSet.symbol`), is passed, held, stored and counted exactly as a String is (`ast.valueForm` gives it `formString`),
and `Option.some` of a String is the String and `Option.none` allocates nothing; an array's or a map's empty place stays 0
and 0, which is no value of it. The IR makes the niche with `strniche` and tests it with `isstrniche`, one compare of the
second word, as the interpreter, whose String is an object and no pair of words, cannot see it through a String's words: it
holds the niche as the object of `kindNone`, and a constant of the data holds it as the datum part `stringNiche`. A branch
on `isstrniche`, or on its comparison with 0, is selected as that one compare and a conditional jump on its flags.
Thrown, a union in the null form or in the String form is held in a box of its own (`ir.errorWrapped`, the box a
one-element tuple of the union), since the error channel's 0 says no failure and a word is all it hands on: the throw makes
it, and the handler that names the error takes the union out and frees it. The case without a payload of either form, a
constant (the null form's 0, the String niche), is thrown in the one box of the data that holds it (`ir.emptyErrorDatum`,
the datums `error null` and `error niche`): the throw tests for that case and copies the box, whose copy is itself and whose
drop frees nothing (the error box's routines compare its address with the datum's, `ir.staticErrorBox`), and the handler
makes the case anew rather than move it out, so the throw allocates nothing.

A union of none of the shapes above, of at most seven cases
(`ast.mostTaggedCases`) each with no payload or one payload that `taggedPayload` takes, is one tagged word
(`ast.UnionForm.unionTagged`): the case's key, its declaration index and 1 (`ast.taggedKeyOf`), added to the payload's
address, or the key alone for a case without a payload. A key fits the low three bits, which are 0 in every payload it
takes: a record, an array, a map's groups, a cursor, a frozen value, a promise, a service handle, a function value and an
interface value, each the address of a box that begins on a word. The other payloads are left out, being no box or having
0 as a value: a number, a `bool`, an enum, a String kind, another union, a type parameter and a Reply, whose dropped
deferred reply is the word 1. The word 0 is never a value: it is an empty place, which a drop and a copy leave alone.
An instance of a generic union is judged by its type arguments, and a union of one case that carries a box is such a
word, so `AesBacking` has no box of its own. The union's one routine (`backend.RoutineShape.taggedUnion`) reads the key
and drops or copies the payload at the word less the key. It is a managed value, so it is moved, stored and passed as one
word and thrown as that word, with no bias; the handler that names it owns it. Otherwise a union is held as a box: a
message union, one with a payload case among more than seven, one with a case of two payloads, and one with a payload that
no form above takes (a union or an unbound type parameter has no niche, so an `Option with Option with String` is a box).
A union held as its case index or a niche holds nothing to drop, so it is a
scalar of the IR: `Option.none` and an Option of a number allocate nothing, an array of them is an array of words, and a
match reads the case from the word. A thrown error of such a union is its word plus a bias that makes it nonzero, as an
enum's case plus 1 is (`ir.errorBias`), and the debug info gives it the kind `unionWord`, each case without a payload at
the word that stands for it.

Code that depends on a union's form matches on every member of `ast.UnionForm`, with no default arm, or asks the one
predicate of its question: `ast.heldAsBox` (a box of its case index and payload), `ast.heldAsPayload` (its payload's own
value, which a match binds whole and which drops as the payload), `ast.heldAsTagged` (a tagged word), `ir.emptyMarker` (the word of its empty case, which the
String form has not) and
`ir.errorWrapped` (a thrown error in a box of its own), so a new form fails the build wherever it is not yet decided. A
question of how a value is held asks its form (`ast.valueForm`, `ast.heldAsString` for a String's two words), never what its
type is (`ast.isStringType`).

A case without a payload of a union held in a box is the one immortal box of its case index in the executable's data, the
case index and the word of padding a box of no payload has (`ir.staticCase`, the datum `ir.caseBoxDatum`, named `case`
and the index), which names no type, so every such union shares it, as Go's `runtime.zerobase` is shared; a message union's
case is no such box, since its box is the queued message. Making the case is the copy of that datum, the path a constant
read for an owner takes, and the union's copy routine gives such a box as it is and its drop routine frees nothing of it, so
the case allocates nothing, and a union whose cases hold nothing to drop but has such a case drops by its routine, not by
the free alone. Its case is read with the one load of any box's, and a match, a comparison and the debug info read it as
they read any box. Every place that makes a case of such a union makes it through one function (`caseBox`: a literal and
the error of a send that gives its arguments back), since a box of a payload-free case on the heap would never be freed. The
datum is shared (`ir.Datum.shared`, as is a thrown error's case without a payload, `ir.emptyErrorDatum`), and the
interpreter holds it as native code does: its copy of the datum's object is that object and its drop frees nothing
(`isSharedBox`). It answers no HeapStats count: whether a case, a tuple or an array is a box at all is the optimizer's
decision (its inlining, boxes to slots, frame areas) and the runtime's representation, neither of which the interpreter runs,
so every HeapStats entry halts an interpreted run with the reason `heapCounts` (the family `HeapCounts` of
`maxon-bin/ir/runtime_entries.tsv`).

A record with no destructor whose every field is a word of nothing to drop or a record held in place, and a tuple whose
every element is a word of nothing to drop, is held in place (`ast.heldInPlace`, `maxon-bin/ir/inplace.maxon`), so a function
that returns such a tuple, as ChaCha20's quarter round its four words, writes it to its caller's area with no box: a register holds the address of its words, a scalar of the IR that nothing drops, and every
holder that keeps the value copies the words. A literal and a `.clone()` are a frame area of their own (`framearea`, the
same words each time the frame reaches it) filled with `setfield`s, with no allocation. A local that owns its value keeps
the words in a frame area of its own, which every store to it copies into (`Lowerer.emit` turns the store of a value into
the copy, `storeLocal`), and the slot holds the area's address; a local that borrows (a binding of a part, a `let` of a lent
result) holds the lender's address. A `let` parameter is the address of the caller's words, and a `mutates` or `sets` one
the address of the caller's place, which holds the address of the words, so an assignment through it copies into them. A
function whose result is held in place, and which does not lend it, takes the address of an area after its arguments,
writes the result there before its scopes end and returns the address (`resultWords`, `returnPlaced`); every caller passes
one, so the function has no other way out and costs what its reads do. A returned literal is written straight into the
area, each word read before any is stored (`placedRecordAt`); any other result is copied there. A call passes an area of
its frame; an async call passes a box it makes (`unfilledBox`), which the promise owns once the function returns it, and
which the coroutine frees where the function throws or never starts (`emitAsyncThunk`).
An array keeps the words of each element in its buffer, the element's size apart (`arrayInPlace`, the `rt.recs` entries,
which take that size): an element read is the address of its words, an insert opens a zeroed room and copies the words in,
a remove copies them out to a frame area and closes the room, a swap, a store and an `exchange` copy words, and the
array's drop and copy routines move its buffer's words and nothing else. The element's place, which a `mutates` argument
is given, is a slot that holds the address of the words; the array's primitives take what they consume as its address,
with no box, and the backend writes an element's address in place, an index shifted or multiplied by the size, which
lowering gives as a constant. An array literal of such records is built where it is read, not laid out as data.
An element whose copy is its bytes (`ir.plainElementBytes`: a byte, a word of nothing to drop, or such a record's words) is
copied with the rest of its span in one copy of the bytes: a slice (`ir.appendSpan`) calls `rt.array.appendSpan`, which
makes the room once, and the array's copy routine copies its buffer whole (`copyPlain`). Any other element, a String or a
box, is copied one at a time, a slice's into room reserved for the span first. An append copies nothing: it consumes its
argument, and `rt.array.appendMoved` moves every element in by one copy of the bytes, whatever the element, and leaves the
argument with none, so that its drop frees its buffer and drops nothing (`ir.arrayAppendMove`).
An append whose argument is the copy of a view made for it alone, `out.append(source.slice(a, endIndex: b).toArray())`, or
the same under a try whose fallback leaves (`ast.TryFailure.transparent`), is the view's making, a failure of its bounds going where
the try sends it before anything is appended, and then one span copied straight from the view's array
(`ir.appendViewOf`): no array is made for the copy, and the elements are copied once. A buffer's slice made for an append
is fused the same way (`ir.appendSliceOf`).
A record of any kind but a tuple keeps the words of a field held in place among its own, one after another in
declaration order (`ir.inlineFieldWords`; `recordFieldOffset` counts them), so records nest at any depth up to
`deepestInline`: a field read is the address of the field's words (`fieldaddr`, a borrow of the record), an assignment
and a literal copy the words in, the field's place is a slot that holds their address, the record's drop routine skips
them and its copy routine copies them as words, and a constant record with such a field is laid out with the field's words
among its own (see "Constants in the data section"). A field
declared as an instance over its record's type parameters (`Wrapper with T`) is a box in every instance. `ir.holding`
(`Holder`, `Holding`) answers, in one place built from these predicates, how a holder keeps a value of a type, and the debug
info takes every one of its answers from it by matching on all of them; the lowering still asks `ast.heldInPlace`,
`inlineFieldWords` and `ast.packsByte` directly, and must agree with it.
Every other holder keeps the value as a managed word, the address of a box of its words that it owns, as every record was
held before: a payload, a half of a map's pair, a capture of a closure, an argument
of a message, the contents of an interface value or of a frozen value, and an argument that a
parameter consumes, since a callee may keep what it consumes past the caller's frame (a coroutine, a behaviour): the value
goes into the holder as a copy of its words into a new box (`boxed`), is read from it as the box's address, which is the address of
its words, and leaves it, by a remove, a take or the start of a function that consumes it, as a copy in a frame area and a
drop of the box (`unboxed`, `adoptPlaced`). `exchange` copies the place's words out and the new ones in.

### Constants in the data section

A constant whose value is a box built only of what is known before the program runs (a top-level or `static let`, and each
raw value of an enum or a union whose raw values are records) is laid out once, at compile time, in the executable's data,
and read from there (`ir.Datum`, the `datum` instruction). `ir.datumOf` (`maxon-bin/ir/datums.maxon`) is the one place that decides
it: it lays out integers and floats that the checker knows, `bool`s, enum cases, plain strings, records and tuples (with
their fields' defaults, and a field held in place as its words among the record's, at any depth), cases of a union with no payload, array literals (a packed one as bytes) of elements that are not held in place (`ast.arrayInData`, which the checker asks too) and byte string literals, `.clone()` of these, the
other constants they name (laid out again inside this one) and calls of a literal factory, whose body is read with its
parameters bound to the arguments. An empty or fixed-length array that a module-level or `static let` makes with `create` of an
`Array` or a `FixedArray` (`Names.create(0)`, `Nums.create(3)`, `Buf.create(4)`, `Buf.create(3, value: 7)`), or with an empty
literal (`Names{}`), and a case of a union with a payload (`Op.add(1)`, `Hold.owned(9)`) are static data too, as maxon's
initializer may make them: neither calls a function the program or the library declares, so the array is laid out as
lowering would make it (a count of zero elements, or of copies of the value, each laid out again; `create(n, zeroed: false)` is
the empty array with room for `n`, zeros in the data, so its `capacity()` is `n`) and the case as its form holds it (its
box, or a tagged word of its payload's box), with nothing run
before `main`. Everything else is built where it is read, as before: a number, a string or a function value
as the whole constant (a number is a constant of the code and a string a literal already), and a constant that holds an
interpolated string, a map or a list, a function value or a closure, a value boxed into an interface, a
conditional or a match, or an operator or a cast the checker does not fold. The raw values of an enum or a union are data
only when every case's is, so a read has the same owner whatever the case.
A module-level or `static let` that calls `create` of a `Set`, a `Map` or a `List` is refused with `E3220`, as maxon's
initializer is (`specs/static-variables.md`); one made from a literal (`Names from ["a"]` of a `Set`) is built where it is read.

A datum is one piece of the data, its boxes laid out as lowering would build them on the heap (a record's words padded as
`boxBytes` pads them, a field held in place among them, an array's header and buffer) followed by its strings, named
`const <module>::<name>` or `raw <type>.<case>`. It holds only the boxes its value reaches. Every unit that reads it defines it and the link keeps one, as it does an instance. The words that hold an
address of the piece are written by the link and listed in the image's base relocations (`.reloc`, `IMAGE_REL_BASED_DIR64`
entries in blocks of a page, in address order), so the loader moves them with the image. The data section stays writable and a
constant has no count and no marker: the checker refuses writing a constant or moving a part out of it (`E2013`, `E3901`), a
read that only borrows reads the data, and so does a `let` bound to the constant, of a type that owns heap (`let names =
NAMES`, `let origin = Pt.ORIGIN`, a module's own constant or another's): the let is lent the datum, as a let bound to `get`
is lent an element (see "Where it differs from Maxon" in DIFFERENCES.md), and owns nothing, so a use that must own it (returned, stored in a
field or a collection, given to a `consumes` parameter, moved) is `E3900`, which `fix` mends with `.clone()` at the use, as
for the element; here the copy is the only change that keeps the meaning, since nothing changes the datum. Any other read that takes the value (a `var`, a `consumes` argument, a box of an interface) takes a copy
(`settle`), so nothing ever drops, counts or writes a datum, and the strings it holds own nothing, as every literal's word
says. How a constant is held is one decision, `ast.ConstForm` (built where it is read, a word, a box of the data, or
assumed), made by one walk (`ast.checkedForm`) that the checker runs when it types each constant and keeps in
`ConstValue.form`, so a module that reads another's constant knows it from that module's tables; lowering lays out a
datum exactly where that form is a box (`ast.constantForm`), and its layout (`ir.datumWord`) decides nothing. A union held
in no box is a word, its payload's or the word of its case (a niche, the String niche, the null form's 0), and a tagged
word is a datum part that names the payload's box and adds the key, or holds the key alone. A field's
default and a literal factory's body, typed later or in another module, are taken as known, and the constant's form is
assumed: lowering walks it again over every module's typing and body, and may build it where it is read after all, so a
binding keeps what a read of it makes until its block ends, as it keeps a built constant's (`check.builtAtRead`,
`ir.keepValue`), and a let lent one that lowering builds owns it, still only read there. A constant built where it is read (a map, a list, an interpolated string, ...) gives a `let` a value of its own, as before. The interpreter makes each datum once by its symbol, as immortal objects, and reports a
drop of one, a store into one or a move out of one as a violation.

### The primitives in the IR

An `Array` (see "Primitives" in SUBSET.md) is a heap box that only runtime entries touch, so the IR holds no
layout of them: an operation is a `runtime` call of a named entry (`maxon-bin/ir/runtime_entries.tsv`), and the interpreter and the
runtime each implement the entries. The element is always visible in the call:

- An entry that takes an element **moves it in** (`rt.array.insert`), one
  that returns an element **moves it out** (`rt.array.remove`), and `rt.<primitive>.elem`
  returns the **address** of an element: a borrow, valid until the next call that changes the primitive. A `get` or a `set`
  is that call and a `loadat` or a `storeat`, and an element lent to a `mutates` argument is the address itself. A value that changes the primitive
  is computed before the address is taken, which is what the ownership pass's exclusivity rules guarantee at the source.
- **The expansion of the primitives** (`maxon-bin/opt/expand.maxon`, maxon's `inlineManagedPrimitives`) writes the common case of
  the entries that read a length or an element of an array, a byte array or a string as operations of the IR, so that the
  optimizer, instruction selection and the register allocator see loads and no call: `length.array %a` and `length.string
  %s` read the count (`rt.array.len`, `rt.bytes.len`, `rt.str.len`), `bounds %i, %n else b7` goes to `b7` unless `%i` is
  below `%n` (unsigned, so a negative index is past every length), `elemaddr %a, %i shl 3` is the address of the element of an
  array of words (`rt.array.elem`) and `elemaddr %a, %i shl 4` of an array of Strings (`rt.strs.elem`), `elem %a, %i shl s`
  reads it where only the `loadat` right after the call reads the address (a scalar, or a managed element or a String lent
  as `loadat` lends it), and `byte.array %a, %i` and `byte.string %s, %i` read a byte
  (`rt.bytes.get`, `rt.str.byteAt`). A read of an element is a `length`, a `bounds` and the read; the failure block of the
  `bounds`, one per read after the function's blocks, makes the call that was there and a `trap`: called there, the entry
  traps with its own message and exit code, natively and under the interpreter, so a miss fails exactly as before. An ordered word of a constant width of 2, 4 or 8 bytes (`__Builtins.readLittleEndian(bytes, at, 8)`) is lowered as a `length`, a compare and a branch for each of its first and last bytes to be below it (two branches, not a bool of both), and `word.array %a, %i, 64` (of 8, 16 or 32 bits too), one load of the bytes, which a native build splits into `buffer` (`strbytes` of a String) and `wordat`, the load at the address plus the index; a big-endian one (`readBigEndian`) then reverses them, `bswap %w, 64` (`bswap` on x64, `rev` on arm64), of the width read, which is no shift of the bytes not read: a word of 4 bytes is `bswap` of the 32-bit register on x64 and `rev` of a `w` register on arm64, whose upper half they clear, and one of 2 bytes is `rol r16, 8` and `rev16` (see "Words of bytes" in SUBSET.md); a word outside the array fails with `indexOutOfBounds` where it is, with no call and no slot (so the read is a leaf that its callers copy), and a variable width always calls `rt.bytes.readWord`, which fails with the index.
  Selection writes a `length` as a load, a `bounds` as a compare and a branch that ends its block (`emitBounds`: an edge
  in the middle of a block would keep what the trap block reads live to the block's end), and an element as a load of the
  buffer's address and an indexed access (`[data + index*8]`, `[data + index]`; a string's bytes are in its box, so a
  byte of one is the access alone). Every
  other entry stays a call: growth, insertion, removal, the byte write, lists. Where an index is proved
  (inside a `FixedArray` by the checker, or by the test of a `try` around `get` and `set`), lowering writes the entry's call
  `proven` (`runtime rt.array.elem(%a, %i) proven`), which the expansion makes the access alone, with no `length` or
  `bounds`: lowering writes calls only, so the source form holds every call the expansion takes out. A `get`, `set`, `first`
  or `last` of an array (of words, Strings, records held in place or bytes, not of a slot array) whose `try` has a panic with a
  constant message as its `otherwise`, the accessor of a table's `return try foos.get(at) otherwise panic("Owner.foos: ...")`,
  is the checked element entry, carrying the panic: `runtime rt.recs.elem(%a, %i, %n) fails "Owner.foos: ..."
  at file.maxon:12`. The failure is no field of the instruction but the function's failure pool (`IrFunction.failStarts`,
  `failTexts`), which holds the strings of the site and the message by where the call's arguments start, as the call pool
  holds a call's float signature, and moves with the arguments when inlining copies the call. The access is then the
  entry's operations, which the expansion and the range analysis treat as an access's, and no length, compare, branch
  and cold block of its own; where the index is outside, the expansion's trap block (`str`, `str`, `rt.panicAt`, reading
  nothing of the function's, so the check of a loop's constant index still leaves the loop), the backend's slow path and
  the interpreter's entry make `rt.panicAt` with the site and the message, as the `try` would have, instead of the entry's
  trap. The site is the panic's own line, also in a copy of the accessor. The interpreter runs the expanded form (the driver expands the IR it keeps for it, as
  lowered), each operation on its model of the collection: a `bounds` by the IR's own meaning (`ir.evalBounds`), as the fold
  decides one whose operands are constants, and an element by the cell its entry's address would name, so its checks of a
  stale or freed box and of a borrow a call is still waiting to use (`elemaddr` and `elem` open a window as `loadat` does)
  are those of the call; none of the passes after inlining run on the interpreter's IR, so the `buffer`, `elemat`,
  `elemaddrat`, `byteat` and `wordat` that the split of the element accesses makes reach only the backend. A native build expands each function after the fold, before leaf inlining; with no call left in
  a loop, a loop that the call let compile may need more registers than x64 has, so the function's IR before the expansion
  is its source form, whose loops decide E5001 (see "E5001 and the optimizations").
- An array whose element is an integer that fits in a byte (`ByteArray`, `Array with Byte`) or an enum of at most 256 cases,
  whose value is its ordinal, packs one byte to an element, so it
  calls the `rt.bytes.*` entries instead of `rt.array.*`: `rt.bytes.get` and `rt.bytes.set` in place of the address of an
  element, and its own `insert`, `remove`, `append` (the bytes of the array it consumes), `appendStr` and `toString`. `ast.packsBytes` decides
  it and `arrayPacked` (`maxon-bin/ir/arrays.maxon`) is the one place lowering asks, so every array operation goes through it. A byte
  has no word address: an element lent to a `mutates` argument is a slot that holds the byte, which is stored back into the element after the
  call returns, on its failure path too.
- A function that returns a borrowed place (`returns borrowed T`) returns the word its `let` borrow would be passed as:
  the box of a managed value (for the contents of a frozen value, the box `rt.frozen.get` reads out of it), which
  neither it nor its caller drops (`IrFunction.lendsResult`), and the value of a scalar. It is not an address, which a
  byte of a packed array and a `let` parameter do not have beyond the call. A call of it is an ordinary call that
  returns a word; the caller reads through the box as through a `let` parameter, and the optimizer and the register
  allocator see nothing new. The interpreter holds such a return to giving a live value that an owner still holds, where
  any other return must give one that nothing owns.
- An entry that is given an index, a key or a slot key that names nothing traps. The queries that cannot miss
  (`rt.<primitive>.len`) are what lowering tests before it calls an entry
  that would trap, failing with the operation's error when the test fails (see "Primitives" in SUBSET.md).
- A search over an array's elements (`contains`, `containsSequence`, `equals`) is lowered inline as a counted loop that leaves it at
  the first element that decides the answer (`leaveLoopWhen` in `maxon-bin/ir/arrays.maxon`, the one place a lowered search stops): the
  first equal element for `contains` and `containsSequence`, the first unequal one for `equals`. The answer is then no value the
  loop carries, and a caller that tests it branches from the loop's exit.
- A slot key is a word, never 0. An entry that returns one returns 0 for none, where the operation fails.
- **The OS entries** (`rt.os.*`) take and give Strings and arrays, never a record or a union: lowering takes the String out of a
  `FilePath` and makes the `FilePath`s and the `CollectedOutput` from what the entry gives, so no entry knows
  the layout of a record. An entry that can fail takes last the address of a word, a slot of the caller's, which it sets to the
  case plus 1 of the operation's error or to 0, and lowering branches on it as on the error of a throwing call. The runtime
  tells a failure from the system's error under it (not found, access denied, busy, already exists, or another), and each
  operation names the case of its own error that each failure is (the runtime's `failureCases`).
- `clone()` is one instruction, `%r = copy %s T` (see "Drops"), whatever `T` is: a record, a union, a string or a primitive.
  What it does to each part is code that depends on the type, so it is a routine of its own for each type that the backend makes
  (below) and the interpreter does by the shape of the value; a copy of an array copies every element by its own type.
- A `SlotKey with T` is `scalar`; everything else here is `managed`.

**Native.** The array, the byte array and the OS entries have code: the entries are functions of `runtime/` (`arrays.maxon`,
`bytes.maxon`, `os.maxon`, `subprocess.maxon`) that the program links like any other function. An array is a box of three
words, the length, the capacity and the address of its elements, which are 8-byte words; `rt.array.insert` grows it by the growth policy
(see "Text" in SUBSET.md) and shifts what follows, and frees the buffer it leaves (the elements moved to the new one, so only the buffer goes), and
`rt.array.remove` hands the element it removes to the caller, who owns it. `rt.array.fill` appends a number of copies of a word that needs no copy of its own, and `rt.bytes.fill` of a byte, each making the room once and writing it in one pass, sixteen bytes to a store: an array of a scalar that `create(n)`, `resize`, `filled`, `growFilled` or `refill` makes or grows, and the words of a buffer of groups, are that one call, and so are the zeroed elements of an array of Strings (`rt.strs.fill`) or of records held in place (`rt.recs.fill`), whose zero is all zero bytes too (`ir.arrayFillZero`). Only an element that has a copy of its own (a String, a record, anything managed) is filled one copy at a time. `rt.array.shrink` sets the length of an array or a byte array and keeps the buffer: `clear` and `truncate` of an element that needs no drop are that one call, and of an element that owns something they drop each element in place, last first, in one loop in the IR (`arrayShrinkTo`), and then call it. A byte array has the same three words, with a buffer
of one byte to an element; its copy and drop routines copy and free the buffer whole.

**Co-allocated buffers.** An array or a byte array made for a count it is told, `create(n)`, `create(n, zeroed: false)`,
`filled`, a literal, a slice, a buffer of groups, a String's bytes (`toByteArray`, `addressableBytes`, a byte string
literal) or `Directory.list`'s, is `rt.array.newWith` (or `rt.bytes.newWith`) in place of a new array and its reserve, and a
copy routine's copy of an array is `rt.array.room`, its length and its capacity the source's length. Both are the runtime's
one constructor of array room (`arrayRoom`): where the elements take at most `arrayInlineBytes` (232) bytes the box and the
buffer are one allocation, the buffer the address right after the box's three words (`heldInBox`), so the pair is at most 256
bytes, the last of the heap's word-sized classes, and is never rounded up to the next one; past that a box and a buffer of the
heap's, and a box alone for none. The room is not zeroed (see "Native freeing", the heap). The address stays in
the box's third word, so nothing that reads an element changes. A buffer held in its box is never freed, grown in place or
handed to the heap as a block: when the array outgrows it, its elements move to a buffer of the heap's (`collectionMove`) and
the bytes stay in the box unused, and a drop frees the buffer only when it is not the box's own (`freeBuffer`). An array made
empty is a box alone until its first push, as is a copy of an empty one: in a build of `maxon-bin/` three
quarters of the arrays made empty are dropped empty. A function's own array of a constant count stays a frame area
(`maxon-bin/opt/arrayframes.maxon` reads the count of `rt.array.newWith`), and the interpreter, whose objects stand for boxes
whatever their buffers, counts one allocation for an array either way
(`tests/run/an-array-made-for-a-small-count-is-one-allocation.maxon`).

### Frozen values and the engine under services in the IR

A frozen value is a box with a count of owners, so it is the one kind of value that more than one place owns
(`maxon-bin/ir/runtime_entries.tsv`):

| Entry | Does |
|---|---|
| `rt.frozen.freeze(v)` | moves `v` into a new box with a count of 1 |
| `rt.frozen.get(f)` | lends what `f` holds, valid while `f` is held: how every read through a frozen value begins |
| `rt.share(f)` | the same box, with the count raised by 1: another owner, which is `share` and the `clone()` of a frozen value |

Dropping an owner (`drop`, `dropslot`, `dropat` of a `frozen with T`) lowers the count by 1, and the box is freed with what
it holds when the count reaches 0. A scalar can be held (`frozen with T` with `T` a scalar in an instance of a generic).

**Native.** `rt.frozen.freeze` is a function of `runtime/frozen.maxon`: one allocation and the stores of the header and the
value, whatever the value holds (layouts `frozen*Offset` of `maxon-bin/backend/abi.tsv`). `rt.frozen.get` is written in place by the
backend, a load of the box's value that leaves the count alone, so a read or a borrow through a frozen value costs nothing
more. `rt.share` (and the copy routine of `frozen with T` and of a function type, `backend.copyShared`) adds 1 to the count
with one `lock xadd`. The drop routine of `frozen with T` (`backend.dropFrozen`) subtracts 1 with one `lock xadd`, and the
owner that found 1 there frees the box and then drops the value with the drop routine of `T`. A string literal owns
nothing inside a frozen value either, since dropping it is the string's drop.

**The engine under services.** A service's message runs as a **behaviour** of Verona's behaviour-oriented concurrency
(Cheeseman et al., OOPSLA 2023) on the service's record, which holds the state (see "Services" in SUBSET.md): Verona's cown, of
which a service is the only kind.
Every send, reply, factory run, stop and posted message lowers to one instruction, `when body service [%record]
captures [%a, %b]` (`maxon-bin/ir/services.maxon`), which a program does not write. Each capture is a value that moves in: a managed one
was moved out of its owner by the instruction before, so it is in flight. **The body is a function of its own**, in
`IrFunction.bodies` of the function around it and printed after it: its parameters are the address of the state, as a
`mutates` parameter has, then the captures, which it owns as a `consumes` parameter does and drops at its end. It returns
nothing, and nothing waits for it. Its name is the enclosing function's with `$when` and a number, in the order the bodies
are made (`ast.behaviourName`).

The instruction allocates the behaviour's **record** (`backend.emitWhen`; layouts `behaviour*Offset` and `request*Offset`
of `maxon-bin/backend/abi.tsv`): a link for the run queue, `run` (the address of the body's thunk) and a request slot
`{service, next, owner}` that the runtime fills in, then the service's record and the captures, a word each, which move
into the record. It hands the record to `rt.service.acquire` (`runtime/mailbox.maxon`): the slot is
exchanged into the service's `tail`, and the behaviour is runnable at once when the service was idle, or else
when the release of the behaviour ahead of it finds it linked. There is no lock word: a service's mailbox is the chain of
request slots. The **thunk** (`run <body>`, `backend.emitBehaviourThunk`, written with each behaviour body) calls the body
with the address of the state and the captures; then `rt.behaviour.release` hands the service to the slot linked after it
(or sets its `tail` back to 0 by a compare-exchange when none is); then the thunk drops the behaviour's hold on the
service, and frees the record. Messages that one thread sends to one service run in that order; messages to different
services run in parallel.

### Function values in the IR

A function value is one word, the address of a **closure**: a box of a count of the values that share it, the address of
the code to call, the address of the routine that drops what it owns (0 for none), and then what it captured, a word each
(`maxon-bin/backend/abi.tsv`'s `closure*Offset` rows). A function named as a value is a closure too, with nothing captured and nothing
to drop: one representation means a call through any value is the same indirect call, at the price of an allocation where
a function is named as a value; a static, immortal box for it would save that and is not built.

| Instruction | Does |
|---|---|
| `%r = closure body [%a, %b]` | a new closure of the body `body` of the function, holding the captures `%a` and `%b`: it owns each that the body's `captureOwned` says it owns, which was moved out of its owner by the instruction before, and holds the others as they are, a scalar it copied, a borrow, or the address of a variable that a mutating closure changes |
| `%r = funcvalue f` | a new closure of the function `f`, which captures nothing |
| `%r = callvalue(%c, %x, %y)` | calls the code that the closure `%c` holds with `%c` first and then the arguments |

**The body is a function of its own**, in `bodies` of the function around it and printed after it, named for it with `$fn`
and its number among the bodies (`main$fn0`). It takes the closure first and its parameters after it, and reads what it
captured from the closure (`field %c+24`), which keeps it for every call: a capture is a borrow in the body, and one that a
mutating closure changes is the address of the variable, which the body reads and writes through as it does a `mutates`
parameter. Native code passes the closure last (`emitCallValue`, and `paramPosition` in the body), after the arguments in
the registers or farthest from the return address on the stack, so the code of a named function, which takes only its
parameters, never reaches it: `callvalue` needs no case for it, and the interpreter skips it for one.

Copying a function value (`copy %s F`, which `clone()`, a consumed place of a function type and the copy of what holds one are) adds 1 to the count and gives the
same box; dropping one subtracts 1, and the last runs the closure's drop routine and frees the box. Every function type has
the same two routines (`backend.dropClosure`, `copyClosure`), and the drop routine of a closure's captures is made with its
body (`backend.emitCaptureDrop`), named `captures` and the body's symbol, since its types are the body's and no function
type names them. Natively the count is stepped by one locked add (`lock xadd`), as a frozen value's is: a function value
is immutable, so a copy of it may reach another thread, as the argument of a message will.

### Interface values in the IR

An interface value is one word, the address of a box of two words: the address of a **table** and the value, a word as any
value is (`maxon-bin/backend/abi.tsv`'s `iface*` rows). The table belongs to the concrete type, the interface and the module of the
conformance the value was boxed with, so its link name says all three (`table export::Square as shapes::Shape by
export`), and it is static code in the image: an entry of a word for each of the routine that drops the value, the one
that copies it (where the interface extends `Copyable`, and a trap where it does not, which the interpreter's copy of such
a box halts with too), the one that names its type, and then each method the
interface requires, its own and then those of the interfaces it extends (`ast.requirementsOf`). An entry is a jump to the
routine or the method, so calling the entry is calling it with the arguments as they are. The program is closed, so no
table is made at run time: every module that boxes a value with a conformance writes the table in its unit, and the link
keeps one, as it does an instance. The table of a value widened to an interface instance (see "Interface values" in SUBSET.md, "Associated types held at an
interface") ends its link name with `widened to` and the instance with what each interface in it binds, since it calls a
stub, named for the table it boxes the result with, where the conformance's own table calls the method. Where a method
lends by address and its requirement gives the value (a `let` receiver's lend of a place in `self`), the table's entry is
a **load stub** (`ast.loadStub`), which calls the method and gives the value at the address as a borrow, loading it only
after a failure is passed on: a call through a table cannot know which method it runs, while a call that does, through a
bound or a `for`'s protocol call, loads the value itself. Both stubs are lowered by `ir.lowerAdapterStub`. A box that owns a
frozen value has the table of the frozen type (`table stdlib::frozen with export::Square as shapes::Shape by export`): its
drop entry is the frozen value's drop routine, which lowers the count, its copy entry shares it, the entry that names its
type names `frozen with T`, and each method entry jumps to a routine of its own (`frozen receiver <n> <table>`) that loads
the contents out of the frozen value in place of the receiver, as `rt.frozen.get` does, once for each frozen value nested,
and jumps to `T`'s method; the interpreter reads the contents the same way where a call through the box finds a frozen
value in it. A frozen value only lent to a `let` parameter is boxed in the frame with its contents and `T`'s own table.

| Instruction | Does |
|---|---|
| `%r = box table, %v` | a new interface value of the table and `%v`, in a box on the heap, which owns the value: one that is consumed (a binding, a `consumes` parameter, a field, an element, a `return`) |
| `%r = framebox table, %v in frame box n` | an interface value whose box is the function's frame box `n`, two words of its frame, which owns nothing: `%v` lent to what borrows it (a `let` parameter, a receiver), which its owner keeps, or a copy of a scalar |
| `%r = callwitness.lent n(%b, %x)` | calls the method in place `n` of the table of `%b` with the value it holds and the arguments; a receiver that is `let` or `mutates` is lent the value, as a record's is |
| `%r = callwitness.moved n(%b, %x)` | the same for a receiver that is `consumes` or `destructs`: the value leaves the box, which is freed |
| `%r = istype %b T` | 1 when `%b` holds a value of the type `T`: the entry that names its type gives the address of the word of data named for `T` (`type` and its link name), which every unit that names it defines and the link keeps once |

A value only borrowed as an interface value is boxed in the caller's frame, so passing one to a `let` parameter allocates
nothing: a borrow cannot outlive the call it is lent to (`E3900`, `E3925`), the frame outlives the call, and a callee that
passes its parameter on to another borrow passes the same box. Each `framebox` has a frame box of its own, which the
backend reserves below the function's registers (`IrFunction.frameBoxes`), and which a `framebox` reached again, in a loop,
fills again.

Dropping an interface value calls its table's drop entry with the value and frees the box, and copying it makes a box on
the heap of the same table and the copy its copy entry makes, whichever box it copies: one routine for every interface
type, since the table knows the type. A scalar is dropped by nothing and copied as it is. The interpreter keeps the box as
a record of two words, the table as its index among the program's tables, and owns, lends, drops and copies it by shape,
as it does any record. A frame box is a record its frame makes the first time it reaches the `framebox` and that ends
with the frame: it is no heap allocation, so it is in no order of frees, and a use of it after its frame has returned is a
use after free.

### Drops

The IR says where every owner dies. Lowering emits a drop wherever the rules of "Ownership" free a value, and both the
interpreter and native code free exactly there.

| Instruction | Drops |
|---|---|
| `dropslot s2 T` | what slot `s2` owns, if anything, and leaves it empty: a local at the end of its block, on every way out of it (fallthrough, `return`, `break`, `continue`), and the old value of a local that is assigned |
| `dropat %a T` | what the address holds, if anything: the old value of a field, an element or a `mutates` or `sets` parameter that is assigned |
| `drop %r T` | the value in a register: a temporary that nothing took, an element removed and discarded, the value given to `array.filled` |
| `%r = move s2` | reads a slot and leaves it empty: a whole local that moves (a binding, a `consumes` argument, a return, a field, a branch of a conditional) |
| `%r = moveat %a` | reads the value at an address and leaves it empty: the payload that leaves the box of a union that `match consumes` takes apart, the String that leaves each element of the array `Directory.list` gives, for the `FilePath` made of it to take its place, and the value that `exchange` takes from a place |
| `%r = copy %s T` | a deep copy of the owned value in `%s`, which stays where it is: a new box for each record, union and array inside it, a new string for each String that owns its bytes or is a view, the same two words for any other (a literal, a String held in its words), and another owner of the same box for a frozen value |

The box of a record whose type the library declares with a native drop (`__ManagedPages`, `__ManagedHandle`, `__ManagedExceptionClaim`, `__ManagedHeldThreads`:
`ast.libraryNativeDrop`) is made by an `alloc` that names that drop (`alloc 16 __ManagedPages drop 1`, `ir.nativeDropEntryOf`): native code
ignores the number, since the type's drop routine calls the runtime's release before it frees the box (`dropNativeRecord`),
and the interpreter runs the same release when it frees the box.

`T` is the type with an instance's type arguments applied, so the backend can call the drop routine of that type. Dropping a value
drops what it owns, deeply by type: the fields of a record, the payload of a union, the elements of a primitive. A borrow is never
dropped: a `let` or `mutates` parameter, a projection, and a `match` binding of a payload, which is stored with
`store s3, %r borrow`. A place that holds nothing, because it was moved from or never assigned, drops as a no-op, so one drop at
the end of a scope serves every path to it and no analysis of paths is needed.

- **One place decides what moves.** The ownership pass marks each expression whose value changes owner (`ast.Typing.consumed`):
  a binding, an assignment, a `consumes` argument, a return, a field or a payload, a branch of a conditional or a match.
  Lowering reads that mark and nothing else. A consumed place is moved out of, and the pass refuses every consumed place that is
  neither a whole local nor a field of one; a consumed fresh value goes to its new owner; a fresh value that is not consumed is a
  temporary. The values a declaration holds outside any function, a constant and a field's default, are checked by the same pass
  for the same reason.
- **Scopes.** A block owns the locals declared in it, and each statement, and each branch of a conditional or a match arm, owns
  the temporaries it makes: they are dropped when it ends, newest first, and a jump that leaves several scopes drops all of them
  (`ir.pushScope`, `popScope`, `unwind`). A condition drops its temporaries before it branches.
- **Sink parameters** are copied into a slot at entry (`OwnerSlot`), which owns them from there, so the callee can move on or
  drop them like a local. A `consumes _` parameter is dropped too.
- **A string is owned like any value.** A literal and the name of a case are never freed (its word does not own its bytes, so a drop of one is a
  no-op), but an interpolation makes a new string, and so does `clone()` of a string that is not a
  literal; the copy of a literal is the literal.

### Native freeing

The backend turns the drops into code, and the IR needs nothing more than what it says: an empty place is 0, a drop of 0 does
nothing.

- **A move empties its source.** `move` and `moveat` load the value and store 0 where it was, and every frame starts with its
  managed slots zeroed (one store each, or `rep stosq` over the slots of a frame with more than six), so a slot that was moved
  from, or never assigned, or whose `dropslot` has run, holds 0. Only the slots that SSA construction leaves in the frame are
  there to zero: a promoted slot's emptiness is a `const 0` where it is read, and a `drop` of a register that a 0 reaches
  through a block parameter does nothing. That includes a slot that a loop body declares: its `dropslot`
  at the end of the body leaves it empty for the next pass. `dropslot` and `dropat` leave the place 0 too. A register is always
  written before it is dropped on every path, so a frame does not zero registers; the interpreter, which runs the IR as
  lowered, reports a drop of a register that holds nothing, which is how a hole in that would show.
- **A routine for each type.** `drop` of a type `T` calls the drop routine of `T`, and `copy` its copy routine; each is generated
  once for the program, for each concrete type (after monomorphization) that the code drops or copies and each type those reach
  (`backend.emitTypeRoutines`); the link drops a routine that only unreachable code calls. A drop routine takes the value (0 does
  nothing) and drops each managed word of it by the routine of its type, then frees the box: a record drops its managed fields,
  a union held in a box switches on its case index and drops the managed words of that payload, a union held as one tagged word switches on the key and drops the payload at the word less the key, with no box of its own, an array drops each element, then frees the
  element buffer and the header, a string frees its bytes when its word says it owns them. A copy routine allocates the box the way
  lowering sizes it, and copies each word, a managed one by the copy routine of its type. A routine calls the routines of its
  parts and nothing is inlined, so a type that contains itself through an array (a tree) is a routine that calls itself. A drop
  of a record or a union with nothing managed in it is `runtime::free` itself, with no routine; a scalar, an enum and a `SlotKey`
  have none and are never dropped. The routines are named by their type's link name and ordered by where the modules first ask
  for them, never by a map.
- **A String is two words**: the address of its bytes, and a word of its length shifted left by three, whether each byte
  is below 0x80, whether the String owns its bytes, and whether it is a view of another String's (`stringLengthShift`,
  `stringAsciiBit`, `stringOwnedBit`, `stringViewBit`). The IR
  holds one in one register of its own kind (`kindString`), which instruction selection makes two virtual registers; a
  place that holds one (a slot, a field, an element, a capture, an interface value's box) takes two words, and the empty
  place is 0 and 0. A literal points at its bytes in the executable's read-only data and owns none of them, so its drop does
  nothing and its copy is itself; the drop of a String frees its bytes only when the owned bit says so, and its copy
  allocates only then or when the view bit says it is a view (`rt.str.view`, which instruction selection writes in place:
  the address plus the start, and the length, the ASCII bit and the view bit), whose copy owns its bytes. A view needs its
  bit because a copy is made where nothing says whether the String is a literal, whose copy may share bytes that outlive
  every copy, or a view, whose copy may not: a `let` parameter is given either. The length is the word shifted right, with no access to memory. `strptr`, `strword` and
  `strmake` take a String apart and make one of its two words, which only the runtime's String intrinsics write. `strniche`
  and `isstrniche` make and test the String niche, two words that no String has, which a union held as its payload's String
  words stands its empty case for (see the layout table under "The IR").
- **A tagged word is a kindTagged register**, a union held as one word (`UnionForm.unionTagged`): its payload's 8-aligned address
  with the case's key, 1 to 7, in the low three bits, or the key alone for a case with no payload. `tagword` makes one from a
  payload and a key (the empty case's payload is the constant 0 of a managed register), `untagword` gives the payload address of
  a word of a key, and `wordtag` gives the key, 0 for a vacant place. They select to `or`, `sub` and `and` (arm64 adds the key,
  since `orr`'s immediates do not hold 5). The verifier lets only what moves the word whole, a call's argument and a drop or
  copy read a tagged word besides these. The interpreter holds a tagged word as its payload's object and its key, with no
  object of its own.
- **A String of 1 to 15 bytes holds them in its two words** (`stringInlineBytes`, `runtime/inline.maxon`): the first eight
  in the first word, the lowest first, the rest in the second between `stringLengthShift` and `stringCountShift`, their count
  in the four bits above, and its top bit (`stringInlineShift`) set, which no length reaches, so the word is negative. Neither
  the owned bit nor the view bit is set, so its drop does nothing and its copy is its two words, as a literal's are, and its
  ASCII bit is exact. Every String of so few bytes is held so, and the empty String never is: literals, data constants, slices,
  joins and every String the runtime makes (`ownedString`, which frees the room of a short one) keep to that one form, so two
  Strings of which one is held in its words are equal exactly when their words are, and a short Map key is hashed and compared
  with no access to memory. A short literal is an address and two loads from a 16-byte constant of its own, and the fold pass
  makes the length of a literal, and its byte at a known index below it, a constant. Only a few accessors know the form: the length (`length.string`,
  `__Raw.stringLength`, `rt.str.len`: the count or the word shifted, chosen by `csel` on arm64 and `cmov` on x64), the
  byte at an index (the word shifted down by the index's bytes, with no call), and `strbytes` (`__Raw.stringBytes`), the address
  of the bytes, which writes a String held in its words to a frame box of the function that asks and gives that box: the
  runtime's byte loops read through it, and only `runtime/inline.maxon`, `runtime/characters.maxon` and a few entries read the
  words themselves (`__Raw.stringFirstWord`, `stringSecondWord`, `stringOfWords`). `rt.str.view` stays in place for a long
  view of a String that is not held in its words, and calls `runtime::stringView` otherwise. A join, an append and a
  concatenation of at most 15 bytes are made in the words with no allocation; a buffer that a join or an append grows is
  made with 16 bytes of slack past the bytes, so a part held in its words goes in as its two word stores. A String's drop and
  copy test its word in place and call its routine only where it has a bit that the routine acts on
  (`RoutineKind.stringBits`): a drop the owned bit, a copy the owned bit or the view bit, and a copy that calls nothing is the
  same two words. The test is made where the String is dropped or copied, in instruction selection (a value, a place) and in
  the routines of what holds one (a record's field, a union's payload, an array's element, each slot of a `Map`'s groups), on
  x64 and arm64 alike; the routines `dropString` and `copyString` test it again at their entry, for the callers that reach
  them through a routine word (an interface's table, a descriptor), which test nothing first.
- **The ASCII bit** of a String's word says that every byte is below 0x80 and none is a carriage return, which a line
  feed after it would join in one grapheme cluster: each cluster and each code point is then one byte. It is set only
  where the bytes are examined anyway: a literal's at compile time, a String made of bytes the runtime has just written
  (`runtime::stringOfRoom`: a `ByteArray`'s, a file read, a UTF-16 text converted), the join of two that have it, a slice
  of one that has it, and an integer's digits. A clear bit only means nothing is known. The text operations
  (`runtime/textops.maxon`) take their byte paths where it is set: the count of clusters, of code points and of UTF-16
  units is the length, a cluster's index and the position of the cluster n after another are arithmetic, and a walk over
  the clusters (trim and the iteration of characters among them) goes a byte at a time; the interpreter keeps no bit and
  always takes the general paths, which give the same answers. A build that counts its allocations
  (`--count-allocations`, so every run of the corpus and of the spec tests) checks the bit of each owned String it drops or
  copies (`Project.checksStrings`, `runtime::checkSimpleBytes`), so a bit set over another byte fails the program.
- **The heap** is `runtime/heap.maxon`, one per thread: a record that the thread's context names and its first alloc makes,
  so `runtime::alloc` and `runtime::free` take no lock and write no word that another thread writes (the process heap's lock
  serialized the workers, and its calls were about 40% of a build). A box of up to 8 KB is a slot of a size class (one per
  word up to 256 bytes, then four per power of two up to 8 KB), carved from chunks of the page heap that the heap's classes
  share (16 KB doubling to 1 MB), and a larger box is a run of the page heap of its own. A word before every box holds its heap's
  record, aligned to 1024 bytes, plus its class's key and, between them, the heap profile's mark of a sampled box, so `free`
  (which skips 0) finds both from the box alone and pushes the
  box's address on the class's stack, which `alloc` pops and zeroes; the stacks are apart from the slots, so an alloc reads
  nothing of a slot that may have left the cache. A behaviour may free what another worker allocated: a box of another heap
  goes on that heap's list of remote frees, linked through the dead box, and the owner takes the whole list with one
  exchange when a class of its runs out, as mimalloc's thread-free list works; only the owner takes, and takes everything,
  so no push meets a box taken and pushed again. A class's stack holds at most two batches (16 KB of slots, 2 to 256 of
  them): a free into a full stack moves its oldest batch to the page heap's central record under one lock, and a class
  that runs out takes a batch from there before it carves, writing its own heap into each slot's header (Go's
  `mcache.refill` and `mcentral.uncacheSpan`, tcmalloc's transfer cache), so the slots that one worker freed serve every
  other worker instead of waiting in the heap of the one that freed them. A build given `--poison-freed` fills each box at its door, `free` or
  `freeUncounted`, with `0x3F` over its whole capacity before any list links it (`rt.poisonFreedFill`, Go's `clobberfree`),
  and the owner puts a box it takes from its list back in its class without passing a door again. The freeing thread gathers up to 64 boxes of one owner and pushes them with
  one compare-exchange, as snmalloc batches its remote frees, since a service's messages are allocated by the sender and freed
  by every worker that runs them, and a push per box had them all fight for the owner's word. A mask over the address would
  save the header word, but the page heap's runs are not aligned to a chunk's size, so a large box would carry up to a chunk
  of padding or every free a lookup in a map of the address space. A freed large box's run is kept by the freeing thread's
  heap (up to 32 runs and 512 KB, the 64 pages of Go's per-processor page cache, the one kept longest given back to the page heap first to make room, and all of them when the
  thread stops for want of work), and the shortest kept run that holds a large box and is at most a quarter longer serves it;
  so a program that grows and drops buffers takes no lock for each. A large box that grows (an array's, a byte array's or a
  String's buffer, by the one growth policy) takes the free pages after its run where there are some (`growInPlace`), so it is
  neither copied nor faulted in again; else it moves to a new buffer. A buffer that grows, small or large, zeroes none of its
  room past the length (`grownBox`, `allocUnzeroed`): whatever lengthens an array writes each element it adds (a push, an
  insert, an opened room, a fill, `create(n)`, `resize` and `setLength` by zeros, a read from a socket or a file by what came),
  and a shrink or a pop leaves old bytes there anyway, as Go's growslice leaves the capacity of a slice of plain data
  uncleared; a reserve before a read (`readAvailableInto`'s 16 KiB) so costs the take of a box and nothing more.
  Whether new storage is zeroed is decided by the runtime's constructor of each kind, never by the code that asks for it.
  Variable-length storage is not zeroed: an array's room (`arrayRoom`, which `rt.array.newWith` and a copy routine's
  `rt.array.room` share) and a String's (`__Raw.stringRoom`, and a copy routine's `rt.allocUnzeroed`) are each written below
  their length before anything reads them, and nothing reads a byte at or past a length: a reader a word at a time masks what
  lies past it (`inlineOfRoom`). A copy's box is reachable from nothing a drop reaches until it is written, and a panic runs no
  drop. Fixed-size boxes come zeroed from `alloc` (a record, a union case, a closure, an interface box, an array's box with no
  room), as does the runtime's uncounted scaffolding (`allocUncounted`), since their builders rely on the zero.
- **The page heap** is `runtime/pages.maxon`, Go's mheap without its spans, the same code on every system over Go's four calls
  of the system's (`sysReserve`, `sysMap`, `sysUsed` and `sysUnused` of mem_linux.go, mem_darwin.go and mem_windows.go:
  `VirtualAlloc` and `VirtualFree` on Windows, `mmap` and `madvise` on Linux, `mmap` on macOS): the one place memory comes
  from and goes back to, shared by the threads under a lock that only their slow paths
  take (a chunk, a large box that no kept run serves, a stack of a class, a block the runtime keeps). Its memory is arenas of
  64 MB of address space reserved with no access, and mapped read-write from the arena's first page up, in whole groups, as
  runs take pages past what it has mapped, so a page nothing has taken faults when read and a system that charges what is
  mapped (a data limit, `vm.overcommit_memory=2`) charges what runs take. The system's page size is read from the system
  (`AT_PAGESZ` of the auxiliary vector on Linux, `hw.pagesize` on macOS, `GetSystemInfo` on Windows), never assumed. A system call
  that the system refuses ends the process through the fatal door, `fatal error: runtime: out of memory` where the system has
  no more memory, as Go's `throw` does, once the page heap's lock is given up. So does a block of more bytes than a run holds,
  `largestRunBytes` (2^48, past every target's address space), before any call of the system: every size that a run is made from
  is `runEnd`'s checked sum of a caller's bytes and what shares their run (a large box's pad, a stack's doubled room), so none
  wraps, and the interpreter ends a run that asks an array for room past the largest box with the same line and exit code. An arena has a bitmap of the 8 KB pages given
  out, those written since the system zeroed them, those the system holds no memory for, and those freed since the last release
  pass, and one of the groups a release may give back (a group is the system's page, and at least 16 KB; no page given out,
  one committed), so a release examines those alone, not the arena; a run is the
  lowest free one, so freed runs merge with their neighbours for nothing and are reused while still committed, and only
  its written pages are zeroed, as Go's needzero spares memory fresh from the system. Free pages go back to the system
  only by a release pass (Go's scavenger in its simplest form): it gives back the free pages that were free at the pass before too, from the highest down,
  until the committed free pages are a tenth of those in use (Go's `retainExtraPercent`). The monitor's round decides when
  one is due, at most once a second by the clock it reads for its round anyway; a program without the scheduler has no
  monitor, and there a pass is due once 8 MB of pages have been freed since the last. No path of the page heap reads the
  clock, so a free under its lock costs no system call. A busy program keeps its free pages and faults none in again; an
  idle one gives them back within two seconds, so an idle service holds no more than it did.
- **Counting allocations.** The runtime knows the heap boxes that are allocated and not freed in every executable, so the
  runtime is the same code whatever the build: each heap counts the slots it carves and the large boxes it holds, less those
  it frees, and the live boxes are the sum over the threads' heaps less the slots on their stacks and lists
  (`runtime::liveBoxes`), so a box of a class costs no count; `checkLeaks` sums them once `main` has returned with nothing it
  started left live (else the executable says how many behaviours and green threads `main` left and exits with 99, as a leak
  does: `mainRunCounted`).
  `--count-allocations` changes the entry stub, which then passes `main`'s exit code to the runtime's `checkLeaks`, and the drop
  and the copy of a String, which check its ASCII bit (see "The ASCII bit"): when
  the count is not 0 the executable writes `leaked allocations: N` to standard error, then a line for each heap with the
  figures its count is made of (`out`, `stacked`, `remote`, `batched`, `live`) and a line of the threads the count waited for
  (`others`, `parked`) and the sum read as signed, and exits with 99, in place of `main`'s own exit code. `maxon corpus` and the program generator always use it, so every native run of the corpus ends with no box
  live, a literal not being one. A panic and a trap exit at once and skip the check, because they end the program with values
  still held; a run test that traps still shows no double free or crash, but not that it freed everything.
- **Depth.** A routine calls itself, or the routine of a part, once for each level of nesting, so dropping or copying a value
  nested a few million levels deep (a chain of that many nodes, each holding the next in an array) overflows the 256 MB stack,
  with a `panic: stack overflow` line. A routine keeps only the words it uses in its frame, to push that out.

### The interpreter

`maxon-bin/interp` runs the IR of a whole program, with the primitives written in Maxon (an array; a frozen value and a service's record, with
their counts) and a simulated scheduler of
behaviours, and tracks the heap as the memory model describes it. It is for tests and development: it is never part of a
compiled program, and the driver reaches it only from `maxon interp`, the test runner and `fuzz`. It has no types; it works
from the shape of the values and from the drops the IR says. `maxon interp <path>` lowers the project as a build does, with no
runtime module, and runs it (`maxon-bin/driver/interp.maxon`); the program's
output and exit code are its own, a violation exits with 4 and a program that outlives the step limit with 5.

- **An array's capacity.** An array and a byte array record the capacity of the native buffer they stand for, which
  `capacity()` answers and a read's room is judged by. It is set only by the constructors that mirror the runtime's writers: none
  for a new one (`arrayNew`, `bytesNew`), exactly the room asked for by `newWith`, by every reserve and by a constant of the data
  that has room, the count of a copy (`arrayRoom`), and, for what grows it (an insert, a fill, an append), the one growth policy
  (`runtime/growth.maxon`, copied to `maxon-bin/interp/growth_gen.maxon` like the text and hash code), which an entry that adds
  many elements applies once to the count it reaches, as the runtime reserves once. A read into a byte array (a file's
  `readAppending` and `readAt`, a socket's `readAppending`, `tryRead` and `readFrom`, and `localAddress`) first asks the one room
  predicate, the interpreter's counterpart of `spareBytes`, and fails (`readFailed` for a file, `bufferOutOfBounds` for a
  socket) without reading when the array has not the room past its length.
- **What it records.** Every heap value's owner (the place that holds it) and whether it was freed; whether a place lends
  what it names rather than owning it (a view's first word, a cursor's source), which a copy of the word keeps through
  registers, block arguments and places alike, so freeing a record that a view's words were copied into frees none of the
  array, while a place that holds what it neither owns nor lends is refused when it is freed (the mark is the copy's own,
  set by one writer of a cell's words, which clears it for every word that does not lend: a lent word copied through a
  scalar register is taken as lending, so a compiler bug that copied a borrowed owner's word into a field that a typed
  drop frees is not told apart from a view copy); every address with the
  version of its structure; and the borrows that a call is waiting to use. A place has one owner, so storing a value that is
  already owned is an error, and so is overwriting a value that the place owns. A frozen value and a service's record have many owners: it
  records the places that hold one, and a count. A cell (a place), an object (a value), a frame and a thread are handles that
  index the columns of the `Vm`. A frame that returns gives its handle to the next call and its slots to the next frame of
  its function, so a run holds what its running calls need and not every call it made; an address of a slot holds the
  epoch of its frame (its call's number), so one taken in a frame that has returned is a stale borrow even once another
  frame holds the slot. The place of an element that an array gave up goes to its next element, and the places of an array
  that was freed to any array's; versions come from one counter, so an address older than its holder is a use after free.
  A String that views another String's bytes (`rt.str.view`: a trim, a slice, a cursor's `current()`) holds its own copy of
  them and records the root String it lends from, a view of a view lending from the root of its source and a view of a
  literal from none, with that String's version, as an address does (Miri's pointer provenance); every read of a String
  holds the view to it (`textIndex`), so a view read after its String was freed is a use after free, and after it was
  appended to, which the native append does in place and may move the bytes of, a stale borrow. The copy of a view is a
  String of its own, as the native copy copies the bytes.
  A freed object keeps its row, for the report of a use after the free.
- **Violations**, each reported with the function, the block, the instruction and what happened: a use after free, a double free,
  a leak (a value still live when the program ends, or a slot that owns a value when its function returns), use of a moved value
  (a slot that was moved out of or never assigned, read again), a value with two owners or one that is freed or returned while
  another owner holds it, a stale borrow (an element's address used after its structure changed), exclusivity (two argument
  words that reach one place where the callee changes or owns what one of them reaches, or a change to a place that a borrow a
  call is still waiting to use reaches), a proven access out of range, a read of an empty slot, and three that only threads can break (below). A violation in a program the checker
  accepted is a hole in the checker or in lowering. It stops the run; a leak is found at the end. A caller that judges a
  run takes the violations as data, each a kind and its text (`Outcome.violations`), and matches the kind.
- **Exclusivity** at a call is decided by each word's access, from the one description of a function's parameter words
  (`maxon-bin/ir/access.maxon`): the lowering takes as many words as `ir.paramWords` counts, and `ir.paramWordAccess` gives the
  access of word i of a function (and `ir.paramWordParam` which declared parameter it is) from its declaration alone, so a pass can ask it at a call of a function of any module,
  lowered or not, by the callee a `Call` or an `Async` names (a `CallValue`'s and a `CallWitness`'s callee is found only when
  it runs); the interpreter keeps each function's list of them (`ir.paramAccesses`). A `let` parameter reads, even one passed by address; `mutates` and `sets` change,
  as do the area of a result and the reply cell of a message that defers; `consumes` and `destructs` own; and the box of a
  closure changes when its function type mutates its captures. Two words that only read may reach one place. Whether a word
  is an address, an object or a scalar decides only what it reaches, and a closure reaches the variables whose addresses it
  captured.
- **Proven accesses.** The expanded IR (`maxon-bin/opt/expand.maxon`) reads an element or a byte with no `bounds` before it where the
  checker proved the index in range; the interpreter keeps the length test on that read (`ElemAddr`, `ElemLoad`, `LoadByte`),
  and an index that fails it is the violation `proven access out of range`, which names the access, the index and the count
  (`a read of an element at index 5, count 5`) at the function, block and instruction. Every read whose check came first
  never reaches it, so the violation is always a wrong proof. An entry that lowering calls `proven` (an element's address, a
  byte's read, a remove or pop, the write of a word over a byte array's bytes) is held to the same test, as is the close of an
  element of an array of Strings or of records: one past the end is that violation where the call is proven, the panic of the
  `try` it carries where it carries one, and `index out of range` otherwise. What a proven call's entry was proved to keep is
  the entry's `proven` column of `maxon-bin/ir/runtime_entries.tsv` (its collection, its index and width, and `indexBelow`,
  `nonEmpty` or `room`), which the interpreter and `--sanitize` both test, and the verifier refuses a proven call of an entry
  that has none. A read of an element of an array, which has no empty slot below
  its count (see "Where it differs from Maxon" in DIFFERENCES.md, the array's slot operations), has no test for one either, and its `loadat` or
  `elem` says so (` filled`) where an empty slot is told apart, a managed element or a String: one that finds its slot empty
  is the violation `read of an empty slot`, which names the read and its index, so the array's invariant is tested as a proof is. The test is the interpreter's own: a program compiled without `--sanitize` carries none of it, and one compiled with it tests the same accesses in its native code (see "The sanitizer"), which `spec-test --sanitize` and `corpus --sanitize` hold every program to. The interpreter
  acts in the directory it runs in
- **Threads.** `main` is the first thread; a message makes a behaviour that is queued on its service, in the order the
  messages were sent, and that becomes a thread once it is first in that queue. A thread is a stack of frames
  that a loop runs only while the scheduler has given it the turn, so exactly one thread executes at any moment and a run is
  deterministic for a **seed**: the scheduler picks the next thread at random among every thread that has started and every
  behaviour that can start, and a thread keeps the turn for a random number of instructions (up to 2, 8 or 64, chosen at random
  each time), so the schedules include interleavings at instruction granularity and long runs of one thread. What is simulated is
  the interleaving, which is where a data race would show. The seed draws from a PCG generator (`words.maxon`). The program ends
  when `main` has returned, with `main`'s exit code: after it nothing starts but the end of a service's state and a message that is only dropped (`onlyDropped`), nothing that waits is
  woken, and the threads that have begun go on until they finish or wait, and a behaviour, coroutine or message still left is then a violation (main did not wait
  for what it started), as the native count of allocations reports it; a trap in any thread ends it at once. `maxon interp --seed=N` runs the schedule of seed N, the test runner seeds 0 up to 20 (`// schedules:`).
- **Strands, timers and services** (`strands.maxon`), as the runtime runs them. An async call makes a coroutine, a thread of
  the caller's strand (the first makes the caller the strand's root): a strand's members run one at a time, only the one
  that holds it takes turns, and it gives the strand to the member that waited first only where it waits, yields or
  finishes, never where its burst ends, so async code is never interleaved with itself while separate strands (main, each
  behaviour) are. A wait (an await, `awaitAny`, a sleep, the wait of a drop that cancelled a promise) parks the thread at its
  instruction, which runs again once the thread is readied and holds its strand. A promise is an object whose contents are
  a row of the Vm: what the coroutine's function or the message's handler gave, which the await takes, its cancel, which
  ends the sleep it is in, and whether it was ended with nobody to take what it gives, which keeps a coroutine that has not
  started from calling its function. A service is a record
  with the runtime's gate (capacity, the messages sent and not started, closed), and its messages are behaviours. Time is a
  **simulated clock**: it moves by 1000 ns at each reading and by 1000 ns every 1000 steps of the run, so time passes with
  work as on a machine whose instruction takes about a nanosecond, and a sleeper wakes while another thread spins; a sleep
  sets a timer on it, and when no thread can run the scheduler moves the clock to the earliest
  timer, so a run of sleeps takes no time and wakes threads in the order of their deadlines (those due at once in the order
  they slept). Every time a program reads comes from this clock, so an interval means the same on each: a reading of the
  monotonic clock, of a thread's processor time or of the calendar (which starts at 2027-01-01T00:00:00Z, the second a
  response's Date field gives first) moves it by 1000 ns,
  and `Process.machineCpu` is the time of one processor (`Scheduler.machineCpuCount()` is 1), idle for the clock's skips to
  a timer and busy for the rest of it. The times of a file are its file system's. A timer that posts a message (`Timer`, `Ticker`) is set on the same clock, and a posted message is a behaviour of
  its service that no send queued, queued by its timer's fire, a cancel or a watched service's end (`posted.maxon`): its start
  takes no place in the gate, a mark counts it while it is queued, and a cancel, a reset or a rearm drops a fire that is queued
  and has not started. Timers due at once fire in the order they are due, then in the order they were armed. Members of one
  strand reach each other's data, and a coroutine reaches the state its root's message holds.
  When no thread can run and no timer is set while main has not returned and a thread waits or a behaviour is queued, the run
  is a **deadlock**: it ends as the runtime's does (`runtime/deadlock.maxon`), with `fatal error: all green threads are
  asleep - deadlock!` on standard error, a blank line, the wait-for chain (one line for each parked thread, depth first from
  main's thread, then from each parked thread not yet reached in the order of their numbers: `waitchain.maxon`, written as
  the held wait oracle writes its chain, below) and exit code 2, a quiesce waiter answered first, so that a program that
  deadlocks gives the same interpreted as compiled; the runtime lists each green thread's stack after the chain, which the
  interpreter has no frames of. The fuzz lanes fail a generated program that ends so. The tests are in `strands.maxtest`.
- **Who owns what.** A value belongs to the thread whose frame holds it, to the service whose state it is part of, or to a
  frozen value, found by following owners up to a slot, a service's state or the contents of a frozen value; a value that
  nothing owns yet belongs to whoever holds it. Touching a value that belongs to another thread, or to a service while the
  thread runs no message of it, is a **data race**; changing anything that is part of a frozen value is a **change to a frozen
  value**; and a frozen value or a service's record whose count is wrong is a **reference count** violation (freed while a
  place or a waiting message still holds it, or lowered below 0). One that is still live at the end is a leak, as any value
  is. Handing a message a value that its sender still owns is a data race at the send. None of this is tracked until the
  first `freeze`, send or spawn runs, so a program without them pays a branch.
- **The race oracle** (`race.maxon`) checks the checker's claim that an accepted program has no data race inside one owner:
  a parallel loop's body writes only its own element, and a value lent to an async call is not used before the await. It
  is a vector-clock detector (FastTrack's): every read and write of a place by an instruction, and every change and read of
  an array's structure, is attributed to the thread that made it, and two accesses of one place by different threads, one
  of them a write, with no ordering between them, is a failure, which the run makes an internal error naming the place, the
  two threads, the instruction and the seed (a fuzz lane's run, data, as the held wait oracle's below). What orders them is a fork (an async call, a loop's worker), after what its
  maker did before it, and a join (the await, take or drop of a coroutine's promise, the end of a loop), after which its
  maker has what the joined thread did; the handing over of a strand is none, so a caller that writes a place it lent
  before the await races with the coroutine although the two never run at once. A thread, its coroutines and its workers
  are one family; what families share is the domain rule's above, so an access from another family starts a place's
  history again, and a family whose forks are all joined records nothing. It costs a run that forks about a tenth of its
  time (a parallel loop over a large array: 690 ms to 740 ms) and nothing otherwise, so the test runner, the spec run, the
  oracles of `fuzz` and `fuzz --services` run it and `interp` only with `--race`. The tests are in `race.maxtest`, on
  traces of accesses and on IR that uses a lent place before its await.
- **The held wait oracle** (`heldwait.maxon`) checks the checker's claim that no message, factory or finish waits on
  another party while it holds its service (E3221), at the wait itself rather than at the deadlock it can cause (Linux
  lockdep's design), so it finds two services that wait on each other while main still runs, which the deadlock check
  cannot. Its edges are exactly E3221's party waits: every park in an await, an `awaitAny`, a drop's wait for what it
  cancelled, a parallel loop's join or `Scheduler.quiesce` asks one test: a thread that holds a service, parked on a
  reply, on the watch of a stop or in quiesce, fails it, once for each hold. A thread holds a service by the frame of a
  factory or a finish it runs in, wherever that frame runs: as a behaviour of the service, in the spawner's own thread
  for a factory that throws (`spawn` calls it where it is), or where the last drop of a service runs its finish; a
  coroutine or a worker runs in the hold of the frame that started it. Otherwise it holds one where its family root runs
  a behaviour that holds its service. A coroutine's or a worker's park is its family's, so a wait reached through one is
  failed at that member's own park. The failure is an internal error, as an oracle of backpressure's is (the run names
  every failure, one a line), but to the fuzz lanes, which take the failures as data with the oracle of each
  (`runChecked`, `Outcome.oracleFailures`) and judge them (`fuzz --waits` by the truth of its programs); it reports `<holder> waits on another party while it holds its service: <clause>; <clause>...`,
  the holder being `the factory Asker.create`, `the finish Asker.finish` or the name of the message, and the clauses the
  wait-for chain from it, which is the line of each parked thread of the report of a deadlock (`waitchain.maxon`): the
  thread's name, the function it starts in as the table of wait names spells it (`ir.waitName`: a message by its handler
  `Asker.ask`, a coroutine by its function, main by `main`), and what it waits on, read of the reason and the subject its park
  recorded (`ParkKind`, `parkThread`): `awaits <target>`, `awaits any of <target>, <target>` in the array's order,
  `drops and waits for <target>`, `joins <target>, ...` and, for a reason that takes no promise, the reason's own words
  (`sleeps`, `is slowed at a send`, `waits in quiesce for every other green thread to idle`, `waits for a socket to be ready
  or a lock of a file that another handle holds`, `waits for a signal on an interrupt watch`, `waits for the lock of a log
  sink`). A target is a coroutine by its name, `the stop of Idle` or `a reply of Asker.ask`, a reply being named by the
  service and the body its cell holds (`rt.reply.new`); what holds the service follows as `, which Asker.put holds`, or
  `, which its muted behaviour holds`, or nothing where it holds nothing, and a walk that returns to a thread on its path
  ends the clause with ` (a cycle)`. Of two instances of one service type the first is bare and each further one, in the
  order the report first names them, has an ordinal (`Asker#2.ask`); a name over 160 bytes is cut and ends in `...`; a clause
  lists at most 8 targets and then `, and N more`. Of two services that await each other through
  interpolation, the report names the cycle: `Asker.ask awaits a reply of Store.get; Store.get awaits a reply of
  Asker.give, which Asker.ask holds (a cycle)`. It is always on, in every run of the interpreter,
  and costs a test of each park; the walk runs only on a failure. The tests are in `heldwait.maxtest`, on
  IR: each edge, a wait reached through an iterator's `current()`, interpolation's `toString` and `==`'s `equals` (each
  a call in the IR they lower to, which the oracle follows whatever the checker sees of it), a factory, a factory that
  throws, called by main, by a one-shot's spawn and by a message, a message posted on a socket's readiness that awaits a
  message which awaits its service, a quiesce of a message, of a factory, of a coroutine of
  one and through those doors, and a coroutine that waits on no other party and a main that awaits after its factory
  that throws returned or threw, which pass.
- **A service's finish.** A count that reaches 0 can happen deep inside freeing a record or an array that holds the reference,
  where a call cannot be made. The interpreter takes the state out of the service's record, frees the record, and appends (finish, state) to
  a list; once the instruction that dropped has finished, the thread that ran it calls the destructors in list order, which is
  the order of the frees, so it is deterministic (`MAXON_SANITIZE=frees=1` logs them of a sanitized native build).
- **Traps** behave as the executable does: `rt.panic`, an index out of range, a stale slot key, a collection ended with `dropEmpty`
  while it holds an element write to standard error and exit with 1; the same
  standard output and the same exit code. A program that uses what the native runtime does and the interpreter does not model
  (a directory's size, a streaming child's output) ends the run as `unmodelled` with a halt reason (see "What it
  does not run", below), which `interp` exits with 6 and the corpus fails unless the program's `// native-only: <reason>` names it,
  and the spec run leaves as it is. A trap is not a violation (an index that a check rejects is a trap; one that no
  check guards is a violation, above). A violation, a trap and a timeout end the run through a
  `Halt` that every function of the run throws.
- **What a program sees.** A program sees the machine the interpreter models, never the state of the interpreter's own process.
  Its command line (`CommandLine.args()`, `commandLineArg`) is its own: the path of the program as the interpreter was given it
  (the source `interp` runs, the case the corpus, `spec-test` or `test` runs, the program `fuzz` generated), the source its native
  run is built from, and nothing after it, since no runner passes an interpreted program arguments (`programArgv`,
  `maxon-bin/interp/program.maxon`). Its files are the run's own (`maxon-bin/interp/files.maxon`), a file system that starts as a
  fixed image of the target's system and that no other run and not the host shares. A POSIX machine's `/` holds `tmp` and `work`,
  which a program may write, and `bin`, which holds its executable, `/bin/program`; a Linux one's also holds `etc`, with `hosts`
  (`localhost` at 127.0.0.1 and ::1), an empty `resolv.conf` and `nsswitch.conf` (`hosts: files dns`), and no `ssl` or `pki`: the
  machine has no certificate authority installed, so the bundles and directories that the library's system roots read
  (`TlsSystemRoots.maxon`) are not found, a load keeps no root and the system's trust is refused, as a macOS or Windows machine's
  is, whose platform verifier the interpreter cannot ask (`maxon-bin/interp/trust.maxon`). A Windows machine's `C:\`
  holds `Temp`, `work` and `bin\program.exe`. A Windows machine holds `bin` exactly: a name the system's lookup tries there that
  is not the program (`program.COM` before `program.EXE`) is not found, so the search goes on; a POSIX machine's `/bin` is the
  system's, whose other programs (`/bin/sh`) it does not model. The working directory is `work`, the temporary directory `tmp` (`Temp`) unless the
  environment names another as the system's row reads it, the process id 1000 and the executable's path the image's. Every other
  directory of the image is closed: a program reads what it holds, a write into it is refused `accessDenied`, as a user's process
  is refused, and a path through it to a name it does not hold (`/proc/self`, `/etc/passwd`), unless it is one that the machine
  lacks (above), is outside the machine, which stops
  the run naming the row and the path; a name that an open directory does not hold is `notFound`. The executable answers whether
  it is there, its kind and its mode, and stops the run at a read of its bytes, its size or its times, since the interpreter builds
  no file of it. A file is made with the mode 0644, 0755 when it is executable, and a directory with 0755; on Windows a directory
  has the attribute 16. Each time a file is given is a reading of the run's calendar, so a modified time compared with
  `WallClock.nowUnixSeconds()` compares two readings of one clock. A listing gives a directory's names in an order drawn from the
  run's seed (`Vm.listings`), as no system promises one, so a program that takes the order for a sorted one fails under some seed.
  The machine's paths follow the host's `FilePath` rules, so a run whose target's system is of the other family (a Linux target
  interpreted on Windows) stops at its first path, naming both systems, and the corpus runs such a program natively alone.
  What it holds open is one table of descriptors (`maxon-bin/interp/descriptors.maxon`), shared by its files and its loopback
  sockets: a word is a row from 1 that is never given again, `descriptorOf(vm, word, kind)` is the one check of every word an entry is
  handed, and a word of the other kind or of a closed socket is an interpreter panic. Its environment is the run's own table
  (`maxon-bin/interp/environment.maxon`), which every environment row reads and writes and no process shares: a POSIX machine starts
  with `PATH=/usr/bin` and `PWD=/work` (the image's working directory), a Windows one (by the project's target) with
  `Path=C:\Windows\system32;C:\Windows` and `TMP=C:\Temp` in a block's sorted order, its names comparing without case, and a
  variable set again keeps its place; a lookup of a program by its bare name finds a directory of that `PATH` that the image does
  not hold, and halts as `foreignProgram` naming the program in it (`/bin` is not on the POSIX `PATH`: it is the image's own
  directory of the program's executable); one run's change is not seen by the next run in the same process, nor by the interpreter's own process.
  A Windows machine refuses a value of more than 32,767 UTF-16 units, as `SetEnvironmentVariableW` does, and keeps the variable as it
  was. The machine's processes are the program's own and the children it starts, which are nested runs of the machine's own program
  (see "Children" below); no process of the host is ever started.
- **Children** (`maxon-bin/interp/children.maxon`, `childrows.maxon`, `nested.maxon`, `programs.maxon`, `machinestate.maxon`).
  One `Machine` holds what every process of a run shares (the files, the loopback, the process-id counter and the root seed): the
  root run owns it and a child's nested run borrows it, so a file a child writes is the parent's to read. Everything else (the
  environment, the working directory, the descriptors, the threads, the clock) is a process's own. Every row that starts a child
  (`rt.subprocess.spawn`, `rt.os.run`, `runIn`, `runInput`, and on Windows `runCommandLine`) does what the native row does before
  the child's program runs (the same refusals, in the same order, with the same last-error words) and then makes a child record; on
  Windows a working directory that exists and is 260 UTF-16 units or more (`windowsDirectoryUnits`) is refused as `CreateProcessW`
  refuses it, ERROR_DIRECTORY at the step of the directory, with the runtime's message of the limit (`directoryLimitMessage`). A
  program is found over the machine's files as the system's lookup finds it (a path in place, a name in each directory of `PATH`,
  and on Windows the program's directory and the working directory first, `PATHEXT` after): only the machine's own program
  (`/bin/program`, `C:\bin\program.exe`) runs, and a path or a name that is anything else (a host program, `/bin/sh`, a command
  line on POSIX, which the native row hands to `/bin/sh -c`, a name that nothing in the search holds) stops the run naming the row.
  The child's program is the root's whole program run again as a separate process: a program tells its processes apart by
  `Process.id()`, which is 1000 for the root and 1001 on in the order the children were started, across every level of the tree.
  A child's program runs whole at the first row that needs its end (`waitCollect`, or `rt.os.run*`, which are a spawn and a collect
  at one instant), and the row parks its caller (as a wait for any other process does) until the nested run has ended: the child
  starts its clock at the instant it was spawned, with the environment (a copy of its parent's, or exactly the block it was given),
  working directory and input it was given, and draws from a seed of its own (`Rng.stream(rootSeed, lo: childStream + pid)`), so a
  tree is the same under the same seed. A child's output and error go where the spawn sent them: collected (up to a limit), a file,
  the parent's own streams, discarded, or the error onto the output, each stream's bytes in the order the child wrote them. A
  collect that has a deadline stops the child at the collect's instant plus the deadline: a child that is still running then is
  cut, and ends `timedOut` with the kill's code, 1 on both systems, whatever it wrote before; its output up to its stop is kept.
  A held input (`stdin` kind 4) never ends: a child that reads it waits until its stop, and one with no stop ends the run, as no
  process answers it. An exit code is a byte on POSIX and the whole code on Windows; a panic exits with 2, a fault as the native
  fault handler ends a process and a signal's default action ends a POSIX process with the signal. A child's steps are the root's
  budget (one limit for the tree), and a tree is at most 16 levels deep. A rule of the memory model or an oracle's finding in a child
  joins the root's with the prefix `process {pid}: `, and a child that ends as unmodelled ends the run, naming the child's
  process and the row that started it. A socket of the loopback is the network's, so a child connects to a listener of its
  parent, and the edge that readies the parent's accept is the parent's to take once the child's run has ended
  (`settleSocketEdges`): a thread parked on a socket, an armed record and the table of a process's waits (`Vm.socketWaits`) are of
  one process. A child that ends closes the sockets it still holds, so its peers read the end of what came. The locks of open files
  (`FileLocks`) are the machine's too, so a handle of one process keeps out the lock of a handle of another, and a process's end gives
  its locks up. A child that has nothing left to run while a thread waits on a socket or a lock that only another process could end
  (an accept, a read or a send whose other socket another process holds, a datagram socket's read from any sender, a lock that only
  a handle of another process keeps out) stops the run naming the row (`waits on another process of the machine`): the child runs
  whole while its parent waits, so nothing answers it. A wait that a thread of the child itself could end, and nothing does, and any
  wait of the root run, is the run's deadlock. The roots of the system that
  `TlsClientOptions.create()` trusts are read by the library from the machine's files and kept by the process that loaded them
  (`KeptRoots`, `trust.maxon`), so a child under `SSL_CERT_FILE` verifies a chain by the bundle its parent wrote. Rows that act on a child the interpreter has not collected (`releaseHandle`, `endTree`,
  `launcherRoute` of a live child), a dump grace on a child that is cut, and the streaming rows (`spawnStreaming`, reads of a live
  child's output, writes to its input, `waitExit`) stop the run naming the row, with the reasons `manages` and `streams`.
- **Open files** (`maxon-bin/interp/handles.maxon`) run every row of an open file that the library's `__ManagedFile` is written over,
  so `FileWriter`, `File.openRead`, `FileLock` and `Logger.file` run. A handle holds its file, not its path: a file deleted or
  renamed while it is open stays the handles', as POSIX keeps it, and as Windows does, where every open shares deleting. Each handle
  has its own position, which `fileReadAt` leaves where it is, and reads and writes only as it was opened; an append handle writes
  at the end of the file. The exclusive open makes the file where none is there in one step, as the interpreter runs one function
  at a time and no process outside the run sees its files. A read of a file
  moves all that the file holds from its position, up to what it asked for and at most `transferMostBytes` (1 GiB, the most that
  one read of the system's is asked for), as the read of a regular file does, and gives 0 at the end of the file; a write moves
  all of its bytes. A read that asks for more bytes than the buffer has room for past its length (its capacity, which the
  interpreter models, below) fails `readFailed` and reads nothing. An open to read of a directory succeeds on POSIX, whose
  reads of it fail, and is refused on Windows. A close retires the handle's word. A lock is its handle's, as `flock`'s is: shared
  locks keep only an exclusive one out, a lock asked for without waiting gives 0 where it is kept out, and one that waits parks its
  thread until the holder unlocks or closes (or its process ends), so a wait that nothing can end is the run's deadlock, and a child's
  wait that only another process's handle could end stops the run (see "Children"). `__Builtins.directoryResolve`
  gives the path from the root, `.` and `..` walked (the machine holds no link), `\\?\` before it on Windows.
- **The process opens itself, and the signals it sends itself run** (the interpreter's `processes.maxon`
  and `interrupts.maxon`). `rt.os.processOpen` of the process id the machine gives (`Process.id()`) opens a handle in the descriptor
  table, with a start that is the calendar's first second (a checked start that differs finds no process); its identity and close
  run. `rt.os.processSignalOpen` to it is the program interrupting itself. A signal whose number a live watch of interrupts
  takes sets the hub's word and answers 0; the hub's step (`rt.os.interruptWatch`, `next`, `take`, `rearm` and `cancel` are the
  runtime's watches) runs at a turn of the scheduler that a stream of its own draws, so a seed that sends no signal moves no
  schedule, and for sure where the scheduler finds nothing runnable, before the clock moves on. It gives each signal that came to
  every watch of it, the newest watch first: a bit of its pending set (two sends before it are one), the thread parked in `next`
  readied (its deadline, a timer, answers 0, and the cancel of the coroutine -1), and the posted record it is armed with queued.
  `next` takes the lowest pending signal. A `next` that nothing can end (no signal sent, no timer) is the run's deadlock. A
  signal that no watch takes has the default action of the table of signals (`target.signalTable`, `SystemSignal.defaultAction`):
  a signal that ends a process ends the run as a signal ends a child (`fatalSignalled`, whose status the runners read as 128 plus
  the number, `interpretedExitCode`); a signal the system ignores is dropped; `0` tests that the process exists; a number of no
  signal answers -3; the kill ends the run; and a stop, or a signal whose action the runtime keeps for itself (`quit`, a fault),
  halts at the row naming the signal. On Windows the kill ends the run with the exit code 1 and any other number answers -4.
- **What it does not run.** An operation the interpreter has no model of stops the run and never gives a result. The message names
  the row, says in a clause why the machine does not hold it, names what the row reached where it reached something (a path, an
  address, a name, a process id, a signal), and ends with the line to write in a program that is to run only natively,
  `// native-only: <reason>`. A child's halt keeps the child's reason and adds the process it came from. The run stops at the
  operation and not before, since a module is lowered whole and a program that never reaches one may hold code that does.
  `__Builtins.writeStandard` runs, adding its bytes to the captured output or error, as `print` does. Each halt has one reason of
  the closed set below, the `reason` rows of `maxon-bin/ir/runtime_entries.tsv`, which generate `HaltReason`; the names in the
  first column are held to those rows by `website/scripts/sync-docs.mjs`.

**Reasons the interpreter halts:**

| Reason | What halts with it, and why the interpreter does not model it |
|--------|---------------------------------------------------------------|
| `streams` | the streaming subprocess rows of the raw surface (`spawnStreaming`, the reads of a live child's output, the writes to its input, `waitExit`): the order in which a live child's bytes meet the parent's comes from host timing that no seed reproduces, and the interpreter runs a child whole while its parent waits |
| `manages` | the rows that manage a child that has not been collected (`releaseHandle`, `endTree` and `launcherRoute` of a live child), the flags of a spawn that ask the system to manage the child, a child left uncollected, and the dump grace of a child that is cut: the interpreter runs a child to its end where it starts, so there is no live process to hold, release or end |
| `hostProcesses` | the rows that act on a process of the host and not of the machine: an open of another id (`rt.os.processOpen`), a process's details, wait, exit status, exit notification, the end of its tree, its console break, its namespace, the listing of the host's processes, the end of a process's descendants, and a signal sent to another process (`rt.os.processSignalOpen`): the machine holds the program and the children it started, and no other process exists to ask |
| `crossProcessWait` | a child's wait that only another process could end (an accept, a read or a send whose other socket another process holds, a datagram socket's read from any sender, a lock that only a handle of another process keeps out): the child runs whole while its parent waits, so nothing answers it, and what would answer it is an interleaving of two processes, which comes from host timing |
| `foreignProgram` | the start of a program the machine does not hold: the machine holds one program, its own executable at `bin`, and no program of the host runs in it |
| `depth` | a child nested deeper than the nesting limit (16 levels): a tree's steps are one budget, and the limit keeps a program that starts itself from running without end |
| `debugger` | the rows of the sampler and the process trace, `DebugLaunch` and the debug port, and a held table that takes over a machine pin (`maxon-bin/interp/pages.maxon`): a debugger, a profiler and a trace act on a process other than the program, and the interpreter's machine has none |
| `sharedMemory` | the `Shm*` rows, which map a shared section of the system's memory: the point of shared memory is a second process that sees the same bytes, and the machine's processes share nothing but their descriptors |
| `instructions` | the rows of the processor's AES, SHA-256 and ChaCha instructions: the interpreter answers `false` to the `CpuHas*` rows, so the library takes its own code, and a program that calls one of these rows directly runs only natively |
| `rawMemory` | a raw read or write of memory outside a page reservation, and a word read or written across two words of one: this is the machine's own surface, which the interpreter runs only inside the reservations it models |
| `sanitizer` | the rows of `--sanitize` (`rt.sanitizeOutside` and the rest of its report): the interpreter has its own memory model and its own findings, and the sanitizer's report is of the executable |
| `outsideMachine` | a file or directory the machine does not hold (a path that reaches `/proc/self` or `/etc/passwd`), a socket address outside the loopback (127.0.0.0/8 and ::1), and a datagram to a name server outside it: the interpreter's files and network are its own, and the host's are never reached |
| `executable` | a read of the program's own executable (its bytes, its size or its times): the executable answers whether it is there, its kind and its mode, and the interpreter builds no file of it |
| `directorySize` | `rt.file.size` of a directory: the size is the file system's own figure, which the interpreter's directories do not have |
| `pathRules` | a path of a machine whose system is of the other family than the host's (a Linux target interpreted on Windows): `FilePath` follows the host's rules, so the interpreter does not hold the target's |
| `signal` | a signal whose action the runtime keeps for itself (`quit`, a fault) or a stop: the interpreter has no handler of the runtime to run it, while a signal that ends a process, that a watch takes or that the system ignores runs |
| `scheduler` | a count of the native scheduler's own work that `Scheduler.counters()` reads (`rt.schedCounter`): its steals, retakes, blocking calls, slices, stops, wakes, parks on the event queue, timer threads and records. The interpreter runs every green thread on one worker that holds the machine's one processor, so it answers the most workers that ran at once (one) and the processors idle (none), and has no such work to count |
| `heapCounts` | every count of `HeapStats` (`rt.heap.*`: the allocations, frees, live boxes and bytes of the calling green thread and of the process, and the bytes a release pass gave back): the native counts are a function of the optimizer's inlining and placement (boxes to slots, frame areas) and of the runtime's representation (an array's growth, a short string in its two words, a box's size), none of which the interpreter runs, so it answers no count rather than one that differs from every executable's |

- **The marker says why a program is not interpreted.** A program that a runner does not interpret says so in
  `// native-only: <word>` (the directive table, "Tests"). The word is a reason of the table above or one of the runner's own, for
  a program that the interpreter runs and does not match: `steps`, a program that runs past the step limit; and `platform`, one that depends on the system's own
  answer of its trust (`trustCannotAsk`). A reason and a runner word never share a name. The marker may end ` on <system>[,
  <system>]` (`windows`, `linux` or `macos`, the cases of `TargetSystem`), and several lines for different systems are allowed,
  none naming a system twice; a line without `on` stands alone. A bare `// native-only`, a word that is neither, a system that is
  none, and a marker in the runtime tier (whose programs always run natively) are refused by the reader of the directives, naming
  the words allowed. The runner checks the marker wherever the host holds the target's path rules: it interprets the marked
  program for that system after its native run, through the loop an unmarked program runs in, and the first schedule that does
  not pass decides. The marker holds when that schedule halts with the marker's reason (for `steps`, when the run times out; for
  a runner word, when the exit code or the standard output differs); a run that passes, ends otherwise or halts for another
  reason fails the test, naming what it saw and the line to write instead (another reason, another kind, or, where every
  schedule passes, no marker); a violation of the memory model or a finding of an oracle always fails. A host that does not hold
  the target's path rules checks nothing. A program that is slow under the interpreter but ends within its limit is not marked:
  `// schedules: N` asks for fewer schedules.
- **Sockets run on a loopback inside the run** (`maxon-bin/interp/socket.maxon`), never on the host's: the rows of the sockets
  that the library's `__ManagedSocket` and its datagram socket are written over behave as `runtime/socket.maxon`'s do on the
  loopback, 127.0.0.0/8 and ::1. A wildcard listener takes a connection to any of them, `::`'s to IPv4's as well; a listener
  queues at most 128 connections not yet accepted, and a connect beyond them waits for room until its deadline; a connect to
  a port nothing listens on fails `connectFailed`; a read after the peer has closed or ended its sending gives what came and
  then the end, 0; a send to a closed peer fails `sendFailed`; a datagram moves whole and keeps its boundary. A send's bytes
  are on the peer's side when it returns, and a send with room never waits. A read, a send, a connect or an accept that cannot
  go on parks its thread, which counts as live for the deadlock; its deadline is a timer on the simulated clock, and a cancel
  ends it. A socket's readiness is posted as a timer's fire is: the arm's record is queued when its edge comes, a close or the
  end of its service takes back a record whose edge has not come, and a record queued already finds its socket closed as it
  starts, each dropped once. A connection's read, `sendFrom`, `sendPair`, `sendFile` and the try rows move a count drawn from 1 to all
  of what they could, from a stream of the run's seed of its own (`Vm.transfers`, beside `Vm.listings`, the stream of a listing's order),
  so a program that takes a read for a whole send fails under some seed as it may natively. `sendFile` sends the bytes of an open
  file's handle from its position, which moves past what the peer took, as a send of a buffer does: it parks while the peer has no
  room until the socket's write deadline (`timedOut`), gives 0 at the end of the file, and fails `sendFailed` for a handle not open to
  read, one of a directory, and a peer that has gone. A draw that had more than one count to
  give is counted in the outcome (`Outcome.choices`), so a program that schedules no behaviour but draws among counts is
  one the seed matters to (`Outcome.seedMatters`), which the corpus and `fuzz` run under every schedule. Name resolution follows the target, as the library's does: on macOS and Windows the
  system's resolver, `rt.socket.resolve`, gives `localhost` as 127.0.0.1 and then ::1 and stops the run at any other name; on
  Linux the library's own resolver runs as it does natively, its reads of `/etc/hosts` and `/etc/resolv.conf` reading the
  machine's own (above), its probe of an address (a datagram socket connected to it) answered on the loopback, and a query to
  a name server outside the loopback stopping the run. An address outside the loopback stops the run as an operation it has
  no model of does. The machine's name (`Process.hostname()`) is `maxon-interpreted` on every host, and the calendar is the
  simulated clock's, from 2027-01-01T00:00:00Z, so a run reads neither the host's name nor its date.
  `fuzz` generates none of these: its programs are drawn from `maxon-bin/fuzz/library.txt`, which names none.
- **How the tests use it.** `maxon corpus` runs every program under it, under 20 schedules when the program schedules
  behaviours or the seed otherwise matters to it (`Outcome.seedMatters`), and requires the same stdout and exit code as the directives and no violation, or leaks alone where the
  directives expect the leak exit, which the executable gives in their place. `maxon-bin/interp/interp.maxtest` tests it on
  IR that is written to break each rule (and to schedule behaviours: their order, their interleaving, the counts). `maxon fuzz` (`maxon-bin/fuzz`) writes random well-formed programs over records, unions,
  strings, the four conventions, calls with overlapping and disjoint arguments, match bindings, loops, generics with bounds,
  arrays, lists through maxon's value API (and a field of an element that get lends, written with a try before the target, often a byte-sized Small, and read again after the list changes shape), slot maps with slot keys, a borrowed place held while a later operand of the same expression changes or
  consumes what it lies in, frozen values, and functions with a lazy parameter that read it on none, one or both of two paths,
  or pass it on to another's, called with a place, a call or the default (an adversarial call passing for the Count the
  function changes a place its lazy argument reads). The checker refuses most of them, since the generator leans
  on the edges of the rules: about two programs in five are careless and break rules throughout, and two in five of the rest
  break exactly one rule of sharing, once (a frozen value changed or taken apart or a method of it that changes it called, a borrowed
  place held across a later operand), so that a rule
  the checker lacked would be all that stands between that program and the interpreter. A refusal is no failure only when
  every error in it is one of the rules the generator aims at (`aimedRefusals` in `maxon-bin/driver/fuzz.maxon`: exclusivity,
  use after a move, a move out of a borrow or a field, use before initialization, a change to a frozen value, a closure's
  borrow, a lazy parameter read twice or changed by its argument, and a `sets` parameter left unset); a refusal with any
  other code is a hole in the generator and fails the run, with the seed and the program. Every program it accepts must run
  clean, and one that does not is a hole. A program is a pure function of
  its seed; the generator draws from `maxon-bin/fuzz/rand.maxon` and the generic library every program starts with is
  `maxon-bin/fuzz/library.txt`. The generator writes a `try` on every piece of arithmetic, and one that the analysis proves
  cannot fail is `E3944`, which is no fault of the program: a program refused for that alone runs after `fix` removes those
  `try`s and nothing else. `maxon-bin/driver/fuzz.maxtest` checks, without running them, the services lane's program and a
  sample of seeds of each generator as a run judges them, so a rule that refuses a generated shape fails `selftest` before a
  fuzz step meets it, judged by the one predicate the run uses (`refusalFault`; `refusalVerdict` for `--waits` and `--ownership`, whose
  verdicts it also tests on chains and outcomes written by hand). A run has one lane, `FuzzLane` (`standard`, `--proofs`,
  `--services`, `--concurrent`, `--waits`, `--ownership`, `--scheduler`), which every place that differs by lane matches on with no default arm: the
  generator, its library, whether `--native` applies and the judge. Two lane flags in one run are refused with an error that
  names both, and so is `--native` in a lane whose verdicts have no executable (`--waits`, `--services`, `--scheduler`), and `--sanitize` in `--scheduler`. The lanes whose
  programs carry their truth by construction (`--waits` and `--ownership`) share one judge (`maxon-bin/driver/fuzzjudge.maxon`) over
  `fuzz.TruthUnit`, the interface of a unit of truth (a chain): its number, the lines it owns, whether it breaks the rule,
  whether the check claims to judge every door on it precisely, the codes it may be refused with and its text. The judge maps
  the checker's refusals to units by their lines (`unitRefusals`), counts each refused unit by its truth and fails a false
  refusal through a door the check claims to judge (`unitRefusalFault`, into the `UnitTally` that a run's tally holds as `judged`),
  finds the holes, the accepted units that break the rule (`holesOf`), and judges the run of the program with the refused units
  calmed (`calmedFault`); a lane adds its own oracle's verdict on the holes. The command runs its seeds in worker processes, each the run's copy of the compiler (`checkout.compilerOfRun`), loads each program from memory
  (`project.loadSourceInto`), and with `--native` also builds each accepted program that has an executable, with its
  allocations counted, and compares it with the interpreter's: the same output and exit code, and no box left live. With
  `--sanitize`, which requires `--native`, the executables are built on the runtime of `--sanitize` (the corpus's, `runtimeSwitched`), and a
  run that ends in a report of the sanitizer (`sanitizerReportOf`) is a failure judged before the comparison of its output,
  since it says the interpreter ran clean a program that the executable's own checks refuse.
  The programs with no slot map, which are the ones with an executable, freeze and share values in half the seeds.
  No program of this generator schedules anything (no message, coroutine or loop of several workers), so its output and exit
  code are the same under every schedule, the executable's and the interpreter's alike.
- **`fuzz --proofs`** writes another kind of program (`maxon-bin/fuzz/proofs.maxon`, over the library `maxon-bin/fuzz/proofs.txt`): a few
  scenario functions that read and store at an index of an array (of numbers and of strings, in a record two deep, and a
  `FixedArray`) under guards, in loops over a count or a bound, in `while` loops that step or drain, some of them requiring
  that the index stays at most its bound, or below a `var` bound that only the invariant keeps at most the count, with a
  branch that moves the bound or changes the array and continues, and at midpoints of two places with and without a guard, each mixed, at the points
  where a fact was just stated, and reads of an end (`first`, `last`, `pop`, once or twice, under guards such as
  `xs.count() >= 2`), with everything that must make the analysis forget it: a built-in that changes the count
  (`pop`, `remove`, `clear`, `truncate`, `push`, `insert`, `set`), an assignment of the array or of the index, a function or a
  method of the record that changes the array, a closure that changes the array or the index, passed, bound or nested, early
  exits, bounds from another array's count, and divisions and conversions under the same guards. Each access is written with
  its own handler (`try xs.get(i) otherwise 7`) so that a program the analysis does not prove still runs, and the compiler's own
  `fix` pass then removes the handler wherever the analysis proves the access (E3944), and an invariant wherever it cannot
  prove it (E3945), so the generator needs no model of what
  the analysis proves. A read or a store at the index of a fact on its array is sometimes bare instead, with no handler: a
  proven one runs with no check, and the fix gives one the analysis does not prove a `try` that panics outside. It stands under a guard
  `within(i, count: xs.count())`, a call the analysis does not look into, so it runs only inside and is proven by the facts
  around it alone, and the other arm makes the same access with its handler, so a wrong proof is still caught there. About
  3% of programs end, after their checksums, in an unproven bare read outside its array (a panic that the executable must
  end with too). Each program prints a checksum; an access the analysis proved that the interpreter finds outside its array
  (`proven access out of range`), or an executable whose output is not the interpreter's, is a failure, which names the seed and
  keeps the program under `--keep=DIR` (the compiler's temporary directory, in `minimaxon-fuzz-proofs`, without it). The checker
  may refuse a program for what it knows of the code (a statically known index outside a `FixedArray`, a divisor that is 0), up to
  a quarter of the programs; any other refusal is a hole in the generator. The run fails when the analysis proves fewer than one
  access in eight, which says that the generator no longer writes what the analysis can prove. A run on
  an analysis that does not forget a variable that a closure captures to change it fails within the first ten seeds, and so
  does one whose `pop` keeps the count.
- **`fuzz --concurrent`** writes programs over what the race oracle and the oracles of backpressure check
  (`maxon-bin/fuzz/concurrent.maxon`, over the library `maxon-bin/fuzz/concurrent.txt`): a few scenario functions, each a fold of a few
  pieces into one number that main prints, the pieces parallel loops of the three forms whose bodies read what is around
  them, write their own element or call a mutates helper with it, end an iteration with `continue`, send to a service,
  await a coroutine of their own, lend a copy of their element to one, or hold a loop of their own; loops over a grid of
  rows; a helper whose loop throws at an index or where an element passes a limit, whose lowest index's error is folded in;
  async calls that lend a local cell and a number to be changed, or the cell to be read, with something done before the
  awaits; a frozen table that the iterations of a loop read and share and that messages to the service carry; and a service whose handler runs a loop of its own over its state. Every program is written to be accepted once
  `fix` takes out the tries the analysis proves needless, so any other refusal is a failure, and to give one output under
  every schedule and worker count: a loop's results land in its own elements, read in index order; a loop's error is its
  lowest index's; and the service's state does not depend on the order of its messages. Each runs under six schedules of the
  interpreter (whose loops take one to four workers as the seed says), whose outputs must agree, under the race oracle and
  the oracles of backpressure, and with `--native` three times as an executable, under the worker count of the fuzzer's
  environment, whose output must be the interpreter's. The gate runs 40 programs (`--count=40`); the wide run,
  `fuzz --concurrent --native --count=2000`, takes about 14 minutes, and is repeated under `MAXON_MAX_PROCS` of 1, 2, 4 and 8.
- **`fuzz --waits`** writes programs over E3221 and the held wait oracle (`maxon-bin/fuzz/waits.maxon`, over the library
  `maxon-bin/fuzz/waits.txt`, judged by `maxon-bin/driver/fuzzwaits.maxon`): one to four services, each of whose bodies
  that run while the service is held (one or two messages, the factory in half the services, the finish in a third) reaches
  a leaf through a chain of one to three doors: a direct call, an async call and its await, an `awaitAny`, an iterator's
  factory, `current` or `advance`, interpolation's `toString`, `==`'s `equals`, `<`'s `compare`, a call through an
  interface value, a generic function's instance, a closure written as an argument, an extension's method, a destructor, a
  field's default, a parameter's default and a function-valued one, a module constant, a call through a bound of a type
  parameter and a function named as its argument, a function value held in a local, a field or a parameter (so named
  nowhere it is passed) that a call through a bound gives to the type argument's method, which calls it or ignores it, and a
  call through a function value bound to a local. Each seed enables half of the doors (swarm testing). A leaf awaits a reply
  of another service, does pure work, awaits a coroutine of its own that does, or asks a service whether it was asked
  to stop; every door's code runs on every run but
  that of a method that ignores the function it is given, which ends its chain, so whether a chain's held body waits on
  another party, its truth, is known by construction. Main spawns each service, sends each message once, then shuts each service down and waits for
  it. The policy hooks, which E3221 also judges, start no chain: an `admit` runs only while its service is behind, which no
  seed can promise. E3221 is reported at the declaration of the held body it refuses, and each chain has a held body of its
  own, so a refusal's line names its chain; an error of any other code or line is the generator's. A refused chain that
  waits is right; one that does not is a false refusal, which fails the run where the check claims to see through every
  door of the chain that its held body reaches, and is counted as its stated conservatism where a door is a call through an
  interface value or a function value, or a method's call of a function value given it that no function named where it is
  passed. The program then runs under `--schedules` schedules with each refused chain's held body calling pure
  work in its place, which the checker must accept whole. An accepted chain that waits is a hole, which fails the run with
  the held wait oracle's report (or with the truth or the oracle wrong, where the oracle is silent); a firing that no hole
  explains fails it too, told apart by a run with the holes calmed as well, and so does any other oracle failure or
  violation. A failure names each chain by its held body, the line of its declaration, its doors and its leaf;
  `--seed=N --count=1` runs the seed alone and `--dump` prints its program. `--native` does not apply: the verdicts are the
  checker's and the interpreter's oracle's. 200 seeds take about 75 seconds.
- **`fuzz --ownership`** writes programs over the ownership rules (`maxon-bin/fuzz/ownership.maxon`, over the library
  `maxon-bin/fuzz/ownership.txt`, judged by `maxon-bin/driver/fuzzownership.maxon`): one to six cases, each a function of its own
  that borrows through one door (a `var` view of a String or an array, a lent `try`, a value that holds a borrow and where it
  goes, a move, places that overlap in one call, a destructor, a borrow returned, a place read while a later operand of the same
  expression or statement moves or replaces it: a part of a string, a compared operand, an argument or a receiver, the target of
  an assignment or an exchange, a match subject, a loop's collection, each with a twin whose call is given another place),
  changes, frees or moves what was lent, and reads through the borrow after it, printing a digest of every byte or element read, so that a stale native read shows in the
  output. Each seed enables half of the doors (swarm testing), and every index, branch and success of a `try` is the generator's,
  so each case carries its truth by construction: whether it breaks the rule at run time, whether the rule as `docs/SUBSET.md`
  states it refuses it, the code the checker gives it and the interpreter's violations that may show the break. A refusal
  maps to the case that owns its line (Go's `// ERROR` expectations of `test/escape*.go`) and fails the run when its code is
  not the case's (a wrong diagnostic names the wrong fix) or when the case breaks nothing and the door is one the check claims to
  judge precisely; a refusal of a case that breaks nothing through a door the stated rule refuses unconditionally, or on a fact
  the generator decides and the rule does not ask, is counted as the check's stated conservatism. Every refused case is then
  written with the fix its code names, and the program must be accepted whole and run clean under the interpreter, and with
  `--native` (and `--sanitize`, the sanitized runtime) as an executable with the interpreter's output and exit code and no report
  of the sanitizer. An accepted case that breaks the rule is a hole, which fails the run whatever the oracle says; each hole runs
  alone with every other case calmed, and the interpreter must report one of the violations the case expects (Miri's role as
  the oracle of the borrow rules), or the failure says that the hole is one the interpreter does not confirm, naming the seed.
  `--seed=N --count=1` runs the seed alone and `--dump` prints its program. The gate runs 200 seeds natively on the sanitized runtime
  (`fuzz --ownership --native --sanitize --count=200`), which take about a minute and a half; the nightly runs the lane over its range.
- **`fuzz --services`** is the brute force of backpressure (`maxon-bin/driver/services.maxon`): every send graph of one to four
  services that service 0 reaches, a service's edge to itself and cycles included, one of each class that renaming the others
  gives (6,898), runs `maxon-bin/fuzz/services.txt` under the interpreter, which reads the graph from its standard input: main
  starts six walks at service 0, and a service passes a walk with hops left (four) on along each of its edges. Each graph runs
  under the seeds 0 to 3, one for each turn of 1 to 4, and once more with main stopping one service after its first start,
  so later sends to it fail "stopped"; the interpreter's oracles of backpressure check each run (see "Services" in SUBSET.md). The lane
  counts the runs of each policy's `admit` and `shed` (`Outcome.hookRuns`, over every graph it runs) and fails naming the first that never ran, the
  `admit` of any policy but `Keep` and the `shed` of the policies that shed. All of them
  take about four minutes (34,490 runs, ten million messages); the gate runs 200 graphs spread evenly over them
  (`--count=200`).
- **`fuzz --scheduler [--seed=N] [--count=M]`** runs the tests of the runtime that exercise the scheduler (`tests/runtime`:
  `green-timers`, `scheduler`, `green-events`, `a-take-s-green-thread-put-with-no-processor-idle-is-run-by-the-thread-that-idles-one`,
  `a-deadline-on-an-event-wait-is-never-lost` and
  `a-cancel-of-a-coroutine-reaches-a-helper-of-a-parallel-loop-run-by-a-helper-of-its-parallel-loop`, the lane's fixed set,
  `schedulerHarnesses`) on the machine model (see "The
  machine model") under the search of each seed from N up, M of them (`maxon-bin/driver/fuzzscheduler.maxon`). A harness decides
  its verdict from the runtime's own state, such as the state word of an event entry, and never from an upper bound on elapsed
  time: a search's clock jumps and its starved threads make any bound on the model's clock fail a run in which nothing was
  lost. A run has no
  program to write, so the lane takes no worker processes: each harness is built for the model once, its calibration run, the
  count of switch points other than the kernel's tick that the search draws its change points over, is made once as `interp --model` makes it, and each seed
  then runs the harness under `Schedule.searched` of that count with the seed as the search's and `getrandom`'s. Every run is
  judged by the corpus's own judge (`judgedModelRun`, `maxon-bin/driver/modeljudge.maxon`): the program's `// expect-exit:` and
  `//>` directives hold the run as they hold its native run. A run that ends in a gap (a `ModelVerdictKind.gapped`), whatever the
  directives say (`GapExcuse.never`: the corpus lets a `// model-gap:` directive excuse its gap, a harness of the lane has none
  to excuse) is counted apart from the other failures, and either fails the lane. A run that is not over after its harness's
  steps ends as a `livelock`, a finding of the search that fails the seed as a `hang` does: its limit is `livelockMultiple` (4)
  times the most steps one run of the harness took over the baseline of the seeds 0 to 199 (the row of the harness in
  `schedulerHarnesses`, which the lane's summary prints against the largest run it had), so that a seed that never ends costs
  seconds and not the 4,000,000,000 steps of the flat bound. The lane prints, for each
  harness, its runs, failures and gaps, the mean and the largest steps and the mean milliseconds of a run, and exits 1 where any run failed or met a
  gap (2 where a harness cannot be built or run at all). A failing seed prints one line: the seed, the harness, whether it was
  a failure or a gap and how the run ended, the search the seed drew (its strategy, `pct d=N` or `random p=1/N`, its
  processors and the knobs it turns on) and the command that replays it, `MAXON_HASH_SEED=<seed> MAXON_HASH_TIER=<tier> maxon
  --hash-env interp --model=x64-linux --seed=N <harness>` (`modelReplayCommand`, which also writes the `rerun:` line of a failed
  corpus job, without the seed): that run has the same arguments, standard input, environment (the run's hash pins, which the
  line sets), calibration and step limit, all from one `ModelPlan`, so the same schedule and the same end, to the step. Where
  `runtime/` is not HEAD's (the run compiles it from the working tree) the line ends with `; runtime/ differs from HEAD
  (runtime digest <digest>)`, since HEAD does not replay it (see "Which runtime a run compiled").
  `--native` and `--sanitize` are refused (no executable runs), and so is `--dump`.

### The machine model

`maxon-bin/model` runs the code that a build of a test of the runtime links for x64 Linux, in the compiler's own process, as the
x64 machine and the Linux kernel would, and gives the run's end and what it wrote. It runs what the tracking interpreter does not
(the runtime's own source: raw memory, system calls, the entry stub, the routines the backend writes), and judges the backend's
lowering: a test of the runtime that passes natively must give the same output and exit code on the model, from the same IR, the
same routines and the same image.

- **What it runs.** `maxon interp --model=x64-linux <test of the runtime>` and the corpus build the program for x64 Linux, link it
  in memory (`backend.Linked`: the sections, the symbols, the routines' steps) and give `model.run` the project, the link and the
  functions as the optimizer left them (`opt.LoweredLists`). A function runs by the meaning of its IR operations over a frame in
  the model's memory (`machine.maxon`); a routine by its steps over the register file; the entry stub, the stack wipe and the
  store of the vector registers, the switch of stacks and the start of a thread by code written once for them
  (`intrinsics.maxon`); a system call by the table of `Kernel.syscall` (`kernel.maxon`) and of the calls of the process's
  threads (`threads.maxon`), answered as Linux answers it, with fixed limits. Memory is a sparse 64-bit space of pages
  (`memory.maxon`) in which an access outside a mapping, or against its protection, is a `Fault` that names the access and the
  address.
- **One source of meaning.** An IR operation has its meaning once, in `ir`'s evaluators (generated from the `computes` column of
  `ops.tsv`, with the lane functions of `ir/vectorcrypto.maxon` for the AES and SHA instructions), and the optimizer's folds, the
  interpreter and the model all call it. A fact of the layout (a width in bytes, a system call's number, a record's offset)
  comes from the one table that has it (`ir.RawWidth`, `abi.tsv`), never a second spelling in the model. A change to what an
  operation means is made there, and every user of it follows.
- **Threads and time.** The process runs one thread at a time (`threads.maxon`), and the scheduler (`scheduler.maxon`) says which
  runs on at each switch point: an operation that orders memory between threads, a system call, a switch of stacks, the
  start of a thread and the kernel's tick, at which a thread that has run 4 ms of its own steps since its slice began gives
  way at the boundary of its next instruction (Linux's tick at `CONFIG_HZ=250`, where CFS takes the processor from a thread
  past its share), so that a loop that reaches no other switch point shares the processor and a signal another thread sends
  it lands wherever the tick left it. A slice begins at a thread's start, at its tick and where it waits, so a woken thread
  begins one; in turn and under random preemption it begins too wherever a thread is given the processor, and under PCT it
  spans the switches the search makes (`Search.slicesSpanSwitches`), since a thread that a higher one waking often takes the
  processor from would otherwise never reach its tick, never owe a lower thread a turn and starve it. The
  tick is fairness, as CHESS's fair scheduling is, and no point of the schedule's own: it comes with every knob off, the
  ticked thread keeps its priority and owes a turn to each other thread that could run at the tick, which it is not given the
  processor before, and the search neither counts it nor steps at it. Under PCT a turn lasts its creditor's own slice
  (`Search.turnEnded`): it ends where the creditor is ticked itself or gives up the processor, as it waits, yields it by
  `sched_yield` or ends, and not at its next switch point, so each thread that can run gets a slice of its own between two of
  another's, as CFS runs a runnable task within one scheduling latency. A spin pause (`__Raw.spinPause`, x64's `pause`) drops
  the thread below every priority of PCT as `sched_yield` does but ends no turn: a `pause` keeps the processor, and a spinner
  that waits on its debtor spends its slice to its tick, as it would on Linux. CHESS's fair scheduler pays the debt with one
  step of the creditor; against a slice of 4 ms of steps that is a share no Linux schedule gives a runnable thread, and it
  would hold a second worker and the monitor off for seconds of the model's time while one thread runs. The corpus runs the
  threads in turn; `interp --model`'s seed draws a search (`search.maxon`) over the
  switch points other than the tick that a run in turn counts: a strategy (PCT of depth 1 to 3, or random preemption), the knobs it turns on (clock
  jumps, spurious futex and event queue wakes, signal delay, preemption) and 1 to 4 processors, each from a stream of its own. `rt.threadStart` makes a thread by `clone` with
  the worker's flags; any other flags are a gap of `processes`. A futex's wait compares its 32-bit word as it begins, fails with
  EAGAIN where the word differs and ends at a wake or its timeout, and a wake wakes the first to wait first; `exit` ends the
  calling thread, and the process with the last one, and `exit_group` the process; `nanosleep` waits. The clock is the process's
  one: each step of any thread moves it a fixed step, a thread's CPU clock reads its own steps, and where every thread waits it
  moves to the earliest deadline, or, with none and no signal to deliver, the run ends as the oracle `hang`. The deadlines are
  one set: a futex wait's timeout, a sleep's end, an `epoll_wait`'s timeout and the next expiry of a timerfd that a wait
  watches. The process's fds (`fds.maxon`) are the standard streams and the eventfds, timerfds and event queues it makes,
  numbered from the lowest free one: `read`, `write`, `close`, `fcntl` and `fstat` of an fd the model made are answered, and of
  any other are a gap of `files`. An eventfd's counter, a timerfd's expirations on the model's clock (`events.maxon`) and an
  event queue's ready list, level-triggered, edge-triggered or one-shot, as Linux's `ep_poll_callback` keeps it
  (`eventcalls.maxon`), are the state of their fds; a thread that reads or waits for one that is not ready waits, and a call that
  makes it ready, or the clock reaching a timer's expiry, ends the wait by making its call again, before a deadline of the
  same instant ends it. A switch of stacks
  saves and loads the switch records in the model's memory as the native code does, and parks the frames of the IR that ran on
  the stack it leaves at the stack pointer it saved: a switch resumes the frames parked at the stack pointer of the record it
  goes to, or starts with none a stack whose next return is to `rt.greenStart`; a switch to any other stack, or the start of a
  stack that a thread runs on, ends the run as the oracle `runTwice`.
- **Signals.** `rt_sigaction`, `rt_sigprocmask` and `sigaltstack` keep each thread's mask and alternate stack and the process's
  actions (`signals.maxon`). `kill` of the process's own id sends a signal to the process, which the main thread takes unless it
  blocks it, else the first thread that does not; `kill` of another process is a gap of `processes`; `tgkill` sends it to the
  thread it names. A thread takes a signal at the boundary between two of its IR operations and as a system call returns, never
  inside a routine or the intrinsic code, which hold it to the next boundary; the search's signal delay holds one sent to
  another thread that many of its own steps more. A wait the signal breaks ends as Linux's: made again under `SA_RESTART` (a futex
  wait without a timeout, a read of an eventfd or a timerfd) or where no handler runs, `EINTR` otherwise; `epoll_wait` always
  fails with `EINTR`, and a sleep or a futex wait with a timeout fails with `EINTR` after a handler and waits on to its deadline
  after none. A handled signal gets the x86-64 frame of the kernel's `rt_sigframe` (`sigframe.maxon`, every offset a row of
  `abi.tsv`): the restorer, the ucontext with the stopped registers, mask and alternate stack, the FXSAVE and XSAVE state, and
  the siginfo, on the alternate stack under `SA_ONSTACK` or below the red zone; the place it holds for an IR function is the
  function's start and `model.interruptOffset`, for a routine its section's address and for the intrinsic code its symbol's.
  `rt_sigreturn` loads them back, and the IR function goes on where it stopped. `SA_SIGINFO`, `SA_RESTORER`, `SA_ONSTACK`,
  `SA_NODEFER` and `SA_RESTART` are honoured; any other flag, an action that stops the process and a frame left at any other
  place are gaps of `unmodelled`. A fault, a trap or a division by zero is the synchronous signal of its kind at the operation
  that raised it, which the thread takes at once, and the kernel's default action, where the thread blocks or ignores it. The
  runtime's handlers (`rt.preemptHandler`, `rt.interruptHandler`, `rt.dumpHandler`, `rt.fault` with its fatal door,
  `rt.asyncPreempt` and `rt.sigreturn`) run as their stubs do (`handlers.maxon`), with the texts and the table of signals that
  the stubs are written from.
- **How a run ends.** `ModelEnd` is `exited` with its code; `signal`, a signal whose default action ended the process; `gap`,
  where the program met what the model has no meaning for; or `found`, what an oracle found (`hang`, `runTwice`, `livelock`).
  A `livelock` is the run that took the steps it was given and was not over: the steps are the limit of its harness where the
  test is one of the scheduler lane's (`harnessStepLimit`: `livelockMultiple`, 4, times the most steps one run of the harness
  took over the lane's baseline, a row of `schedulerHarnesses`), and `model.stepBound`, 4,000,000,000, for any other test of the
  corpus and `interp`; it names the function the run was in and where in it (the block of a function, the step of a routine, 0
  in an intrinsic). A signal and a gap name the function they ended in. `ModelOutcome` carries the end and the bytes the process
  wrote to standard output and standard error by then.
- **Gaps.** A `gap` has a kind. `files`, `processes`, `residue` and `memory` are the kinds that a test of the runtime may say in
  `// model-gap:` (see "Tests"): a test that reads `/proc`, makes a directory or maps a file; one that asks the system for its
  processors' affinity or signals another process; one that reads the vector registers or the stack that a call leaves
  behind, which the model, running IR over values it keeps outside the register file, has no allocation of; and one that holds
  more of the host than a run may, `model.heldBound`, 512 MiB: the pages of its memory the model made, the frames of the
  IR its threads run and park, each its record and its words, and the output it wrote, which the outcome keeps
  (`Machine.heldBytes`), checked at every step. A frame of the IR
  holds many times the bytes it takes of the program's stack, and the corpus runs its model jobs beside each other and beside
  its executables, so a run with no bound could take the host's memory and end the host's whole run, a CI runner's with no
  line of output. `unmodelled` is a call or a feature that the model has no meaning for yet and that no directive excuses.
- **In the corpus.** Each test of the runtime whose targets include x64 Linux gets a second job, `<name> [model]`, which compiles
  it for x64 Linux (on any host), runs it on the model with its `// stdin:` text and the seed 0, and judges its standard output,
  its standard error and its exit code, or the signal that ended it, by the directives that the native run is judged by, or,
  for a test with `// model-gap:`, requires the run to end in exactly that gap. That is one function, `judgedModelRun`
  (`maxon-bin/driver/modeljudge.maxon`), whose verdict is a pass, a gap that no directive excuses, or any other disagreement
  (`ModelVerdictKind`): the corpus fails its job for either of the last two, and `fuzz --scheduler` (see "Tests") counts them
  apart and fails for either; neither decides a verdict itself.
- **The oracles.** What the model's threads can get wrong ends the run as `ModelEnd.found` with an `interp.OracleFailure` of the
  interpreter's `Oracle` (`maxon-bin/interp/oracles.maxon`, one set for the interpreter and the model): `hang`, where every live
  thread waits in the system, no deadline exists anywhere and no signal can be delivered (decided only where every thread
  waits, `Machine.allBlocked`), `runTwice`, where a switch of stacks goes to a stack that holds neither frames the model parked nor the start of a green thread,
  or starts a stack that a thread is running on: two threads would run on one stack, and `livelock`, where the run has taken
  its step limit (see "How a run ends") and is not over, which a thread that can run still keeps from ending. A finding is never a gap and no directive excuses it: the corpus and the scheduler lane
  fail the run, and `interp --model` exits 4.
- **Which runtime a run compiled.** `interp --model`, the corpus's model jobs and the scheduler lane compile `runtime/` from the
  working tree as they run, so a run over a `runtime/` that is not HEAD's cannot be repeated from HEAD. The line that reports
  a run (a failed seed of the lane, the end of an `interp --model` run that did not exit) therefore ends with
  `; runtime/ differs from HEAD (runtime digest <16 hexadecimal digits>)` where `git status` of `runtime/` is not empty, the
  digest being that of the names and the text of the `.maxon` files of `runtime/` in the order of their names (one decision,
  `runtimeNoteSuffix` in `maxon-bin/driver/runtimenote.maxon`, for all of them), and with `; runtime/ cannot be compared with
  HEAD (<why>; runtime digest ...)` where git cannot say; it says nothing where `runtime/` is HEAD's.
- **The program's inputs.** The corpus's job, `interp --model` and the scheduler lane of fuzz take one `ModelPlan`
  (`maxon-bin/driver/modelrun.maxon`): the program's one argument is its source path as the command names it (not the path of
  an executable, which no replay could name), its standard input the text of its `// stdin:` directives, and its environment
  (`modelEnvironment`), the one a native run gives its program: the command's own, in its order, with `MAXON_HASH_SEED` and
  `MAXON_HASH_TIER` set to the run's pins (what `MAXON_HASH_SEED`, `MAXON_HASH_TIER` and `--hash-env` pin, or a seed drawn for
  the run), so a program that starts a process finds `PATH` as it does natively. The program is a Linux one, so it reads the
  command's entries as a Linux program does (`linuxEntries`): on Linux and macOS as they are, and on Windows with the search
  path, which Windows spells `Path` in any case and apart by `;`, as `PATH` apart by `:`, each directory as WSL spells it
  (`Wsl.path`, `C:\dir` as `/mnt/c/dir`) and one with no drive (empty, relative or UNC) left out, since WSL mounts drives alone. The `rerun:` line of a failed job and the
  replay line of a failed seed of the lane (`modelReplayCommand`) set the pins and name the same path, so that run starts
  from the same stack and the same bytes of environment, and replays in a shell of the same environment to the same step.
- **From the command line.** `maxon interp --model=x64-linux` runs the threads in turn, as the corpus does, and with `--seed=N`
  under the search of that seed, so that the command a failing seed of `fuzz --scheduler` prints replays its run; it prints what
  the program wrote and exits with its code, or 128
  and the signal's number where a signal's default action ended it; the other ends print one line on standard error and exit 6
  (a gap) or 4 (an oracle's finding, a livelock among them), and a line that ends the run names the runtime/ it compiled where
  that is not HEAD's (see "Which runtime a run compiled"). A test that is one of the scheduler lane's runs to its harness's step
  limit, which is how the replay of a seed of the lane ends at the step the seed did.

### The sanitizer

`--sanitize` (on `build`, `execute` and `run`; a runner flag of `spec-test` and `corpus`, below) builds a program whose native code tests what
the checker proved and the optimizer relies on, as the interpreter tests it, and reports a test that fails as the interpreter reports a
violation, exiting as Go's race detector does, with 66. It sets `ast.RuntimeSwitches.sanitizes`, a switch of the runtime like
`--poison-freed`, which reaches the build cache's key through the digest of the switches alone, so a sanitized build and a plain one share
no unit and no checked state.

- **Where the checks are written.** The checks are no pass of the optimizer. `opt.refine` ends each module's code as it does in a plain
  build, and that list is the module's inline source: what the inline of every module reads, what `leafDigest` and the checked state hold,
  what the cache keeps. Then, in a module that `ast.sanitizesModule` accepts (under the switch, and outside the runtime's tier, which the
  report door is in), `opt.sanitizedCode` takes a copy of each function that `refine` refined, the bodies of its closures and behaviours
  too, writes the checks into the copy (`Sanitizer.sanitize`, `maxon-bin/opt/sanitize.maxon`), and gives each function that got a check the
  backend's order again (`backendOrder`: `carries.arrange`, then `layout.lay`, the tail that ends `refine`, since a check may stand between
  the two words of a carry pair or between a frame box and its users). The copy is the code that the module's emit, `--emit-ir` and
  `--verify-ir` read. No optimizer, the module's own or a caller's, sees a check, so a sanitized build inlines what a plain one does and
  tests the code that a plain build runs; every module instruments what it emits, the functions inlined into it included, and the tier
  that decides is the emitted module's (a function of the runtime's tier that is inlined into a program's is tested with its caller). A
  build without the switch has one list for both roles and makes no copy.
- **The check sites.** The sites are a closed set over a Buffer, a StrBytes or a Datum, the data of a collection: `ElemAt`, `ElemAddrAt`,
  `ByteAt` and `WordAt data, index, width, disp`, the read of a word of a byte array or a string (`maxon-bin/opt/buffers.maxon` splits a
  word read into its data and a `WordAt`, never an add and a raw load, so a `LoadRaw` is always the code's own read). The index plus the
  displacement of a site (and, for a `WordAt`, the bytes after the first that it reads) is tested against the length of the collection
  whose data it reads. A read that takes its slot to be filled (an `ElemAt` marked `filled`, a managed element or a String, and a filled
  load through an element's address) is followed by a test that the slot is not the empty one, by the predicate that lowering tests an
  empty place with (`ir.emptySlotWord`). A call of a runtime entry that lowering marks `proven` and that no expansion made a load is tested
  by what the checker proved of it (`indexBelow`, `nonEmpty` or `room`).
- **One set of tables.** The `proven` column of `maxon-bin/ir/runtime_entries.tsv` gives, for each entry a proven call may name, its
  collection operand, its index operand and its requirement; the pass, the interpreter's `requireProven` and the verifier, which refuses a
  proven call of an entry with none, read it through `ir.provenAccess`, and `ir.callRuntimeArg` reads a call's operand for all of them.
  The `violation`, `access` and `detail` rows of `maxon-bin/backend/abi.tsv` give the kinds' names (`proven access out of range`,
  `read of an empty slot`), what each access is called (`a read of an element`) and the texts of a report's index and count, generated
  into the interpreter's, the pass's and the door's modules (`tools/gen/abi`): the three report a defect alike.
- **A failed test** branches to a block of its own after the function's, which calls the report door, as the expansion's checks branch to
  theirs, so a test that passes costs a compare and a branch. The door (`runtime/sanitize.maxon`) takes the fatal door's claim, writes
  `sanitizer: <kind> at <function>[ (<file>:<line>:<col>)]: <detail>` on standard error, the place where the build has debug info (`--sanitize`
  adds none), and ends through the fatal door's listing of the green threads with `backend.sanitizerExitCode`, 66, the exit code `abi.tsv`
  names.
- **The runner's flag.** `spec-test --sanitize` and `corpus --sanitize` compile each program that passes natively again on a twin of the
  runtime that is prepared with the switch (`RunRuntimes.sanitized`, beside the twin that `--async-trace` prepares), run it once in a
  directory of its own, and fail it for a report of the sanitizer, a build that does not compile or a run that times out alone: its output and
  exit code are the plain run's to judge. One predicate reads a run, `sanitizerReportOf` (`maxon-bin/driver/test.maxon`): the exit code is
  66 and a line of standard error starts with `sanitizer: `. Every spec test runs so, those with `procs:`, `preempt:` or `Args` and the
  compute-heavy libraries' among them, and a program of the runtime's tier, which the checks do not instrument, runs plain only.
  `--sanitize` with `--compile-only` is refused. `fuzz --native --sanitize` builds the executables of its programs on that runtime
  and judges each run by the same predicate, before it compares the output with the interpreter's (see "Tests"). Every report of such a run is a defect, in the compiler or the program, or a false
  positive of the pass, but one: a program that expects the leak exit (`backend.leakExitCode`, `// expect-exit: 99` or an `exitcode` block
  of 99) is run sanitized with `SanitizedHold.leaks`, which has it end as a report of kind `leak` (the plain build's own end check and the
  sanitizer's leak report are the one defect) or, where `main` returned 99 itself, as exit 99 with no report (a sanitized build reports
  every leak before its end check could exit 99), and fails it for any other end.
- **The heap layer's code.** Four things of the compiler's own code change under the switch, none of them a pass of the optimizer. The `alloc`
  of the IR names the type of the value its box holds (`alloc 24 Pair`, `ast.noType` where no type owns the words), and every box the
  compiler's code allocates in a sanitized build, in every module, the runtime's tier among them, and in every routine (`Selector.allocBox`
  and `allocateWork`, which make the one choice), is allocated through `rt.allocTyped`, which is given the size, the box's kind (a row of
  `abi.tsv`) and a datum that names the type: the symbol `typeNameSymbol` makes for a cast, which a sanitized build defines as a String of the
  type's display text (`ast.typeName`) in place of one zero word (`CodeUnit.typeNameOf`, once a unit), and is 0 for a box that no type owns.
  A count door finds a box's count by the kind its record names, and fails on a kind that holds none, so no box reaches it with the
  runtime's own kind; the checks still leave the runtime's tier out (`ast.sanitizesModule`). The routines that count
  owners go through the runtime's doors: the copy routines of a closure and of a frozen value call `rt.sanitizeShare`, `releaseHold` (the drop
  of a closure, of a frozen value and of a behaviour's hold on its service) calls `rt.sanitizeRelease`, which gives the count before the step
  and finds the count's offset from the box's kind, and the drop of a String frees its bytes through `rt.sanitizeFreeString`, which is given the
  String's word as well. Those routines are shared and emitted by the global switch, as is the name datum, so every unit agrees; a call that
  leaves no register as it was keeps the box of `releaseHold` in the routine's last local (`holdLocals`).
- **The heap layer's boxes and records** (`runtime/sanitize.maxon`, with hooks in the page heap, the heap, frozen values and mailboxes, the
  arrays', byte arrays' and strings' makers, and the start and the end of the program). Every box that a heap's alloc door gives has a
  **box record** outside the box, of words carved from blocks of the runtime's own memory: a state word (`live`, `quarantined` or `released`,
  the kind of the box (the `kind` rows of `abi.tsv`: the interpreter's kinds, then the array buffer, the interface value and the runtime
  record) and why it was freed), the datum that names its type (`allocTyped`) or none, the bytes asked for, the allocation and the free
  stack, the quarantine's link and the heap that holds it. A box's kind is the one its door gives until its maker names a truer one: a
  counted door's box is the program's to own, a `record`, and an uncounted door's is the runtime's own, a `runtime record`; the makers of
  arrays, byte arrays and frozen values name theirs, and every room of a String that the runtime fills is made by `__Raw.stringRoom`, whose
  lowering in a sanitized build names it a `string`, or grown from one by a maker that names it so. The records are reached by a **page map**, Go's arena index: a word for each 64 MiB
  of the 48-bit address space, each a directory of a word for each 8 KiB page, each a page record of a word for each 8 bytes of the page,
  which holds the record of the box that starts there. Lookups take no lock, and a directory or a page record is published by one
  compare-exchange; only the heap's alloc doors write the map, so a record is exactly the doors' header: what `keep`, a frame buffer or the
  system made has none and is never quarantined, and a run that goes back to the page heap takes its page records out of the map. The stacks
  are up to `sanitizerMostFrames` return addresses by the frame walk of the heap profile, interned in a stack depot (a chained table of the
  runtime's memory, read without a lock and inserted into under one, whose bucket is chosen by Go's `stkbucket` hash of the frames), so a
  record holds one word for each. A state changes by
  compare-exchange (`live` to `quarantined` at a free), and a change that fails is the report. The runtime's own hooks (`sanitizeKind`,
  the alloc doors', `pageFree`'s, the free door's, the count doors', the start's and the leak doors') are empty functions that a plain build
  copies into their callers as nothing and that `ir.sanitizeSwaps` (`maxon-bin/ir/linkswaps.maxon`) settles to their sanitizing forms under
  the switch, as `poisonFreedSwaps` settles the poison.
- **The doors.** `free` and `freeUncounted` are a door and a release: the door checks the record (a box that no allocation gave is
  `ownership`, one not `live` is `double free`, a counted box whose count of owners is not 0 is `reference count`), takes the box from `live`
  to `quarantined`, counts the free as a plain free is counted (`HeapStats` reads a plain build's figures), poisons the box with the one
  poison (`poisonFreedFill`, 0x3F) and appends it to its heap's FIFO quarantine, which holds up to `sanitizerQuarantineBytes` (16 MiB;
  `MAXON_SANITIZE=quarantine=<bytes>`, 0 to 2^40, 0 releasing each box at once) before the oldest leaves; a box larger than the cap leaves
  at once. A box leaving checks that its poison is whole, and a poison that is broken is a `use after free` ("a write to a freed <label> after
  it was freed"), found when the box leaves and not where the store is made, then gives the box back through the release,
  which counts and poisons nothing again. The count doors are the routines' calls
  (`rt.sanitizeShare`, `rt.sanitizeRelease`) and the runtime's own (`share` of frozen values, the mailbox's holds of a service): a share or a
  release of a box that is not `live` is a `use after free` or, as the interpreter's `unref` reports it, a `double free`. The place that a
  report names is the door: `rt.free`, `rt.freeUncounted`, `rt.share`, `rt.release`.
- **The reports and the logs.** The first line of a heap report is `sanitizer: <kind> at <door>: <detail>`, where the label is the box's
  type, or its kind where no type names it; it is followed by `freed at (diag_base=0x<base>):` and `allocated at (diag_base=0x<base>):`, each
  with the frames of its stack as the listing writes them (`  at 0x<pc>`), then the fatal door's listing and exit 66. `MAXON_SANITIZE`
  (GODEBUG's form, `name=value` apart by commas, read before `main` and only by a sanitized build; a bad name or value ends the program
  with exit 1 through `refuseVariable`; its names and their values are rows of `abi.tsv`, which the driver reads too) has `frees`, which writes
  `sanitizer free: <label>` to standard error at each free through the counted door, as the door takes the box, and
  `sanitizer free: String "<text>"` for the bytes of a String, written by `rt.sanitizeFreeString` (the runtime's quote writer is its own, held
  equal to `Strconv.quote` by a test); a String of up to 15 bytes holds them in its words and has no box, so is never logged. The **leak
  report** is the check at the end of the program (`checkLeaks`) in the sanitizing form: it gives every heap's quarantine back (so no box is
  counted as out), holds its count of `live` records to `liveBoxes()` (a fatal error otherwise) and reports `sanitizer: leak at the end of
  the program: <n> boxes are still live, which no owner freed` and a group for each (label, allocation stack) with its frames, the largest by
  bytes first, then by count, label and frames, at most `maxLeaksReported` groups and then `and <n> more`, so every run writes the same
  report; a `main` that returns with behaviours or threads still to run (`liveAtMainEnd`) reports as a leak through the same door.
- **A plain build carries nothing of it.** No call of `rt.sanitizeOutside`, `rt.sanitizeEmpty`, `rt.sanitizeEmptyAddress`, `rt.allocTyped`,
  `rt.sanitizeShare`, `rt.sanitizeRelease` or `rt.sanitizeFreeString` is in a build without the switch, nor any other trace of a test; the type an `alloc` names
  reaches no code of it. `maxon-bin/driver/sanitize.maxtest` pins the first three from
  `--emit-ir`, `maxon-bin/driver/sanitize_heap.maxtest` the heap layer's four from `--emit-map`.
- **Plants.** A test of the sanitizer plants the defect its checks are for: `Options.plant`, which no command line sets, mutates the lowered
  IR of the program's entry (`maxon-bin/driver/plant.maxon`) where the interpreter's copy is kept, before the optimizer, moving the index of
  an access to the collection's count and marking a call proven as a wrong proof would, or emptying the slot that a filled read takes. A
  plant is held four ways in `driver/sanitize.maxtest`: the planted program is silent without `--sanitize`, the sanitized build reports the
  kind with exit 66, `interp.run` of the same planted IR reports the same kind, and the program unplanted is clean under `--sanitize`. A
  planted build is compiled with no cache (`uncached`), since no key holds a plant.
  The heap's plants (`HeapPlant`) are wrong ownerships: `doubleDrop` drops a String twice, `copyAfterDrop` puts the drop of a frozen value
  before its first copy, `storeAfterDrop` the drop of a record before its last store, `releaseTwice` drops a frozen value twice,
  `retypedDrop` drops a frozen value as the record of its content, so that the free door gets a box whose count of owners is 1, and
  `droppedDrop` leaves out the drop of a record. Their sanitized kinds are `double free` (at `rt.free`), `use after free` (at `rt.share`),
  `use after free` (the broken poison, found at the end of the program), `double free` (at `rt.release`), `reference count` and `leak`.
  A plain build is silent for `storeAfterDrop` and `releaseTwice`, and ends with its own check of the allocation count (exit 99) for the
  others, whose frees or leaks it counts. The interpreter reports the same kind of each but `retypedDrop`, which it does not report: it
  drops a value by the kind of the object, not by the type the IR drops it as, so it releases the frozen value as it would have.

### The machine IR

A machine IR lies between the IR and the encoder (`maxon-bin/backend/mir.maxon`): `emitModule` selects each function into it,
allocates it and encodes it, and `selftest` also runs it on functions written by hand. A function (`MirFunction`) is blocks
of fixed-size instructions over virtual registers, in SSA form: a block is a range of `instrs` with a range of
`blockParams`, a branch names an edge (`MEdge`: a target block and a range of `edgeArgs`), and the encoder lays the blocks
out in `order`, the order they are written in. A block can be made before it is written (`addBlock`, then `writeBlock`),
so that IR block b is machine block b and a branch can name a block that comes later; selection writes a prologue block
first, so that a branch to the IR's first block does not run it again, and the blocks a helper's branches need where they
are. A slot that can own a value is emptied before its first use, so that a drop finds 0 where nothing was stored, and not
in the prologue (`slotzero.maxon`): on entry to the nearest block that dominates every instruction naming it and that no
loop holds, which runs at most once a call and before each use, so a path that never reaches the slot pays nothing for it
(a branch that is rarely taken, a log call that does not log) and a slot used in a loop is emptied once, before it. The
prologue empties the slots the IR's first block names, and the rest where that block is the dominator; on x64, a prologue
of more than six slots to empty clears all of them with `rep stosq` and no block empties one again. Every register of the IR is the virtual register of its number (`vregOf`), so a block's parameters and an edge's
arguments are those. A conditional branch whose edge has arguments ends its block, before the jump that does; one in the
middle of a block goes to a failure block, with no arguments, as the IR's own do. A `switch.table` is an indexed jump: its
block ends in the jump of the value less the first case's past the last, along the fallback's edge, and then a block of the
address of the table (`lea` of `rip` on x64 and `adr` on arm64, whose reference is `MRef.table`), the doubleword at the index
(`movsxd` of `[table + index*4]`, `ldrsw` with the index scaled by 4), the two added, a `TableEntry` form for each case that
names its edge and generates no code, and the jump through the register (`jmp` and `br`, which `isTableJump` says end a
block): to liveness, edge splitting and the allocator the entries are the block's successors, as a conditional branch's edge
is. The encoder writes the table right after the jump, on a doubleword, one entry for each `TableEntry` before it: the
distance from the table's start to the entry's block, a 32-bit field of `FixupKind.tableOffset` that holds the negated start
until the block's label is bound, so it is as position independent as the code (a function is moved whole), with no
relocation. A table of an `Indexed` switch has an entry for each case, so it repeats the arms' blocks. The frame below the frame pointer holds
first the `fixedSlots` that selection gives the IR's slots and frame boxes, and then the spill slots allocation adds (a word for a general register's value, and for an xmm register's two words, 16-aligned on arm64, which hold a vector whole). Each
block has a loop depth and a likelihood (`cold` for a failing check) for the passes that will read them. A virtual register's class
(`RegClass`: `gpr` or `xmm`) is in `classes`, from `firstVirtual` (64) on;
an operand below that is a physical register by its number in the register file, which is how selection fixes a value to a
register: it copies the value into, say, rcx before a shift by `cl`, and the allocator sees the fixed register at the copy.

An instruction (`MInstr`, 32 bytes when packed: kind, reference kind, form, condition, three register operands `a b c`, a
32-bit `aux` and a 64-bit `imm`) is a form of the function's architecture (`MKind.target`, its `FormID`; `MirFunction.arch`) or a pseudo-instruction: `copy`, `parallelCopy` (a range
of `copies`, every source read before any target is written), `spill` and `reload` against a spill slot, `restore` (the end of a bracket that a `spill` of the same register opened:
the value comes back into its own register, which the instructions between were lent), and `frameSetup`
and `frameTeardown`. A form's register operands are in one order: the register it defines, then the one a two-address form
reads and writes (which the definition must be given the register of: `reuses`), then the ones it reads. `aux` is a
memory operand's displacement, or what the reference of a form's last 32-bit field names (`MRef`: an edge, a symbol of the
function's `symbols`, a data offset, an import, the address the block's next call returns to), which the encoder turns into the same label uses and fixups as the rest
of the backend. `machine.maxon` holds the constraints the allocator reads, never the encodings, over the tables of every
form by FormID and of every architecture (`machine_gen.maxon`): `operandCount`,
`defines`, `reuses`, `implicitUses` (a form's fixed uses, and the result registers at a return) and `implicitDefs` (fixed
results, clobbers and a call's convention), the register file's masks by architecture (`classMask`, `allocatable`, `reservedMask`) and the
calling conventions of the target compiled for (`Conventions.make(target)`, each a `CallConvention`: what a call keeps),
built from the target table's declarations (`regs_x64_gen.maxon`, through `x64KeptBy`): the internal one, the system's host
one for an import (Win64) and its system call's for a `syscall` (Linux's), whose form is the call of that convention
(`isKernelCall`, `callConvention`). A call's `imm` is the
registers its arguments are in, which `implicitUses` counts as read by it (`newCall`), and a return reads the result
register of its function's class (`MirFunction.floatResult`).

A build that writes debug info gives a `MirFunction` a column of spans beside its instructions too (`MirFunction.spans`; see
"Debug info").

Before allocation, `DeadCode` (`dead.maxon`) has every read of a virtual register that a copy of another one defines read
that one instead (in SSA form the two hold one value wherever the copy's is live, so no point holds more values; a read of
a parameter is such a copy), then removes the instructions whose only effect is a virtual register nothing reads, or
flags that nothing reads before they are written again (the flags are live into a block whose first instruction that
touches them reads them, or that touches none), and no other effect: no store, call, return, fixed register or branch. A selection rule that fuses an operation into its one reader (`Selector.fuses`: the reader is the only one, and the
operation's instruction comes right before it in its block, so nothing between writes the flags or memory and no operand
lives longer) leaves the operation's own code, selected at its place first, with no reader, and this pass takes it out: a
constant made an immediate, a comparison made into a branch's flags, a length compared in its box, an address made the
operand of its load or store.

**Register classes** (`classes.maxon`): the IR keeps no types, so selection gives each IR register its class by what reads
and writes it (`ClassChoice`): a float operation wants its operands and its result in xmm registers, a constant, a load
and a store take either, a call's arguments and result, a parameter and a returned value the class their float signature
passes them in, and every other operation a general one; a block's parameters and the arguments passed to them are one
class, the one more of their reads and writes want, a tie general.
The rules then pick the xmm forms of a constant (`movsd` from a word of the unit's data, `DataSection.wordOffset`), a load
and a store (`movsd`) for a value in an xmm register. Before the dead code removal, `legalizeClasses` moves each value that
an operand of the other class reads or writes after all (a float's bits that an integer operation reads, a float that a
runtime entry takes as a word) by `movq`, so the analysis decides how many moves there are, never what the code computes. Liveness, pressure, spilling, E5001 and the colouring and its repair are per class, each against its
own registers; a float is spilled to a word slot by `movsd`, an xmm copy is `movaps`, SSA destruction exchanges two xmm
registers with `xorps`, and the callee-saved `xmm6` to `xmm15` that a function's values get are saved whole by `movups`
below its slots in the prologue and restored before each return. A float argument, result or parameter is in the internal
convention's float registers (see "Floats across calls"), and a float live across a call stays in `xmm6` to `xmm15` as
an integer does in `rbx` and `r12` to `r15`.

**arm64's frame** (`encode_arm64.maxon`) is maxon's: every function but a leaf that needs none has a frame record, `stp
x29, x30` and the frame pointer pointed at it (a leaf with no slots, spills, callee-saved registers, stack arguments or
calls, that names neither register, keeps both in their registers and has no prologue, as AAPCS64 allows and as x64's
leaf has no frame); below it the room for the arguments its calls pass past the registers (`MirFunction.outgoingBytes`, which
selection grows), at the stack pointer, where AAPCS64 has a callee find them; above it the slots, the fixed ones and then the
spill slots, at `[x29 + 16 + slot*8]`, and above them the callee-saved registers the function's values were given. The
stack pointer does not move between the prologue and an epilogue. A function that takes arguments on the stack has its
prologue leave their address, its caller's stack pointer, in `x16` (`MirFunction.incomingStack`), which the loads of them
right after it read, since no displacement from the frame pointer is known before the frame is. A frame of more than a page
touches each page on the way down, and an offset past a scaled field goes through `x17`. A `b.cond`, `cbz` or `cbnz` reaches
1 MB either way: one whose block is farther is left unpatched (`Asm.farBranches`), and the function is written again with
each such branch the inverted branch over a `b`, until every branch reaches, as maxon relaxes them. A function under 1 MB is
written once.

`emitModule` allocates each function it selects with an `Allocator` the module's functions share (`regalloc.maxon`):
spilling, then colouring, below. The frame holds, from the frame pointer down, the slots given before allocation
(`slotsGiven`: the `fixedSlots`, then the slots of block parameters in memory and those spilling gave out), then the
callee-saved registers the function's values were given (`savedRegs`), pushed below them so that `rsp` is 16-byte aligned at
a call. A leaf with no slots, no spill and no call that names neither `rbp` nor `rsp` has no frame: its prologue only pushes
those registers and its epilogue pops them. `encodeMachineFunction` writes an allocated function into a code unit, laid out
by a `BlockLayout` (`branches.maxon`): a block that only jumps on is left out and every branch to it goes where its chain of
jumps ends; the blocks that leave the path the code goes on along (exits) come after the others, and the cold blocks (those of
IR blocks that end in a trap: a failing check's) after them, so the code that goes on runs straight on past a branch that is not
taken. An exit is a block that ends in a return or a trap with no branch in it (an early `return`, a `throw`, a panic that is
not cold, the error return after a call), or that jumps only to such a block that no other branch goes to (a `throw` sets the
error and jumps to the return), which one side of a two-way branch alone goes to, when the other side goes on (has a branch in
it) or is longer; where both sides are such blocks of one length, or the branch is the one that closes a loop (the code after
the loop is that loop's exit, which a loop's body goes on along), the function's order stays, since nothing says which side is
likelier, and the other side of a branch to a cold block, a check, is never one (`BlockLayout.findExits`). Exits and cold blocks follow every block of every loop, so none lands inside the span that
the loop's alignment measures, and a loop's body is shorter by each early return in it. A jump to the block laid out next is
left out, and a conditional branch to it over a jump becomes one branch the other way, so the branch to an exit is the one
that is taken to leave. Where the flags are dead after it, a constant 0 is the 32-bit `xor` of the register with itself, and a copy
followed by the addition or subtraction of a constant to the copied register (the copy allocation makes of a two-address
form's operand that lives on) is one `lea`.

Code is placed by its lines (`align.maxon`): x64 fetches code and caches its decoded operations by 64-byte lines, and code
that runs through one more line than its length needs costs that line each time it runs (on a Zen 3 the same loop took 150
or 195 ms, and the same recursive function 140 or 152 ms, by where the line breaks fell). The head of a loop as the code runs
it (a block that a hot block laid out at or after it branches back to) is padded with the fewest of the x64 table's
recommended multi-byte nops to the start of the next line when that has the loop, from its head to the end of the last block
that branches back, span one line fewer (`fitLine`); where that is not so, and the first 24 bytes of the loop
(`loopHeadBytes`, what a trip runs to its first two branches) would run into a second 32-byte window of fetch (`fetchWindowBytes`),
to the start of the next window, by fewer than 24 bytes, or to the start of the next line where the next window would cost the loop a line
(`placeLoop`): on a Core i7-8700 the scan of a string in `stringFind` took 16.6 ns with its head 0 to 8 bytes into a window, 20.7
with it 9 in and 23.7 with it 10 to 14 in; the window rule makes the code of `maxon-bin` 0.5% larger. arm64 pads no loop. A function with a loop is encoded twice for that, first without padding
to measure its loops, and its section starts on a line, which the padding is computed from. The link starts every section
on 16 bytes, and moves one to the next line when that has it span one line fewer; it starts each unit, and the image its
code, on a line, and fills the gaps with `int3`. A section carries the boundary it asks for (`CodeSection.alignment`), which
the build cache keeps with it. Against none of this, the code of `maxon-bin` is 7% larger and the spread of a loop's time over
where it lands went from 48 ms to 3 ms.

#### Liveness, spilling and E5001

The first half of the register allocator (`liveness.maxon`, `pressure.maxon`, `spill.maxon`) brings every instruction of a
function under the registers free there, which the second half, colouring in dominance order, needs. Every function a
native build compiles goes through it; `selftest` also runs it on hand-built functions (`maxon-bin/backend/spill.maxtest`), which
colouring then finishes and which run: those functions are x64's code, so on a host of another architecture they are linked
into an x64 Linux executable and not run.

- **Blocks** (`prepareBlocks`): the block laid out first, selection's prologue, becomes block 0, the graph's entry; the
  layout becomes the reverse postorder, which keeps it first and leaves each block's instructions as they are, so a
  conditional branch with arguments still ends its block before its jump; an edge out of a block with more than one
  successor is split into a block of its own when its target has more than one predecessor or it has arguments; every
  loop gets a preheader; then the instructions are written in the layout's order (`writeLayout`), so that an
  instruction's index orders it as the layout does, which the walks along a block and the use lists read. Dominators and
  natural loops come from `maxon-bin/ir/graph.maxon`, the graph algorithms that
  `ir.Flow` uses too. A block is cold when it is marked so (a failing check) or a cold block dominates it; an ordinary
  `if` arm is not, however rarely it runs, since nothing says so.
- **Block parameters in memory** (`paramsToMemory`): a block with more parameters of a class than the class has registers
  could neither start with them in registers nor have an edge into it read all its arguments at its jump. The parameters
  past the registers, those whose uses weigh least by loop depth, are taken off it, each with a frame slot of its own:
  every edge into the block stores the argument into the slot before its jump, and the block starts by reloading the
  parameter's value from it, a value spilling takes as stored, so it stays in a register while there is room and is reloaded
  where there is not, and a reload nothing reads is dropped. An edge of a loop that passes one of its header's memory
  parameters copies it first, so no store overwrites a slot that a later reload of the same edge reads. So an argument goes
  register to slot at its jump and slot to register in the block, and from slot to slot through a register.
- **Liveness** (`Liveness`): per value, a walk back from each use through predecessors to its definition, with no
  fixpoint (SSA: the definition dominates the uses). An edge's arguments are uses at its branch and a block's
  parameters definitions where it starts. It gives each value's uses in layout order and each block's live-in values.
- **Pressure** (`BlockScan`): at each instruction, the values live across it plus the larger of those it reads last and
  those it defines (a definition may take a dying operand's register; a dead definition still needs one), or both where
  a two-address definition, a copy of its reused operand before the instruction, may take no dying operand's register:
  the reused operand lives on, and the form does not commute or its other use lives on too (`sharesDying`). That is per
  class, against the class's registers no fixed value holds around it; the values live across it
  must also fit outside the registers it writes (a call keeps only its convention's callee-saved registers, read from
  the convention table).
- **Tiers**, each one placement and no search: (1) a loop over its class's whole pool sends out the values it holds idle
  (live across it, neither defined nor read on its hot path), farthest next use first, outermost loop first, so a value
  that only an outer loop reads leaves the inner loop and is reloaded in the outer one, each loop measured as the splits
  for the loops before it left the function (a value a sibling loop sent out that this one reads is reloaded in its
  preheader, and still counts); (2) constants over a hot point
  are made again before their uses, but one the next instruction reads, which would be made again at the same point;
  (3) on a hot path, the values live across a call past the registers of their class its convention keeps are spilled
  at the call, or at a point over the whole pool before the call where their next use is past it (a later call in the
  loop, by the layout) while more of them are in registers than the call keeps: they are in memory across the call
  whatever the program does, so that spill code costs nothing the call does not and is no reason to refuse; (4) on a hot
  path, at a point over its class's whole pool, the values the optimizer made live there (`MirFunction.lengthened`, from
  `ir.IrFunction.lengthened`: moved out of a loop by code motion, or kept by elimination for a later computation merged
  into it) are split, farthest next use first, which reloads them before their uses in the loop: the program as written
  computed each there, so a hoist or a merge that does not fit is undone in that loop alone and no reason to refuse; (5)
  the E5001 test, which the caller may skip (`HotLoops.spill`) where it knows that the loop as the program wrote it fits
  (see "E5001 and the optimizations"), or ask for alone (`HotLoops.test`); (6) everywhere, a point still over its free registers spills by
  farthest next use, constants first, then values already stored or defined outside the loop; in a cold block, a value
  live across a call, or one the loop's hot path reads, is bracketed instead: stored before the point and restored into
  its own register after it, which lends its register to the instructions between, so the hot path keeps it. A bracket
  whose value nothing reads after its restore (a split whose cut lies past it reloads the value at every later use) is
  dead, and each round's analysis deletes it before the round goes on.
- **A split** stores the value once, after its definition, and gives each use the cut reaches a reload (or the constant
  made again), one per block and stretch of uses, hoisted to the preheader of every loop that holds neither the cut nor
  the definition. A reload defines a new value that dominates its uses, so the function stays SSA with no new
  parameter. The work is in rounds of analysis and one sweep each; an analysis is reused while nothing changed, and a
  function that fits costs one. A round's analysis after the first starts from the one before, since edits change only
  instructions within blocks: the graph is kept and only the block of each instruction found again; the operands of an
  instruction no edit touched, and the live blocks of a value whose definition and uses no edit touched, are taken over;
  and only a block whose instructions or live-out values changed is surveyed for pressure again. The known limit: the sweeps
  of constants, calls and lengthened values end by construction (the measure (U, C) that `sweepRounds` in `spill.maxon`
  writes out), while `Relief.all` and its brackets end only by the bound on rounds, `roundLimit` (the block count plus
  64), past which the compile stops as an internal error naming the function.
- **The invariant** (`verifyPressure`, which `--verify-ir` holds every function to): every virtual register has one
  definition; at every instruction each class's demand fits its free registers; no bracket is dead; and spill code in a
  hot block lies only in loops that define or read its value (a slot is one value). So a store runs where the definition
  does and a reload no deeper than its uses. A register is the piece of every slot it is stored to or loaded from: the value
  a loop defines and reads after it is in a slot of its own and, if it is passed on to a memory parameter, in that one too.
- **E5001** (`refuseHotLoops`, a `PressureRefusal` per loop nest and class, which the emit stage reports as a compile error
  at the function's declaration, since the IR keeps no place of a loop, and an instance's at its generic's): after tiers 1
  to 4, a point of a loop's hot path over its class's whole pool. It names the loop,
  the target, the class's register count, the registers over at the worst point, and how many of the source's variables
  (values joined by edges) must leave the loop: found by taking out, one at a time, the variable that relieves the most
  excess, where a variable out of registers still needs one at each instruction that reads or writes it. That can be
  more than the registers over: sixteen accumulators, a counter and a bound are 19 registers at the worst point, five
  over x64's 14, yet six must go, since an accumulator in memory frees nothing at its own update. A fixed register, a
  call or a two-address definition's register of its own never refuses (the test counts values, the larger of those
  read last and defined); it is spilled around.

#### Colouring, constraints and SSA destruction

The second half (`regalloc.maxon`, `ssa_destruction.maxon`) gives every virtual register of a spilled function one physical
register and takes the function out of SSA form; `Allocator.allocate` runs both halves, `colourFunction` after
`spillFunction`, on every function a native build compiles. `selftest` also runs it on the kernels of
`maxon-bin/backend/colour.maxtest` and on every function of the machine IR's and spilling's tests, each held to the checker and run.

- **What a value may not be in** (`survey`, one walk back through each block): the registers written by an instruction it
  is live across (a call's caller-saved ones, from the convention table; a division's rax and rdx) and the physical
  registers holding a fixed value while it is live (rcx from the copy of a shift's count to the shift). Inside a bracket the
  bracketed value is out of its register, so nothing there confines it; a value defined inside a bracket and live past its
  restore may not take the register the bracket lends.
- **The sweep** (`sweepBlock`): blocks in the layout's reverse postorder, the values live in in their registers, then the
  parameters, then each instruction's definitions; a definition may take the register of a value that dies at it. Since the
  definitions dominate their uses, the values live where one is defined are coloured already, and the sweep needs no more
  registers than the most live at a point.
- **The choice** (`choose`), strongest first: the fixed register the value is copied to or from; the register of a value it
  is copied to or from (an edge's argument and its parameter, a two-address operand, a copy), so the copy disappears; that
  partner's fixed register; then the lowest free caller-saved register that values defined in its life do not want as their
  fixed register, and only then a callee-saved one, which a value live across a call is confined to anyway.
- **Two-address forms** (`colourReuse`): the definition takes the reused operand's register when that operand dies there; for
  a commutative form, the other use's when that one dies (the uses are swapped); otherwise another register, never one the
  instruction reads but the dying reused operand's, and a copy of the operand before it, which pressure has counted beside
  the dying operands. The dying operand's register stays one to start in when the operand was in a window there and another
  value has it as its home: the definition then gets a home of its own and starts in a window.
- **The repair** (`repair`): when every register a value may be in is held (the count fits, but the values about it are
  confined to different sets: Hall's condition), first a breadth-first search from those registers to a free one, through
  values that die in this block, each of which may move to the next register for the rest of its life in the block and
  gives its register up to the one before it on the path. Each move is one copy before the instruction and a window in
  which the value is in the new register.
- **Homes and windows** (`homeElsewhere`, `relocate`, `reconcile`): failing the search, which the confinements of values
  that live on past the block can make fail though the point fits, the value is given as its register (its home) one that
  no value live there has, which the count guarantees, preferring one it may be in: it starts its life in another register
  while its home is held, by a value that gave its own up, or a two-address definition takes its dying operand's register
  though it may not be in it somewhere. A value outside its home, or whose home is a register it may not be in somewhere,
  is watched: before an instruction that fixes or clobbers its register while it lives across it, it moves, by one parallel
  copy with the others that must, to a free register that suits, or to the register of a value that dies there, which moves
  out of the way; before every branch each value out of its home goes back, by one parallel copy, and a value that gave its
  home up moves out of a home it is in. So every block is entered with every value in its home, no parameter is added, and
  spilling's bound (the values live across an instruction fit the registers it leaves) makes every move possible: a value
  with nowhere to go is an internal error, never a program's.
- **SSA destruction**: each edge's arguments become one parallel copy before its jump into the registers of the target's
  parameters (a parameter nothing reads gets none), sequenced so no copy overwrites a source another still reads; a cycle
  is broken through a register that holds nothing the copy or the target's live values need, caller-saved first, or, when
  every register holds one, by exchanging two registers with three xors. A copy whose source and target got one register is
  dropped, and so is a `copy` whose two sides did.
- **The frame**: the callee-saved registers the function's values were given are `savedRegs`; the encoder pushes them below
  the spill slots in the prologue and pops them before each epilogue, which then drops the frame with `leave`.
- **The checker** (`checkColouring`, one walk): it runs the coloured function beside the original on tokens: a register holds
  a token, a copy moves one, an exchange swaps two, and what an instruction writes without a value gets a new one. Wherever
  the original reads a value, a fixed register or an edge's argument, or a block's live values and parameters are entered,
  the register the coloured function reads must hold the same token. That says that no two live values share a register,
  every fixed constraint holds and every edge delivers its arguments.

Measured on the kernels of the allocator study (moves and stack operations per iteration of the inner loop; Maxon's figures
from the study's kernels, ours from the same shapes in machine IR): a counted loop 0 moves (Maxon 1, Go 1); nested loops 0;
seven accumulators with the counter, the bound and the half, ten live, 7 moves, one per shift of an accumulator that lives
on (Maxon 12, Go 4); the branchy loop 1 move on each arm, the test of the counter's bit (Maxon 4 and 7, Go 4 and 6); a
division and a variable shift 2 moves; two parameters that swap at the back edge 3; a call with 2, 4 and 8 values live
across it under the internal convention, which keeps five callee-saved registers, 0, 0 and 5 stack operations with 1, 1
and 3 moves, the one the copy of the argument into its register (Maxon 0, 0 and 6 stack operations, 3, 5 and 14 moves), and
under a convention that keeps nothing 3, 7 and 15 stack operations.

Against the trivial allocator that every build used before (a frame slot per virtual register), the programs of
`tests/bench` have 42 to 44% less code and run 1.0 to 2.9 times as fast (the counted loop is the division's), the
compiler's own code is 44% smaller (3.57 MB of `.text`), and a build of `maxon-bin/` spends about 3.8 s of its emit stage
allocating, against about 0.9 s for the whole emit stage before, which the faster code it runs on more than half repays.

### CPU levels

A function is compiled for a **level** of the processor (`ast.CpuLevel`): `baseline`, every x64 processor the compiler targets,
or `avx2`, one with AVX2, BMI1 and BMI2. The runtime's source puts a function at level avx2 by making the **marker**
`__Raw.avx2Level()` the first statement of its own body (after its `requires` lines): a call that makes no code, which the checker
reads at the function's declaration (`levelOfBody`, `maxon-bin/check/levels.maxon`, as `newFuncEntry` makes the entry) into
`FuncFacts.level`, so that a call of the function in any function of the module is judged against it whatever the order of the
functions. The marker is refused (`E3979`) anywhere but there: after another statement, in a method, a message, a closure or a
generic function (a method may be called through an interface and a closure anywhere, and a caller reads the level of what it calls from
the declaration alone). Only a module of the runtime can write it (`__Raw`), so only the runtime has such a function.

*The level reaches the code.* Lowering copies it to `ir.IrFunction.level` (`lowerFunction`, one read of the entry for each function) and
`ir.printIr` writes ` level avx2` after the function's header, so the text that the build cache hashes for the leaves of a module
(`leafDigest`) and every `--emit-ir` file carry it; the level is a fact of the function's own source, which the module's key
(its source's digest) already holds, so the cache has no other key for it. Instruction selection keeps it as `Selector.level` for the
function being selected (`Selector.prepare`), and a rule guarded `sel.avx2()` (`x64.rules`) picks BMI2's forms there: a rotate by
a constant is `rorx` (`RorxRegRegImm8`, `Rorx32RegRegImm8`: the count that rotating left by `k` turns right by is `turnRight(k, width)`, which
arm64's `extr` rules take as well), a variable shift is `shlx`, `shrx` or `sarx` (`shiftedBy` in `emitShift`, whose test of a count past the word
stays, since the instructions take their count modulo the word), which need no `rcx` and leave the flags alone, and the and of a value with another's
complement, where nothing else reads the complement, is `andn` (`AndnRegRegReg`, both operand orders). `tzcnt` (BMI1), which `trailingZeros` already
is, needs no level (a processor without it runs it as `bsf`). A leaf of the baseline that the inliner copies into a function at level avx2 is selected at that level
with the rest of the function. `mulx` and `adcx`, which write two results, are not forms yet. arm64 has one level, and its rules read none; the
marker is a no-op there. `tests/runtime/a-function-at-level-avx2-picks-bmi2-instructions.maxon` holds each form's result to the baseline's, and
`'a function at level avx2 takes BMI2 instructions'` of `maxon-bin/backend/codegen.maxtest` counts the instructions in the selected code (and finds none in the baseline's).

*The VEX pass.* A function at level avx2 writes no legacy SSE instruction. After selection and before allocation, `vexify` (`maxon-bin/backend/vexify.maxon`, called by
`selectFunction` for a function at that level alone: a function at the baseline pays one test of its level and enters nothing) gives each machine instruction that
has a twin (`hasVexTwin`) its twin (`vexTwin`), in one pass over the instructions that changes the form of each and nothing else (see "The VEX twins"): the
float arithmetic, comparisons, conversions and moves, and every vector operation, become `vaddsd`, `vucomisd`, `vpxor`, `vpshufb` and so on. The allocator then sees
three-operand forms, which reuse no register, and makes no copy of the operand that a two-address form would have overwritten while it lives on (`movaps xmm0, xmm6; pxor
xmm0, xmm7` is `vpxor xmm0, xmm6, xmm7`), so the allocator itself changed in one place alone: it is told the function's level (`MirFunction.level`, `Colourer.level`)
for the exchange of two registers it may make by three exclusive ors, which at level avx2 is the twin's (`exchangeForm`), since colouring is where an instruction is
made after the pass. `MirFunction.level` is the level that selection took; the SHA-NI forms, which have no twin, stay as they are (a function at level avx2 that uses
them writes legacy SSE for them: no routine at that level does).

*The code no machine instruction stands for.* The copy of an xmm register, its spill and reload, and the saves and restores of the callee-saved xmm registers in the
prologue and the epilogue are the encoder's own code, and a function at level avx2 has them in VEX: `vmovaps xmm, xmm`, `vmovups` to and from the frame
(`encodeVectorCopy`, `encodeVectorStore` and `encodeVectorLoad`, each a match on the level, so that a level added fails the build where it is not handled). So no function
at level avx2 has a legacy SSE instruction in its code but the SHA-NI ones, which `'a function at level avx2 is given the VEX twins of its xmm forms'` of
`maxon-bin/backend/vexify.maxtest` holds the allocated function to (no instruction of a form that has a twin, no copy of an xmm register where the baseline's function
has them, the same answer from both when they run), `'the code of a function at level avx2 that no machine instruction stands for is VEX'` holds the encodings of
the copy, the spill and the reload to, and `'the prologue of a function at level avx2 saves its xmm registers in VEX'` those of the prologue and the epilogue.

*vzeroupper.* A function that holds a 256-bit vector (`MirFunction.holdsWide`, which only a function at level avx2 can) writes `vzeroupper` before each call, kernel call and return
(`encodeTargetInstr`, one test of `writesVzeroupper` on a call or a return), so that the upper halves of the ymm registers are clear when legacy SSE code runs in a callee and in a caller, whose
instructions would otherwise wait on the dirty halves. The VEX forms of 128 bits clear the upper half of what they write, so only a 256-bit value dirties it: a function at level avx2 that
holds none (the first step's) writes none, and a loop of 256-bit vectors that makes no call has none inside it and one before its return. No 256-bit value lives across a call (`E5900`), so the
instruction loses nothing. A function at the baseline writes none, and its code is what it was.
`tests/runtime/a-function-at-level-avx2-writes-vex-and-gives-the-baseline-results.maxon` runs the same vector and float code at both levels (bitwise and lane operations, shuffles,
the search of bytes, AES and the carry-less product, twenty vectors live at once, floats of arithmetic, rounding and conversion, eighteen floats live at once, floats live across
calls) and holds the results of the avx2 functions to the baseline's.

*The inliner.* A function above the baseline is neither a leaf nor a body (`Leaves.classify`, as a function a link may replace is not): it is copied
nowhere, so no copy puts its instructions in a function below its level (`opt.Preemptible` is the same shape of rule), and a copy into a function of its
own level, which would be sound, is not made yet. Calls of it stay calls.

*The call rule.* A function at level avx2 may be called only from a function at level avx2, or in the **then-branch of an `if` whose condition
is `__Builtins.cpuHasAvx2()` itself**: a nested block or loop in that branch is covered, and `else`, an early return (`if not cpuHasAvx2() then
return`), the answer kept in a variable or a longer condition (`cpuHasAvx2() and ...`) are not; a closure's body is a function of its own at the
baseline, so a call in a closure made inside a guard is not covered. Any other call is `E3980`, whose message names the fix. The rule is simple because the
guard is syntactic: `checkIf` sets `Checker.guardFn` to the function being checked for the then-branch of such an `if` (`isAvx2Probe`), and `callFunction`
asks `refusesLevelCall`. A function at level avx2 is no function value (`E3981`: a call through a value is none that a guard can be shown to cover, and a
method of an interface cannot carry the marker either). Only a module that has such a function judges calls and conditions (`Checker.hasLevels`), so every
other module pays a test of that flag on each call and each `if` it checks, and a function at the baseline nothing else: the level is read once from its
declaration, at its entry's making, and the one pass it adds (`vexify`) is not entered for it.

*The 256-bit vector.* `__Vector256` is the type of a ymm register (`Vector256` of `maxon-bin/ast/builtins_types.tsv`, `ast.TypeKind.builtinVector256`, `ir.IrKind.kindVector256`: a kind of its own,
not a width on the 128-bit one, so that the verifier can hold the operands of a vector operation to one width), nameable by the runtime alone and only in a local or in the signature of a function copied into each of its calls (`E3965`,
as a 128-bit vector, in a field, a payload, an element, a type argument, or a parameter or result of a function type or a closure). **A function that uses a 256-bit operation must carry the marker** `__Raw.avx2Level()`: a call of a `__Raw.vector256...`
built-in in a function that does not (a closure among them, whose body is a function of its own at the baseline) is `E3982`, whose message names the fix. The level is the call's, never the
value's: `NeedsAvx2` of the built-in's row (`intrinsicNeedsAvx2`, which `callFunction` asks through `refusesVectorWithoutLevel`), so a value that a function only holds, which it can have got
from nowhere else, implies nothing. The operations that the 128-bit vectors have (`VecBin`, `VecShift`, `VecShuffleDwords`, `VecAlignBytes`, `VecLoad`, `VecStore`) take their width from the kinds of
their registers, a 256-bit one acting on each 128-bit half of its operands by itself, as the instructions of AVX2 do; the verifier checks that the operands of each agree (`Verifier.checkVectors`); optimization,
the fold, motion and common subexpression elimination work by operation and needed no change. The operations that join and cross the halves are new: `VecHalves` (`vinserti128`; `Broadcast128` is `VecHalves` of
one vector twice, which a constant makes one `vbroadcasti128`), `VecPermute128` (`vperm2i128`) and `VecBlendDwords` (`vpblendd`). The selection rules choose the forms by `sel.wide(r)`, whether the class analysis
gave the register a 256-bit vector, which also asserts that the function is at level avx2. **Only what the SHA routines use exists**: the rows and forms were chosen by reading the AVX2 schedules of Go's
`crypto/internal/fips140/sha256` and `sha512` (amd64), and a row, an IR operation or a form is added later with its first user (the search of bytes has `vector256CompareBytesEqual` and `vector256MatchMask`, below; `andNot`, the halves' `Low` and `High`, `Zero` and the rest of
the design's list are not here yet).

*Allocation.* There is **one register class**, xmm, whose sixteen registers a ymm register aliases, so a third class would allocate them twice: each virtual register has a width bit
(`MirFunction.wide`, set from `kindVector256` by `ClassChoice.choose`, handed on to the pieces of its live range by `newVRegLike`), and pressure and colouring are unchanged by it. The width
changes four things only. The room a spill takes: four words from the first even slot where the pair has two (`spillSlotGiven` and `spillSlotsAfter` of the width; no 32-byte alignment is asked, since
the moves are `vmovups`, which has no alignment rule, so the frame is as it was). The instructions that move a register to and from the frame: a spill, reload or restore carries the width in its `imm`
(`movesWide`, set where colouring writes the register over the virtual one it was made for) and the encoder writes `vmovups ymm` for it. The copies and the exchange of two registers, which in a function that
holds any 256-bit vector (`holdsWide`) are of whole ymm registers (`vmovaps ymm`, and three `vxorps ymm` for a cycle that no free register breaks: `exchangeForm` of the width), since a ymm move also moves the
low half of an xmm value and so no copy needs to know which of its registers holds which. And `E5900`, no vector across a call, which is the predicate over both vector kinds: no convention keeps more than
the low 128 bits of a vector register and the `vzeroupper` before a call clears the rest. The IR's own slots (`slotWords`, two words) never hold a vector, since SSA construction turns every slot that
nothing takes the address of into a register, and an address of a vector is never taken. The callee-saved xmm registers are saved by the prologue as 128 bits, as before: a 256-bit value lives in no register across a call.

*arm64.* The type and the built-ins are the checker's and target-neutral, as the arm64-only instructions' are for x64; arm64 has no such register, and a function that holds a
256-bit vector, compiled for arm64, is the compile error **E5901** (`reportWideVectorTarget`, in `selectOrRefuse` before anything is selected, at the function, naming the fix: write the routine under `#if arch(x64)`),
which `'a function that holds a 256-bit vector is refused on arm64'` of `maxon-bin/backend/vector256.maxtest` holds (a corpus program that must fail on one target lists the others in its `unsupported-targets` line, as
`tests/runtime/a-vector-constant-refused-in-the-arm-of-the-target-that-holds-it.maxon` does for E3992; this test selects an IR function for an explicit arm64 target instead, which every lane compiles alike); the operations that only a 256-bit vector has (`vecHalves` and the others) are
`emitX64Operation` in `arm64.rules`, which no function reaches. The runtime's source writes its 256-bit routines inside `#if arch(x64)`, which an arm64 build never parses. The interpreter's arms of the new operations stop the
program, as every vector operation's does.

## The runtime

The runtime is Maxon source: the `runtime/` directory at the repository root, beside `maxon-bin/`, one module that is compiled
with every program, so a change to it is tested by the next compile with no rebuild of the compiler. Only what is derived from
the program's types stays compiler-emitted: the drop and copy routines and the entry stub (`maxon-bin/backend/routines.maxon`,
`entry.maxon`). Both are written in x64 by the internal convention: a routine takes its value in the first argument
register, which its prologue stores in its frame, returns a copy in the result register, and works only in registers a
call may leave holding anything, so it saves none; the stub passes `main`'s exit code to `checkLeaks`, and its result on,
in the same registers. `runtime/README.md` lists the files and the rules a runtime file follows. On `wasm32-wasi` the system layer is `runtime/wasi.maxon`, over the `import wasi` rows of `abi.tsv` and `__Raw.memoryGrow`. What the host has no function for (files, standard input, processes, threads, sockets, shared memory) has no function there: the runtime files of those facilities are written inside `#if os(Windows) or os(Linux) or os(macOS)`, and a shared file that reaches one has a `#if os(Wasi)` arm that ends the program where it is reached. A program of the user's is refused with `E3104` where it crosses into a runtime entry that the system lacks (the `missing` column of `runtime_entries.tsv`).

**Where it is found.** As maxon finds its library tiers: walking up from the compiler's executable, the first directory
that holds a `runtime/` directory (`project.runtimeDirectory`), so a compiler built in a checkout uses the checkout's and an
installed one the one installed beside it; a run's copy of the compiler walks up from the directory that the file `<executable>.home` beside it names (`project.homeStart`, `checkout.compilerOfRun`). A project whose root is that directory is the runtime itself
(`ast.ModuleTier.isRuntime`): `maxon check runtime` checks it as a library, with no `main`, and `build` and `execute` refuse
it as a program with no `main` (`E3001`). The runtime's link path is `runtime` wherever it is compiled, so its functions
are `runtime::alloc` and the like; `runtime` is a reserved top-level module name (`E3182`), so no module of a program
takes it. The compiler finds it from `Process.executablePath()`, and a project's directory is that one when their absolute
paths, made with `Directory.currentPath()`, are equal as the host compares paths (`FilePath.canonicalForCompare`: without case
on Windows, exactly elsewhere), or when the file system names both alike, every link along them followed
(`FilePath.resolvedPhysically`), so a project named through a symbolic link or a junction is still the runtime; the library and
the compiler's own source are recognised the same way (`project.tierOf`). A compiler must sit in or below the directory that
holds `runtime/`. The compiler's own source is not found by its name: it is the `maxon-bin/` of the checkout the running compiler
belongs to (`project.CheckoutRole`, decided once by `project.homeFrom`), and there are two ways to belong to one. A build of the
checkout is its own: the runtime and library the compiler found are, as places, the `runtime/` and `stdlib/` of a directory that
holds `maxon-bin/` (C1 in `bin/`, C2 in `maxon-bin/.maxon/`, a copy under `temp/<task>/` or one whose `<executable>.home` names
such a place), and it has that `maxon-bin/` as its compiler tier and the checkout's `specs/` and `tests/` as its spec tests and
corpus. The seed the checkout pins is the other: the nearest directory at or above the compiler's start that holds
`tools/scripts/seed-tag`, when the record beside the running executable (`<executable>.tag`, `<tag> <target>`, as
`tools/scripts/fetch-seed.sh` and `fetch-seed.ps1` write it) names the release that file pins and the directory holds
`maxon-bin/`; it builds C1 from `.bootstrap/lib-<tag>-<target>/` against its release's runtime and library, and has the
`maxon-bin/` as its compiler tier and no spec tests or corpus. Any other compiler has no compiler tier, so a directory called
`maxon-bin` anywhere else, beside a `runtime/` and a `stdlib/` above an installed compiler or with a copy of a compiler built below
it, is an ordinary directory whose programs may not go through the raw surface (`E3185`). The rule guards against a name that
coincides, not against a forged record. A `build` or `execute` first loads the runtime as module 0 (`project.addRuntime`, from `prepareRuntime` in
`maxon-bin/driver/compile.maxon`) and takes it through resolve, check, lowering and emit alone, and the program's modules are
added after it; no module is its parent, so no program names it. The compile holds it to the table
(`checkRuntimeFunctions` in `maxon-bin/driver/runtime.maxon`, also run by `check runtime`), and the linker keeps of it only what the
entry reaches. A test run does this once and links every program with that code (`SharedRuntime`).

**The intrinsics.** The runtime is written on `__Raw`, maxon's name for the closed set of raw machine and OS operations,
here the static functions of a built-in record (the rows of `maxon-bin/ast/builtins_raw.tsv`). An address and a word
are a `Count`:

| Intrinsic | Gives |
|---|---|
| `__Raw.loadByte(address, offset: o)`, `loadWord16`, `loadWord32`, `loadWord` | the 1, 2, 4 or 8 bytes at `address + o`, zero-extended: a `Byte` for one byte, a `Count` for more |
| `__Raw.storeByte(address, offset: o, value: v)`, `storeWord16`, `storeWord32`, `storeWord` | writes the low 1, 2, 4 or 8 bytes of `v` at `address + o` |
| `__Raw.loadAcquire(address, offset: o)`, `__Raw.storeRelease(address, offset: o, value: v)` | the word at `address + o`, read as an acquire, or `v` written there as a release: no access after the acquire is done before it, and none before the release after it, so a thread whose acquire sees a word another thread released sees what that thread wrote before it; the hand-over of a word that threads share without a lock or an atomic operation |
| `__Raw.wrappingAdd(a, right: b)`, `__Raw.wrappingSub(a, right: b)` | address arithmetic: the sum or the difference modulo 2^64, unchecked |
| `__Raw.mulHigh(a, right: b)` | the high word of the 128-bit product of two words of no sign: one `mul` on x64, `umulh` on arm64 |
| `__Raw.vectorLoad(address, offset: o)`, `vectorStore(address, offset: o, value: v)`, `vectorZero()`, `vectorOfWords(low, high: h)`, `vectorWord(v, lane: n)`, `vectorXor`, `vectorAnd`, `vectorOr`, `vectorAddLanes32(a, right: b)`, `vectorShuffleBytes(v, picks: m)`, `vectorShiftBytesUp`/`Down(v, bytes: n)`, `vectorShiftLanesLeft`/`Right(v, bits: n)`, `vectorShiftLanes32Left`/`Right(v, bits: n)` | the 128-bit vectors, of the built-in type `__Vector128`, which only the runtime module names: 16 bytes at any address, byte i of a vector the byte at `address + o + i` and lane 0 its low word; the bitwise operations, the sum of each 32-bit lane, the bytes of `v` that the bytes of `m` pick (one below 16 picks, one of 128 or more gives 0, and `m` holds no other), and the shifts of the whole vector by 1 to 15 bytes toward its high or low end of each 64-bit lane by 1 to 63 bits, and of each 32-bit lane by 1 to 31 bits (shl and ushr `.4s`, pslld and psrld), `n` a constant. Each is one IR vector operation (`VecLoad` ... `VecShift`) on a register of kind `vector`, in an xmm register on x64 (SSE2 to SSE4.1) and a q register on arm64; `vectorOfWords` of two constants (literals or named constants, or what the fold finds constant) is a `VecConst` (`vecconst`), which the fold makes of the `VecFromWords`: 16 bytes of the unit's read-only data on a 16-byte boundary (`DataSection.vectorOffset`, once for each pair of words in a unit), read by one aligned load (`movaps xmm, [rip+d]` on x64, `adrp` and `ldr q` on arm64), and of two zeros no data, as `vectorZero`; on x64 a constant operand of `pxor`, `pand`, `por`, `paddd` or `pshufb` is that operation's own memory operand, which holds no register, and a load or a store at a base plus a register that only it reads is `movups` at `[base + index]`; a vector is a local, or a parameter or the result of a function that is therefore copied into each of its calls (`ast.expandedBy`, SUBSET.md "Expanded functions"), never a field, an element, a type argument or a parameter or result of a function value (E3965), and is held across no call (a 256-bit vector's, too): one still to be read after a call the function makes is `E5900` at the function, which instruction selection finds by the liveness of the vector registers of the IR it is given (`backend/vectorcalls.maxon`), since the switch of a green thread keeps only the low half of each vector register that arm64's convention has a call keep. `tests/runtime/vectors.maxon` holds each to its words |
| `__Raw.vectorAddLanes64(a, right: b)` (each 64-bit lane's wrapping sum: paddq, add .2d), `vectorShuffleDwords(v, order: o)`, `vectorAlignBytes(high, low: l, bytes: n)`, `vectorBlendWords(a, right: b, mask: m)`, `vectorAesEncrypt`/`EncryptLast`/`Decrypt`/`DecryptLast(state, key: k)`, `vectorAesInverseMix(v)`, `vectorClmul(a, right: b, select: s)`; arm64's `vectorAese`/`Aesd(state, key: k)`, `vectorAesmc(v)`, `vectorSha256H(abcd, efgh: e, words: w)`, `vectorSha256H2(efgh, abcd: a, words: w)`, `vectorSha256Su0(first, second: s)`, `vectorSha256Su1(first, third: t, fourth: f)`, `vectorSha512H(gh, fg: f, de: d)`, `vectorSha512H2(sum, cd: c, ab: a)`, `vectorSha512Su0(first, second: s)`, `vectorSha512Su1(first, last: l, middle: m)`, `vectorSha1C`/`P`/`M(abcd, e: e, words: w)`, `vectorSha1H(v)`, `vectorSha1Su0(first, second: s, third: t)`, `vectorSha1Su1(first, second: s)`; x64's `vectorSha256Rounds2(state, other: o, words: w)`, `vectorSha256Message1`/`Message2(a, right: b)`, `vectorSha1Rounds4(state, words: w, logic: l)`, `vectorSha1NextE`/`Message1`/`Message2(a, right: b)` and `cpuid(leaf, subleaf: s, register: r)`; `cpuFeaturesAddress()` | the shuffles by a constant (pshufd's 32-bit lanes, lane i picked by bits 2i and 2i + 1 of `o`; the 16 bytes from byte `n`, 1 to 15, of `l` and then `high`, palignr's and ext's; pblendw's 16-bit lanes of `b` where a bit of `m` is set), on arm64 by dup, ext or tbl and by eor and and with the mask's lanes; the AES rounds as x64's instructions do them on both targets (arm64: aese or aesd with a zero key, aesmc or aesimc, and the key's eor), InvMixColumns, and the carry-less product of the 64-bit lanes that `s` picks as pclmulqdq's immediate does (0x00, 0x01, 0x10 or 0x11; pmull, pmull2, with ext for a mixed pair). The instructions of one target are refused by the other back end, so the runtime's source writes them under `#if arch(...)`: arm64's AES rounds, which take the key first, and the SHA-256 instructions of each (x64's sha256rnds2 reads its third vector in xmm0, and arm64's sha256h, sha256h2 and sha256su1, and its SHA-512 instructions sha512h, sha512h2 and sha512su1 (FEAT_SHA512), theirs in v0, which instruction selection copies it into; the SHA-512 ones are the runtime's `sha512Blocks` (runtime/sha512.maxon), the routine of the library built-ins `cpuHasSha512` and `sha512Blocks`), and x64's cpuid, the word of register `r` (0 eax, 1 ebx, 2 ecx, 3 edx), a constant. The SHA-1 instructions are the same kind of row, which the runtime's SHA-1 routine (runtime/sha1.maxon) writes out as Go's does: x64's sha1rnds4 (four rounds of A to D, A in the highest lane, with four words that have E added to the highest lane, by the round function that the constant `l` names, 0 choose, 1 parity, 2 majority, 3 parity; its own IR operation `VecSha1Rounds4`, whose `Logic` is sha1rnds4's immediate), sha1nexte (the E of the next four rounds: the second vector with its highest lane increased by the first's rotated left by 30), sha1msg1 and sha1msg2, and arm64's sha1c, sha1p and sha1m (four rounds of A to D, A in the lowest lane, with E in the lowest lane of a vector and, in v0, the four words with the constant added), sha1h (lane 0 rotated left by 30, the rest zero) and sha1su0 (its third vector in v0) and sha1su1, each a case of `VecShaOp` that only its back end selects. `tests/runtime/vector-shuffles.maxon`, `vector-crypto.maxon`, `vector-sha1.maxon` and `vector-sha512.maxon` hold them to their definitions, FIPS-197's blocks, a GCM multiply and FIPS 180-4's "abc" (SHA-512's on macOS's processors, which have the instructions, scheduled as Go's arm64 routine does) |
| `__Raw.addressOf(word)` | the address of a local `Count`, passed `mutates`: an out-parameter of a DLL function |
| `__Raw.stringBytes(text)`, `stringLength(text)`, `stringAscii(text)` | the address of the first byte of a borrowed `String`, its length in bytes, and whether each byte is known to be below 0x80 (false where nothing says so) |
| `__Raw.stringRoom(capacity)`, `__Raw.freeStringRoom(bytes)`, `__Raw.stringOf(bytes, length: n, ascii: a)` | room for that many bytes that a `String` will own, not zeroed: its maker writes every byte below the length it gives the `String`; its free when no `String` took it; the `String` that owns the room, of its first `n` bytes |
| `__Raw.stringSize()`, `__Raw.storeString(address, offset: o, bytes: b, length: n, ascii: a)`, `__Raw.stringBytesAt(address, offset: o)`, `stringLengthAt(...)` | the bytes a `String` takes in memory (an element of `Array with String`, a slot an entry fills); the `String` that owns room stored there; the first byte and the length of a `String` held there, which stays there |
| `__Raw.heapAddress()` | the address of the global that holds the process heap, which only the Windows entry stub defines; on any other system E3104 |
| `__Raw.stdinAddress()`, `stdoutAddress()`, `stderrAddress()` | the address of the slot of standard input, output or error, a global of the entry stub (`g.stdin`, `g.stdout`, `g.stderr`, `slotBytes` each, the handle in the first word): what `writeSlot` and `readSlot`, the runtime's one writer and one reader of a handle on each system, write and read the stream through |
| `__Raw.callImport0(name)` to `__Raw.callImport10(name, arg1: a, ..., arg10: j)` | calls the library function `name`, a string literal (`E2004` otherwise), with that many words by the host convention, and gives what it returns: a kernel32 function on Windows, which the executable then imports, a libSystem function on macOS, each with a row in the ABI table's import rows of its system: a name with no row for the target's system is E3993, which names the row to add to `maxon-bin/backend/abi.tsv` (then `gate generate`), and so is a variadic function of macOS given fewer words than its fixed ones, which the message counts; on Linux, whose programs import nothing, a call is E3104, which names Windows and macOS and the `#if` arm to keep it in, and the name is checked only once the system has it, so a call gets one error |
| `__Raw.syscall0(number)` to `__Raw.syscall6(number, arg1: a, ..., arg6: f)` | makes the system call of the number with that many words by Linux's system call convention, and gives what the kernel returns, `-errno` as a word when it failed; Linux only, so a call built for Windows or macOS is E3104 |
| `__Raw.processStartAddress()` | the address of `g.processStart`, where the Linux and macOS entries keep the stack pointer the process started with: the argument count, the arguments, a null, the environment; on Windows E3104 |
| `__Raw.atomicAdd(address, offset: o, value: v)`, `__Raw.atomicExchange(address, offset: o, value: v)` | adds `v` to the word at `address + o`, or puts `v` there, as one locked step (a full fence), and gives the word it found |
| `__Raw.compareExchange(address, offset: o, expected: e, desired: d)` | puts `d` in the word at `address + o` when `e` is there, as one locked step, and gives the word it found: it succeeded when that is `e` |
| `__Raw.spinPause()` | `pause`, in a loop that waits for another thread |
| `__Raw.avx2Level()` | makes no code: the marker that puts the function it opens at level avx2 (see "CPU levels"); it is the first statement of the own body of a function that is no method, closure or generic, after its `requires` lines (`E3979` anywhere else) |
| `__Raw.xgetbv(index)` | the low 32 bits of the extended control register `index` that x64's `xgetbv` reads (0 is XCR0, the state the operating system saves; edx is clobbered), the IR's `Xgetbv`: it faults where cpuid's OSXSAVE bit (leaf 1, ecx bit 27) is clear, so it is asked after that bit; only x64's back end selects it |
| `__Raw.frameBuffer(bytes)`, `__Raw.frameBufferWiped(bytes)` | the address of `bytes` bytes (a constant from 1 to 4096, `E3992` otherwise) of the calling function's own frame, rounded up to words, on the machinery of frame areas (`FrameArea`, `ir.Builder.frameArea`): no allocation or free, the same area at each run of the call and an area of its own for each call of the function (a recursion's calls do not share one), alive until the function returns, its bytes not zeroed at the start; the wiped one is overwritten with zeros before the function returns by any way out, a throw among them (every full unwind of the lowering, `unwind`, ends in the `FrameWipe` of each such area, an operation that no pass takes for a dead store), which is how key material leaves a frame (`tests/runtime/a-frame-buffer-is-the-functions-own-area-and-a-wiped-one-is-zeroed.maxon`) |
| `__Raw.vectorCompareBytesEqual(left, right: r)`, `vectorMatchMask(v)`, `vectorMatchStride()` | the search of bytes on the 128-bit vectors: a vector whose byte is 255 where the bytes of `left` and `right` at its place are equal and 0 where they are not (`pcmpeqb`; `cmeq .16b`, the IR's `VecBin` of `CompareBytesEqual`), a word that gathers such a vector into `matchStride()` bits for each byte, the lowest bits for byte 0, all set for a byte of 255 and all clear for one of 0 (the IR's `VecMatchMask`, defined for the result of `vectorCompareBytesEqual` alone), and that stride, **a constant of the target that lowering folds** (1 on x64, where `pmovmskb` gathers one bit a byte; 4 on arm64, where `shrn` by 4 of the 16-bit lanes and `fmov` leave four, a nibble a byte), of the built-in type `MatchStride`, an integer from 1 to 4 that goes into a `Count`'s place and whose quotient needs no `try` (`WorkerCount` is the same kind of type): the stride is part of the contract, so a caller finds the lowest match as `trailingZeros(mask) / stride` and clears it with `mask and not (unit shl bit)`, `bit` being that quotient times the stride and `unit` the `stride` low bits set. The interpreter has no vectors (the runtime's source never runs under it), so it has no stride of its own: its arms of these operations stop the program, as every vector operation's does. `tests/runtime/the-byte-search-built-ins-find-the-bytes-that-match.maxon` holds them on both strides |
| `__Raw.vector256Load(address, offset: o)`, `vector256Store(address, offset: o, value: v)`, `vector256OfWords(w0, w1: w, w2: w, w3: w)`, `vector256Broadcast128(h)` | the 256-bit vectors, of the built-in type `__Vector256`, which only the runtime module names, and only a function at level avx2 uses (`E3982`; see "CPU levels"): 32 bytes at any address (`vmovups ymm`), byte i the byte at `address + o + i`; the four 64-bit words from the low end (two `VecFromWords` and a `VecHalves`); a 128-bit vector in both halves (`vinserti128` of it twice, or `vbroadcasti128` where it is a constant). Only the rows that the SHA-256 and SHA-512 routines of AVX2 use exist (see "CPU levels") |
| `__Raw.vector256Xor`, `vector256And`, `vector256Or`, `vector256AddLanes32`, `vector256AddLanes64(a, right: b)`, `vector256ShiftLanes32Left`/`Right`, `vector256ShiftLanesLeft`/`Right(v, bits: n)`, `vector256ShuffleBytes(v, picks: m)`, `vector256ShuffleDwords(v, order: o)`, `vector256AlignBytes(high, low: l, bytes: n)` | the 128-bit operations of the same names on each 128-bit half of a 256-bit vector by itself, as the instructions of AVX2 do (the same IR operations on registers of the other kind): the bytes picked and aligned and the 32-bit lanes shuffled stay in their half, `n`, `m` and `o` the constants of the 128-bit built-ins |
| `__Raw.vector256CompareBytesEqual(left, right: r)`, `vector256MatchMask(v)` | the search of bytes on 32 bytes at a time, beside `vectorCompareBytesEqual` and `vectorMatchMask` (above): a vector whose byte is 255 where the bytes of `left` and `right` at its place are equal and 0 where they are not (`vpcmpeqb ymm`, the IR's `VecBin` of `CompareBytesEqual` on registers of kind `vector256`: the form `VpcmpeqbYmmRegRegReg`, the 256-bit counterpart of the twin of `PcmpeqbRegReg`), and a word whose low 32 bits gather such a vector, one bit a byte, bit 0 for byte 0 (`vpmovmskb r32, ymm`, the IR's `VecMatchMask` of stride 1, the form `VpmovmskbYmmRegXmm`, whose `Xmm` is its legacy form's name; the upper 32 bits are 0). Only x64 has 256-bit vectors, so the stride is `vectorMatchStride()`'s 1 and the lowest match is `trailingZeros(mask) / stride`. There is no byte-spread row: the byte looked for is spread by `vector256OfWords` of four equal words (the byte times `0x0101010101010101`), made once before a loop. The forms' bytes are held to those of clang's assembler (`maxon-bin/backend/testdata/x64.literal`, checked by `maxon-bin/backend/golden.maxtest`). `tests/runtime/the-byte-search-built-ins-find-the-bytes-that-match-on-256-bit-vectors.maxon` searches buffers of 32 and of 64 bytes (two vectors a trip, tested together by `vector256Or`) for a hit at every place, the first of two hits and no hit; `'the search of bytes on 256-bit vectors is selected to vpcmpeqb, vpor and vpmovmskb of ymm registers'` of `maxon-bin/backend/vector256.maxtest` holds the forms selected. The program is `unsupported-targets: arm64-macos, arm64-linux`, which refuse a function that holds a 256-bit vector (E5901) |
| `__Raw.vector256BlendDwords(a, right: b, mask: m)`, `vector256Permute128(a, right: b, select: s)` | what crosses the halves: the 32-bit lanes of `b` where a bit of `m` (below 256) is set and of `a` where it is clear (`vpblendd`); each half of the result one of the four halves of `a` and `b` that `s` names as `vperm2i128`'s immediate does (bits 0 and 1 the low half, 4 and 5 the high, 0 and 1 `a`'s halves and 2 and 3 `b`'s, bit 3 or 7 zeroing the half). The interpreter's arms stop the program. `tests/runtime/vector256-built-ins-give-what-the-instructions-of-avx2-do.maxon` holds every one to a lane-by-lane scalar computation, and `vector256-values-spill-and-mix-with-the-128-bit-vectors.maxon` the spills (twenty live, eighteen carried round a loop) and the mix of 128-bit and 256-bit vectors in one function; on a processor without AVX2 and on arm64 they are passed over |
| `__Raw.copyBytes(source, target: t, count: n)` | copies `n` bytes from `source` to `t` with the copy routines' copy (`RoutineOp.copyBytes`: Go's memmove plan on arm64, `rep movsb` on x64), which the entry stub's `rt.copyBytes` calls by the internal convention. The contract is the caller's to keep, and nothing checks it: `n` is above 0, so a caller that may have nothing to copy decides so with an `if` of its own and does not call; and the two places do not overlap, so it is no move within one buffer: an array's gaps move with the runtime's loops `copyForward` and `copyBackward`. The runtime's `copyBytes` calls it for a copy of more than 64 bytes (`longCopyBytes`) and runs `copyForward` for a shorter one, which a call would only slow (`tests/runtime/raw-copy-bytes.maxon` tests it) |
| `__Raw.threadContext()` | the running thread's context: the word in the runtime's thread-local slot |
| `__Raw.callCode1(code, arg1: a)` | calls the code at the address `code` with one word by the internal convention, as a behaviour's thunk is called with its record, and gives what it returns |
| `__Raw.callHost0(code)` to `__Raw.callHost11(code, arg1: a, ..., arg11: k)` | calls the code at the address `code` with that many words by the host convention, as an import is called: a function of a library that the import table does not name, which the runtime found by its name; on Windows by Win64 (`LoadLibraryA`, `GetProcAddress`), and on arm64 macOS by AAPCS64 (`dlopen`, `dlsym`), the systems whose programs reach the system by imports, so a call built for Linux is E3104; words only, no float argument |
| `__Raw.threadStartAddress()` | the address of `rt.threadStart`: on Windows the code a thread that `CreateThread` makes starts at, and on Linux the routine that clones the worker's thread (see "Threads") |
| `__Raw.codeAddress(name)` | the address of the code of the function of the module that `name`, a string literal, names (`E2004` otherwise, and `E3004` when there is none): what a `callCode1` calls, as a test of the scheduler builds a behaviour's `run` |
| `__Raw.stackSwitchAddress()`, `greenStartAddress()`, `asyncPreemptAddress()` | the address of the entry stub's `rt.stackSwitch`, `rt.greenStart` and `rt.asyncPreempt` (see "Green threads") |
| `__Raw.preemptHandlerAddress()`, `signalReturnAddress()` | on Linux and macOS, the address of the stub's handler of the preemption signal, `rt.preemptHandler`, and of the restorer it returns through, `rt.sigreturn`; on Windows E3104 |
| `__Raw.preemptibleCodeAddress()` | the address of the link's table of the code a green thread may be stopped in, `g.preemptibleCode` (see "Green threads") |
| `__Raw.waitNamesAddress()` | the address of the link's table of the names of the green threads by the code they start in, `g.waitNames` (see "Green threads") |
| `__Raw.calleeStackDepth()` | the most of the stack that the calls of the function it is written in may take below its stack pointer: a read-only word of the data that the link fills in, from the stack each section of code says it takes (`CodeSection.stackBytes`: a compiled function's frame and what it pushes for a call, a stub's own) through the sections its symbol fixups name; a call that recurses has no bound and fails the link |
| `__Raw.wipeStack(bytes, floor: f)` | `rt.stackWipe`: zeroes the vector registers the internal convention lets a call change, then the words below the caller's stack pointer from the top down to the higher of `f` and that pointer less `bytes`, so that `wipeStack(calleeStackDepth(), floor: ...)` leaves nothing of what the calls before it kept in vectors or frames; AES-GCM's seal and open end with it, floored at `stackFloor()` (a green thread's stack above its guard page, else 0) |
| `__Raw.framePointer()` | the address of the frame record of the function it is written in, the IR's `framepointer` (`mov` from `rbp` on x64, from `x29` on arm64): the instruction names the frame pointer, so the function keeps a record even as a leaf (`needsFrame`, `arm64NeedsFrame`), and the inliner never copies it into a caller, whose record it would then give (`meansOwnFrame`, as for `calleeStackDepth`). The walk of the chain of records starts there |
| `__Raw.heapProfilePathAddress()` | the address of `rt.heapProfilePath`, the NUL-terminated path of the `.mxheap` file, which the start unit defines only in a build given `--heap-profile`: only the form of the runtime that such a build settles names it |
| `__Raw.codeStartAddress()` | the address of `rt.codeStart`, the first byte of the program's code, which the link defines in every build: a return address less it is the code offset a sidecar's tables hold, as the heap profile writes its frames |
| `__Raw.storeVectorRegisters(at)` | `rt.vectorRegistersStore`: stores the vector registers the internal convention lets a call change at `at`, sixteen bytes each in the order of their numbers, and gives how many; a test reads through it that a wipe zeroed them |

An operand that the machine takes as an immediate, or the frame as a size, is a constant inside the bounds its row of
`maxon-bin/ast/builtins_raw.tsv` states with the `constant` fact: the lane of `vectorWord`, the amount of a shift or of
`vectorAlignBytes`, the order of a shuffle, the mask of a blend, the selection of `vectorClmul`, `vector256Permute128` and
`vectorSha1Rounds4`, the register of `cpuid` and the bytes of `frameBuffer` and `frameBufferWiped`. A constant is what the
fold of a module's `let` gives one value: a literal, the name of a constant, or arithmetic over them (`pageWords * 4`), with no
local or parameter in it, even one that holds a single value. The checker holds the call to it on every target whose
conditional arm holds the code, refuses any other with `E3992` at the operand, and records the value, which the lowering reads
(`Typing.operands`), so the lowering has no refusal of its own.

Only the runtime module may call them: a call anywhere else is `E3152` (maxon's `rawIntrinsicOutsideRuntimeTier`, with
its message), which `callFunction` in `maxon-bin/check/calls.maxon` raises from the rows' runtime-only flag
(`ast.intrinsicRuntimeOnly`). An intrinsic that only some systems lower names them in the rows' `on` fact, and `callFunction`
refuses a call of it in a program built for another system with `E3104`, which names the systems that have it and the `#if`
arm to keep the call in (`ast.intrinsicRunsOn`, whose backend twins `requireSystemReach` and `requireArm64Import` are the
invariant panics); a conditional arm that the target leaves out is not checked, so the runtime's calls of it sit in its arm.
They lower to IR operations that only the runtime's code has: `loadraw.W`
and `storeraw.W`, W the width in bits, at the address plus the offset; `globaladdr` of an `Rt` global; `import`,
which names the DLL function among the function's strings; `syscall`, a call of the system call convention; `loadacquire` and `storerelease` of the word at the address plus the
offset (a plain `mov` on x64, whose loads are acquires and stores releases, and `ldar` and `stlr` on arm64, which
are sequentially consistent between themselves, as Go's `atomic.Load` and `Store` are, though a plain load after a
`stlr` may be done before it); `atomicadd`, `atomicxchg` and `cmpxchg` at the address plus
the offset (`lock xadd`, `xchg`, `lock cmpxchg`; LSE's `ldaddal`, `swpal` and `casal` on arm64); `spinpause`; `threadcontext`, which on Windows reads the slot straight from the
TEB (`mov rax, gs:[rcx + 0x1480]`, `rcx` the slot's offset in `g.tlsOffset`), on macOS the thread's slot of the TSD
array that `tpidrro_el0` points at, and on Linux the word that `fs` points at
(`mov rax, fs:[0]`, `tpidr_el0` on arm64), maxon's thread pointer; `callcode`, an indirect call; `callhost`, an indirect call by the host convention, which
`emitHostCall` (`emitArm64HostCall` on arm64) sets up as it does an import's; and `copyBytes`, a call of the entry `rt.copyBytes`. Each
ordered access, atomic operation and `spinpause` reads and writes memory, so no pass moves a load or a store across one;
a plain `loadraw` or `storeraw` is ordered on x64 alone, so on arm64 a word that threads hand over without a lock
needs an ordered access. The interpreter never runs the
runtime's source, so it panics on each of them. The wrapping arithmetic is an unchecked `bin`, `addressOf`
the `addr` of the local's slot. The String operations after them
say nothing of a String's layout: each lowers to the loads, stores, `rt.alloc` and
`rt.free` of the layout of the compiler compiling it, here two words (`strptr` the bytes, the length and `stringAscii` read
from `strword`, room an `rt.alloc` that `strmake` makes an owner of, `stringSize` two words). `maxon-bin/backend` writes them
(`visitLoadRaw`, `visitStoreRaw`, `visitGlobalAddr`, `emitSyscall`, and `emitCallImport`, which aligns the stack itself, since a Maxon
function's frame is not aligned, and keeps `rsp` in a value that allocation puts in a register Win64 keeps).
An import's call and a `callhost` write the thread's system record around the call (`enterSystem` and `leaveSystem`,
Go's `m.libcallsp` and `m.libcallpc` and its `libcCall`): before it, in the context's words at `contextSystemRecordOffset`,
the stack pointer the call is made with, the frame pointer and then the address the call returns to (`MRef.callReturn`, a
`lea` of `rip` on x64 and an `adr` on arm64), and after it a 0 in the address and then in the stack pointer; the frame
pointer is never cleared. sp is the record's owner flag (set first, cleared last), and pc is its validity flag (set last,
cleared first): a reader tests only pc, so a record whose pc is 0 is no record, whatever the other two words hold, and a
debugger walks a thread that is in the system's code from a record whose pc is not. Only the call that wrote the record
clears it. The call chooses where it writes in three steps, each a conditional move: the base is room of the call's own
frame where the thread has no context (a thread of the system's that runs the runtime's code), else the context's record;
the sp word is read through the base; and the record is the room of the call's own frame where that word is not 0 (a call
made from a callback of the system, a signal's handler among them, even one that lands between the outer call's stores),
else the base. The call writes and clears through that one register, so it takes no branch, and a call from a callback
leaves its caller's record in place. A handler that lands between a call's clear of pc and its clear of sp writes its own
frame's room and leaves no record of its call.

**From an entry to a function.** The runtime entries the compiler calls are the `entry` rows of `maxon-bin/ir/runtime_entries.tsv`
(`ir.Rt`), and its `function` rows name the function of `runtime/` that defines each one with its signature
(`alloc(bytes Count) Count`, `write(handle Count, text String)`, ...). From it the generator writes `ir.rtFunctions` and
`ir.rtSymbol`, which gives a mapped entry its function's link name (`runtime::alloc`) and an entry that
the stub or the linker defines its own symbol (`rt.entry`, `g.heap`); the linker resolves `rtSymbol(x)` by that text as
it does any call. The two calling conventions are one by construction: a `callruntime` and a `call` of a Maxon function
both pass their arguments through the architecture's call (`Selector.callSymbol`, on x64 `callForm` of
`maxon-bin/backend/isel_x64.maxon`) by the internal convention, a
`callruntime` all of them as words (`Selector.callWords`), and the callee returns a word in `r8`. So a runtime function
takes only words (an integer, a `bool`, a `String` as
its box address), takes none `mutates`, is not generic and throws nothing, since a function that throws returns its
error in `r10` too. `maxon check runtime` holds the runtime to the table: each
mapped function exists with exactly that signature (`E3004` when it is missing, `E3005` when it differs) and links as
`rtSymbol` says. A new entry is a row of each table and a function in `runtime/`. **Inside the runtime's module, a call of an entry of the
tier Source is a call of its function**: `callOwnEntries` (`maxon-bin/ir/lower.maxon`, at the end of `lowerFunction`, so the re-lowering of a
function for its source form has it too) rewrites each such `callruntime` of a function of the runtime's module, and of its bodies, into a `call`
of the function `ast.functionNamed` finds by the name of the entry's link symbol, the call the runtime's source makes of any function of its
own, so that the inliner, which copies only calls, sees it (`__Builtins.cpuHasAvx2()` in a runtime function is then a load and a test).
The rule is by tier and module, never by entry: an entry of any other tier, one that stores a routine, one whose function passes or gives
more than words, and every call outside the runtime's module (a program's, the library's, the interpreter's) stay a `callruntime`; the
checker has judged the call before (the guard of `E3980` is the built-in call itself).

**Globals.** The entry stub keeps the process heap and the slots of the three standard handles (`g.heap`, `g.stdin`, `g.stdout`, `g.stderr`, each slot `slotBytes`, its handle in the first word and the runtime's own words after it; the runtime's heap uses no process heap, but the backend's test runtime does),
which it sets before `main`, on Linux the standard handles, fds 0, 1 and 2, and the stack pointer the process started with
(`g.processStart`), and no heap. Runtime source reaches a global through its address intrinsic.
The runtime is the same code whatever the build: each thread's heap always knows its live boxes, and `--count-allocations` changes only
the stub and the String routines (see "The ASCII bit"), which then passes the exit code to the runtime's `checkLeaks`, which sums the live boxes of the threads' heaps;
that exits with the leak report and 99 when
a box is live, and gives the code back otherwise. Behaviour, exit codes and messages are maxon's runtime's.

**Threads.** Each thread keeps its context, a record of `contextBytes` (`maxon-bin/backend/abi.tsv`), in one thread-local slot. Before
`main` the stub takes it with `TlsAlloc`, first of all, panics when it is not one of the TEB's 64 inline slots (as
maxon's `emitRequireTebTlsSlot` does, `TLS_OUT_OF_INDEXES` included), keeps its offset in the TEB's slot array in
`g.tlsOffset`, and stores the main thread's context, the global `g.mainContext`, in that slot of the TEB itself, as `TlsSetValue` stores an inline slot (Go's `settls`), so that `TlsAlloc` is the one call into the system the thread makes before it has a context, whose system record names every later one to a walk of the thread; a program without
the scheduler needs it too, since the heap is the thread's. Then it calls `rt.runMain` (see "Main with or without the
scheduler"). A thread the runtime makes starts at `rt.threadStart`, which `CreateThread` calls by Win64 with the thread's
context: it saves the registers Win64 keeps that the internal convention does not (`rsi`, `rdi`) and the one it holds
the context in (`rbx`), stores the context in its slot of the TEB, keeps the fault handler's stack
(`SetThreadStackGuarantee`) and calls the runtime's `workerMain` with it. The ABI table also has the layouts of a frozen
value's box, a service's record, a behaviour's record with its request slot, the scheduler's record, a processor, a green thread's
record, a pooled stack and a thread's block.

**Threads on Linux.** The context of a thread is the word that its `fs` points at, as maxon's runtime keeps its slot block: the entry
makes `fs` point at `g.tlsSlot`, which holds the address of `g.mainContext` (`arch_prctl(ARCH_SET_FS)`), and moves the main
thread to a stack of the same 256 MB reserve that a worker has (`mmap` with `MAP_NORESERVE`, its lowest page the guard), since
the kernel's is as large as the shell's soft limit. To start a worker the runtime maps its stack the same way, stores the
context in the stack's top word and calls `rt.threadStart` with that word's address (`callCode1`), which clones the thread
(`CLONE_VM | CLONE_FS | CLONE_FILES | CLONE_SIGHAND | CLONE_THREAD | CLONE_SETTLS`, maxon's worker flags but the join) with the
word as both its stack and its thread pointer; the new thread starts after the `clone`, gives itself a signal stack and calls
`workerMain` with the word it finds at its stack pointer. A thread's sema is a futex count in its block, and a note a futex
word of 0 or 1 (Go's lock_futex.go: `FUTEX_WAIT_PRIVATE` while the note is 0, and a waker's `FUTEX_WAKE_PRIVATE` after it puts 1
there, so a wake before the sleep makes the sleep return at once); a thread with no processor parks on its block's note, as a
Windows thread parks on a note over its event (lock_sema.go). A thread yields with `sched_yield` (`osyield`), and counts the
processors by its affinity mask (`sched_getaffinity`), as maxon's does. The process ends with `exit_group`.

**Green threads.** The compiler holds what green threads need of it, and the runtime schedules them (`runtime/README.md`,
"The scheduler and Go's"). A thread's context is Go's M, the OS thread: beside its scheduler, the link of every such
thread, its heap and random state it has the processor it runs (Go's P), the green thread it runs, its block (the
switch record of its scheduler, Go's g0, the room its clock and its take of events go through, its sema, the link of the
waiters it is among and its park note, Go's m.park), its idle flag, the pair of switch records a switch is given, whether it is in a blocking call, whether it spins, whether it is the main thread's drain, the pending
preemption, what stops the thread (a handle on Windows, the thread id on Linux), the code `rt.asyncPreempt` and the
preemption signal call, the processor it is handed, the idle list's link, and the code a thread the runtime starts runs
(`contextStartCodeOffset`, which `workerMain` calls with the context in place of the scheduler when it is set), and its
system record (`contextSystemRecordOffset`, which an import's call and a `callhost` write).
`contextBytes` is 27 words, which the entry reserves for the main thread, so the stub of the compiler that built a
program fixes it and the offsets the stub reads. The entry stub of either system has three routines for them, each a section that the
link keeps only when the runtime's code names it (`maxon-bin/backend/green.maxon`):

- `rt.stackSwitch`, called by the internal convention with the address of the context's pair of switch records, saves
  the registers the internal convention keeps (rbx, r12 to r15, xmm6 to xmm15) and rbp and rsp into the first, on Windows
  also the TEB's bounds of the running stack (StackBase, StackLimit and DeallocationStack, which the kernel grows a stack
  and raises its overflow by), loads the second's, and returns on its stack with the first record: to the switch that
  left it, or to `rt.greenStart` on a stack that has not run. A switch is a call to the code that makes it, so it keeps
  what a call keeps and no more, as maxon's `__gt_context_switch` does; the switch record's layout (`switch*Offset`) is
  held to the convention's kept registers when the stub is written.
- `rt.greenStart` calls the code in r12 with the word in rbx, which the runtime seeds a new stack's record with.
- `rt.asyncPreempt` is where the monitor makes a green thread it stops resume (Go's `asyncPreempt`): it saves the flags and
  every register, xmm0 to xmm15 whole, calls the code at `contextPreemptCodeOffset` with the thread's context, and goes on at
  the address the thread was stopped at with every register as it was. The stop writes that address into the word below the
  stopped stack pointer before the thread runs the stub's first instruction (`resumeAt`), so a walk of the stack finds the
  stopped code through it from there on; no code writes below the stack pointer, so the word holds nothing. The word is the top
  of the stub's frame, which its first instruction makes whole: it lowers the stack pointer once (`asyncPreemptX64FrameBytes`
  on x64, `asyncPreemptArm64FrameBytes` on arm64) and stores the registers by moves. On Linux and macOS the stop leaves the
  stack pointer where it was, since memcheck does not see a signal's handler move it and would report the stub's stores as
  writes outside the stack; until the stub lowers it nothing writes the word, as every handler of the runtime's runs on the
  signal stack and the kernel lays any other signal's frame past the red zone. On Windows the stop moves the stack pointer to the
  word, as Go's does, since the kernel lays the frame of a special user APC (`QueueUserAPC2`), which may run as the thread
  resumes, right below the stack pointer (`target.preemptResumeMoved`). The gate's step `memcheck of a preempted program` holds
  the Linux form to no error. On Linux and macOS the stop is the signal's handler, on the stopped thread itself. On Windows it is
  the monitor's thread, and Windows grows a stack through its guard page only for the thread whose stack it is, by its
  TEB's bounds: the monitor writes the word only where `VirtualQuery` finds its page committed and not the guard page,
  and otherwise leaves the green thread running, counted as `guarded`, for its next ask. A stop is taken only with at least
  `asyncPreemptStackBytes` between the stopped stack pointer and the stack's guard page, the room that `rt.asyncPreempt`'s frame
  and the code it calls on that stack need (Go's `asyncPreemptStack`, tested in `isAsyncSafePoint`); the link fails a program
  whose stub's frame and what a stop reaches before the switch to the scheduler's stack outgrow it. On Windows the monitor
  also stops a thread only where `GetThreadContext` reports (`CONTEXT_EXCEPTION_REQUEST`) that it is not in the kernel handling
  an exception or a system call (Go's `preemptM`). On Linux the stub also has `rt.preemptHandler`, the
  handler of the preemption signal (SIGURG, as Go's), which calls the code at `contextSignalCodeOffset` with the signal's
  context, which may rewrite its rip to resume in `rt.asyncPreempt`; on Windows the monitor suspends the thread
  and sets its registers (`SuspendThread`, `GetThreadContext`, `SetThreadContext`, `ResumeThread`, kernel32 imports). Every target's stub has
  `rt.interruptHandler`, the handler of a watched interrupt (`maxon-bin/backend/interrupt.maxon`, `runtime/interrupts.maxon`), whose address
  the entry keeps in the main thread's context (`contextInterruptHandlerOffset`, a word the main thread has no other use for) for the
  runtime to install.

The monitor may stop a green thread only in code that holds nothing of the OS thread it runs on, which is maxon's and
Go's rule that the runtime's own functions are not asynchronously preemptible: a section of code is preemptible when it
is a function of a program's module, or of a test of the runtime, and not when it is of the runtime's own source, a
drop or copy routine, or the stub (`CodeSection.preemptible`, set by `ast.preemptibleFunction` and kept in the build
cache). The leaf inliner holds to the same rule: it copies no leaf of the runtime's own source into a preemptible function
(`opt.Preemptible`), whose copy would make that code preemptible.
Code outside the image, a DLL's, never is. When live code names `g.preemptibleCode`, the link writes after the data of
every unit the table of the preemptible code: the count of ranges, then each range's start and end as how far below the
table they are, sections next to each other in the layout as one range, which the monitor searches with the address it
stopped a thread at. `tests/runtime/stack-switch.maxon` switches between two stacks by hand, reads the table, and stops
on both systems a thread of its own, which holds no processor and so is never stopped by the monitor.

A green thread has a name, the function a reader of a report knows, which is a property of the program: `ir.waitName`
(`maxon-bin/ir/waitnames.maxon`) gives it for the code a thread starts in, and the interpreter reads the same name from
the function a thread starts in (`Program.fnWaitName`). A behaviour's body, which every send site makes of its own, is
named for its handler (`Greeter.ask`, never the body's `<sender>$when<n>`), the body that ends a service's state for the
finish that ends it, or `<Type>.drop` where the type has none, the body of a posted message `<Type>.posted`, a coroutine
for the function it runs, a loop's workers for the function around the loop, and main's thread `main`. When live code
names `g.waitNames` (`__Raw.waitNamesAddress()`), the link writes into the read-only data, above the code, the table of
these names, as Go's linker writes the pclntab that a goroutine's traceback is named from: the count of rows, then
each row's code as how far below the table it is, its name's bytes as how far above, and its length, then the bytes of
each distinct name, once. The backend gives the link each unit's rows (`CodeUnit.waitNames`: a symbol and its name),
and the link keeps those of the code it keeps, so an instance copy that is dropped has none. `runtime/waitnames.maxon`
reads it: `waitNameRow` finds a start's row, and fails where there is none, and `greenWaitNameRow` a green thread's,
which for a loop's workers, who all start in `parallelHelper`, is the row of their loop's chunk, and for a behaviour's
green thread the row of the code its current behaviour's record runs (the record in `greenArgOffset`, which each
behaviour of a turn replaces), so the thread is named for the message it waits in and not the one that started its turn.
The runtime's own
threads (`mainBody`, the interrupt hub, a child's waiter and its watchers and stream threads) are named by
`ir.runtimeStartName`. A service's creation (`rt.service.new`, `rt.service.newPending`) is given the name of its type as
a datum of one String (`ir.serviceNameDatum`), the prefix of its handlers' names, which the service's record keeps
(`serviceNameOffset`).

Every wait of a green thread goes through one door, `park(context, reason, subject)` (Go's `gopark`, whose `waitreason` it
records): `parkGreen` stores the reason, a `waitReason` row of `maxon-bin/backend/abi.tsv`, and the subject, the one word the
reason says what it names, in the green thread's record (`greenParkReasonOffset`, `greenParkSubjectOffset`) before the
scheduler marks it waiting, and nothing clears them: they are read of a green thread whose status is `greenWaiting` and of
none else. The subject is the awaited record for `awaits` and `drops`, the selector for `awaitsAny` (whose
`selectorArrayOffset` word holds the array in its order), the loop's job for `joins`, the mutex, the receiver of a slowed
send, and the strand's root, and `noParkSubject` where the reason names nothing. A reply's cell (`rt.reply.new`) holds the
record of the service its message goes to and the code address of its behaviour (`bodyaddr` of the behaviour's body, which
for a behaviour body is its thunk, the code its record runs), in `greenReplyServiceOffset` and `greenReplyBodyOffset`.
The drop of a promise waits through `rt.async.dropWait`, which parks for `drops` where an await parks for `awaits`.

The wait-for chain of a deadlock (`runtime/waitchain.maxon`, written by `deadlockFatal` between the fatal error and the stack
listing, as Go's `checkdead` ends the program through its fatal door and `tracebackothers` gives each goroutine's `waitreason`) has a
line for each green thread that waits, in the order of a depth-first walk from main's green thread and then from each green
thread it did not reach, the least id first. A line is the thread's name (`greenWaitNameRow`; for a service's thread the behaviour
it runs now), the text of its reason (`waitReasonText`) and, for `awaits`, `awaits any of`, `drops` and `joins`, its targets in
order, the first eight and then `, and N more` (every one is still walked): a coroutine by its name, a reply by
`a reply of <the behaviour that answers it>` and a stop by `the stop of <the service's type>`, each followed by the
behaviour that holds the service where it is not the one the reply waits for (`, which T.put holds`), or `, which its muted
behaviour holds`, and ending in ` (a cycle)` where it names a thread on the walk's path. The second of two services of one type
that the report names is `T#2`, up to 64 services, and a name over 160 bytes is cut with `...`. The walk runs with every thread
idle, takes no lock, allocates nothing and does not recurse: a line is made in the frame of the writer (written in pieces
where it outgrows the dump's `dumpLineBytes`), and a green thread's own `greenWalkOffset` holds the thread it was reached from
and whether the walk has left it.

**The scheduler** (`runtime/sched.maxon`, `green.maxon`, `monitor.maxon`, `timers.maxon`, `eventqueue.maxon`) is Go's: green
threads (G) run by threads (M) that each hold a processor (P) while they run one. There are as many processors as
the process may use (`availableProcessors`, as Go's default GOMAXPROCS counts them, at least 1: the bits of its affinity mask, which
a job object's own affinity is in, and on Linux no more than its cgroup's CPU quota, read only for a mask of more than one
processor; macOS's online processors) or as `MAXON_MAX_PROCS` asks (a decimal count from 1
to 2^31 - 1 with an optional `+`, as maxon reads it; any other value is ignored); `Scheduler.processorCount()` is that count
(`osProcessorCount`), the same before the first behaviour as after it. `MAXON_AFFINITY`, a testing aid, pins the process
to the one logical processor it names before the scheduler makes a thread (`affinityAtStart`, `runtime/affinity.maxon`: the
process's mask on Windows, the main thread's on Linux, which every later thread inherits), and is refused on macOS, which
has no affinity. A processor's record (2 KB, most of it its run queue)
is made when a thread first takes it (`makeProc`), so a program that keeps one busy holds one; those not yet made count as
idle. The main thread is thread 0 with processor 0 from `mainRun` on, which also starts the monitor; other threads are
started by work, each with the main thread's 256 MB stack reserve. A behaviour is a green thread:
`schedPush` gives its record a green thread that calls its `run` with the record, and counts it finished when that returns,
so the code at `run` must have released and freed what the behaviour holds by then.

- **Run queues.** Each processor has Go's local run queue, a ring of 256 that its owner puts at the tail of and that the
  owner and thieves take from the head of with a compare-exchange, and runnext, the green thread readied last, which runs
  next, so the work a green thread just made runs on the core that has its data; a full ring sends half of itself to the
  global run queue, under the scheduler's lock, which a processor takes from once in 61 schedules (the 61st, 122nd, ... of
  its slices that start a tick, counted as maxon counts them: the first slice of a processor, a program's main, is not
  one) and when its own is empty. A thread with nothing to run spins, stealing half of another processor's ring (at most half the busy processors'
  worth of threads spin), and then gives its processor back and parks on its note, or waits in the event queue when a timer
  or an event entry is pending. Once `main` has returned in an executable that counts its allocations the search is the same one
  until the drain's end is decided: it runs the timers, takes the events and waits in the event queue, so that what a green thread
  in a blocking call waits for still comes, and it steals as before. What it finds goes through one predicate before it runs (`goesOnAfterMain`), and so does each message that a running one's release hands on in the same turn (`runTurn`): no message starts, and an
  entry that may not is taken off its queue and stays counted as live. What goes on is told by the entry alone: a green thread, a parallel loop's part, a
  message whose start would only drop it (`onlyDropped`), or a record marked so before it is queued, a bit of its request slot's owner word
  (`requestGoesOn`), which the compiler sets on the behaviour that ends a service's state (`endsState` of its body,
  `maxon-bin/ir/function.maxon`) and a mute on the release that it keeps back (`keepsRelease`). Whether a message is only dropped is asked by the
  same predicates that its start asks (`postedOnlyDropped`, `postedSocketClosed`, `stoppedAtOnce`, `markedShed`), each of which stays true once it
  is, so a message let through runs no handler; two more bits of the owner word say that the record is a posted message (`requestPosted`) and
  that a policy shed it (`requestShed`). Nothing is pending for it once the drain's end is due (`eventsPending`, `drainDue`), so
  a sleep or an event to come never holds the end off. A green thread readied while a processor is idle and no thread spins starts one. The green
  threads a take of the event queue readies go through Go's injectglist (`injectGreenList`): a thread that holds no processor
  puts them all on the global run queue in one batch and starts a thread on an idle processor for each while one is idle, and
  one that holds a processor puts as many as there are idle processors there, with a thread started for each, and the rest on
  its own ring, so that green threads readied together run at once. A put on its ring ends in a wake (injectglist's last wakep),
  for a processor that went idle meanwhile.
- **Stacks.** A green thread takes a stack from a pool when it first runs and gives it back when it finishes: a reserve of
  256 MB that the system commits a page at a time, with a guard page, never moved. A thread runs one by `rt.stackSwitch`
  from its own stack (its scheduler's, Go's g0), and the green thread comes back by the same switch with what it asks: to
  park, to be requeued (a yield or a preemption, onto the global queue as Go's are, with a thread woken for an idle processor
  unless the requeuing thread has nothing else to run and takes the green thread back at once), to wait for a processor it lost in a
  blocking call, or to finish, which its thread's scheduler then does on its own stack.
- **The run log** (`runtime/runlog.maxon`, minimaxon's), which `--trace` lays its lanes by: once a program turns it on
  (`__Builtins.schedRunLogStart`), each run of a green thread on a processor is a run segment, a record of six words: the green
  thread's id, the processor's id, the run's start and end in nanoseconds of `Clock.nowNanos`'s clock, its kind and a task id
  (the `runSegment` rows of `maxon-bin/backend/abi.tsv`). The one switch onto a green thread opens it (Go's traceGoStart) and
  the switch back closes it, whatever the green thread asked (Go's traceGoStop); a green thread that leaves a blocking call on
  an idle processor opens one there, since it runs on with no switch, and so does one that takes its processor back from the
  blocking call of another green thread, which the monitor had handed it to, whose segment ends there (Go's
  exitsyscallfast_reacquired). `__Builtins.schedRunLogTask` records a task's span, its
  id, start and finish, as a task record of the running green thread (Go's runtime/trace task events). A processor writes its
  records into a buffer of its own (Go's traceBuf), a page of the runtime's that is never one of the program's boxes, so a
  program's counts of its allocations are the same with the log on, and a full one goes on the scheduler's list. Each write
  takes the processor's write flag by a full barrier and reads the log on inside it (Go's m.trace.writing).
  `__Builtins.schedRunLogStop` turns the log off and, for each processor, waits only while a write holds its flag, ends its
  open segment then and puts its buffer on the scheduler's list (Go's traceAdvance(stopTrace)): it never waits for the
  scheduler to go quiet, so a green thread held in a blocking call does not hold it. `__Builtins.schedRunLogDrain` writes the
  records of the scheduler's list into a byte array and takes them out of the log, and `__Builtins.schedRunLogGreenId` is the
  id of the running green thread that its records name. Off, each end of a switch reads one word of the scheduler's record.
- **The monitor** (Go's sysmon) is a thread of its own that holds no processor and allocates nothing. It wakes every 20 µs
  to 10 ms, the sleep short again only after it took a processor (Go's sysmon), and on Windows sleeps on a high-resolution
  waitable timer as Go's does, since `Sleep` counts in the system's 15.6 ms ticks. On Windows its thread runs at
  `THREAD_PRIORITY_HIGHEST`, the level of Go's profileLoop, set while the thread is made suspended, before its first run
  (`startRaisedThread`): only the monitor stops a spinner, and a thread of the normal level waits behind threads that spin
  at that level for a quantum or more, and under a debugger loses its turn at each debug event. While every processor is idle it sleeps on
  a note instead (Go's `sysmonwait` and `sysmonnote`), until the page heap's next release pass and, unless the thread that waits
  in the event queue already waits for it, the earliest timer, and the first thread to take an idle processor wakes it, which
  starts its sleeps short again; an idle program wakes it about once a second. It asks a green thread that has run 10 ms on
  one schedule tick to stop, and stops its thread from outside, on Windows by
  `SuspendThread`, `GetThreadContext` and `SetThreadContext`, on Linux and macOS by SIGURG, which every thread that runs
  green threads unblocks for itself as it starts (Go's `minitSignalMask`), when the thread is in the program's code,
  on the green thread's stack and not in a blocking call; takes a processor from a thread in a bracketed blocking call
  (`enterBlocking`, `exitBlocking`, Go's entersyscall and exitsyscall, around file I/O, path and directory calls, `write`,
  the wait for a child and the clocks a program reads)
  and hands it to another thread, ending the run log's segment of the green thread in the call as it takes it (Go's ProcSteal)
  and counting the green thread among the blocking calls without a processor (`schedSyscallNoProcOffset`, Go's nGsyscallNoP), which
  the drain's end after `main` waits for (`drainDue`), until the call's return gives it a processor or queues it, in one hold of the lock
  (`idleProcOrQueued`, Go's exitsyscallNoP);
  and takes the events no thread has taken for 10 ms, until the drain's end is decided. With `MAXON_PREEMPT=off`, read once
  before `main` runs as maxon's runtime reads it, it does neither the stop nor the taking of a processor (unset, empty and
  `on` are the ordinary monitor; any other value is maxon's runtime abort 116, `schedulerPreemptSwitchUnreadable`). A stop asked while the thread is in
  the runtime's code, a DLL's or libSystem's is not taken, and nothing in the compiled code takes it later, so while the tick
  does not move the monitor asks again 100 µs later, then after twice as long each time up to 1 ms (Go re-signals every
  round, its sleep growing): a green thread that spends nearly all its time in the runtime's calls still gives up its
  processor within a few slices, a thread that takes its first ask costs one signal a slice, and one in a long call that
  no signal ends gets at most about 1,000 a second; a thread whose last ask is unanswered is not asked again (its signal
  pending, on Windows its cycle count unmoved since it was suspended, a suspension waiting for the system to run the
  thread and spending that turn). A program a debugger holds is preempted as any program is: the debugger's correctness at a
  stop rests on its host's contract and its step-resume trap (docs/internals/debugger.md), not on the monitor. An executable run with `MAXON_COUNT_PREEMPTS=on` writes on standard error, once
  everything has finished, a line of the counts of preemption (`preempt: asks N, first asks N, signals N, ...`): every ask
  and the first of each slice, the signals or suspensions sent and the asks that sent none since one was unanswered, what
  each stop found (stopped, a thread not asked, in a bracketed call, in code that may not be stopped, or on Windows a resume
  slot in a page not committed or in the guard page, `guarded`), the asks taken,
  the processors retaken, the slices and the nanoseconds the stops took (a measurement aid; off, each count reads one
  word). A program's clock read is a system call on Linux (a signal that comes
  during one is handled as it returns, in the runtime's code, so a loop of them takes about one ask in thousands) and a call
  into kernel32 or libSystem elsewhere, so the runtime brackets it and the monitor takes the processor instead (Go's
  sysretake). On Windows it holds the exit claim
  while a thread it stopped is suspended, which a thread that ends the process takes for good first (the runtime's
  exit door `exitProgram`, which the stub's fault handler and its end after main go through too, `exitProcess` and
  `drainScheduler`), so `ExitProcess` never meets a suspended thread (Go's
  suspendLock). The dump of the runtime's state ends the process without it: its writer is the monitor, and a stuck thread may hold
  the claim for good.
- **Timers and the event queue.** A sleeping green thread (`greenSleep`) is on one heap under the scheduler's lock; the thread
  that waits in the event queue waits until the earliest timer, ended at that timer's time and not at a whole millisecond or a
  tick of the system's timer (Windows' high-resolution waitable timer, Linux's timerfd, macOS's critical kqueue timer: `runtime/README.md`),
  and a new earlier one breaks its wait. The event queue is a
  completion port on Windows (`GetQueuedCompletionStatusEx`, broken by `PostQueuedCompletionStatus`), epoll with an
  eventfd on Linux and a kqueue on macOS; a completion whose key is an event entry's readies the green thread that
  waits on it. The key holds the entry's address and the low bits of its sequence (`entryKey`, Go's fdseq): a take drops an
  event whose key an earlier owner of the entry made, and a release waits for the takes delivering to the entry (`entryGive`). A
  record holds an entry by the same key (`storeEntryKey`), and a party that is not the entry's owner evicts or kicks it through
  the record only by that key (`eventKeyed`), counted in as a take is, so an end or a look that reads the record before the owner
  gives the entry back never reaches the entry's next owner. An event entry (Go's pollDesc) is a user event's (`eventUserNew`, signalled from any thread) or a handle's
  (`eventRegister`): an fd or a HANDLE registered once, edge-triggered for reading and writing on Linux and macOS, and on
  Windows with an OVERLAPPED of its own for each, an operation that completes at once posting nothing (so the entry is 192 bytes on
  Windows, where it holds the two OVERLAPPEDs, and 128 on Linux and macOS, two cache lines: the `entry` rows of `maxon-bin/backend/abi.tsv`; entries are made a
  page of the page heap at a time, so each starts on a line and shares none with a record of another kind), or a process's
  (`eventProcessNew`), ready once a child the caller started has exited: its pidfd (`pidfd_open`, Linux 5.3) registered as a
  handle on Linux, a kqueue `EVFILT_PROC` with `NOTE_EXIT` on macOS, and on Windows a wait completion packet that ties the
  child's process handle to the completion port, keyed by the entry, as an open process's exit's does (the child's job object
  holds its tree, and its messages, whose delivery Windows does not promise, are never the exit; the program stops on a system
  without wait packets, as it does on a Linux without `pidfd_open`), or an open process's exit
  (`eventExitNew`), one entry for each wait for the end of a process that a program opened, whoever started it: a duplicate of
  the process's pidfd registered as a handle on Linux, a kqueue of its own that holds `EVFILT_PROC` with `NOTE_EXIT` (one filter
  for a pid is all a kqueue holds, so one in the event queue's own kqueue would serve one wait only) and that the event queue's kqueue
  reports readable, on macOS (the entry registers the read filter alone, and its unregister deletes that one filter and no other,
  where a handle's deletes both: `kevent` stops a changelist at its first error; the kqueue reports the exit once, so the entry's
  wait also reads its kqueue for the event, and a pid whose filter the kqueue refuses has no entry), and on Windows a wait completion packet (`NtCreateWaitCompletionPacket` and its two siblings, found
  once as the event queue is made, the calls the wait timer uses) that ties the process's handle to the completion port, keyed by the entry. A wait
  (`eventWait`) ends at an event, at its deadline (a timer of the same heap, which a wait whose event came first takes
  off it, so a wait allocates nothing), at an eviction (`eventEvict`, which `eventForget` does before it waits out the
  waits in progress and takes the handle off the event queue) or at its coroutine's cancel; on Windows a wait that ends
  otherwise than by the completion cancels its operation and waits for the completion, so no operation is pending once
  the wait returns. Descriptors are kept for good on a free list, so an event the event queue took for one that was closed
  meanwhile finds an entry still, and is at worst a wake whose call finds nothing. `eventTransfer` reads or writes
  through one, and `eventPipe` makes a pipe whose ends it takes (on Windows a named pipe, the one pipe that overlapped
  I/O works on).
- **What a debugger reads** of the green threads is the `debugger` rows of `maxon-bin/backend/abi.tsv`, figures of every
  sidecar by name (see "Debug info"), never a copy of its own. Every green thread's record is on one list from the moment it
  is carved (`carveGreen`, in the critical section of the scheduler's lock that carves it: `schedAllGreensOffset`, linked
  through `greenAllNextOffset`) and is never unlinked, as Go's `allgs`: records are kept for good and reused, so the list is
  every record there is, which a debugger reads whole while every thread of the program is stopped. A record's id
  (`greenIdOffset`) is new each time `newGreen` gives it a green thread, stored before its status: ids start at 1
  (`noGreenId`, 0, is a record that has held none), from a batch of `greenIdBatch` (16) that each processor takes with one
  atomic add on the scheduler's counter (Go's `goidcache`), or one at a time by a thread that holds no processor. A finished
  green thread's record, and every free record, reads `greenDead`. An awaited cell (`newCell`: a reply's, a stop watch's) holds
  no green thread: it runs no code (`noGreenCode`) and keeps `noGreenId`, so a debugger lists none. A debugger holds a green thread
  by writing `greenHeld` into its record (`greenHoldOffset`) and counting it in the scheduler's `schedHoldsOffset`, while the
  program is stopped: `execute`, the one place a green thread is switched onto (whatever brought it there: a run queue,
  runnext, a steal, a timer, a wake, a pinned green thread's hand-off), parks a held green thread on the scheduler's list of held
  ones (`schedHeldGreensOffset`, under the lock) with its status as it was, and wakes and pauses no thread for it (Go's `gopark`
  on a list that `goready` empties). A lifted hold is a write of memory that no thread sees, so the monitor looks at the list
  each round (`releaseHeldGreens`), which the monitor does not sleep deeply through while one is listed (`mayRestDeeply`), and puts the green threads whose hold is lifted on the global run queue, starting a thread for
  each (`injectGreenList`); the list's length counts in `schedLockedThreadCountOffset` as parties that run, so a program whose
  threads are all idle but for held green threads is no deadlock, and the drain's end after `main` is not decided while one is
  listed (`drainDue`): it runs once its hold is lifted. A debugger that ends without lifting it ends the program too: Windows ends the
  debuggee with it, and on macOS the anchor of the debugger's run ends the program's group. One held while it waits, or before its first ready, is held
  once it is readied. With no hold the check is a load of the scheduler, a load of the count and a compare. A debugger finds the context of an OS thread by the thread's base (its TEB on Windows, its TSD array on macOS) and `g.tlsOffset`, and the green thread it runs
  by `contextGreenOffset`; the frames of one that is not running start at its switch record (`greenSwitchOffset`,
  `switchSpOffset`, `switchRbpOffset`).

**The event queue** is how a green thread waits for the system. Nothing in it polls: a handle is registered once
(`eventRegister`), a green thread that waits on it parks (`eventWait`), and the kernel queues an event, a completion
packet on Windows, an epoll event on Linux, a kqueue event on macOS. A thread with nothing to run blocks in the kernel's
wait until an event comes or the earliest timer is due, takes what was queued (`takeEvents`) and readies the waiters; the
monitor takes the events that no thread has taken for 10 ms, without waiting. The runtime never polls. A run of a child
process (`runChild`, `runtime/subprocess.maxon`) is a few green threads each parked on one entry: the child's pipes are
registered ends read (and the input's written) through `eventTransfer`, the child's exit is a process entry, and all wait until
the run's deadline, at which the child is ended; the run's own green thread parks until they have finished, and the child, which
has exited, is then waited for, which returns at once. A cancel of the run's own green thread reaches the one that waits for the
exit, which ends the others and leaves the child to the event queue to reap (`cancelEnd`).

**Main with or without the scheduler** (`maxon-bin/backend/start.maxon`). The link decides by reachability, with no flag,
whether a program runs the scheduler (`SchedulerChoice`): it marks the live code from the entry as for a program of one
thread, with each of the scheduler's routines that code outside it names linked to its single-thread form, and the
program uses the scheduler when that code reaches `rt.stackSwitch`. Running a green thread and leaving one are the only
switches of a stack, so a send, an `async` call, an `await`, `sleep`, `Scheduler.yield()`, a run of a child process (its pipes and its exit are waited for on green threads) and whatever comes to start
or park a green thread reach it, in whichever function or module they are, and nothing else does: printing, files,
the environment, allocation, `Process.setExitCode`, `Scheduler.processorCount()`, panics and the leak count
do not. `Scheduler.counters()` is a witness of its own (`rt.schedCounter`): asking for the scheduler's counts installs it,
as maxon's does, so a program that only prints and asks counts its print's bracket. The single-thread forms (the substitutes) are the blocking call's bracket (`enterBlocking`, `exitBlocking`), the preemption point (`preemptionPoint`), the
exit claim (`takeExitClaim`), each a routine that does nothing (`rt.unbracketed`) since no other thread can take a
processor or stop one, `Process.setExitCode`, which keeps its code in the stub's `g.exitCode` (`rt.setExitCodeAlone`)
rather than in the scheduler's record, and the pins (`rt.pinAlone`, `rt.unpinAlone`, `rt.pinDepthAlone`), which count the
one thread's pins in the stub's `g.pinDepth`, an unpin with none being the fatal error the scheduler's is; `exitBlocking` may switch to the scheduler, so without its substitute every program
that prints would reach the witness. The link chooses the routine rather than the runtime testing a mode on each call: the
bracket costs a call to a `ret` around a write, and the scheduler's code is not in the executable at all. WSL's launcher is in every Linux
image and ends its program's tree there by the walk of a tree's end, which waits on its own thread and keeps no record in the handle table:
the walk's parked forms (`rt.descendantGreenPause`, `rt.rootParked`, the waiters' wake `rt.kickWaiters`, and the handle table's `rt.setLastError`
and `rt.processRecordsOfSame`) stand in their single-thread forms until live code reaches `rt.greenWalk`, `rt.waiterAdd` or `rt.handleTable`
(`ir.linkOptions`), so that the launcher does not give a program that has no other need of the scheduler one. The entry calls
`rt.runMain` either way:

- **Without the scheduler** it is `rt.mainAlone`, which calls `main` (or each test of an executable of tests) by
  `rt.mainGreen` on the main thread's own stack, as the entry did before green threads, and gives its code, or the code
  `Process.setExitCode` set last. The process has one thread; no scheduler, processor, monitor, event queue or green stack is
  made, the main thread's context never names a scheduler, and a panic, a fault, the leak count (`liveBoxes`) and the exit
  read nothing of one. An empty program is about 5 KB, its code about 1.3 KB.
- **With it**, `rt.runMain` calls the runtime's `mainRun` with the address of `rt.mainGreen`, and `main` runs as a green
  thread, as Go runs it as a goroutine, so that it can wait: `mainRun` makes the green thread and has the main thread run the
  scheduler as every thread does, and when `main` returns, the thread that ran it ends the process with `main`'s code, or the
  code that `Process.setExitCode` set last, and `ExitProcess` ends the other threads wherever they are, as Go's `exit` after
  `main.main` does. In an executable that counts its allocations the stub calls `mainRunCounted` instead, which after `main`
  starts nothing more and comes back to the entry once every processor is idle, to report what `main` left live or count the boxes. Its `main` may be
  preempted.

`main` has the same stack in both: the main thread's is the 256 MB reserve of the executable's header on Windows and the
stub's mapping of that size on Linux (see "Faults and the stack"), and a green thread's is a reserve of the same size. A
test of the corpus says which it expects with `// expect-scheduler: used` or `none`, which the runner holds to the link's
answer, and runs the programs the link gave the scheduler several times, and again under one and two workers. A panic or a
trap on any thread writes its line, the stack of every green thread and exits with 2 at once.

- **Strands.** The coroutines that `async` starts run in strands, as maxon's do (`runtime/strand.maxon`): a strand is a
  green thread that started a coroutine, its root, and the coroutines it and they start, and only the member that holds the
  strand runs program code. A member gives the strand to the member that waits to run first where it parks (an await, a
  sleep, the event queue) or yields, and when it finishes; a preemption and a blocking call keep it. A member readied by a timer,
  a finish or the event queue takes the strand again before it goes on, on whatever thread readied it, so a strand moves between
  threads between its waits and its coroutines never run at once. The strand is the root's record (its holder, the queue of
  members that wait to run and their lock), which outlives every member, since each coroutine is awaited in a frame of the
  strand. An async call makes the coroutine's green thread with the address of the thunk of its function
  (`rt.async.new`), writes its argument words, and queues it last in the strand (`rt.async.start`), so it runs once the
  caller waits; the thunk calls the function with the words, keeps what it failed with (`greenErrorOffset`) and gives back
  what it returned. The green thread holds eight argument words (`greenArgWords`); a call that passes more writes every word
  into an argument image, which it allocates through the heap's uncounted doors as a behaviour's record is, and whose
  address the green thread's first argument word holds (`backend.CoroutineArgs`), and the thunk frees the image once it has
  read the last word, after the call or, for a coroutine whose promise was ended before it started (`greenUnwantedOffset`), after the drop of what the function
  was given to own. The tests of `tests/runtime/` that start
with `green-` hold the scheduler to many green threads ping-ponging, a busy loop stopped for another, a loop in the runtime's calls (the clock, allocation) giving way
about once a slice, the float state
across a preemption, a blocking call handed off, timers and a completion of the event queue.

- **The parallel loop's fork-join** (`runtime/parallel.maxon`, `parallelRun`, which the language's parallel loop lowers to,
  see "The parallel loop" in SUBSET.md). A loop of `count` indices is cut into chunks of consecutive indices, at most
  8 for each processor, and one job holds a part for the caller and one for each other processor that may help, the
  job being the loop's one allocation. The helpers' parts are queued on the caller's processor as behaviours are, so
  an idle processor steals them as Go's steal, and a helper holds a pooled green thread and stack only while it runs;
  every part takes the next chunk by an atomic add and runs it by the chunk code the compiler makes for the body (the
  indices of the part, `partLowOffset` to `partHighOffset`), the caller on its own stack, so a body that never parks is a
  call and an iteration allocates nothing. The caller parks only once no chunk is left to take, so its processor runs
  other work meanwhile (the helpers not stolen among them), until the last helper readies it. A chunk gives 0 or the
  word of the error of its first index that failed; the lowest index's error is the loop's, every other is dropped by
  the job's drop code, and a chunk whose first index is past it is not run. Off a green thread, with one processor and
  with one index, the loop is one chunk, run in the part area the caller's frame gives it: no job is made, so such a loop
  allocates nothing and is one call of the chunk code. `tests/runtime/parallel-run.maxon` holds it to results, the lowest index's error, nesting and
  bodies that park. Measured on a 16-thread x64 machine (Windows): a join of 8 to 512 empty indices takes 1.4 to 2.1 µs
  across the processors and 25 ns with one, where Go's equivalent (a goroutine per helper claiming the same chunks by an
  atomic add, a `WaitGroup` as the join) takes 2.5 to 4.3 µs and 50 to 80 ns; ten million squares written to an array
  take 3.2 ms against Go's 3.1 ms, both bound by memory.
  The statement itself, `parallel (i, w) in out.enumerated()` against a plain `for` writing the same elements, with a
  CPU-bound body (100 rounds of a 64-bit multiply, add, shift and xor per element), on the same machine:

  | indices x rounds | plain `for` | 1 processor | 4 processors | 16 processors |
  |---|---|---|---|---|
  | 1 x 1 | 1 ns | 6 ns | 6 ns | 6 ns |
  | 8 x 1 | 7 ns | 12 ns | 735 ns | 1.16 µs |
  | 64 x 10 | 0.43 µs | 0.45 µs | 1.45 µs | 2.77 µs |
  | 1000 x 100 | 123 µs | 125 µs | 43 µs (2.8x) | 35 µs (3.4x) |
  | 100000 x 100 | 12.1 ms | 12.2 ms | 3.2 ms (3.8x) | 1.11 ms (11x) |
  | 1000000 x 100 | 122 ms | 125 ms | 31 ms (3.9x) | 9.9 ms (12.3x) |

  A loop of one index, and any loop with one processor, is one call of the chunk (no job, no allocation): a few
  nanoseconds over the plain loop. Across processors a loop pays the fork and join, about a microsecond, so it gains
  from some thousands of nanoseconds of work up.

**Log sinks.** The library's log writes through the runtime's sinks (`runtime/logsinks.maxon`, the rows `__Builtins.logStream`,
`logOpenFile`, `logOpenRootFile`, `logWrite`, `logDropped` and `logEnd`, library tier only): a record of the runtime's for each sink,
with a green threads' mutex (`runtime/mutex.maxon`) under which each write is made whole, named by an id that is its index and
its generation, as a service handle is, so an id whose sink has ended is refused. The table is made with the first sink, so a
program that never logs pays nothing, and a record is never freed: it counts what its sink drops for the life of the process. A
write is dropped and counted where the sink has ended, where the green thread that holds its lock writes to it again, or where the
system refuses it. The sinks of standard output and error are there from the start and never end; once a logger has joined one
(`logStream`), `print`, `printError` and `writeStandard` to that stream take its lock too, so they never split a record, and until
then `print` pays the load of its thread's scheduler, a test of it (a program without the scheduler has none, and no sink, and the
link puts a routine that does nothing in place of the locked write, `rt.log.standardWrite`), one load of the scheduler's word of the
logged streams and a branch. `logOpenFile` is `Logger.file`'s sink: the file opened to append, made where it is not there, shared by
the file's identity (device and inode by `fstat` on Linux and macOS, volume serial and file index by `GetFileInformationByHandle` on
Windows, as Go's `os.SameFile` reads them), so two paths of one file are one sink, one descriptor and one lock; it is never ended,
and the system closes it at exit. `logOpenRootFile` opens a sink of its own, which `logEnd` ends and closes. A log file is opened
as Go's `O_APPEND|O_CREATE` opens it, sharing reading, writing and deleting on Windows as every open of a file does, and stays
off the Linux writers' list: that list guards the run of a file the process wrote and closed while a cloned child still held it,
and a log is never run. A panic writes without any lock, so its line may come between the bytes of a log record. A sink of a custom writer is `__LogSink with W`, a built-in type of
static functions over the sink's id that only the library tiers name: `open` moves the writer into a new sink (the runtime keeps its
box), `take` ends the sink under its lock and gives the writer back as its writes left it, and `write` is lowered to
`rt.log.enter`, a direct call of W's own `write` on the box it lends, and `rt.log.leave` (`maxon-bin/ir/logsinks.maxon`), so the writer
runs under the runtime's lock and keeps its state without one of its own. W must be a record that declares exactly
`function write(mutates self, bytes ByteArray)`, throwing nothing (E3989; a type parameter meets it through its bounds, and an instance
whose parameter is no record is refused where it is made): a requirement by name, which the table cannot state as a bound yet. The
enter and the leave have no row of their own, so only that lowering calls them; a write by the writer to its own sink is the
lock's holder writing again, dropped and counted, and a panic inside a writer ends the process with the lock held. Generic code
names the sink by a typealias of its type (`typealias Sink = __LogSink with W`), since a call cannot write the instance itself. The interpreter models the sinks as rows of a table
(`maxon-bin/interp/logsinks.maxon`), its standard streams captures, and shares a sink of `Logger.file` among the paths that name one file. A custom writer's sink has
the native sink's lock: a thread that enters it while another holds it (a write that parks inside its writer, or a `take` in progress) parks
until the holder leaves, then every thread parked on it runs its call again and the seed's schedule picks the one that takes it, and a
park that nothing can end is the run's deadlock. A `take` of a sink waits for the write in progress too.

**Scratch bytes.** A log record is formatted into the running OS thread's scratch bytes (`runtime/scratch.maxon`, the library-tier
rows `__Builtins.scratchBytes` and `returnScratchBytes`), so writing one allocates nothing: a byte array with room for
`scratchRoomBytes` (1024) that a word of the thread's heap record keeps between records. A take moves it out, empty, and leaves the
word empty, so it is the taker's owned value until the give: whatever code it is lent to may grow or replace it, a green thread that
parks between the two holds it on whichever thread it goes on, and a take while it is out, as by a writer that logs again from
inside a write, makes a fresh one. A give keeps the array where the running thread keeps none and its room is still at most
`scratchRoomBytes`, and frees it otherwise: a record longer than the room grows it onto the heap, and that array goes when it comes
back. The runtime's code is never preempted, so the word needs no atomic, and a program that counts its allocations frees each kept
array before it counts. The interpreter makes a new array at each take and frees it at the give.

**Faults and the stack.** The executable's main thread has a 256 MB stack reserve (`peStackReserve` in
`maxon-bin/backend/pe.maxon`): the compiler's passes recurse once per level of nesting of an expression, except down a chain of
operators, which each pass walks with a loop (`ast.leftChain`), so a sum of 200,000 terms needs no deep stack. A reserve is address space, committed a page at a time as the stack grows:
the header has the system commit one page when a thread starts (`peStackCommit`, maxon's 4 KB), and a green thread's
stack starts with one page and, below it, guard pages that the scheduler sizes for the host as it starts (`stackGuardBytesOfHost`):
the kernel writes the lowest byte of a fault's frame first, so they hold the context with the extended state the system enables
(`GetEnabledXStateFeatures`, which a fault's frame holds whether or not the thread enabled an optional feature) that
`InitializeContext2` sizes (about 11 KB with AMX's tile state), the rest of the frame and a page for a frame the faulting code
had not touched, rounded up to pages: two on a host without AMX. Before `main` the stub has the system show no dialog for a failing program
(`SetErrorMode` with `SEM_FAILCRITICALERRORS`, `SEM_NOGPFAULTERRORBOX` and `SEM_NOOPENFILEERRORBOX`, then Windows Error Reporting's
`WER_FAULT_REPORTING_NO_UI`, Go's `preventErrorDialogs`; `MAXON_WER=on` clears `SEM_NOGPFAULTERRORBOX` as the runtime starts, Go's
`enableWER`, so a process an exception ends past the handlers below is reported and the `LocalDumps` setting keeps its dump), keeps 32 KB past the stack's guard page (`SetThreadStackGuarantee`),
registers a vectored exception handler (`rt.fault`) and, to run after every other, a vectored continue handler (`rt.lastFault`,
Go's `lastcontinuehandler`). `rt.fault` judges an exception as Go's `isgoexception` does: a stack overflow is the program's
wherever it is, and an access violation, an in-page error, an integer divide fault, an integer overflow, a floating-point
exception, a breakpoint or an illegal instruction only where the faulting instruction lies in the program's own code
(`rt.codeStart` up to `rt.codeEnd`; the codes are `target.windowsFaults`), so a DLL's handler of its own fault (`IsBadReadPtr`'s) still
runs. A converted fault writes `panic: stack overflow at rip=0x<address> diag_base=0x<address>` (or `nil pointer or invalid
memory access`, `integer divide by zero`, `integer overflow`, `floating point error`), or for a breakpoint and an illegal
instruction `fatal error: trace trap at …` and `fatal error: illegal instruction at …`, to standard error, and exits with 2,
the panic code, so a program, the compiler among them, never dies without a word; an exception that reaches `rt.lastFault`, which
no handler took, ends it as `fatal error: exception 0x<code> at rip=0x<address> diag_base=0x<address>` and a line
`module=<file of the faulting address> thread=<green, system or foreign>`, with 2. `rt.lastFault` is the top-level filter too,
which an exception the system unwinds to a thread's own start meets instead of a continue handler. The first thread through the
door takes `g.faultThread`; an exception on that thread inside the door, Go's "panic during panic", writes
`fatal error: exception 0x<code> during the fatal path at …` and the same where line, calls nothing of the runtime, and ends the
process with `TerminateProcess` and 2. On Linux the entry
makes the handler (`rt.fault` of `entry_linux.maxon`) the action, as Go's `initsig` makes `sighandler` the action of each signal
that throws or panics, of every `signal` row of `maxon-bin/backend/abi.tsv` (Go's `sigtable` flags) that has `panic` or `throw`:
`SIGSEGV`, `SIGBUS` and `SIGFPE` write `panic: <words> at …`, and `SIGILL`, `SIGTRAP`, `SIGABRT`, `SIGSYS`, `SIGQUIT` and
`SIGSTKFLT` (`SIGEMT` on macOS) write `fatal error: <words> at …` with the words of the row (the scheduler's dump handler takes
`SIGQUIT`'s action over when it starts), each then writing the stack of every green
thread and exiting with 2 (`emitFaultExit`; `rt_sigaction`, with `SA_ONSTACK` and the
restorer `rt.sigreturn` that x86-64 requires). The door's gate is Windows', by the thread's id (Go's `m.procid`: `gettid`, and
`pthread_self` on macOS): the thread that takes `g.faultThread` lets the caught signals through (Go's `unblocksig`), which the
handler runs with its own blocked, so a fault of that thread inside the door, anywhere up to its end, re-enters the handler and
writes `fatal error: signal 0x<number> during the fatal path at …` and exits with 2, calling nothing of the runtime. Each thread maps a signal stack of the same 32 KB (`sigaltstack`) with a
`PROT_NONE` guard page below it, a signal stack that cannot be mapped ending the program with a line; a
`SIGSEGV` or `SIGBUS` within 64 KB of the faulting `rsp` is a stack overflow (maxon's `StackFaultReachBytes`) when that `rsp` is
within 64 KB of the guard of a stack the thread knows, its own (`contextStackGuardOffset`, which the entry and a worker's start
write) or the running green thread's (its pooled stack's low end), any other an access violation (arm64 on Linux and macOS alike), and a `SIGFPE` an integer divide fault, an integer overflow when its `si_code` says so. The handler
calls only kernel32 and allocates nothing up to the end of its line, so the line is written when the heap or the stack is what
failed. An exception that is not the program's, outside its code, goes on to the system's handlers. A `panic(message)` of the program, or of the runtime's source, writes maxon's line, `panic at <file>:<line>:
<message>`, with the last component of the file's path (`runtime::panicAt`, the location a constant of the call), and
then the stack of every green thread, as a fault does; a panic of an operation the runtime refuses (an index past the end) writes `panic: <message>`.

**What runtime source may do.** It is ordinary Maxon apart from the intrinsics: integers, `bool`, loops, `panic` with a
literal (which calls the runtime's own `panicAt`, which allocates nothing), and `String` values, borrowed as a
parameter or owned once `stringOf` makes one. A dropped `String` goes through the compiler-emitted drop routine, which
calls `free`, so no free comes back into the code that started it. It uses none of the primitives (`Array`, `Map`, ...),
which the runtime implements, and throws nothing. Runtime collections are not generic: an array entry takes a
descriptor of its element's size and layout, and only a thin typed wrapper is per type.

**Layouts.** `runtime/layout_gen.maxon` holds, as named constants, the layouts that the compiler's code and the runtime
share: the word, the string box (its length at 0, its bytes at 8), the array and byte array box (its length, its
capacity and the address of its buffer, with a buffer of 8-byte words or of bytes), the first capacities and the empty
box. A generator (`tools/gen/abi`, see "Generated code") writes it, and `maxon-bin/backend`'s, `maxon-bin/ir`'s and `maxon-bin/ast`'s
layout constants, from one table, so the runtime and the backend cannot disagree. The array entries
(`runtime/arrays.maxon`, `bytes.maxon`) are thin functions over one set of routines that take the size of an element
as a word (`collectionReserve`, `collectionExtend`, `collectionOpenGap`, `collectionCloseGap`): collections take a layout
descriptor, and only a thin typed wrapper is per type.

**Compiled once.** The runtime reads no build option, so one compiled runtime serves every program a compiler builds in a
run: the test runner does it once (`SharedRuntime`). A `build` keeps its unit in the build cache (see "Build cache") under a key
of the compiler's digest and the runtime's source, and a program's modules hold the runtime's source in their keys too, so an
edit to `runtime/` rebuilds everything.

## Changing the language

A language change reaches the grammar, the checker's messages, every program that uses the construct (the corpus, `maxon-bin/`,
`runtime/`, the program generator), the converter and the docs, and a difference from current Maxon is recorded in "Where it
differs from Maxon" in the same change. A change to the syntax touches many programs, so tools do the mechanical part:

- **`maxon rewrite --keyword=old=new <path>...`** renames a keyword. It lexes each file and changes only keyword
  tokens, so a name, a label, a comment or a string's text that reads the same is left alone, and a keyword inside an
  interpolation is renamed. Where the file parses, a keyword that stands as a name (a function or a parameter named by it,
  a call or a read of one) is left alone too. Run it before editing `Maxon.g4`: once the grammar stops reserving the word, a use of it
  cannot be told from a name, and the command refuses. A file the lexer refuses, such as a test of a lexer error, is
  left alone and listed if it contains the word. In a Markdown file it renames the code: inline code spans, and fenced
  blocks tagged `maxon` or not tagged; prose, and a span or block that does not lex (IR text, a command), are left
  alone, and the first such span holding the word is named.
- **`maxon rewrite --services <path>...`** writes `service` for the `type` of each type that a `spawn` starts. It
  checks every program under the paths as far as the checker goes (a directory of the corpus of tests is a program in
  each `.maxon` file and a project in each directory of `modules`, any other directory one project, as `self`, `runtime`
  and `stdlib` are), takes the type that owns the static factory of each `spawn` by what the checker resolved and not
  by text, a qualified `lib.T` declared in another module included, and writes `service` at the `type` of its header, with
  `export`, `is noncopyable` and `implements` left as they are. It takes all the roots in one run, so a type declared in
  one root and spawned in another is found once. A type declared in a file outside the paths, and a generic one, is
  reported and not edited, and so is a `spawn` that the checker did not reach (a program that stops at an error, a test of
  a library tier, which the checker takes for a program), whose type is written by hand. It changes nothing in a type
  that is a `service` already, so a second run is a no-op. A file of tests named as a path is read with the source of the
  project it is in (CLI_REFERENCE.md, "Which project a path is in"); a program that its project file refuses, or that cannot
  be read, has its error printed, and the run goes on with the other programs and exits 1.
- **`maxon rewrite --owners <path>...`** writes the ends of the owners of services that the programs under the paths
  (found as `--services` finds them, a directory's files of tests among its program's, and refused as there) leave unended. It is `fix` with the owner analysis's findings reported
  (`Options.reportsOwners`): the ownership pass holds a `T.owner` as a value that cannot be dropped, as every check does (`CapNeed.droppable`)
  and finds every exit of a scope that leaves a local holding one (a block's end, a `return`, a `break` or `continue`, a
  `throw`, a handler `otherwise return ...`), what it would decide as `E3919`, and the fix of each writes, in the reverse
  order of binding, `x.handle.shutdown()` and `x.wait()` in a task, or `x.shutdown()` in a service's own code (a message, a
  factory, a finish or a method of the service), before the exit; a return that computes its value takes it into a local
  first. A return or a throw that is a match arm's action, which is one statement, has its ends on lines before the match
  where every arm of the match leaves the function and nothing in it names the owners (`matchLeavingFix`). A local array of
  owners is walked out by its drain, each element ended so, and a call of `Process.exit` ends the paths through it as a
  panic does. A bare `spawn` statement, or a `try spawn ...` one, becomes `_ = spawn ...` in a service's code and a binding
  in a task, and so does a one-shot `_ = spawn ...` in a task, whose end would not wait for it; the next round ends the
  binding. That one-shot is the rewrite's preference, not what `E3919` decides: only the findings that are
  (`reportsOwnerFindings`) are reported by a compile that does not ask for the rewrite's, in every module, the library's
  included. An owner
  returned, moved or ended on its own is left alone, and so is one whose handle the scope hands on to be kept (into a
  field, an element, a return, or a built-in such as a collection's `push`): it is meant to live as long as that holder,
  and like an owner held by a field of an owned value or by a service's state (`E3956` without `Ends`) it is listed and not
  written, A test
  that expects a diagnostic is left alone; a test of the library tier is checked there, and one of the runtime tier as the
  runner compiles it, one module with the runtime's files (`FixProgram.inRuntime`). The fix of a spec test that
  expects a diagnostic writes the ends too, leaving the errors it expects (`Kept`). The same findings are what `E3919`
  reports.
- **`maxon fmt [--check] <path>...`** is the tool for a layout change (a rule about spaces, indentation, blank
  lines or comments): change the rule in the parser or the grammar, run `maxon fmt .` from the checkout's root, then check.
  It rewrites every `.maxon`, `.maxtest`, `.maxproj` and `.maxtasks` file under the paths, and the fenced blocks of `.md` files that are tagged `maxon` or not
  tagged, parse as whole programs and belong to no spec case ("Documentation Examples" in SPECS.md); a case's blocks, other
  blocks, code spans and prose are left alone. `fmt --check`
  writes nothing and exits 1 listing the files that are not in the layout. The last line is `N files formatted, M left alone
  because they do not parse`. `fmt` proves its output by idempotence (formatting the output again changes nothing) and
  by token equality with the input, as gofmt is tested. A file that does not parse is reported and left alone (over a directory, a corpus
  holds such files on purpose; a file named on the command line that does not parse is an error and exits 1), and a named file of another kind
  than `.maxon`, `.maxtest`, `.maxproj`, `.maxtasks` or `.md` is refused (`E1909`).
- **`maxon qualify <dir>...`** qualifies, in each project, every bare name of another module's declaration, as a
  program must write it: it resolves each module and writes the module's path (`export` for the root's) before each
  name that the module, the standard library and its scopes do not declare and another module does. The name is taken
  to mean what Maxon's bare lookup finds, the root's declaration, else the one exported declaration of that name; a
  name that two modules export is listed and left alone. A bare name in the body of a type, an enum, a union or an extension
  is left alone when the type has a method of that name (its own, one of an extension of it in any module, or one an
  interface it implements requires), which the name calls on `self` as the check reads it. It is the step after converting a Maxon project, whose names
  may be bare. `maxon fix` writes the same qualifiers (kind `qualify`) at the errors that report such a name, so a
  project or a spec test is qualified together with its other fixes. A spec test whose files are in several directories
  has them written first, all at once, by the same resolution (`qualifyFirst`, over the test's files in memory), before its
  first check: its fixes stop at the error the test expects, which comes first when it is in a file that sorts before the
  one that names another directory's declaration, and the names after it would stay bare and be an error of their own.
- **`maxon rename <rule>... <program>...`** changes the programs that use a built-in when the table renames it or
  changes its signature, while the old one still compiles: it checks each program and rewrites each type name and each
  call by the declaration the checker resolved, so `append` on an `Array` becomes `push` and `append` on a `List` stays.
  A rule can write a call again from a template, reordering its arguments or wrapping it in a `try`, and write a call of
  a built-in free function again as a whole (`isDir()=Directory.isDirectory({path})`); a file of cases is
  checked case by case after its `--prelude`. What the checker does not reach, in a program that stops at an error
  first, is listed for a hand edit; a program that does not parse has no tree to list, so `rename` leaves it alone and says
  nothing of it.
- **`maxon corpus --update-positions`** moves each `expect-error` whose code is now reported at another line or column,
  as after a rename that changes a line's length: of the directives of one code that no error is at, in the order of
  the file, each takes the next error of that code that no directive has taken. It never changes the code a test
  expects, so a test that now fails with another error still fails, and one that expects more errors of a code than the
  program reports still fails.
- **The compiler's own source.** `maxon rewrite` over `maxon-bin` and `runtime` renames keywords in the compiler, its
  tests and its runtime. The program generator spells each keyword it writes through one constant
  (`maxon-bin/fuzz/keywords.maxon`), so a rename edits that; the only other keyword spellings are in the generators' tests
  (`tools/gen/grammar/grammar.maxtest`) and the converter (`tools/convert/`), which `maxon test tools/convert` finds.
- **The seed.** The pinned seed (`tools/scripts/seed-tag`) has the language as it was when it was built, and it must compile `maxon-bin/`
  against its own release's `runtime/` and `stdlib/` (C1; "Use"). A change that `maxon-bin/` must follow therefore takes two commits: first the
  compiler accepts the new form while `maxon-bin/` still uses the old one, and `.\tools\seed.ps1` (`./tools/seed.sh`) publishes a new seed and its
  pin is committed; then `maxon-bin/` moves to the new form and the old one goes. `runtime/` and `stdlib/` are compiled by C1 and the
  compilers after it alone, so they may use the new form in the commit that adds it. A change that `maxon-bin/` does not use needs no
  new seed, a change of a layout that the code a compiler makes shares with the runtime (a String's two words) included: C1 runs on the
  seed's runtime, with the seed's layout, and builds C2 with its own against the tree's runtime.
- **`.\tools\gate.ps1 check`** runs every check this repository requires (see "Tests"), writing the generated files again first
  (a generated file that changed fails the run, named and left written for committing),
  and stops at the first failure. The seed builds `maxon-bin/` as `maxon-bin\.maxon\maxon.exe`, which runs every later step, so a change that only the compiled
  `maxon-bin/` shows (a symbol that two modules
  share, a runtime behaviour) fails here. Arguments go to `maxon corpus`, so `.\tools\gate.ps1 check --update-positions` works.

A refactoring is a list of `syntax.Edit`s (a byte range and its new text), applied by `syntax.applyEdits`, so a language
server can send the same edits to an editor. `.claude/skills/language-change` holds the checklist for a change to the
language: the order of the steps above, the grammar and what it regenerates, the words the compiler says (diagnostics name the
fix, so they quote syntax), the converter, the tests and the docs.

## Adding a feature

A typical change touches one file per stage. `.claude/skills/write-self` has the patterns the subset's code follows
(handles for shared things, `consumes` and `exchange` for owned values, result unions for errors):

1. **Syntax:** a rule in `maxon-bin/syntax/Maxon.g4`, listed in the set it belongs to (`stmt`, `expr`, `decl`), with an `@ast::Node`
   block for the fields later phases fill in; then `.\tools\gate.ps1 generate`. That writes the node, its parse function and
   its keywords into `maxon-bin/`; a token conversion the grammar asks for is a function to write in `maxon-bin/syntax`, and the steps
   below handle the node. A syntax error is the parser's generic one, never a diagnostic of its own.
2. **Resolution:** the resolver (`maxon-bin/resolve`), binding any names the node holds.
3. **Typing:** the checker (`maxon-bin/check`), and the flow of `maxon-bin/ast/flow.maxon` for a statement. Record what lowering needs in
   the module's `Typing` (`maxon-bin/ast/tables.maxon`). Read the types and signatures of the modules the module reaches freely (the
   stages visit them first), but never write them: only a module's declare stage writes its own declarations.
4. **Ownership:** the ownership pass (`maxon-bin/check/ownership*.maxon`). An expression whose value goes to a new owner is passed
   through `consume`, which is what marks it for lowering.
5. **Lowering:** the lowerer (`maxon-bin/ir`), built from the existing instructions where it can. A value it makes that nothing
   consumes is a temporary, and a place it declares or assigns drops what it held (see "Drops"). A new instruction is a row of
   the IR table (`maxon-bin/ir/ops.tsv`, see "Generated code"); after `.\tools\gate.ps1 generate`, `gen rule`
   fails until `maxon-bin/backend/x64.rules` selects it, and the interpreter (`maxon-bin/interp`) fails to build until it handles it. A new built-in is a row of
   `maxon-bin/ast/builtins_functions.tsv` (or `builtins_library.tsv`, `builtins_raw.tsv`), and the dispatch names the function for it in the checker, the lowerer and the interpreter.
6. **Tests:** a `tests/run/` program for the behaviour (it runs natively and under the interpreter), a `tests/errors/` program
   for each diagnostic, and a test in the module's `.maxtest` files only when a part needs one. A new construct that the memory model's
   rules cover also goes into the program generator (`maxon-bin/fuzz`).

A rule that is only a diagnostic, such as a new ownership or sharing check, usually needs steps 3 or 4 and a test, and nothing
else. Before a commit `.\tools\gate.ps1 check` passes (see "Tests").
