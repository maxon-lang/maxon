# Releasing Maxon

Cutting a release means producing four tested compilers and the package manifests that point at
them — then publishing the lot under one version.

Almost all of it is automated. This document exists for the parts that are not.

---

## ⛔ Maxon compiles Maxon, so every build needs a seed — and the seed is pinned

There is no second implementation. Every machine that builds the compiler needs a compiler first, and
the one it takes is **the seed: the `seed-*` pre-release named by [`tools/scripts/seed-tag`](../tools/scripts/seed-tag)**,
for its own target. `tools/scripts/fetch-seed.sh` downloads it from the release's public URL with `curl` (no sign-in and no
`gh`; `MAXON_DOWNLOAD_BASE` names another base laid out as `<base>/<tag>/<asset>`; a 5xx answer or a cut connection is retried with a growing wait, and a 404 fails at once, naming the URL), checks the archive against the release's
`SHA256SUMS`, unpacks it with no tool a host may lack (on Windows, Windows' own `tar.exe`; see "Platform-specific
facts that have bitten") and renames the compiler, its `<tag> <target>` record and the `runtime/` and `stdlib/` the archive carries
into place as one directory, `.bootstrap/lib-<tag>-<target>/` (docs/COMPILER.md, "Use"). Each seed archive holds, for one target, the compiler and, beside it,
the `runtime/` and `stdlib/` of the commit `release freeze-seed` froze, laid out as a release archive is. Where `bin/gate`
cannot prepare itself, as where there is none or the seed is not installed whole, `tools/gate.sh` calls
`tools/scripts/fetch-seed.sh --if-stale`, and `tools/gate.ps1` its PowerShell twin for the x64 Windows seed,
`tools/scripts/fetch-seed.ps1 -IfStale`, which fetch a seed that is not installed whole. CI and `release.yml` start there. No compiler binary
is committed.

The compiler is built to `maxon-bin/.maxon/maxon` (`maxon.exe` on Windows): `.\tools\gate.ps1 build` (`./tools/gate.sh build`) has
the seed build `tools/gate/` and the intermediate compiler `C1` against the `runtime/` and `stdlib/` of its own release (the copy
in `.bootstrap/lib-<tag>-<target>/`), and `C1` build `maxon-bin/` against the tree's, so the result carries today's code
generator and runtime even where the seed's are older. The tree's `runtime/` and `stdlib/` are compiled only by `C1` and the
compilers after it, so they may use a new row, intrinsic or language form in the commit that adds it; `maxon-bin/` may use a
library API only once a seed's library has it, and where the seed's library and the tree's differ in something it uses it writes
both spellings, the seed's under `#if bootstrap(true)` and the tree's under `#else`, which the commit of the new pin
trims to the tree's (a build by a seed is given `--bootstrap`). `release.yml` runs `./tools/gate.sh build` on every release target.
Scripts and workflows that name `maxon-bin/.maxon/maxon` find it there.

⭐ **The seed is frozen, not rolling.** A release does not change it: the seed changes when a commit moves
`tools/scripts/seed-tag`, so a commit and the compiler that builds it travel together, and a published release can
be deleted or superseded without breaking the build of any commit. A seed pre-release is never the
`releases/latest`, which the installers and `maxon upgrade` follow.

⛔ **A seed tag is never moved and its assets are never replaced.** The pin means exactly the bytes that were
frozen; a different compiler is a different `seed-*` tag. `fetch-seed.sh` refuses an archive that does not
match the release's `SHA256SUMS`.

### Renewing the seed — `tools/seed.ps1` and `tools/seed.sh`

The seed is renewed only when `maxon-bin/`, `tools/gate/`, `tools/gen/`, `tools/sitesync/`, `tools/ci/` or `tools/release/` is to use a language feature the seed does not compile
or a library API its release's library does not have (`maxon-bin/AGENTS.md`, "Building and testing"): land the feature written
without using it, then renew, and commit the new pin as that section says. `runtime/` and `stdlib/` never wait for a renewal. `.\tools\seed.ps1` on Windows and `./tools/seed.sh` on Linux and macOS start `gate seed [--date=YYYY-MM-DD] [--dry-run]`
(`tools/gate/seed/`), the freeze and the publish in one command. The publication needs a `gh` that may write to the repository. Its
four steps, of which the first that fails ends it with its exit code:

1. `gate chain` proves that the seed that builds the tree reproduces itself (the seed builds C1 against its release's library,
   C1 builds C2 against the tree's, C2 builds a C3 identical to it);
2. `gate build` builds the compiler at `maxon-bin/.maxon/`, which the renewal removes first, so that it is written after every
   source;
3. `release freeze-seed [--date=YYYY-MM-DD]` (`tools/release/`, which the seed builds) has that compiler build `maxon-bin/` for
   each native target (another system's is cross-built) under its final name, and packs each as the seed's archive, the compiler
   with the `runtime/` and `stdlib/` of HEAD beside it, into `temp/seed/dist/` with `SHA256SUMS` and the pre-release's notes. The
   tag is `seed-<date>-<first 12 of HEAD>`, the date being today's in UTC where none is given. It refuses a compiler older than a
   source under `maxon-bin/`, `stdlib/` or `runtime/`, and an uncommitted change under them (prose aside), because the tag is cut
   at `HEAD`;
4. `release publish-seed [--dry-run]` makes every check before it writes anything: the files of the freeze, `SHA256SUMS`
   giving each archive its digest and listing nothing else, `gate settled`, HEAD being the frozen commit, write access, the tag
   being at no other commit here or on `origin`, and no published release of the tag. It then tags HEAD (keeping a tag that is
   there), pushes the tag, has GitHub confirm that it holds it, creates the pre-release and uploads the archives. It reads the
   release once more and goes on only where GitHub holds every archive with the digest that `SHA256SUMS` gave it when it was
   checked; then it uploads `SHA256SUMS`, without which a release is no seed, as the text that was checked, and writes
   `tools/scripts/seed-tag`, which the caller commits. A second freeze in the checkout while the archives upload therefore
   publishes and pins nothing.

The machine's lock is held for the first three steps and not for the publication. A publication that stopped part of the way is
run again: its unfinished pre-release, one with no `SHA256SUMS`, is deleted and made again, unless the `tools/scripts/seed-tag`
of the release repository's `main`, read through `gh`, names its tag. Right before each deletion the publication reads that
pin again, and the release by its id, and deletes only what is still an unfinished pre-release of the tag; where either cannot
be read, it deletes nothing. `--dry-run` freezes as a renewal does, then makes the publication's checks, says what it would
do and sends nothing: no tag, no push, no write to GitHub and no pin.

Publishing a seed deploys nothing and starts no workflow: none starts at the event `release`, which a pre-release is too, or at
the push of a seed's tag, and `bin/ci workflows` refuses one that does (`docs/COMPILER.md`, "Continuous integration").

CI proves each platform's new seed: every gate whose parts include `main` holds the host's seed to reproducing itself.
Old seeds stay published, because every `seed-*` release is pinned by some commit, and bisecting and a benchmark's control
arm build from them.

---

## Landing a change — `gate land`

Development changes reach `main` through `.\tools\gate.ps1 land` (`./tools/gate.sh land` on Linux and macOS), run in the worktree of the
branch with its work committed; the `land` skill (`.claude/skills/land`) is the procedure. It rebases onto `origin/main`,
runs the focused gate on the rebased branch and pushes fast-forward only: origin refuses the push when `main` moved, so that
agents on several machines land one at a time, and the next round rebases over the new `main` and, when it gained more than
rows of the self compile times, runs the focused gate again. The maintainer's merge of the shipped tag in step 5
preserves the tag's ancestry. There is no landing workflow, no landing App and no bootstrap chain: a tree the pinned seed
cannot build waits for a renewed seed, as above.

CI (`ci.yml`, described in `docs/COMPILER.md`, "Continuous integration") runs the full gate
(`.\tools\gate.ps1 check`, `./tools/gate.sh check`). A release pauses main's CI lanes while development continues
through the focused gate in `gate land`. `gate selftime --follow`, on one
machine set aside for it, times the newest commit on `main` each time it is free and adds its row to
`docs/self-compile-times.md`.

---

## The version lives in the binary

Nothing writes the version down. The gate's builds of the compiler (`gate selfargs`) derive it from git and pass it as
`--define`, the way go's `-ldflags -X` does — a tag `vX.Y.Z` or a branch `release/X.Y.Z` gives the number, and anything else
is `dev`. The arguments also carry `--hash-env`; `release freeze-seed` and, for a target it cross-builds, `release package` ask
the gate for them, so every build of the compiler is made the same way.

What ships is whatever the **built compiler reports**:

```bash
./maxon-bin/.maxon/maxon version    # maxon 0.1.1 (a1b2c3d 2026-09-09) (x64-windows)
```

The shape is rustc's: the release number, then the commit and day it was built from. The last two are
what make a bug report about "0.1.1" answerable when there have been forty builds of 0.1.1.

`release package` names an archive by it (a cross-built one, which cannot be run here, by the version its build is
told), and `release publish` asks the compiler inside this host's archive in `dist/` and refuses a tag that
disagrees, or an archive of another version beside it. That is what keeps the archives and the Homebrew formula from
naming different releases — a binary built before a version bump reports the old one, and asking the artifact is
the only way to notice.

⇒ **Cut a `release/X.Y.Z` branch or tag `vX.Y.Z`, then rebuild (`.\tools\gate.ps1 build`, `./tools/gate.sh build`), then
package.** The number follows the ref, so there is no file to forget to edit — but packaging without the rebuild still publishes
whatever the binary already said.

`release.yml`'s **`guard` job refuses any other ref before a target is built** (`release ref`), because
the check that would otherwise catch it is late: a compiler built on `main` reports `dev` and is refused
by `release publish` only after four runners have each built it. A `release/X.Y.Z` branch
**builds but publishes nothing** — that is what rehearsing a release is — and only a
`vX.Y.Z` tag publishes, since a branch has no tag and could only invent a version.

The runtime is Maxon source (`runtime/`) loaded as a module of every program, so a change to it reaches the compiler and
the programs it builds in one build; nothing in a release needs a second self-compile.

---

## The release program

Every part of a release that a program does is a verb of `tools/release`, one Maxon program. A person builds it and
runs it at the repository's root:

```bash
./tools/gate.sh program tools/release      # .\tools\gate.ps1 program tools/release
bin/release help                           # bin\release.exe help
```

| Verb | Does | Run by |
|---|---|---|
| `ref <git ref>` | says whether a run at the ref publishes, and refuses a ref that is no release | `release.yml` |
| `fetch-vendor [target] [--force] [tool...]` | installs the pinned WebAssembly tools under `vendor/` | the gate, a person |
| `notes` | prints a release's entry of `RELEASE_NOTES.md`, or the commits since a tag | `release.yml`, a person |
| `extension` | says whether a release publishes the VS Code extension | `release.yml`, `vscode-extension.yml`, a person |
| `package` | packages one target into `dist/` | `release.yml`, a person |
| `probe-upgrade` | holds `maxon upgrade --dry-run` of the compiler about to ship to recognising a script install | `release.yml` |
| `collect <staged>` | gathers every package job's archives into `dist/` | `release.yml` |
| `publish <tag>` | creates the GitHub release | `release.yml`, a person |
| `dispatch <tag>` | starts the workflows that follow a release | `release.yml`, a person |
| `asset <tag> <name> <directory>` | downloads one asset of a published release | `homebrew.yml`, `install-script.yml` |
| `formula [<X.Y.Z>]` | writes the Homebrew formula | `homebrew.yml`, a person |
| `announce <X.Y.Z>` | writes the website's release material | a person |
| `preflight <X.Y.Z>` | asks before the tag what the release is asked at it | a person |
| `postflight <X.Y.Z>` | asks what a published release actually serves | a person |

`bin/release fetch-vendor` installs `wasmtime` and `wasm-tools` for the host. Name the tools to install just those,
including the optional `wasm-opt`. For example, `bin/release fetch-vendor arm64-macos wasm-opt` stages Binaryen
and its shared library for Apple silicon. The target, tool names and `--force` can appear in any order.
Use `--help` for the supported targets.

Each tool lives in `vendor/<tool>/` with its executable and a `.fetched` stamp recording the tool, version and target.
A matching stamp and executable let the next run reuse that installation. `--force` fetches a fresh copy.
The HTTP client allows ten minutes per exchange and retries transient failures up to five times.
The command verifies the archive's pinned SHA-256 and locates the executable before replacing the installed tool.
For a version change, download each target's artifact and compute its digest for `tools/release/vendor.maxon`.

A workflow builds it with the action `.github/actions/seed-tool`, as it builds `tools/ci`: **the pinned seed
compiles it, never a compiler of the commit being released.** `guard` runs it before any compiler of the tag
exists, and it judges the compiler that ships, which a compiler cannot do for itself. It therefore uses only what
the seed's release library has, and the gate builds it with the seed, so a change the seed cannot build is refused
before it reaches a tag.

⛔ **A tag at which `tools/release` does not build publishes nothing.** `guard` fails, every job that builds or
publishes needs it, and the retry is that of any failed release (4b). A `release/X.Y.Z` branch builds it in the
same job, so a rehearsal shows the break before there is a tag.

---

## The pipeline

Packaging and publishing are two verbs because they run in different places.

### `release package` — one target, on a machine of its own architecture

```bash
bin/release package                       # this host's target
bin/release package --target=arm64-linux  # cross-build another
```

It takes the built compiler (`maxon-bin/.maxon/maxon`), **runs the whole suite** with it (unless `--skip-tests`, which
`release.yml` passes: see below), stages `maxon` + `stdlib/` + `runtime/` + `examples/` + `docs/` (the agent rules and
every document they link, transitively) + both licences + `README.md` + a generated INSTALL.md, and archives the
result into `dist/`. `stdlib/`, `runtime/` and `examples/` are taken as `HEAD` holds them, so nothing git ignores
is shipped.

⛔ **`stdlib/` AND `runtime/` BOTH SHIP, AS SIBLINGS OF THE BINARY.** The compiler resolves `stdlib/` by
walking up from its own executable and reaches `runtime/` beside it, so an archive carrying one without
the other installs a compiler that cannot compile anything.

- ⛔ **A cross-built archive is not a tested one.** `--target=` cannot run the suite for a machine it
  is not, and says so on stderr; it leaves a `<archive>.untested` marker beside the archive, and
  `release publish` flags that archive in the release notes' asset list. Use it for a target you
  have no hardware for, never as a shortcut past a runner you do have.
- ⭐ **CI'S GREEN VERDICT ON THE TAGGED COMMIT IS THE PROOF THE SUITES PASSED.** `release.yml`'s `ci` job runs
  `bin/ci green` (`tools/ci`, built by the seed) on the tag's commit and fails the release unless CI's verdict on that exact sha, the
  commit status `ci/main-verdict` (`docs/COMPILER.md`, "Continuous integration"), is `success`; it waits (up to 75
  minutes) for a run still going and for a `pending` verdict, whose lanes that got no runner are being re-run, and a
  missing or red verdict fails with the commit named, as does an undecided one no re-run will follow (`error`: re-run
  the failed jobs or push again). The package jobs then run `release package --skip-tests`,
  which is why packaging takes about a minute and not ten to twenty-five. Run without `--skip-tests` it
  runs the suites, which is what a local run wants.
- ⛔ **Wait for green CI on the exact release tip before tagging.** Pushing the branch starts `ci.yml`.
  A commit CI never ran (for example a `main` commit a batched run skipped) has no verdict to find: dispatch
  a run with `gh workflow run ci.yml --ref <branch>` and tag when its verdict is green.

### `release publish` — once, anywhere, over what the package jobs left

`release.yml`'s `publish` job first runs `release collect staged`, which gathers every package job's archive and
`.untested` marker into `dist/`.

```bash
bin/release publish v0.1.0 --dry-run   # check and write everything, upload nothing
bin/release publish v0.1.0
```

It takes every archive in `dist/` and refuses unless they are one for each release target and nothing else, all of
the tag's version, which the compiler inside this host's own archive must report; refuses a version with no release
notes entry; writes `SHA256SUMS`; and creates the GitHub release with `gh release create --verify-tag`, so a tag that
GitHub does not hold is refused rather than made. It publishes to `maxon-lang/maxon`, and `release dispatch` starts
the workflows there, whatever repository the checkout's remotes name; a fork's run of `release.yml` builds, and
publishes nothing.

⭐ **The generated notes link to maxon.dev rather than copying it**: the release's announcement post,
the release notes page, and the installation page, then the asset list and a line about `SHA256SUMS`. The
release notes and the install instructions each live in one place, and notes published once cannot follow
the installation page as it changes. A `dist/NOTES-<X.Y.Z>.md` you wrote by hand for that version is used in their
place; where there is none, every publication writes them to `dist/NOTES.md` anew, a `--dry-run` included, so an edit to
that file is lost — they are a floor, not a template to fight. `release.yml` starts `website.yml` right after the release, so the links go
live within minutes. **A release published from a machine starts none of the workflows that follow a release**: run
`bin/release dispatch vX.Y.Z`, which starts each of them at the tag.

---

## Targets are rows of `tools/scripts/targets/targets.tsv`

Every target of the release matrix is one row of `tools/scripts/targets/targets.tsv`, and the scripts, the workflows and the
installers read their targets from it. It is TAB-separated with a header row, `-` marks an
empty cell, and a cell that holds several values is a comma list. Readers find a column by its header name.

| Column | Holds |
|---|---|
| `target` | `<cpu>-<os>`, as `--target=` spells it |
| `runner` | the GitHub runner that runs it natively, as `runs-on` of the workflows that matrix over its row. Every native row has a seed and runs `fresh-clone` in CI. `-` makes it a cross target, which the `native` selector of `ci targets` leaves out (`wasm32-wasi` is one: no GitHub runner is that target, and its executables run through the vendored wasmtime on every native one) |
| `executable` | the extension of its executables |
| `archive` | the extension of its release archive |
| `channels` | where a release ships it: `release`, `homebrew`, `install-sh`, `install-ps1`, `docker` |
| `docker` | its Docker platform architecture |
| `shell` | the login shell `install-script.yml` runs `install.sh` under |
| `roles` | the CI work the row's lane hosts, as a comma list of the roles below; a workflow tests one with `contains(format(',{0},', matrix.roles), ',<role>,')`, or selects the rows that hold it with `ci targets`' `roles=<role>` |
| `gate-main` | the parts of the gate that the lane's `gate-main` job of `ci.yml` runs, joined by `+`: `main`, and with it each part that has no job of its own (`main+fuzz`); `-` for a target with no gate job. The row with the role `cross-built-compiler` has the same cell |
| `gate-parts` | the other gate jobs of the lane's CI run, as a comma list, each job's parts joined by `+`: `fuzz,cross1,cross2,specs,run1,run2,wasm` is seven jobs, `fuzz+specs,cross1+cross2,run1+run2` is three (one that runs both `fuzz` and `specs`, one for the two halves of what is compiled and not run, and one for the two halves of the corpus), `-` is none. `ci.yml` makes one `gate-parts` job per item (`ci targets json --each part=gate-parts native roles=gate`) and passes it to `gate check --part=`; the row with the role `cross-built-compiler` has the same cell, and `ci.yml` makes its `cross-built-lanes` jobs the same way and passes each to `gate suites --part=` |
| `gate-cap` | the minutes that each gate job of the lane may take (`docs/COMPILER.md`, "Continuous integration"): `ci.yml` gives it to the job as its `timeout-minutes` and to its gate as `--cap-minutes=`. Every row with the role `gate` or `cross-built-compiler` has one, and `-` is for a target with no gate job |

The roles a row can hold:

| Role | Meaning |
|---|---|
| `gate` | `ci.yml` runs `gate check` on the lane's runner, from the lane's own seed: the job of its `gate-main` cell, and its `gate-parts` jobs |
| `host-only` | the lane's gate jobs pass `--host-only`, because its runner has no WSL distribution to run the Linux targets in |
| `services` | the lane's runner runs every `ci.yml` job that is no target's lane (`lanes`, `scripts`, `cross-built-compiler`, `verdict`). It is also the one host that runs the lanes of `maxon fuzz` whose `gate-hosts` is `services` (`tools/fuzzshards/lanes.tsv`), and the nightly fuzzing's jobs of the lanes whose `nightly-hosts` is `services` run on its runner. Exactly one native row has it (`ci targets list target native roles=services`), the gate reads it from the table too, and a workflow spells its runner as `runs-on: ` followed by the runner of that row |
| `vscode-suite` | the lane runs the VS Code extension suite after the gate of its job that runs the part `servers`: on the Node version `vscode-extension/.node-version` names, `npm test` in `vscode-extension/`, under `xvfb-run` on Linux, where `npm run package` then builds the `.vsix` as the publish does, with `MAXON_E2E_COMPILER` set to the compiler its gate built |
| `nightly-fuzz` | `nightly-fuzz.yml` fuzzes on the lane |
| `model-windows` | The Windows scheduler search runs on this one native target in the gate and nightly. The nightly takes the model target and runner from this row. |
| `cross-built-compiler` | CI and nightly fuzzing use a compiler cross-built for the target. Its CI jobs (its `gate-main` cell and each item of its `gate-parts` cell, `gate suites --part=`) run on the lane's runner. Exactly one row has it (`ci targets list target native roles=cross-built-compiler`), and the gate reads it from the table too |

Workflows build their matrices with `bin/ci targets json`, and read lists with `bin/ci targets list COLUMN` (`tools/ci`), which select rows by
`native`, `cross` or `COLUMN=VALUE`. `--columns A,B,...` emits only those columns, in that order. `--with NAME=A,B` crosses every
row with a list, and `--each NAME=COLUMN,...` crosses every row with the items of that row's comma-list cells in those columns,
in turn, none for `-`. The added dimensions follow the columns.

### Adding a target

1. Add its row. Its `roles`, `gate-main` and `gate-parts` put it in the CI gate, the nightly fuzz and the installer lanes, and no workflow names it.
2. This table is the release matrix only. The compiler's own targets are `maxon-bin/backend/targets.tsv`, from which
   `gate generate` writes the target model (`docs/COMPILER.md`, "Generated code"): what a target means — its backend,
   its runtime and its debugger — is compiler code, and a row here without it builds nothing.
3. Build, run the gate, and fix what it names: `tools/release/vendor.maxon` needs a URL and a
   hash for every tool on every native target.

The installers take the new target from the release itself, whose `SHA256SUMS` lists its archive.

---

## Platform-specific facts that have bitten

- ⛔ **On macOS, build the binary AS `maxon` and never rename it afterwards.** `MachOWriter` bakes the
  output filename into the ad-hoc code-signature identifier. Measured: two otherwise byte-identical
  self-compiles differ in exactly one byte when written as `stage2` and `stage3`, so a post-build
  rename leaves a signature naming a file that no longer exists.
- ⛔ **The executable bit has to be put into the archive where the filesystem cannot carry one.** `tar`
  records the mode it finds on disk, and Windows has no POSIX mode to find — `chmod +x` in Git Bash
  changes nothing a native `tar` can see. Symptom when this lapses: `bash: ./maxon: Permission denied`
  on Linux and macOS, from an archive that looks perfectly normal.
  ⚠ `--mode` is GNU tar's and **macOS ships bsdtar, which refuses it**, so the packer (`release package`'s, which
  `release freeze-seed` shares) PROBES for the flag rather than inferring it from the platform, and falls back to a
  plain tar where `chmod +x` is real. It then reads the mode back out of the listing and fails the package if it is
  not executable — this bit has shipped wrong twice and neither build nor upload noticed.
- ⛔ **On Windows every archive is unpacked, and every `.zip` written, by Windows' own bsdtar**,
  `System32\tar.exe`, named by its full path, by the release program and by the scripts, which only unpack. Git for
  Windows need not ship `unzip` or `xz` (the CI image's ships neither) and never ships `zip`, and the
  `tar` its bash finds first is GNU tar, which reads no zip. PowerShell's `Compress-Archive` is no
  substitute: it writes backslashes as path separators, which extract as files with literal
  backslashes in their names everywhere but Windows. Elsewhere a bsdtar does the same where the host
  has one (macOS's `tar`), and a host without one needs `zip` (to write) and `unzip` (to read) only for a `.zip`.
  The tests of `tools/release`, which CI runs on every host, hold the release program and the scripts' unpacking to it.
- ⚠ **`maxon.mxdbg` is not a release asset.** A cross-build writes one beside its output, so `release package`
  builds outside the stage and copies the compiler alone into it.

---

## The install scripts

`curl -fsSL https://maxon.dev/install.sh | sh` and `irm https://maxon.dev/install.ps1 | iex` are the
primary way to install. Both scripts live in `website/public/` and are served verbatim by the website
deploy, as `text/plain` (`website/public/_headers`). They read the newest version from the redirect of
`releases/latest`, download that release's archive and `SHA256SUMS` from GitHub, and install into
`~/.maxon`. So a release is installable by script the moment it is published, with nothing to
regenerate.

Each script derives this machine's `<cpu>-<os>` and reads `SHA256SUMS`
first: it is that release's exact list of builds, so a machine it does not name is refused with
`Maxon v<version> has no build for <cpu>-<os>` before any archive is downloaded. The Docker image does the
same with the platform it is built for.

The swap replaces `bin/`, `stdlib/`, `runtime/`, `examples/` and `docs/` (a release that ships no `docs/`
leaves none), and anything else in the install directory stays as it is. When `claude` is on `PATH`, each script
offers Claude Code's `maxon-lsp` plugin (`claude plugin install maxon-lsp --marketplace maxon-lang/maxon`, the
plugin and marketplace names of `.claude-plugin/marketplace.json`): `--claude-plugin` / `-ClaudePlugin` installs it
without asking, `--no-claude-plugin` / `-NoClaudePlugin` neither offers nor mentions it, giving both is an error, a
terminal is asked `[Y/n]`, and without one the script prints the install command. A plugin that is already installed
is not offered, and a missing `claude` is a warning only under `--claude-plugin`. The plugin starts `maxon lsp`, and
the scripts never ask the compiler they installed, so a plugin installed beside an older pinned release (`--version`
before the one that carries `maxon lsp`) finds no server. `install-script.yml`
asserts all of it against a fake `claude` that records its arguments, in both scripts.

`install-script.yml` runs both on every platform against the latest release. `release.yml` starts it
once a release is published, and a push that touches either script runs it too.

⛔ **THE SCRIPTS' INTERFACE IS PERMANENT.** `maxon upgrade` runs them from every compiler that has
it, with `MAXON_INSTALL` set to its own install and `--no-modify-path` / `-NoPathUpdate`, and reads
only the exit status. Renaming, dropping or changing the meaning of any of those breaks upgrading from
every release already shipped. A new option is fine; a changed one is not.

---

## Package managers

The Homebrew formula is **generated from the published artifacts, never committed**, because it
carries the hash of each archive. A formula checked in beside the source is stale the first time anyone
rebuilds.

| | |
|---|---|
| **Homebrew** | `release formula` → `dist/homebrew/maxon.rb`, for the targets whose `channels` cell in `tools/scripts/targets/targets.tsv` holds `homebrew`. `homebrew.yml` installs and `brew test`s it on each of them before committing it to `maxon-lang/homebrew-tap` as `Formula/maxon.rb`. ⛔ Installs as `maxon-lang/tap/maxon` and cannot be shortened: bare `maxon` is Maxon Computer's **cask**. |
| **Docker** | `tools/installer/docker/Dockerfile`, built by `docker.yml` from the release's own archives into `ghcr.io/maxon-lang/maxon` — `debian` (the default) and `distroless` variants, for each target whose `channels` cell holds `docker`, on the platform its `docker` column names, each built on its own runner and tested before anything is pushed. Tags `X.Y.Z` and `X.Y` (plus `X` from 1.0), with `-distroless` for the second variant; `latest` and `distroless` move only when the version is the newest release. ⚠ GHCR creates the package private: make it public once, in the organisation's package settings. |
| **VS Code** | `vscode-extension/`, published to the Marketplace and Open VSX from the same `.vsix`. Its version is a calendar version, `YEAR.MONTH.PATCH` (`2026.9.0`), independent of the compiler's so the two are never confused: a release takes the month it ships in, a second that month bumps PATCH, no leading zeros. `release extension` decides whether a release publishes it (see **The VS Code extension's version** below). |

---

## The release notes

**`RELEASE_NOTES.md` is written by hand**, for people installing a compiler rather than changing one.

⭐ **A commit subject is not a release note.** MEASURED on `v0.1.0..HEAD`: 21 commits, of which
about six mean anything to a reader — the rest are CI, spec pins, docs and the release tooling
itself. Generating the entry and then correcting it means rewriting seventeen lines of twenty-one,
which is hand-writing with extra ceremony.

Each release gets a `## X.Y.Z — YYYY-MM-DD` heading and `### Breaking changes` / `### Added` /
`### Changed` / `### Fixed` / `### Removed` beneath it, in that order and each only when it has
something to say. Write the rest at the cut, with the whole release in view, so related changes are
described together rather than as one bullet each.

**A release breaks whatever it has to.** Maxon never holds back an improvement to stay compatible, and
never ships a deprecation period: an agent applies the fix the release notes give, and the compiler shows
each project the fixes it owes on its first build with the new release.

⛔ **Every breaking change carries its fix.** A change that breaks what the latest release shipped — Maxon
source that release compiled now fails to compile or runs differently: a removed or renamed spelling,
syntax or standard-library API, or a program the compiler accepted that it now refuses or runs
differently — is a bullet under `### Breaking changes`: the change, then an indented `Fix:` line saying
how to put the project right. A change to a command, flag, tool output or event stream is not such an
entry: its source under `docs/` says what is.

```markdown
### Breaking changes

- `Build.buildOne` in a build manifest is renamed `Build.build`.
  Fix: call `Build.build` with the same arguments.
```

A bullet and its `Fix:` line may each wrap onto further lines indented two spaces, and each bullet has
exactly one `Fix:` line. A release's breaking changes may be grouped under `####` headings, each heading
ending the bullet above it. The fix is concrete and short, and is checked against the documentation as it
stands. The release notes may say how to fix what a release broke; commands, install steps and usage advice
for the product as a whole stay on the website's installation page and in each archive's INSTALL.md.

**The compiler reads these entries.** The generator `tools/gen/releases/` writes the releases, newest first,
and every breaking change with its fix into `maxon-bin/driver/releases_gen.maxon`, from which `build` and
`test` of a project report the changes since the release that last built it, and the language server shows
them on its project file, and `maxon breaking-changes` lists them (CLI_REFERENCE.md, "Breaking changes since the last build"). It refuses, as
`RELEASE_NOTES.md:<line>: <what>`, a release heading that is malformed, out of order or named twice, and a
breaking change that is empty, has no `Fix:` line or two, or is followed by a line that is neither its
continuation, a blank line nor a heading, so the gate's `generators` step fails on a malformed entry.

**`## Unreleased` holds the source breaks of the release being prepared: Maxon code that compiled with the
previous release and does not compile or behaves differently with this one.** The change that causes one adds
its entry under `## Unreleased` › `### Breaking changes` in the same commit, since it is the one that knows
the fix. A change to a command, flag, tool output or event stream is not entered there as it lands; it updates
its `docs/` source, and the release notes describe it at the cut. The section is the first in the file and
exists only while it holds something. Cutting a release renames it to `## X.Y.Z — YYYY-MM-DD` and adds the
other subsections.

⛔ **An entry is owed against the latest release only.** A change to something added since that release
owes none, even when it breaks code written against `main`, and neither does a program the latest release
already refused when only its diagnostic code or message changes. Successive changes to one surface between
releases are one bullet stating the end state against the latest release, with one `Fix:`: a change to a
surface that already has an entry rewrites that entry rather than adding another. An entry is checked by
compiling the program it says breaks with the latest release's compiler, run from its unpacked archive so
that it reads the `stdlib/` and `runtime/` it shipped with, and again with the tree's compiler.

```bash
bin/release notes --commits-since
```

lists what has landed since the last release. ⚠ **It is reference material, not a draft** — read it to
write the entry; do not paste it into one.

**One file, rendered on the site.** `release announce` puts the matching section in the maxon.dev post and in
the site's `/docs/release-notes/` page, and the GitHub release notes link to both. The words therefore
exist once and cannot come to disagree about what shipped.

⛔ **A release with no entry does not ship, and neither does one still holding `## Unreleased`.**
`release notes --section=<version>` refuses a version the file has no heading for and a file
that still has the `## Unreleased` heading. `release.yml`'s `guard` asks before any target is built, and
`release publish` asks again at the last moment — an authored file's failure mode is that nobody
wrote it.

⚠ **A hand-written `dist/NOTES-<X.Y.Z>.md` replaces the whole body**, the links to the site included.

⚠ **The VS Code extension keeps its own `vscode-extension/CHANGELOG.md`**, also hand-written, on its
own version line. The marketplace renders it as a tab.

### The VS Code extension's version

A change to the extension adds its lines under the CHANGELOG's `## Unreleased` heading and leaves
`package.json`'s `"version"` alone. The release that ships it sets the version, `YEAR.MONTH.PATCH` for the
month it ships, and renames `## Unreleased` to that version (step 2 below). So no feature commit bumps the
version, and no version is published without its CHANGELOG entry.

`release extension` decides, for the release at `HEAD` (`--at=<rev>` for another) against
the newest release tag that revision does not contain, reading the manifest and the CHANGELOG as committed:

- `skip` — nothing under `vscode-extension/` but its CHANGELOG changed. The ordinary case; nothing is published.
- `publish` — it changed, the version moved, the version is `YEAR.MONTH.PATCH` with no leading zero in any
  part, the CHANGELOG's newest `## ` heading is that version, and no `## Unreleased` heading remains.
- exit 1 — it changed and any of those does not hold. Every reason is named at once, with its fix.

`release preflight` asks it before the tag, `release.yml`'s `guard` before any target is built, and
`vscode-extension.yml` decides with it whether to publish. ⚠ It compares against the previous release tag only,
so it cannot see a version a failed attempt already published (4b).

---

## Secrets and variables

A workflow with nothing to do **skips with a warning** rather than failing. A red mark on every
release until someone adds a secret teaches people to ignore red marks.

| Name | Kind | Used by | Without it |
|---|---|---|---|
| `TAP_TOKEN` | repository secret | `homebrew.yml` | The formula is generated but not pushed; commit `dist/homebrew/maxon.rb` to the tap by hand. |
| `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID` | repository secrets | `website.yml` | The deploy step prints a notice and deploys nothing, and the job still succeeds; the postflight's `website-deployed` fails on it. |
| `VSCE_PAT` | secret of the environment `extension-publish` | `vscode-extension.yml`, its VS Code Marketplace publish | ⛔ **A hard failure, naming each one missing, when the release must publish the extension.** |
| `OVSX_PAT` | secret of the environment `extension-publish` | `vscode-extension.yml`, its Open VSX publish | ⛔ Likewise — VSCodium, Cursor and Windsurf install from Open VSX. |

⛔ **The extension's credentials are the exception, and only in the case that has already been
decided.** `release extension` answers `skip` when nothing under `vscode-extension/`
changed, and those steps do not run at all — which is the ordinary case. When it answers `publish`,
a missing credential is a silent failure of something the gate just asserted: a registry would stay on
an old version of an extension whose install flow points at a release that has moved on. Every one
missing is named before anything is built.

⭐ **Both registries take secrets in the `extension-publish` environment.** `vscode-extension.yml`'s `publish` job
runs in the GitHub environment `extension-publish`, passes `VSCE_PAT` to `vsce publish`, and passes `OVSX_PAT` to
`ovsx publish`. It needs:

- `VSCE_PAT`, an organization-scoped Azure DevOps personal access token of a member of the `maxon-lang` publisher with
  **Marketplace (Manage)** scope, stored as a secret of the `extension-publish` environment. Its expiry is the
  maintainer's to renew, and a publish without it fails by name;
- `OVSX_PAT`, an Open VSX access token of a member of the `maxon-lang` namespace, as a secret of the
  `extension-publish` environment.

`GITHUB_TOKEN` covers the release itself and nothing else; it cannot write to another repository,
which is why the tap needs its own.

`gate land`, `tools/seed.ps1` and `tools/seed.sh` push and publish with the credentials of whoever runs them.

---

## Cutting a release

A release happens on a **release branch**, and the tag is what turns it into one.

`/release` is the agent-facing form of this procedure and links back here for every "why".

### 1. Choose the commit, cut the branch and get its CI green

```bash
git fetch origin
git checkout -b release/0.1.1 <commit of main>
git push -u origin release/0.1.1
```

**The commit is a promising one, not a finished one.** Its CI need not be green: choose a recent commit of `main`
with no known serious fault, or with faults whose fixes are small or already on `main`. What is still wrong is fixed on the
branch, so `main` is never held for a release, and nothing that lands there afterwards is in it.

**Pushing the branch pauses main's CI lanes** so the release can use the macOS runners. A main run already testing
the code finishes. On the next push to `main`, `ci.yml` checks for any branch under `release/`. Even an accidental
branch there pauses the run. The summary names the branches and the run leaves no verdict, changes no issue and
gets no re-run. If GitHub cannot answer, CI warns and runs. Release and cloud branches, pull requests, ordinary
manual runs and the nightly workflow continue as usual.

**Fix the branch until its CI is green.** Each release push starts `ci.yml`.

- A fix that `main` already has is cherry-picked (`git cherry-pick -x <commit>`). Any other is written on the branch, under
  the same rules as on `main` and with its test, checked with `./tools/gate.sh check --focused`, and reaches `main` with the
  merge of step 5. `gate land` is not used here: it pushes to `main`.
- Only fixes go on the branch, and what the release itself needs: its notes, its website material, its versions.
- On a release branch a newer push cancels the run of the one before, so push the fixes that are ready together.
- A job that got no runner says nothing of the commit: re-run it with `gh run rerun <run> --failed`.

The verdict that counts is the one on the commit that is tagged, so the release notes and the website material (steps 2 and
3) can be written while CI runs, and their commit gets its own run.

⭐ **The branch is what makes preparation possible.** A release usually takes more than one commit to
get right — the release notes entry, a last documentation fix, a version-sensitive correction — and a
compiler built on `release/X.Y.Z` already reports `X.Y.Z`, so everything can be rehearsed at the real
version before anything is public. On such a branch `release.yml` builds all four targets, after CI's
run of the branch tip is green, and **publishes nothing**.

Once the branch is cut, rebuild the compiler and build the release program:

```bash
./tools/gate.sh build                     # .\tools\gate.ps1 build
./tools/gate.sh program tools/release     # .\tools\gate.ps1 program tools/release
```

⚠ **Pushing the branch does not start it** — `release.yml` triggers on `v*` tags and
`workflow_dispatch` only. Rehearse with `gh workflow run release.yml --ref release/X.Y.Z`.

### 2. Write the release notes entry

```bash
bin/release notes --commits-since
```

Read what landed and write the `## 0.1.1` section by hand — what a user would want to know, not what
each commit did. See **The release notes** above: rename `## Unreleased` to `## 0.1.1 — YYYY-MM-DD`, whose breaking changes are already in place, and add the other subsections. Then run `./tools/gate.sh generate` and `./tools/gate.sh site` and commit what they regenerate with the entry.

When `release extension` does not answer `skip`, the extension ships with this release: set
`vscode-extension/package.json`'s `"version"` to this month's `YEAR.MONTH.0` (PATCH one past the last if a version
already shipped this month), by `npm version <version> --no-git-tag-version` run in `vscode-extension/`, which sets
`package-lock.json` too, and rename its CHANGELOG's `## Unreleased` to that version (**The VS Code extension's
version** above), until the gate answers `publish`.

### 3. Write the website's release material

```bash
bin/release announce 0.1.1
```

It writes three files under `website/` — the announcement post, the release notes page, and the
`RELEASE_VERSION` the download links are built from — and **commits nothing**. Commit them with the
release notes entry and everything else this branch carries, before the preflight:

```bash
git add -A && git commit -m 'release notes: 0.1.1'
git push origin release/0.1.1
```

### 3b. Run the preflight

```bash
bin/release preflight X.Y.Z
```

⭐ **WHAT IT ASKS IS ASKED AGAIN AT THE TAG, WHERE FAILING IS EXPENSIVE**, but for one row. `guard` refuses a
tag whose release notes entry or extension version is missing, and `website.yml`'s `deploy` needs its
`build`: a page that has drifted from `docs/` fails that build, `deploy` is skipped and the run is red — with
the release already published and its notes pointing at a post the site never received. Asking here costs
seconds and moves all of it before the tag exists. ⛔ **Nothing at the tag runs `worktree-clean`:** the tag
carries the committed tree, so an uncommitted change is left out of the release without a word.

It publishes, commits and tags nothing. Its website and CI rows build programs into `bin/`, which git
ignores; a file that keeps its output goes outside the tree, or `worktree-clean` fails on it.

⚠ **A SKIPPED CHECK IS NOT A PASS** and the preflight says so: shellcheck absent, `gh` unauthenticated,
no CI run yet. Read the skips before deciding the list is clean.

⛔ Run it AFTER the rebuild and the commit — `compiler-version` reads the built binary, whose number
comes from the ref at BUILD time, and `worktree-clean` fails on anything uncommitted, because the tag
carries only the committed tree. A fix made after the preflight is committed and the preflight run
again.

### 4. Tag it

Push any preflight fixes to the release branch and wait for `ci/main-verdict` to be green on the exact commit you will tag.

```bash
git tag -a v0.1.1 -m 'Maxon v0.1.1'
git push origin v0.1.1
```

⛔ **The tag goes on the finished branch tip.** Everything downstream reads the repository AT THE TAG:
the maxon.dev post and release notes page take their text from `RELEASE_NOTES.md` there, and `website.yml`
builds the site from there. A fix committed after the tag is a fix nothing ships.

`release.yml` then fans out over `windows-latest`, `ubuntu-latest`, `macos-15` and
`ubuntu-24.04-arm`, builds each target natively once CI's run of the tagged commit is green (that run is the suite
proof), and publishes. The `publish` job
then starts the workflows that update Homebrew, the Docker image, the VS Code extension, maxon.dev
and the install-script check, at the tag — so the download links go live only once the downloads exist.
⚠ It has to start them itself: no workflow starts at the publication of a release, since the publication
of a seed is one too.

