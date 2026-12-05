---
title: Compiler Development
description: How the compiler is built from a seed, the gate that every change passes, how a change lands with gate land and the landing lock, and how the seed is frozen and renewed.
sidebar:
  order: 10
---

The compiler is written in Maxon, and nothing else in the repository compiles Maxon, so every build starts from a **seed**: a compiler
that was built from the sources and published. This page is for the person who changes the compiler or the standard library. The rest
of the documentation is for the person who uses it, and [Contributing](/docs/contributing/) says how to take part.

## The seed

The seed is a `seed-*` pre-release named by `tools/scripts/seed-tag`. `tools/scripts/fetch-seed.sh` downloads the one for the host, checks the
archive against the release's `SHA256SUMS`, places the binary alone at `.bootstrap/maxon` (`maxon.exe` on Windows) alongside
`<seed>.tag` holding `<tag> <target>`, and refuses a non-host target without `--output=PATH`; `tools/scripts/fetch-seed.sh --print-record`
prints the slot's recorded `<tag> <target>` (or `none`) without fetching. `tools/gate.ps1` and `tools/gate.sh` run
`tools/scripts/fetch-seed.sh --if-stale` on every start so absent or stale seeds are replaced, and when building `tools/gate/` fails report
`build tools/gate failed (exit N, seed TAG TARGET)` (or `seed none`). Build-only scripts (`tools/scripts/build-from-seed.sh`,
`tools/scripts/cross-target-gate.sh`) refuse a missing, unrecorded or mismatched seed naming the pinned tag and target, the recorded one
or `none`, and `tools/scripts/fetch-seed.sh`. Fetching needs the [GitHub CLI](https://cli.github.com/), signed in. Only the binary and its
`.tag` record are placed: the compiler finds `stdlib/` and `runtime/` by walking up from its own executable, and a released library
left beside the seed would be compiled in place of the checkout's own.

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
.\tools\gate.ps1 check            # the same gate on Windows
```

`build` has the seed build C1, and C1 build `maxon-bin/`, so the result carries the code generator of the sources as they are. Run
a compiler that lives inside the checkout, never one installed on your PATH, which would compile this tree's sources against the
release's library.

The gate (`check`) builds that compiler, runs the generators and fails if a generated file changed, and then has the compiler run its own
tests (`selftest`), check the runtime and itself, check the formatting of every Maxon source and every Maxon code block of the documents,
compile every sample of the documentation, run the corpus of whole programs and diagnostics for each target (the Linux corpus under WSL on
Windows), run every spec test (failing when one that `specs/passed.txt` lists does not pass), and fuzz. It ends by proving that the
compiler reproduces itself: the seed builds C1, C1 builds C2, and C2 builds a C3 that is byte for byte C2. Before a commit, the gate
passes.

Files named `*_gen.*` are written by the generators of `tools/gen/` from a table or the grammar, and are never edited by hand: the table,
`Maxon.g4` or a `.tsv` they come from is.

## Landing a change

A change reaches `main` with `gate land`, run in the worktree of its branch with the work committed.

```bash
./tools/gate.sh land         # .\tools\gate.ps1 land on Windows
```

It runs the focused gate on the branch, rebases onto `origin/main`, and repeats as much of the gate as what `main` gained calls for.
Then it takes the **landing lock**, the branch `land-lock` of the origin, whose commit says which machine and branch holds it and when,
so that agents on several machines push one at a time. It pushes fast-forward only, and the last round holds the lock through its checks.
Nothing pushes to `main` around it. There is no landing workflow and no bootstrap chain: a tree that the pinned seed cannot build waits for a
renewed seed. Continuous integration runs the full gate on every push to `main`, on Linux, macOS and Windows, and natively on arm64
Linux.

The focused gate is not a list of steps of its own: each step of the full gate has a rule that says which changed paths call for it. A change
to `maxon-bin/backend/` adds the debug-info step and the benchmarks' compile for every target, a change to `stdlib/` adds the
library's compile for each target, and a change to `tools/gen/` or to a generator's input adds the generators. After a landing that changes
`maxon-bin/` or `runtime/`, `gate selftime` adds a row to `docs/self-compile-times.md`, and the landing says `WATCH` when the compile of
the compiler is more than 3% slower than the median of the machine's last five rows.

## Renewing the seed

The seed is renewed only when `maxon-bin/` or `runtime/` is to use a language feature that the seed does not compile. Land the feature
written without using it, renew the seed, and commit the new pin on its own. `.\tools\seed.ps1` is the freeze and the publish in one command,
run on x64 Windows with Git for Windows' `bash` and an authenticated `gh`:

1. `gate chain` proves that the seed that builds the tree reproduces itself.
2. `gate build` builds the compiler at `maxon-bin/.maxon/`.
3. `tools/scripts/freeze-seed.sh` has that compiler build `maxon-bin/` for each native target (Linux's and macOS's are cross-built on Windows)
   under its final name, and packages each as a release archive with `SHA256SUMS`. It refuses a compiler older than a source under
   `maxon-bin/`, `stdlib/` or `runtime/`, and an uncommitted change under them, because the tag is cut at `HEAD`.
4. `tools/scripts/publish-seed.sh` pushes the tag `seed-<date>-<first 12 of HEAD>`, creates the pre-release, uploads the archives, and writes
   `tools/scripts/seed-tag`, which the caller commits.

Continuous integration proves each platform's new seed: every gate holds the host's seed to reproducing itself. Old seeds stay published,
because every `seed-*` release is pinned by some commit, and bisecting and a benchmark's control arm build from them.

## Where to read more

The compiler's own documents are in the repository: `docs/COMPILER.md` (the pipeline, the IR, the packages, the build cache, the gate and
its tests), `docs/SUBSET.md` (the language the compiler implements), `docs/DIFFERENCES.md` (every difference from the previous compiler),
and `docs/RELEASING.md` (how a release is built and published).
