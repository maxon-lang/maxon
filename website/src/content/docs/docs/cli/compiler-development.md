---
title: Compiler Development
description: How the compiler is built from a seed, the gate that every change passes, how a change lands with gate land, and how the seed is frozen and renewed.
sidebar:
  order: 10
---

The compiler is written in Maxon, and nothing else in the repository compiles Maxon, so every build starts from a **seed**: a compiler
that was built from the sources and published. This page is for the person who changes the compiler or the standard library. The rest
of the documentation is for the person who uses it, and [Contributing](/docs/contributing/) says how to take part.

## Building from a clone

With the release that `tools/scripts/release-tag` names installed, a clone builds in two steps:

```bash
git clone -c core.longpaths=true https://github.com/maxon-lang/maxon.git
cd maxon
maxon run build              # builds maxon-bin/.maxon/maxon (maxon.exe on Windows)
```

In a checkout, `maxon run` runs the tasks with the release that `tools/scripts/release-tag` names, which it fetches once into
`.bootstrap/release/`, so `maxon run build` works whichever `maxon` is on `PATH`, a build of the checkout older than its sources included.

The installed `maxon` compiles none of the tree. `maxon run build`, a task of the root's `maxon.maxtasks`, starts the repository's
launcher: `tools\gate.ps1 build --local` on Windows, through Windows PowerShell by its path under the Windows directory, and
`tools/gate.sh build --local` on Linux and macOS. In a fresh clone the launcher downloads the pinned seed from its public release and
builds the compiler through it (below); after that, the compiler it built builds the next one where it can. The task shows the launcher's output as it runs and exits with its code. Beyond the release and the
clone it needs only the system's own tools: Windows PowerShell on Windows, and `sh`, `bash`, `curl`, `tar` and `gzip` on Linux and
macOS. No `gh`, no sign-in and no Git Bash. The seed is published for x64 Windows, x64 and arm64 Linux, and arm64 macOS.
CI's `fresh-clone` job checks this flow on every native target. It installs that release,
runs `maxon run build` in an environment with no token and, on Windows, no bash, and has the compiler it built build and run
`examples/hello.maxon`.

The root's `maxon.maxtasks` also offers `build-extension` and `install-extension`, which run `npm ci` in `vscode-extension/` and then
package the extension as `extension.vsix` in `vscode-extension/`; `install-extension` installs it with VS Code's `code` and hands `code` the
words after the task (`maxon run install-extension -- --extensions-dir <directory>`).

## The seed

The seed is a `seed-*` pre-release named by `tools/scripts/seed-tag`. `tools/scripts/fetch-seed.sh` downloads the one for the host from the
release's public URL with `curl` (`tools/scripts/fetch-seed.ps1`, with PowerShell alone, on Windows), checks the
archive against the release's `SHA256SUMS`, places the binary alone at `.bootstrap/maxon` (`maxon.exe` on Windows) alongside
`<seed>.tag` holding `<tag> <target>`, stages the `runtime/` and `stdlib/` the archive carries in `.bootstrap/lib-<tag>-<target>/` with a
second copy of the binary, and refuses a non-host target without `--output=PATH`; `tools/scripts/fetch-seed.sh --print-record`
prints the slot's recorded `<tag> <target>` (or `none`) without fetching. `tools/gate.sh` runs
`tools/scripts/fetch-seed.sh --if-stale` and `tools/gate.ps1` runs `tools/scripts/fetch-seed.ps1 -IfStale` on every start so absent or stale
seeds are replaced, and when building `tools/gate/` fails they report
`build tools/gate failed (exit N, seed TAG TARGET)` (or `seed none`). Build-only scripts (`tools/scripts/build-from-seed.sh`,
`tools/scripts/cross-target-gate.sh`) refuse a missing, unrecorded or mismatched seed naming the pinned tag and target, the recorded one
or `none`, and `tools/scripts/fetch-seed.sh`. Fetching needs no sign-in: `MAXON_DOWNLOAD_BASE` names another base than the
repository's releases, laid out as `<base>/<tag>/<asset>`. Only the binary and its
`.tag` record are placed in `.bootstrap/`: the compiler finds `stdlib/` and `runtime/` by walking up from its own executable, and a
released library left beside the seed would be compiled in place of the checkout's own. The seed's own library sits one directory
lower, in `.bootstrap/lib-<tag>-<target>/`, where only the copy of the seed there finds it, and that copy builds `tools/gate/`, `tools/gen/` and `tools/sitesync/`, so they compile against the seed's library and never the tree's; a seed whose release staged no library makes the gate fail, naming the renewal.