⚠ **It does not delete `release/X.Y.Z`.** Nothing has succeeded yet: the five workflows are only just
starting and nothing has verified what shipped, and a release that fails is retried on that branch
(4b). It is retired in step 5.

⚠ **The Release tags ruleset** (Settings → Rules → Rulesets) refuses any update, deletion or
non-fast-forward of a `v*` tag, so no tag moves or disappears by accident. The one deliberate deletion
is a failed release's retry, below, which lifts it for a single push.

### 4b. If the release fails — delete the tag, fix the branch, tag again

A release has failed when `release.yml` is red, any of the five workflows it starts is red, or
`release postflight` is not clean. It is retried **at the same version** (user ruling): the
release and its tag are deleted, the fix goes on `release/X.Y.Z`, and the branch is tagged again. The
release skill's §5b carries the commands; this is why each is shaped as it is.

- **Every run at the tag finishes or is cancelled first.** Deleting a tag under a running `publish`, or
  under `homebrew.yml` committing a formula, races it.
- ⛔ **The fix goes on the branch the release was cut from, and it is still there**: nothing deletes
  `release/X.Y.Z` before the release has succeeded (step 5). If it was deleted by hand, it is pushed back
  from the tag BEFORE the tag is deleted — after that, nothing on the remote reaches those commits. A
  local `release/X.Y.Z` is already there from the first attempt, which is why the branch is reset to the
  remote one with `checkout -B`: `checkout -b` fails on it, and what runs next runs on `main`.
