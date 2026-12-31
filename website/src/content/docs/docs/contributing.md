---
title: Contributing
description: How to contribute to Maxon — fix bugs, improve the compiler and standard library, write docs and examples, or build something real in the language.
sidebar:
  order: 7
---

Maxon is free and open source, dual-licensed under MIT and Apache-2.0. It was written by AI,
but it's built in the open — and contributions are welcome, whether that's a fix to the
compiler, a documentation fix, a real program written in the language, or a bug report.

Everything lives in one repository:
[github.com/maxon-lang/maxon](https://github.com/maxon-lang/maxon).

## Ways to contribute

### Fix a bug

**We prefer a fix to a report.** Maxon is written by AI, and an AI coding agent pointed at the
repository can usually turn a failing program into a fix — so a pull request that fixes a bug
is worth far more than an issue describing it, and reaches everyone sooner. The repository
carries instructions for coding agents in `AGENTS.md` files — the root one, and one beside each
tree with rules of its own — plus the skills in `.claude/skills/`, so an agent opened in a
checkout already knows how to build, test and land a change. Claude Code reads `AGENTS.md` from
version 2.1.277.

Found a miscompile, a crash, a confusing diagnostic, or a place where the docs and the
compiler disagree?

1. Add a spec case that reproduces it (see [Tests](#tests)) and watch it fail.
2. Fix it until that case — and the rest of the suite — passes.
3. Open a pull request. A bug fix needs no issue first.

### Report a bug you cannot fix

If you cannot fix it, open an issue on the
[issue tracker](https://github.com/maxon-lang/maxon/issues/new?template=bug_report.yml) — an
unfixed bug is still worth knowing about. A good report includes:

- A minimal `.maxon` program that reproduces the problem.
- What you expected to happen, and what actually happened (exact output or error code).
- Your platform (Windows / Linux / macOS) and how you built the compiler.

The smaller the reproduction, the faster it can be fixed — Maxon's whole philosophy is that
code should be easy to read, and that applies to bug reports too.

### Propose a feature or change

Ideas for the language, the standard library or the toolchain go in
[Ideas](https://github.com/maxon-lang/maxon/discussions/categories/ideas), not the issue
tracker. Search there first — if someone has already proposed it, upvote it and add your use
case in a comment. The most-upvoted ideas are the ones looked at first.

### Improve the compiler or standard library

The compiler (written in Maxon, with its from-scratch native backends), the runtime and the standard
library are all open. Patches that fix bugs, improve diagnostics, or extend the standard library are
welcome. A bug fix goes straight to a pull request. A new feature or a change of design starts in
[Ideas](https://github.com/maxon-lang/maxon/discussions/categories/ideas), so the approach can be
agreed before you invest the work. [Compiler Development](/docs/cli/compiler-development/) explains
the seed, the gate and how a change lands.

The standard library holds what needs the compiler or the runtime. Library behaviour that follows a standard is
stated by a [Canra](https://canra.dev) spec, whose test vectors the library runs: search there before you propose a
module. A fix that a program in another language would need too adds its test vector to the pull request, and its
commit message says so in a `Canra:` line. Advice that helps any implementation, on security and performance above all,
is welcome as a suggestion on the spec's page; report a flaw that can be exploited
[privately](https://github.com/maxon-lang/maxon/security/advisories/new) first. [`maxon-bin/AGENTS.md`](https://github.com/maxon-lang/maxon/blob/main/maxon-bin/AGENTS.md)
has the rule.

### Improve the docs and examples

Documentation and examples are some of the highest-leverage contributions, because a language
built for *review* lives or dies on how well it's explained. Typo fixes, clearer
explanations, and new [example programs](/examples/) are all valuable. Examples should be real,
compilable `.maxon` files.

### Write something in Maxon

The most useful thing you can do is build something real. Writing actual programs surfaces the
rough edges no test suite will, and shapes where the language goes next. Share what you build —
report what felt awkward, what was missing, and what worked.

## The plan

One project board holds the project's plans: **[Maxon Plan](https://github.com/orgs/maxon-lang/projects/4)**.
An idea starts in [Ideas](https://github.com/maxon-lang/maxon/discussions/categories/ideas), and one taken
up becomes an issue on the Plan with one of four statuses:

- **`Backlog`**: proposed and not yet decided — features, and design questions still open to discussion.
  It has no priority.
- **`Ready`**: decided, and free to take while nobody is assigned. The issue carries the label `accepted`
  and a priority; comment on it before you start.
- **`In progress`**: somebody is on it.
- **`Done`**: finished.

An idea is accepted by moving from `Backlog` to `Ready` with the label `accepted`. A design is an issue
labelled `design`: every `design` issue on the Plan outside `Backlog` (labelled `accepted`) binds every
change as a specification does, and a pull request that contradicts one starts as a comment on that issue;
a proposed design in `Backlog` binds nothing yet. A release is a milestone.

To list the rulings (leaving out proposals, and rulings that a later one replaced):

```bash
gh issue list --repo maxon-lang/maxon --state all --limit 1000 --search 'label:design label:accepted -reason:"not planned"'
```

## Building from source

Maxon is written in Maxon, so building it needs a Maxon compiler as a seed: a frozen compiler,
published as a `seed-*` pre-release and pinned by `tools/scripts/seed-tag`. No binary is committed. With the
[latest release installed](/docs/getting-started/installation/), a clone builds in two steps:

```bash
git clone -c core.longpaths=true https://github.com/maxon-lang/maxon.git
cd maxon
maxon run build                               # builds maxon-bin/.maxon/maxon (maxon.exe on Windows)
```

The installed `maxon` compiles none of the tree: `maxon run build` starts the repository's launcher, which downloads
the pinned seed from its public release and builds the compiler through it. The task shows the launcher's output as it
runs. It needs only the system's own tools besides: Windows PowerShell on Windows, and `sh`, `bash`, `curl`, `tar`
and `gzip` on Linux and macOS. No `gh`, no sign-in and no Git Bash. The seed is published for x64 Windows, x64 and arm64 Linux, and
arm64 macOS. On Windows the checkout needs `core.longpaths=true`.

Every command of the repository is a command of the gate, a Maxon program in `tools/gate/`: `.\tools\gate.ps1 <command>`
in PowerShell on Windows and `./tools/gate.sh <command>` on Linux and macOS. Its other commands start the repository's
shell scripts, which on Windows need Git for Windows, whose Git Bash runs them. Node.js 22 or later is needed to build
the VS Code extension, and 22.12 or later to build the website.

```bash
./tools/gate.sh build                    # through the seed: the seed builds C1, and C1 builds maxon-bin/.maxon/maxon
./tools/gate.sh check                         # the gate: generators, selftest, fmt, corpus, spec tests, fuzz
```

```powershell
.\tools\gate.ps1 build                        # maxon-bin\.maxon\maxon.exe
.\tools\gate.ps1 check                        # the gate on Windows
```

Run a compiler that lives inside the checkout, never an installed one: the compiler finds `stdlib/` and
`runtime/` by walking up from its own executable, so an installed `maxon` compiles this repository's
sources against the release's library. Run a program with the freshly built compiler:

```bash
maxon-bin/.maxon/maxon execute examples/basic.maxon
```

Files named `*_gen.*` are written by the generators of `tools/gen/`; edit the table or the grammar they come
from and run `.\tools\gate.ps1 generate`. See [Compiler Development](/docs/cli/compiler-development/) for the
seed and the gate in full.

### Landing a change

A change reaches `main` with `gate land` (`.\tools\gate.ps1 land`, `./tools/gate.sh land`), run in the worktree of
your branch with the work committed. It rebases the branch onto `origin/main`, runs the focused gate on the rebased
branch and pushes fast-forward only: origin refuses the push when `main` moved, which is what makes agents on several
machines land one at a time, and the next round rebases over the new `main` and repeats as much of the gate as what
`main` gained calls for. Never push to `main` around it. A pull request from a fork needs none of this: open it,
and a maintainer lands it.

### Tests

Maxon's tests are of four kinds, all run by the gate:

- **Tests of a part of the compiler**: `test 'name'` declarations in the `.maxtest` files beside its
  module, run with `maxon test maxon-bin/<module>`, a module below `dev/` with `maxon-dev test`, and all of
  them with `maxon test maxon-bin` and `maxon-dev test maxon-bin --program=dev`.
- **The corpus** under `tests/`: whole programs, diagnostics (with `// expect-error: CODE`), programs
  that must only compile, claims about the optimized IR, and multi-module projects.
- **Spec tests** in `specs/`: each language feature's documentation and its executable cases together.
  `maxon-dev spec-test` runs them, and the count that passes may only go up; with `--sanitize` each program that passes runs again
  with the [sanitizer](/docs/cli/#the-sanitizer)'s checks, as the gate runs them.
- **Fuzz**: `maxon-dev fuzz`.

Add a test when a bug would otherwise come back, or nothing in the corpus covers a feature, and make
sure `.\tools\gate.ps1 check` (`./tools/gate.sh check`) passes before you open a pull request.

## Pull requests

- A bug fix needs no issue first. A new feature or a change of design starts in
  [Ideas](https://github.com/maxon-lang/maxon/discussions/categories/ideas), so the design can
  be agreed on.
- Keep changes focused: one logical change per pull request.
- Make sure the compiler builds cleanly and `.\tools\gate.ps1 check` (`./tools/gate.sh check`) passes.
- Format Maxon source with `maxon fmt`, run `maxon lint` on what you changed (the gate lints every tree), and match the style of
  the surrounding code. Maxon favors explicit, readable code over clever or terse code, in the compiler as much as in the
  language.

By contributing, you agree that your contributions are dual-licensed under MIT and Apache-2.0,
the same terms as the project.