**The seed is frozen, not rolling.** A release does not change it. It changes when a commit moves `tools/scripts/seed-tag`, so a commit and
the compiler that builds it travel together, and a published release can be deleted or superseded without breaking the build of any
commit. A seed tag is never moved and its assets are never replaced: a different compiler is a different `seed-*` tag. A seed is never
the `latest` release that the installers and `maxon upgrade` follow.

## The gate

Every command of the repository is a command of the **gate**, a Maxon program in `tools/gate/` that the seed builds and runs:
`.\tools\gate.ps1 <command>` on Windows and `./tools/gate.sh <command>` on Linux and macOS. The scripts that call it only name a command, so every host
runs the same steps, and a step is added or changed in the gate, never in a script.

```bash
./tools/gate.sh build        # the seed builds C1, and C1 builds the compiler at maxon-bin/.maxon/maxon
./tools/gate.sh check             # the gate: generators, selftest, fmt, the corpus, every spec test and fuzz
```

```powershell
.\tools\gate.ps1 build            # maxon-bin\.maxon\maxon.exe, built through C1
.\tools\gate.ps1 build --local    # built by the compiler already there, where it can
.\tools\gate.ps1 check            # the same gate on Windows
```

`build` has the seed build C1, and C1 build `maxon-bin/`, so the result carries the code generator of the sources as they are.
`build --local`, which `maxon run build` starts, has the compiler already at `maxon-bin/.maxon/maxon` build the next one, where it was
built against `runtime/` and `stdlib/` as they are and compiles the sources, and builds from the seed otherwise. Every other command of
the gate builds the compiler again from the seed after a local build. Use `build` to start again after a change that broke the compiler. Run
a compiler that lives inside the checkout, never one installed on your PATH, which would compile this tree's sources against the
release's library.

The gate (`check`) builds that compiler, runs the generators and fails if a generated file changed, and then has the compiler run its own
tests (`selftest`), check the runtime and itself, lint each tree of Maxon (`maxon lint`), check the formatting of every Maxon source and
every Maxon code block of the documents, hold those blocks to what the documents say of them, run the corpus of whole programs and
diagnostics for each target the host can execute (x64 Linux under WSL on Windows) and compile it for the others, run every spec test
with the sanitizer's checks (failing when one that `specs/passed.txt` lists does not pass), and fuzz. It ends by proving that the
compiler reproduces itself: the seed builds C1, C1 builds C2, and C2 builds a C3 that is byte for byte C2. Before a commit, the gate
passes.