- **The release goes before the tag**, and while no release exists `releases/latest` resolves to the
  previous one — which both installers and `maxon upgrade` follow. The window stays short.
- ⛔ **The ruleset is lifted for the one deletion and restored at once**, then read back: `active`, with
  `update`, `deletion` and `non_fast_forward`.
- ⛔ **An extension version the failed attempt published is spent.** `vsce` and `ovsx` refuse to republish
  it, but `release extension` compares only against the previous release tag and still answers
  `publish` — so `guard` passes and the retry fails at its last step, after the compiler is out. Its PATCH
  is bumped on the branch, under a CHANGELOG heading of its own above the spent one, since the gate refuses a
  newest heading that is not the manifest's version.
- **What the failed attempt published is overwritten, not recalled.** `homebrew.yml` commits a new formula
  and `docker.yml` re-pushes `X.Y.Z`, `X.Y` and `latest`, but an archive someone already downloaded no
  longer matches the new `SHA256SUMS`.
- **The release notes entry and the website material follow the fix**: the entry gains what changed and takes
  the retry's date, and `release announce`, which refuses to overwrite a post, runs once the old one is removed.
- **Then the rebuild, the preflight and the tag, exactly as the first time.** The merge back has not run —
  it waits for a clean postflight — so `main` holds nothing of the failed attempt.

