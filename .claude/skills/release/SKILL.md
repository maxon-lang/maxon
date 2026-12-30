---
name: release
description: Cut a release of the compiler — a release branch, the hand-written release notes entry, the website's release material, then the tag that publishes everything. Use when asked to cut, tag, ship or publish a release, or to rehearse one on a release branch. Invoke as `/release <X.Y.Z>`.
---

# Cut a release

**`docs/RELEASING.md` IS THE PROCESS AND THIS IS NOT A SECOND COPY OF IT.** Read it. It carries the
whole picture — the seed and `gate land`, the version in the binary, the platform gotchas, the install
scripts, the package managers, the verification afterwards. This file is the ORDER of operations
and the checks, and it links out for every "why".

Every step of the process that a program does is a verb of the release program, `tools/release`: build it on the
branch (§1) and run `bin/release <verb>` (`bin\release.exe` on Windows) at the repository's root; `bin/release help`
lists the verbs.

⛔ **THE TAG IS THE STEP THAT PUBLISHES.** `release.yml`'s `guard` stops a tag with no release notes entry, an
unbumped extension or a `tools/release` that does not build before any target is built; its `ci` job fails a commit
whose CI verdict (the commit status `ci/main-verdict`) is not green (that run is the suite proof; the package jobs
pass `--skip-tests`); and `publish` runs only after all four targets have built — so a failed target publishes
nothing.

## 0 · No rehearsal unless the user asks for one

Go straight from a green branch (§1) to the tag (user ruling): the tagged run checks CI's verdict on the tagged commit
(`ci` job) and builds the same four targets before `publish` starts. A failed target publishes
nothing and costs a retry at the same version (§5b), not a broken release.

When the user does ask, a `release/X.Y.Z` branch runs the whole pipeline at the real version with no
tag: `guard` recognises the ref and sets `publish=no`. ⚠ **Pushing the branch does not start it** —
`release.yml` triggers on `v*` tags and `workflow_dispatch` only:
```bash
gh workflow run release.yml --ref release/X.Y.Z
```
`guard`'s release notes and extension checks run only on a tag, so no rehearsal reaches them.

## 1 · Choose the commit, cut the branch, get its CI green

```bash
git fetch origin
git checkout -b release/X.Y.Z <commit of main>
git push -u origin release/X.Y.Z
```

**The push reserves the macOS runners for release testing.** Development continues on `main`. Its current run
finishes, but new push runs check for any remote branch under `release/` and pause before the lanes. A paused
summary names the branches. The run posts no status, changes no issue and gets no re-run. A failed lookup warns
and lets CI proceed. Release and cloud branches, pull requests, ordinary manual runs and nightly runs continue.

⛔ **THE RELEASE IS MADE ON THE BRANCH, AND `main` IS NEVER HELD FOR IT (user ruling).** Choose a promising recent commit of
`main`; its CI need not be green. Then fix on the branch until its CI is green, and only then tag. A fix `main` already has is
cherry-picked (`git cherry-pick -x`); any other is written on the branch with its test, checked with
`./tools/gate.sh check --focused` and pushed to the branch, never by `gate land`, which pushes to `main`. Nothing but fixes and
the release's own material goes on it. `docs/RELEASING.md`, step 1, has the rest: which push cancels which run, and a job that
got no runner.

⛔ **THEN REBUILD, BEFORE ANYTHING ELSE** — `.\tools\gate.ps1 build` (`./tools/gate.sh build`), which builds
`maxon-bin/.maxon/maxon` with the version arguments of `gate selfargs`. The version comes from the ref at BUILD time, so a
compiler built before the branch existed still reports `dev`, and §3b's `compiler-version` check refuses it.

Then build the release program, and build it again after a change to `tools/release`:

```bash
./tools/gate.sh program tools/release     # .\tools\gate.ps1 program tools/release
```

## 2 · Write the release notes entry, by hand

```bash
bin/release notes --commits-since
```

⭐ **THAT LISTING IS REFERENCE MATERIAL, NOT A DRAFT.** A commit subject is written for someone
changing the compiler; the entry is for someone installing it. Rename `## Unreleased` — the breaking changes the
release's commits already recorded — to `## X.Y.Z — YYYY-MM-DD`, or write that heading when the file
has no `## Unreleased`, and add `### Added` / `### Changed` / `### Fixed` / `### Removed` beneath it.
`### Breaking changes` comes first.

**Do not paste commit subjects in**: nearly every one would need rewriting for an installer.

