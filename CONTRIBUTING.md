# Contributing to Maxon

Maxon is free and open source, dual-licensed under
[MIT](LICENSE-MIT) and [Apache-2.0](LICENSE-APACHE). It was written by AI, but it's built in
the open — and contributions are welcome, whether that's a fix to the compiler, a documentation
fix, a real program written in the language, or a bug report.

The project's guiding philosophy is **"*You* aren't going to write it."** The AI writes the code,
so the code has to answer for itself when anyone checks it. Maxon favors explicit, reviewable
code over clever or terse code — and that applies to contributions, in the compiler and standard
library as much as in the language itself.

## Ways to contribute

### Fix a bug

**We prefer a fix to a report.** Maxon is written by AI, and an AI coding agent pointed at this
repository can usually turn a failing program into a fix — so a pull request that fixes a bug is
worth far more than an issue describing it, and reaches everyone sooner. The repository carries
instructions for coding agents in `AGENTS.md` files — the root one, and one beside each tree with
rules of its own — plus the skills in `.claude/skills/`, so an agent opened in a checkout already
knows how to build, test and land a change. Claude Code reads `AGENTS.md` from version 2.1.277.

Found a miscompile, a crash, a confusing diagnostic, or a place where the docs and the compiler
disagree?

1. Add a case that reproduces it (see [Tests](#tests)) and watch it fail.
2. Fix it until that case — and the rest of the gate — passes.
3. Open a pull request. A bug fix needs no issue first.

### Report a bug you cannot fix

If you cannot fix it, [open an issue](https://github.com/maxon-lang/maxon/issues/new?template=bug_report.yml)
— an unfixed bug is still worth knowing about. A good report includes:

- A minimal `.maxon` program that reproduces the problem.
- What you expected to happen, and what actually happened (exact output or exit code).
- Your platform (Windows / Linux / macOS) and how you built the compiler.

The smaller the reproduction, the faster it can be fixed.

### Propose a feature or change

Ideas for the language, the standard library or the toolchain go in
[Ideas](https://github.com/maxon-lang/maxon/discussions/categories/ideas), not the issue
tracker. Search there first — if someone has already proposed it, upvote it and add your use
case in a comment. The most-upvoted ideas are the ones looked at first.

### Improve the compiler, the standard library or the runtime

The compiler (a native backend, with no LLVM), the standard library
([`stdlib/`](stdlib/)) and the language runtime ([`runtime/`](runtime/)) are all open. Patches that fix
bugs, improve diagnostics, or extend the standard library are welcome. `runtime/` is the code every
program needs before any of its own runs; its files are written under tighter rules than the rest of
the language — see the runtime section of [`docs/LANGUAGE_REFERENCE.md`](docs/LANGUAGE_REFERENCE.md).
A bug fix goes straight to a pull request. A new feature or a change of design starts in
[Ideas](https://github.com/maxon-lang/maxon/discussions/categories/ideas), so the approach can be
agreed before you invest the work.

### Improve the docs and examples

Documentation and examples are high-leverage contributions — a language built for *review*
lives or dies on how well it's explained. Typo fixes, clearer explanations, and new example
programs in [`examples/`](examples/) are all valuable. Examples should be real, compilable
`.maxon` files.

### Write something in Maxon

The most useful thing you can do is build something real. Writing actual programs surfaces the
rough edges no test suite will, and shapes where the language goes next. Share what you build,
and report what felt awkward, what was missing, and what worked.

## The plan

One project board holds the project's plans: **[Maxon Plan](https://github.com/orgs/maxon-lang/projects/4)**.
An idea starts in [Ideas](https://github.com/maxon-lang/maxon/discussions/categories/ideas); one taken up
becomes an issue on the Plan with one of four statuses:

- **`Backlog`**: proposed and not yet decided — features, and design questions still open to discussion.
  It has no priority.
- **`Ready`**: decided and free to take. The issue carries the label `accepted` and a priority; comment on
  it before you start.
- **`In progress`**: somebody is on it, assigned to whoever took it.
- **`Done`**: finished.

An issue is accepted when it moves from `Backlog` to `Ready` with the label `accepted` — a design ruled, a
feature committed to, or a bug confirmed.

On the Plan:

- **A design is an issue labelled `design`.** Its body states the problem and the ruling that binds.
  The full design and its current state — which stages have landed — are its page on the
  [wiki](https://github.com/maxon-lang/maxon/wiki), `Design-<slug>`, and the two link to each other.
  **Every `design` issue on the Plan outside `Backlog` (labelled `accepted`) binds every change as a
  specification does**, open or closed: a pull request that contradicts one starts as a comment on that
  issue. A proposed `design` issue in `Backlog` binds nothing yet. A ruling replaced by a later one is
  closed as not planned, linked to its replacement, and taken off the Plan.
- **A large feature is an issue of type `Feature`, and its stages are its sub-issues.** What a stage waits on is in its
  "Blocked by" list. A sprint is a week, in the `Sprint` field, and takes stages, never a whole feature.
- **A release is a milestone.** What is in the next milestone is what that release is planned to carry.

To list the rulings (leaving out proposals, and rulings that a later one replaced):

```sh
gh issue list --repo maxon-lang/maxon --state all --limit 1000 --search 'label:design label:accepted -reason:"not planned"'
```

## Building from source

Maxon is written in Maxon, so building it needs a Maxon compiler. There is no second implementation
in this repo to fall back on — a frozen seed compiler, pinned in the repository, is what seeds a build. No binary is committed.

A clone builds with a release installed and nothing else (the one that `tools/scripts/release-tag` names, which CI installs):

```sh
git clone -c core.longpaths=true https://github.com/maxon-lang/maxon.git
cd maxon
maxon run build                             # builds maxon-bin/.maxon/maxon (maxon.exe on Windows)
```

The installed `maxon` compiles none of the tree. `maxon run build` (the root's `maxon.maxtasks`) starts the repository's launcher,
`tools\gate.ps1 build --local` on Windows (Windows PowerShell, by its path under the Windows directory) and `tools/gate.sh build --local`
on Linux and macOS, which in a fresh clone downloads the pinned seed from its public release and builds the compiler through it. The task shows the
launcher's output as it runs and exits with its code. Beyond the release and the clone it needs only the system's own tools:
Windows PowerShell on Windows, and `sh`, `bash`, `curl`, `tar` and `gzip` on Linux and macOS. No `gh`, no sign-in and no Git
Bash. The seed is published for x64 Windows, x64 and arm64 Linux, and arm64 macOS.
CI's job `fresh-clone` checks this flow on every native target.
Once a compiler is built there, `maxon run build` has it build the next one where it can, and starts from the seed where it cannot.

### Prerequisites

For the gate's other commands and the repository's scripts:

- Git (on Windows, **Git for Windows**, which includes Git Bash)
- Node.js 22+, only if you are building the VS Code extension, and for the gate's step `driver tasks`, which packages and
  installs it
- Node.js 22.12+, only if you are building the website (`website/` — Astro 7's minimum)
- OpenSSL 1.1.1 or later, for the suite's `specs/tls-interop.md` cases, which handshake with a live
  `openssl`. Git for Windows includes one and Linux distributions install one. macOS ships LibreSSL, which
  lacks the options they use: install `openssl@3` with Homebrew and set `MAXON_OPENSSL` to its `openssl`
  (`tools/scripts/openssl-for-interop.sh` prints the path CI uses).

> Every command of the repository is a command of the gate, a Maxon program in `tools/gate/`: `.\tools\gate.ps1 <command>` in PowerShell
> on Windows and `./tools/gate.sh <command>` on Linux and macOS. The scripts that call it (`tools/gate.ps1 build`, `tools/gate.ps1 check`, `tools/gate.sh check`, ...)
> only name a command, so every host runs the same steps. On Windows, `tools/seed.ps1` (`tools/seed.sh` on Linux and macOS) and the `tools/scripts/*.sh` it runs need the
> `bash` of Git for Windows, not WSL's.

### Build and test

`tools/gate.ps1` runs `tools/scripts/fetch-seed.ps1 -IfStale` and `tools/gate.sh` runs `tools/scripts/fetch-seed.sh --if-stale` on every
start, downloading the `seed-*` pre-release pinned by `tools/scripts/seed-tag` from its public URL into `.bootstrap/maxon` (`.exe` on
Windows) alongside its `<seed>.tag` (`<tag> <target>`) record whenever the slot is absent or stale, then build `tools/gate/` with it
and run the command. Only the binary and its `.tag` record
are placed: the compiler resolves `stdlib/` and its sibling `runtime/` by walking up from its own executable, and released
ones left beside it would be compiled in place of this tree's. `tools/scripts/fetch-seed.sh` refuses a non-host target without
`--output=PATH`, and build-only scripts (`tools/scripts/build-from-seed.sh`, `tools/scripts/cross-target-gate.sh`) refuse a missing,
unrecorded or mismatched seed naming the pinned tag and target, the recorded one or `none`, and `tools/scripts/fetch-seed.sh`.

```powershell
.\tools\gate.ps1 build                      # through the seed: the seed builds C1, C1 builds maxon-bin/ into maxon-bin\.maxon\maxon.exe
.\tools\gate.ps1 check                      # the gate: generators, selftest, fmt, corpus, spec tests, fuzz
```

```bash
./tools/gate.sh build                  # maxon-bin/.maxon/maxon
./tools/gate.sh check                       # the gate on Linux and macOS
```

The gate is the one list of steps (`docs/COMPILER.md`, "Tests"); a step is added or changed there, never in a script. Before a
commit, `.\tools\gate.ps1 check` (`./tools/gate.sh check`) passes. `.\tools\gate.ps1 generate` runs the generators of `tools/gen/`, and the files they write
(`*_gen.*`) are never edited by hand: the table or grammar they come from is.

⛔ **Run a compiler that lives INSIDE this checkout — never one installed on your PATH.** The
compiler finds `stdlib/` and `runtime/` by walking up from its own executable, so an installed `maxon`
compiles this repository's sources against the RELEASE's standard library and runtime. It
succeeds and exits 0, having built a compiler from a library that is not this tree's.

Run a program with the freshly built compiler:

```bash
maxon-bin/.maxon/maxon execute examples/basic.maxon
```

`execute` compiles the program, runs it, forwarding its streams and its exit code; the tail of the command line is the
program's own. To produce a binary you can keep, build it instead:

```bash
maxon-bin/.maxon/maxon build examples/basic.maxon
./examples/basic.exe      # ./examples/basic on macOS and Linux
```

The Maxon generator in `tools/gen/unicode` builds the Unicode General Category tables for the runtime and
interpreter from `runtime/ucd/DerivedGeneralCategory.txt` and `runtime/unicode.tsv`. After editing the data or
the generator, run `./tools/gate.sh generate` or `.\tools\gate.ps1 generate`. Keep `UCD_SUPP_COUNT` in
`stdlib/text/generalcategory/unicodeCategory.maxon` equal to the generated `strUcdSuppEntryCount`.

See [docs/CLI_REFERENCE.md](docs/CLI_REFERENCE.md) for every command and flag, [docs/COMPILER.md](docs/COMPILER.md) for how the
compiler is built and gated, and [docs/RELEASING.md](docs/RELEASING.md) for how a release is built and published.

### Landing a change

A change reaches `main` with `.\tools\gate.ps1 land` (`./tools/gate.sh land`), run in the worktree of your branch with the work committed.
It rebases the branch onto `origin/main`, runs the focused gate on the rebased branch (the compiler through C1, the layout, the
change's own cases and the steps the changed paths call for) and pushes fast-forward only: origin refuses the push when `main`
moved, which is what makes agents on several machines land one at a time, and the next round rebases over the new `main` and
runs the focused gate again when `main` gained more than rows of the self compile times. Never push to `main` around it; the procedure is `.claude/skills/land`. CI runs the full gate on every push,
and a break that only it shows is fixed forward.

## Tests

Maxon's tests are of four kinds, all run by the gate:

- **Tests of a part of the compiler** — `test 'name'` declarations in the `.maxtest` files beside its module, run with
  `maxon test maxon-bin/<module>` (all of them by `maxon selftest`).
- **The corpus** under [`tests/`](tests/) — whole programs (`tests/run/`), diagnostics (`tests/errors/`, with
  one `// expect-error: CODE [at L:C] [containing text]` per reported error), programs that must only compile (`tests/check/`),
  claims about the optimized IR (`tests/ir/`) and multi-module projects (`tests/modules/`). When the same code and position
  could mean another error, use `containing` to pin the part of the message that distinguishes them.
- **Spec tests** in [`specs/`](specs/) — each language feature's documentation and its executable cases together (see
  [`docs/SPECS.md`](docs/SPECS.md) for the format). `maxon spec-test` runs them, and the count that passes may only go up.
- **Fuzz** — `maxon fuzz`.

When you change behaviour, add the case that covers it (a test is added when a bug would otherwise come back, or nothing in the
corpus covers a feature) and make sure `.\tools\gate.ps1 check` passes before opening a pull request.

## Pull requests

- A bug fix needs no issue first. A new feature or a change of design starts in
  [Ideas](https://github.com/maxon-lang/maxon/discussions/categories/ideas), so the design can be
  agreed on.
- Keep each pull request focused on one logical change.
- Make sure the compiler builds cleanly and `.\tools\gate.ps1 check` (`./tools/gate.sh check`) passes.
- Format Maxon source with `maxon fmt` and match the style of the surrounding code. Maxon favors
  explicit, readable code — no implicit coercions, no silent failures, meaningful error
  messages.

## License

By contributing, you agree that your contributions are dual-licensed under
[MIT](LICENSE-MIT) and [Apache-2.0](LICENSE-APACHE), the same terms as the project, without any
additional terms or conditions.