### 5. Merge the tag back, then retire the branch

After a clean postflight the maintainer merges the tag in a clean checkout. Start detached at the fetched tip so
local commits on `main` stay local. Stop on any failed command. If the push loses a race with another push to
`main`, repeat this block from the start to build and check the new merge. Keep the release branch until the push succeeds.

```bash
changes="$(git status --porcelain)" && test -z "$changes" &&
git fetch origin --tags --prune &&
base="$(git rev-parse --verify origin/main)" &&
git checkout --detach "$base" &&
git merge --no-ff v0.1.1 &&
./tools/gate.sh build &&
./tools/gate.sh check --focused --since="$base" &&
git push origin HEAD:refs/heads/main
```

The merge push is itself subject to the pause. Retire the remote branch with your own Git credentials so that GitHub
delivers the deletion event. The lease refuses to delete a branch that moved after the fetch.

```bash
tip="$(git rev-parse --verify --quiet origin/release/0.1.1)"
if ! git merge-base --is-ancestor 'v0.1.1^{commit}' origin/main; then
	echo "Keep the branch until origin/main contains the tag"
elif [ -z "$tip" ]; then
	echo "origin has no release/0.1.1 to retire"
elif [ "$tip" = "$(git rev-parse 'v0.1.1^{commit}')" ]; then
	git push --force-with-lease="refs/heads/release/0.1.1:$tip" origin --delete release/0.1.1 && git branch -d release/0.1.1
else
	echo "release/0.1.1 has commits past v0.1.1: work nothing shipped"
fi
```