⛔ **EVERY BREAKING CHANGE CARRIES ITS FIX.** A change that makes Maxon source accepted by the latest release
fail to compile or behave differently goes under `### Breaking changes`. Describe command, flag, tool output and
event stream changes in the relevant documentation and the other release notes sections. Follow each breaking change bullet with
an indented `Fix: …` line: concrete, short, and checked against the documentation as it stands. Read
`--commits-since` for any such change no commit recorded. `./tools/gate.sh generate` fails on a
breaking change without a `Fix:` line, and `bin/release notes --section=X.Y.Z` refuses a file that still
has `## Unreleased`. The compiler reports these entries to a project an older release last built (`build`, `test`, the
language server and `maxon breaking-changes`), so a vague fix fails that project's author.

⛔ **THE VS CODE EXTENSION SHIPS UNDER ITS OWN VERSION, SET HERE.** Run `bin/release extension`.
`skip` means nothing under `vscode-extension/` but its CHANGELOG changed, and there is nothing to do. Otherwise set
`"version"` in `vscode-extension/package.json` to the year and month the release ships, `YEAR.MONTH.0` (PATCH one past
the last if a version already shipped that month; no leading zeros) with `npm version <version> --no-git-tag-version`
run in `vscode-extension/`, which sets `package-lock.json` too, and rename `vscode-extension/CHANGELOG.md`'s
`## Unreleased` to `## YEAR.MONTH.PATCH`, the same version, so the gate answers `publish`. It refuses a version that did not
move or is malformed, a newest heading that is not that version and a `## Unreleased` left anywhere, and `guard` asks it
again at the tag.

⚠ **THE REST OF THE ENTRY STATES WHAT CHANGED.** No install steps, no "click More info", no warnings
about how to use the product. Those belong on the website's installation page and in each archive's
`INSTALL.md`, which already carry them; an instruction elsewhere in the notes is either stale or
duplicated. Only a fix for what the release broke is an instruction.

⛔ **THEN `tools/gate.sh site` AND `tools/gate.sh generate`, AND COMMIT THE RESULT.** The first rewrites
the pages of the site generated from `docs/` and the diagnostic tables, and the preflight fails on a stale one. The second rewrites the
compiler's own list of releases and breaking changes, `maxon-bin/driver/releases_gen.maxon`, which the gate's `generators` step
fails on when it is stale.

## 3 · Write the website's release material

```bash
bin/release announce X.Y.Z
```

Three files under `website/` — the announcement post, the release notes page, and the `RELEASE_VERSION`
the download links are built from. It **commits nothing**.

⛔ **EVERY `### Added` AND `### Changed` ITEM HAS A PAGE THAT DESCRIBES IT.** The tag deploys maxon.dev, and
a feature the release notes announce but no page explains sends its reader nowhere. For each item, find the
section of the `docs/` source that describes the shipped behaviour (`website/MAINTAINING.md`'s map says
which); a missing or false one is written on this branch and synced with
`tools/gate.sh site`.

Then commit everything the branch carries — the release notes entry, the website material, any page:

```bash
git add -A && git commit -m 'release notes: X.Y.Z'
git push origin release/X.Y.Z
```

## 3b · Preflight — the checks the tag would otherwise apply

```bash
bin/release preflight X.Y.Z
```

⛔ **RUN IT, AND RUN IT AFTER THE REBUILD AND THE COMMIT.** What it asks is asked again at the tag, where a
failure costs a re-tag or a release whose links 404 — all but `worktree-clean`, which nothing at the tag runs.
It publishes, commits and tags nothing, but its website and CI rows build programs into `bin/`; a file that
keeps its output goes outside the tree, or `worktree-clean` fails on it.

It reads the worktree (`worktree-clean` fails on anything uncommitted), the copied docs, the extension gate, the
release notes entry, shellcheck, CI at this commit, and the built binary's version. A fix made after it is
committed and the preflight run again.

⚠ **SKIPPED IS NOT PASSED.** The summary names every skip; read them rather than the exit code alone.

## 4 · Tag

Push any preflight fixes to the branch. Wait for green `ci/main-verdict` on the exact release tip before tagging.

```bash
git tag -a vX.Y.Z -m 'Maxon vX.Y.Z'
git push origin vX.Y.Z
```

⛔ **THE TAG GOES ON THE FINISHED BRANCH TIP.** Everything downstream reads the repository AT THE TAG
— the maxon.dev post and release notes page, which the release notes link to, take their text from
`RELEASE_NOTES.md` there, and
`website.yml` builds the site from there. A fix committed after the tag is a fix nothing ships.

## 5 · Watch it

