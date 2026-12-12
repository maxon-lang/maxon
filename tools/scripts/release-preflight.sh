#!/bin/sh
#
# Every question a release must answer BEFORE the tag is pushed. It reads and reports; it writes,
# commits and publishes nothing.
#
# ⭐⭐ **THESE QUESTIONS ARE ALL ASKED AGAIN AT THE TAG, WHERE ANSWERING ONE COSTS A RETRY.**
# `release.yml`'s guard refuses a tag with no release notes entry or a changed extension that cannot be
# published as it stands, and `website.yml` fails its build on a page that has drifted from `docs/` — by which point
# the tag is pushed and four runners are building, and the fix means deleting the tag and cutting the
# release again. Every one of them is a one-line edit while it is still asked here.
#
# ⛔ **THE WHOLE LIST RUNS AND EVERY ANSWER IS PRINTED.** Stopping at the first failure turns one
# release into one fix per attempt.
#
# Usage:
#   tools/scripts/release-preflight.sh <X.Y.Z>
#
#   <X.Y.Z>   the version about to be tagged, with or without a leading `v`
#
# Non-zero when any check FAILED. A SKIPPED check tested nothing, is not a pass, and is named again in
# the summary.

set -eu

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
# The libraries are resolved against the repository root, which shellcheck has no way to know.
# shellcheck disable=SC1091
. tools/scripts/lib/release-checks.sh
# shellcheck disable=SC1091
. tools/scripts/lib/host-binaries.sh
# shellcheck disable=SC1091
. tools/scripts/lib/system-temp.sh

WebsiteDir="website"
SyncDocsScript="scripts/sync-docs.mjs"
InstallShPath="website/public/install.sh"
CiWorkflow="ci.yml"

version=""

for arg in "$@"; do
	case "$arg" in
		-h|--help) sed -n '2,21p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
		-*)        echo "release-preflight.sh: unknown argument '$arg' (see --help)" >&2; exit 2 ;;
		*)         version="$arg" ;;
	esac
done

[ -n "$version" ] || { echo "release-preflight.sh: pass the version about to be tagged, e.g. tools/scripts/release-preflight.sh 0.2.2" >&2; exit 2; }
version="$(check_release_version "$version" release-preflight.sh)" || exit 2

# Captured stderr lands here rather than in the tree, which the first check reads.
temp_make dir release-preflight
work="$TempMade"

head_commit="$(git rev-parse HEAD)"
printf 'release-preflight.sh: %s at %s\n\n' "$version" "$(git rev-parse --short HEAD)"

# ⛔ EVERYTHING DOWNSTREAM READS THE REPOSITORY AT THE TAG. An uncommitted file is one the release does
# not carry, and every check below reads the working tree — so a dirty tree makes each of them a
# statement about something that is not being released.
if [ -n "$(git status --porcelain)" ]; then
	check_fail worktree-clean "uncommitted changes — the tag carries the committed tree, not this one"
	git status --porcelain > "$work/dirty"
	check_detail "$work/dirty"
else
	check_pass worktree-clean "nothing uncommitted"
fi

# ⛔ **A DRIFTED COPY OF `docs/` FAILS `website.yml`'s BUILD, ITS DEPLOY IS GATED `needs: build` AND
# THEREFORE SKIPS, AND THE RUN STILL REPORTS SUCCESS.** maxon.dev then stays on the previous release
# while the published notes link to a post that does not exist.
if [ ! -f "$WebsiteDir/$SyncDocsScript" ]; then
	check_fail website-docs-sync "$WebsiteDir/$SyncDocsScript is missing"
elif ! command -v node >/dev/null 2>&1; then
	check_fail website-docs-sync "node is not on PATH, so the check that gates the website build cannot run here"
elif ( cd "$WebsiteDir" && node "$SyncDocsScript" --check ) > "$work/sync.out" 2>&1; then
	check_pass website-docs-sync "the pages and generated files copied from docs/ and RELEASE_NOTES.md still match"
else
	check_fail website-docs-sync "a page or generated file copied from docs/ or RELEASE_NOTES.md has drifted — website.yml's build fails on this and its deploy then skips"
	check_detail "$work/sync.out"
fi

# The gate answers `skip` or `publish` on stdout and explains itself on stderr; exit 1 is a changed
# extension that cannot ship as it stands — a version that did not move, which `vsce` refuses at the very
# last step of a release, or a version or CHANGELOG not ready for one — each reason with its fix.
if extension_decision="$(tools/scripts/extension-release-gate.sh 2>"$work/extension.err")"; then
	check_pass extension-gate "the VS Code extension is a '$extension_decision' for this release"