Check that `ci-resume.yml` dispatched `ci.yml` on the current `main`. If the deletion event was lost, start that run by hand:

```bash
gh workflow run ci.yml --ref main -f resume=true
```

The run checks for remaining release branches and names any that still pause it. After the last one is gone,
check that the lanes started. The summary lists the commits since the previous decided verdict on main's
first-parent history, including the pushes that waited through the release.

⛔ **Only once `release postflight` is clean.** This commits the release's entry in the release notes,
website material and extension version to `main`; merged ahead of a retry, `main` keeps a spent
extension version and a superseded entry, and the next release trips on them.

⛔ **The branch is retired here and nowhere earlier (user ruling).** A clean postflight is the first
point at which the release has succeeded; until then a failure is retried on the branch (4b). Once it
has, a commit on `release/X.Y.Z` would describe a release that never existed, and `release.yml` would
build and test it at the real version — a branch that does not exist cannot take one. It is deleted
only when its tip IS the tagged commit: a commit past the tag is work nothing shipped, and is left for a
person.

The release notes entry, the website material and any fixes made while preparing all belong on `main` —
without this they exist only at a tag nobody builds from again. The TAG is what is merged rather than
the branch, because the tag is exactly what shipped.

⚠ **Merge, never rebase.** A merge keeps the tag an ancestor of `main`, so `release notes
--commits-since` starts after it. Rebased copies carry other ids, and the next release's listing would
offer this one's changes again as new. `main` has moved since the branch was cut, so build the merge and
run `./tools/gate.sh check --focused` on it before pushing it. The merge combines work nobody has tested together.
A fix that was cherry-picked is on both sides: where the two differ, `main`'s
form stays.