`release.yml` checks CI is green for the tag's commit, builds four targets natively and publishes, then starts the Homebrew,
Docker, VS Code extension, maxon.dev and install-script workflows at the tag — so the download links
go live only once the downloads exist. Check all five actually ran: nothing but that job starts them for a release.
`install-script` green is what says both one-line installers can
install the new release.

**Report what actually happened**, per job, and read the deploy step's log rather than its exit code:
on a missing credential the maxon.dev deploy SKIPS with a notice and the Homebrew tap with a warning,
and both still report success. (The VS Code extension fails loudly on one instead.)

**Then verify what actually shipped**, which is not the same question as whether the jobs are green:

```bash
bin/release postflight X.Y.Z
```

⛔⛔ **DO NOT MERGE BACK UNTIL THIS IS CLEAN.** §6 commits the release's release notes, website material
and extension version to `main`; run it over a release that has to be cut again and `main` carries a
published extension version and a superseded entry, which the NEXT release then trips over.

## 5b · If the release fails — delete the tag, fix on the branch, tag again

**The release has failed** when `release.yml` is red, any workflow it starts is red, or the postflight is
not clean. It is retried **at the same version** (user ruling). `docs/RELEASING.md` has the why of each
step below.

**First, let every run at the tag finish or cancel it** — a deletion under a running `publish` or
`homebrew` races it.

```bash
# 1. The branch the release was cut from. Nothing deletes it before the release succeeds (§6).
git fetch origin --tags --prune
git checkout -B release/X.Y.Z origin/release/X.Y.Z

# 2. The release and its assets, if `publish` got that far.
gh release delete vX.Y.Z --yes

# 3. The tag, with the ruleset lifted for this ONE push.
ruleset="$(gh api repos/maxon-lang/maxon/rulesets --jq '.[] | select(.name == "Release tags") | .id')"
gh api -X PUT "repos/maxon-lang/maxon/rulesets/$ruleset" -f enforcement=disabled
git push origin --delete vX.Y.Z
gh api -X PUT "repos/maxon-lang/maxon/rulesets/$ruleset" -f enforcement=active
gh api "repos/maxon-lang/maxon/rulesets/$ruleset" --jq '.enforcement + " " + ([.rules[].type] | join(","))'
git tag -d vX.Y.Z
```

⛔ **READ THE LAST `gh api` LINE: it must print `active update,deletion,non_fast_forward`.** A protection
left off is worse than the release that needed it lifted.

⚠ **`-B`, never `-b`.** A local `release/X.Y.Z` is already there from the first attempt, so `-b` fails —
and every command after it then runs on `main`. ⛔ If `origin/release/X.Y.Z` is missing, someone deleted
it by hand: push it back from the tag BEFORE step 3, or nothing on origin reaches the release commits
once the tag is gone — `git push origin 'vX.Y.Z^{commit}:refs/heads/release/X.Y.Z'`.

**4. Make the changes on the branch.** A fix already on `main` is cherry-picked. A new fix is written
under the `write-self` skill — invoke it first — and a change to compiler source still owes its case red
then green before it goes on: the tagged run is a battery, not an acceptance. Then, where they apply:

- ⛔ **The VS Code extension, if the failed attempt published it** — its `vscode-extension` run logs
  `Published maxon-lang.maxon-lsp-client v<version>`. That version is spent: bump PATCH and add its
  `## YEAR.MONTH.PATCH` heading above the spent one in `vscode-extension/CHANGELOG.md`, with a line saying what the
  retry changed, or the retry publishes the compiler and then fails on the extension. The gate cannot see a spent
  version; it refuses only a newest heading that is not the manifest's.
- **The release notes entry** gains what the fix changed, and its heading takes the retry's date.
- **The website material**: `release announce` refuses an existing post, so remove
  `website/src/content/docs/blog/maxon-X-Y-Z.md` and run §3 again.

**5. Then §1's rebuild, §3b's preflight, §4's tag and §5's watch**, exactly as the first time. §6 has not
run — it waits for a clean postflight — so `main` holds nothing of the failed attempt.

## 6 · Merge the tag back, then retire the branch

After a clean postflight the maintainer merges the tag in a clean checkout. Start detached at the fetched tip so
local commits on `main` stay local. Stop on any failed command. If the push loses a race with another push to
`main`, repeat this block from the start to build and check the new merge. Keep the release branch until the push succeeds.

```bash
changes="$(git status --porcelain)" && test -z "$changes" &&
git fetch origin --tags --prune &&
base="$(git rev-parse --verify origin/main)" &&
git checkout --detach "$base" &&
git merge --no-ff vX.Y.Z &&
./tools/gate.sh build &&
./tools/gate.sh check --focused --since="$base" &&
git push origin HEAD:refs/heads/main
```