else
	check_fail extension-gate "the extension changed and cannot be published as it stands"
	check_detail "$work/extension.err"
fi

# ⛔ A RELEASE WITH NO ENTRY DOES NOT SHIP: the maxon.dev post and the site's release notes page are both
# rendered from this section, and the release notes link to them.
if tools/scripts/release-notes.sh --section="$version" >/dev/null 2>"$work/release-notes.err"; then
	check_pass release-notes-entry "RELEASE_NOTES.md has an entry for $version"
else
	check_fail release-notes-entry "RELEASE_NOTES.md has no entry for $version"
	check_detail "$work/release-notes.err"
fi

# ⛔ `maxon upgrade` RUNS THIS SCRIPT FROM EVERY SHIPPED COMPILER, so `install-script.yml` lints it on
# every platform at the tag. Absent shellcheck the answer here is unknown, never clean.
if ! command -v shellcheck >/dev/null 2>&1; then
	check_skip install-sh-shellcheck "shellcheck is not on PATH — install-script.yml runs it at the tag"
elif shellcheck --shell=sh "$InstallShPath" > "$work/shellcheck.out" 2>&1; then
	check_pass install-sh-shellcheck "$InstallShPath is clean"
else
	check_fail install-sh-shellcheck "shellcheck refuses $InstallShPath"
	check_detail "$work/shellcheck.out"
fi

gh_unavailable="$(check_gh_reason)"

# ⚠ NOT EVERY COMMIT HAS A VERDICT, AND THAT IS NOT ONE. `ci.yml` publishes it (the status ci/main-verdict) at the end
# of each run on `main` and `release/*`, and its path filter skips a commit that changes only the self compile
# times — so a commit with no finished run legitimately has none, and the honest answer is "unknown". The tag's
# `ci-green.sh` waits for it.
if [ -n "$gh_unavailable" ]; then
	check_skip ci-green "$gh_unavailable"
elif ! ci_verdict="$(bash tools/scripts/ci-verdict.sh status '{owner}/{repo}' "$head_commit" 2>"$work/ci.err")"; then
	check_skip ci-green "gh could not read $CiWorkflow's verdict on this commit"
	check_detail "$work/ci.err"
elif [ -z "$ci_verdict" ]; then
	check_skip ci-green "no $CiWorkflow verdict at this commit yet — a run of it on main or release/* publishes one when it ends"
else
	ci_state="$(printf '%s' "$ci_verdict" | cut -d' ' -f1)"
	ci_url="$(printf '%s' "$ci_verdict" | cut -d' ' -f2)"

	case "$ci_state" in
		success) check_pass ci-green "$CiWorkflow is green at this commit" ;;
		failure) check_fail ci-green "$CiWorkflow is red at this commit — $ci_url" ;;
		pending) check_skip ci-green "$CiWorkflow is undecided at this commit while its lanes that got no runner are re-run — $ci_url" ;;
		error)   check_fail ci-green "$CiWorkflow is undecided at this commit and no re-run will follow: re-run the failed jobs or push again — $ci_url" ;;
		*)       check_fail ci-green "$CiWorkflow's verdict at this commit is '$ci_state', which no reader maps — $ci_url" ;;
	esac
fi

# ⛔ THE VERSION IS DERIVED FROM THE REF AT BUILD TIME AND LIVES NOWHERE ELSE, so the artifact is the
# only thing that can be asked. `release.sh --publish` refuses a tag the binary disagrees with, and
# that refusal arrives after four runners have each built and suite-tested the compiler.
maxon="$(maxon_compiler_path .)"

if [ ! -x "$maxon" ]; then
	check_fail compiler-version "no compiler at $maxon — build one on this branch before releasing"
elif ! reported="$("$maxon" version 2>"$work/version.err")"; then
	check_fail compiler-version "$maxon could not report its version"
	check_detail "$work/version.err"
else
	case "$reported" in
		*"maxon $version "*)
			check_pass compiler-version "$reported" ;;
		*)
			check_fail compiler-version "the compiler reports '$reported'"
			check_note "The number comes from the ref AT BUILD TIME: a vX.Y.Z tag or a release/X.Y.Z branch"
			check_note "gives it and anything else gives 'dev', so a branch cut after the last build still"
			check_note "reports the old number. Rebuild on the release branch, then run this again." ;;
	esac
fi

if ! check_summary release-preflight.sh; then
	exit 1
fi