A build by the tree's compiler keeps each module's code in the [build cache](/docs/cli/#the-build-cache), and every build by the seed
has it off (`MAXON_RUN_CACHE_ROOT=off`). `specs/passed.txt` is the list of the spec tests that pass: `gate specs --record [<file.md>...]`
writes it again, of every spec file or of those named.

Files named `*_gen.*` are written by the generators of `tools/gen/` from a table or the grammar, and are never edited by hand: the table,
`Maxon.g4` or a `.tsv` they come from is.

## Landing a change

A change reaches `main` with `gate land`, run in the worktree of its branch with the work committed.

```bash
./tools/gate.sh land         # .\tools\gate.ps1 land on Windows
```

It rebases the branch onto `origin/main` if needed, runs the focused gate and compares the self compile time.
Each round rebases again if `main` moved and repeats the checks those changes call for.

If a rebase changes the seed pin or `tools/gate/`, the landing stops with the branch rebased. Run `gate land` again
without `--gated` to rebuild the gate and check the branch. Edits confined to the contents of existing regular `.maxtest`
files under `tools/gate/` that leave the gate's build inputs unchanged allow the landing to continue with the usual checks.

The push is fast-forward only. Origin refuses the push when `main` moved, which is what makes agents on several machines land one at a time,
and the next round rebases over the new `main` and repeats what that calls for, for at most `--rounds` rounds (default 5).
Nothing pushes to `main` around it. A tree that the pinned seed cannot build waits for a
renewed seed. Continuous integration runs the full gate on every push to `main`, on Linux, macOS and Windows, and natively on arm64
Linux.

The focused gate is not a list of steps of its own: each step of the full gate has a rule that says which changed paths call for it, and
`./tools/gate.sh check --focused` runs it without landing. A change to `stdlib/` adds the library's compile for each target, a change to
`tools/gen/` or to a generator's input adds the generators, a change to a tree of Maxon adds that tree's lint, and a change to a driver
file the repository ships adds the lint of the driver files. The step `driver tasks`, which runs every task of the repository's
`.maxtasks` files and builds every target of its project files, each in a scratch copy of the repository, is left to continuous
integration. The spec files a change touches run with the
sanitizer's checks, and what passes is recorded in `specs/passed.txt`. The debug-info step and the benchmarks' compile run in a focused
gate only for a change of their own files; continuous integration runs both.

The self compile time is the time the first compiler built from the seed takes to build the compiler, which the focused gate does when
it proves that the compiler reproduces itself. For such a change, `gate land` compares that figure with the one recorded for the newest
commit under the branch. A rise of more than 20% is measured again on both sides, and a rise that holds stops the landing before the
push. Find the cause, or land with `--accept-rise=<reason>`, which adds both figures and the reason to the commit message.

One machine set aside for it also runs
`gate selftime --follow`, which times the newest commit on `main` each time it is free, adds a row to `docs/self-compile-times.md` and one to the same file's table of growth,
and marks `WATCH` in the row when a figure rose past the noise of that machine's base, which moves only by an accepted rise or a control.

## Growth with the size of a program

Compilation must stay linear in the size of the program, because the compiler compiles itself and every program grows. `gate scale` measures it:

```bash
./tools/gate.sh scale        # .\tools\gate.ps1 scale on Windows
```

It builds a ladder of generated programs with the compiler. The generator has a table of shapes of growth, the knobs (many functions, many files, one
long chain of `if`, call chains, loops, structs, strings, generics, interfaces and more), each with a base size, and rung r doubles every knob.
`--rungs=<n>` sets the number of rungs, 3 to 10 and 6 by default, `--knob=<name>` grows one knob alone, to find the shape whose cost bends, and
`--compiler=<path>` names the compiler under test, the day-to-day compiler by default. Each rung is built twice with `maxon build --timings` and
linted twice with `maxon lint --timings`, with the build cache off, one process, no preemption and a fresh copy of the compiler, and its
executable runs and must print the answer the generator computed.

The verdict is the difference ratio `g(r) = (f(r) - f(r-1)) / (f(r-1) - f(r-2))` of the allocations made, at the top two rungs, which
cancels what a compile costs at every size: a compile linear in the program gives 2.00, and the run fails above 2.05, which refuses n log n
growth, for the builds or for the lints. The two builds of a rung, and its two lints, must make the same allocations and bytes, or the run
fails as nondeterministic, and the lint of the top rung may not allocate more than the build of the same program. The growth of the bytes
allocated, the processor time, the peak memory and the time of each stage are printed and never decide.

## Renewing the seed

The seed is renewed only when `maxon-bin/`, `tools/gate/`, `tools/gen/`, `tools/sitesync/`, `tools/ci/` or `tools/release/` is to use a
language feature that the seed does not compile or a library API that its release's library does not have; `runtime/` and `stdlib/` never
wait for a renewal. Land the feature written without using it, renew the seed, and commit the new pin with the first use of the feature.
`.\tools\seed.ps1` on Windows and `./tools/seed.sh` on Linux and macOS start `gate seed`, the freeze and the publish in one command, which
needs a `gh` that may write to the repository:

1. `gate chain` proves that the seed that builds the tree reproduces itself.
2. `gate build` builds the compiler at `maxon-bin/.maxon/`.
3. `release freeze-seed` has that compiler build `maxon-bin/` for each native target (another system's is cross-built) under its final
   name, and packs each with the `runtime/` and `stdlib/` of `HEAD` and `SHA256SUMS`. It refuses a compiler older than a source under
   `maxon-bin/`, `stdlib/` or `runtime/`, and an uncommitted change under them, because the tag is cut at `HEAD`.
4. `release publish-seed` makes every check, then pushes the tag `seed-<date>-<first 12 of HEAD>`, creates the pre-release, uploads the
   archives and `SHA256SUMS` last, and writes `tools/scripts/seed-tag`, which the caller commits. A publication that stopped part of the
   way is run again.

The first step that fails ends the renewal. `--dry-run` does the first three, makes the checks of the fourth and sends nothing.

Continuous integration proves each platform's new seed: every gate holds the host's seed to reproducing itself. Old seeds stay published,
because every `seed-*` release is pinned by some commit, and bisecting and a benchmark's control arm build from them.

## Where to read more

The compiler's own documents are in the repository: `docs/COMPILER.md` (the pipeline, the IR, the packages, the build cache, the gate and
its tests), `docs/SUBSET.md` (the language the compiler implements), `docs/DIFFERENCES.md` (the language changes the compiler records),
and `docs/RELEASING.md` (how a release is built and published).