The merge push also checks for the pause. The maintainer deletes the branch with personal Git credentials to
trigger the deletion workflow. The lease protects work pushed since the fetch.

```bash
tip="$(git rev-parse --verify --quiet origin/release/X.Y.Z)"
if ! git merge-base --is-ancestor 'vX.Y.Z^{commit}' origin/main; then
	echo "Keep the branch until origin/main contains the tag"
elif [ -z "$tip" ]; then
	echo "origin has no release/X.Y.Z to retire"
elif [ "$tip" = "$(git rev-parse 'vX.Y.Z^{commit}')" ]; then
	git push --force-with-lease="refs/heads/release/X.Y.Z:$tip" origin --delete release/X.Y.Z && git branch -d release/X.Y.Z
else
	echo "release/X.Y.Z has commits past vX.Y.Z: work nothing shipped"
fi
```

Check that `ci-resume.yml` started `ci.yml` on the current `main`. If the delete event was lost, run

```bash
gh workflow run ci.yml --ref main -f resume=true
```

Check that the lanes started or that the summary names another release branch holding them. The first resumed
run covers the commits since the last decided verdict on main's first-parent history.

⛔ **THE BRANCH IS DELETED HERE AND NOWHERE EARLIER (user ruling).** A clean postflight is the first
point at which the release has succeeded; until then a failure is retried on the branch (§5b). If the
last arm prints, the branch holds work nothing shipped — leave it and tell the user.

⚠ The merge back is not optional — the release notes entry and the website material exist only at the
tag until it happens. The TAG is what is merged rather than the branch, because the tag is exactly what
shipped.

⚠ **Merge, never rebase**, and since `main` moved, build the merge and run `./tools/gate.sh check --focused` on it
before pushing it. A
merge keeps the tag an ancestor of `main`; rebased copies would reappear in the next release's
`--commits-since`.

## 6b · Move `maxon.maxtasks` and its pin, when the release changed an API it calls

⛔ **`maxon.maxtasks` IS COMPILED BY THE INSTALLED RELEASE THAT `tools/scripts/release-tag` NAMES, NEVER BY THE TREE'S
COMPILER** (`docs/COMPILER.md`, "Use", where `maxon run build` is described; `maxon-bin/AGENTS.md`, "Building and testing"). The gate's steps `driver files` and `driver tasks` and CI's job
`fresh-clone` all read that one pin. So a release that changes an API the file calls — a process call, a library function, a
language form it spells — breaks the file for every reader of the pin the moment the pin moves, and for a developer's
latest release at once. Read the release notes' `### Breaking changes` and `### Removed` against what `maxon.maxtasks` calls
(`git diff <previous tag>..vX.Y.Z -- stdlib/ runtime/` for the library it names). When one of them is an API the file uses, and
only then:

1. Rewrite the file in the new spelling, which the release compiles and the previous one does not.
2. Write `vX.Y.Z` to `tools/scripts/release-tag`, in the same commit.
3. `maxon run build` at the root passes, by the release that the pin now names. Then land it: CI's `driver files` compiles the
   file by that release and its `driver tasks` runs every task.

⚠ **THIS IS A COMMIT ON `main` AFTER A CLEAN POSTFLIGHT, NOT A COMMIT ON THE RELEASE BRANCH.** The pin names a release the
gate downloads, and the release exists only once the tag has published it; on the branch the pin would name nothing and
`release.yml`'s `ci` job would fail the commit. A release that changed no API the file calls leaves both as they are.

## 7 · The seed does not move with a release

The seed is the `seed-*` pre-release that `tools/scripts/seed-tag` pins, frozen and independent of releases:
cutting one changes nothing about what builds `main`, and there is nothing to refresh locally. A new seed
is made only when a commit needs one: `tools/seed.ps1` (`tools/seed.sh`) freezes and publishes it from the pushed commit before that commit (maxon-bin/AGENTS.md).
`docs/RELEASING.md` owns the procedure.

## What this skill may not do

- **Never create credentials, accounts or tokens**, and never ask the user to paste a secret. Secrets
  are set with `gh secret set`, which prompts and hides the input.
- **Never move a tag with a force-push**, and never delete one except by §5b: the release first, then the
  tag with the `Release tags` ruleset lifted for that single push. ⛔ **Never leave the ruleset disabled.**
- **Never delete `release/X.Y.Z` before the release has succeeded** — a clean postflight, §6.
- **Never delete a release that went out clean.** §5b is for a release that failed; one whose postflight
  was clean and is later found wanting is superseded by the next patch version.