### 6. The seed stays where it is

A release does not touch the seed: `tools/scripts/seed-tag` pins a `seed-*` pre-release, and the tag just cut builds with
the same seed the commit before it did. Freeze a new seed only when the tree needs one, as above.

---

## Verifying a release, after it is published

```bash
bin/release postflight X.Y.Z
```

⛔⛔ **A GREEN WORKFLOW IS NOT EVIDENCE THAT ANYTHING SHIPPED.** This asks the artifacts instead: the
four archives and `SHA256SUMS` are attached, `releases/latest` redirects to this tag (which is what
both installers resolve), the announcement post and release notes page answer 200, the served
`install.sh` and `install.ps1` are byte-identical to this tag's copies — `maxon upgrade` fetches
those at run time, so a stale one breaks upgrading from every shipped compiler — the website run's
`deploy` job did not skip and its step logged `Deployment complete`, and every downstream workflow
ran — the list that `release dispatch` starts them from. A MISSING downstream run is a failure, not an absence: nothing but `publish` starts them for a release, and only a run that was dispatched at the tag counts.

When the extension gate at the tag (`release extension --at=vX.Y.Z`) answers `publish`, it also asks the
Marketplace's gallery API and Open VSX's REST API which version of `maxon-lang.maxon-lsp-client` each serves, and
fails on one that does not serve the tag's manifest version; otherwise it names the gate's answer as the skip. It
reads GitHub with `gh`, signed in.

Then, by hand, the things no program can judge:

Re-download from the release page — not the local `dist/` copy, which is the thing under test:

- Extract into a directory **outside any git checkout**, `cd` somewhere else entirely, and compile a
  program with the full path to the extracted `maxon`. This is what proves the walk up from the
  executable finds the packaged `stdlib/` and `runtime/`, and that a build places its output when there is
  no checkout above either the compiler or the source.
- Both install scripts on a clean machine, then `maxon version` in a new terminal.
- `docker run --rm ghcr.io/maxon-lang/maxon maxon version`, logged out, so the package is public.
- `brew install maxon-lang/tap/maxon` on macOS and on Linux, then `maxon version` in the same shell —
  Homebrew's symlink is the point, and the compiler resolves it.
- Install the published VS Code extension on a machine with **no** compiler, and confirm the
  not-found flow offers to install one rather than dead-ending.
