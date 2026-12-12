#!/usr/bin/env bash
#
# Should this release publish the VS Code extension?
#
# ⭐⭐ **THREE ANSWERS, NOT TWO, AND THE THIRD IS THE ONE WORTH HAVING.** `vsce` REFUSES to republish a
# version that already exists, so an extension that changed without its version being bumped fails at
# the very last step of a release — after the compiler is published and the tag is public. The bump is
# hand-maintained and nothing anywhere reminded anyone to make it.
#
#   skip      nothing under vscode-extension/ changed in this range. Publish nothing. NOT a failure:
#             measured, 0 of the 21 commits since v0.1.0 touch it, so this is the ordinary case.
#   publish   it changed, its version moved, and the version and the CHANGELOG are ready to ship.
#   (exit 1)  it changed and cannot ship as it stands: the version did not move or is not
#             YEAR.MONTH.PATCH, or the CHANGELOG's newest heading is not that version or `## Unreleased`
#             remains. Every reason is named at once, each with its fix.
#
# ⚠ THE EXTENSION'S VERSION IS ITS OWN, NOT THE COMPILER'S. Lockstep would republish a byte-identical
# extension under a new number at every compiler release and make its version history meaningless.
# It is a calendar version, YEAR.MONTH.PATCH (`2026.9.0`), so it is never read as a compiler version:
# a release takes the year and month it ships in, a second one that month bumps PATCH, and no part has
# a leading zero, which the Marketplace refuses.
#
# Usage:
#   tools/scripts/extension-release-gate.sh [--at=<rev>] [<tag>]
#
#   --at=<rev>   decide for the release at <rev> (default HEAD). The manifest and the CHANGELOG are read
#                as committed there, so an uncommitted edit counts for nothing.
#   <tag>        the release to compare against (default the newest release tag <rev> does not contain)

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
# The library is resolved against the repository root, which shellcheck has no way to know.
# shellcheck disable=SC1091
. tools/scripts/lib/release-checks.sh

ReleaseTagGlob='v[0-9]*'
UnreleasedHeading="Unreleased"
# YEAR.MONTH.PATCH with no leading zero in any part, and a month that exists.
CalendarVersionPattern='^[1-9][0-9]{3}\.([1-9]|1[0-2])\.(0|[1-9][0-9]*)$'

at="HEAD"
previous=""

for arg in "$@"; do
	case "$arg" in
		--at=*) at="${arg#--at=}" ;;
		-*)     echo "extension-release-gate: unknown argument '$arg'" >&2; exit 2 ;;
		*)      previous="$arg" ;;
	esac
done

if [ -z "$previous" ]; then
	# ⛔ `--no-contains`, because the publish workflow runs AT the release's own tag: the newest tag
	# there is the release being published, the range is empty, and the answer is a green `skip` for an
	# extension that must ship. Excluding tags on or after <rev> gives the previous release from the tag
	# and from an untagged commit alike.
	previous="$(git tag --list "$ReleaseTagGlob" --no-contains "$at" --sort=-v:refname | head -n1)"
fi

if [ -n "$previous" ]; then
	# ⛔ THE EXTENSION'S OWN CHANGELOG IS EXCLUDED: editing it is not a change to the
	# extension, and counting it would demand a version bump for a file the marketplace renders rather
	# than runs.
	changed="$(git log --format='%h %s' "$previous..$at" -- "$ExtensionDir" ':(exclude)'"$ExtensionChangelog")"

	if [ -z "$changed" ]; then
		echo "extension-release-gate: nothing under $ExtensionDir/ changed since $previous" >&2
		echo "skip"
		exit 0
	fi
fi

now="$(extension_manifest_field "$at" version)"

[ -n "$now" ] || { echo "extension-release-gate: $ExtensionManifest at $at declares no version" >&2; exit 1; }

refusals=0

refuse() {
	refusals=$((refusals + 1))
	echo "extension-release-gate: $1" >&2
	shift
	for line in "$@"; do
		echo "  $line" >&2
	done
}

# ⚠ NO PRIOR RELEASE MEANS EVERYTHING IS NEW, so there is no version to compare a bump against; the
# version and the CHANGELOG are still refused below like any other.
if [ -z "$previous" ]; then
	echo "extension-release-gate: no prior release tag; the first release publishes the extension" >&2
else
	was="$(extension_manifest_field "$previous" version 2>/dev/null || true)"

	if [ "$was" = "$now" ]; then
		refuse "the extension changed since $previous but its version is still $now." \
			"vsce refuses to republish an existing version, so this release would publish the compiler and" \
			"then fail to publish the extension. Set \"version\" in $ExtensionManifest to this month's" \
			"YEAR.MONTH.0, or bump PATCH if the extension already shipped this month." \
			"" \
			"Commits touching $ExtensionDir/:"
		printf '%s\n' "$changed" | sed 's/^/    /' >&2
	fi
fi

if ! printf '%s' "$now" | grep -E "$CalendarVersionPattern" >/dev/null; then
	refuse "the extension's version $now is not YEAR.MONTH.PATCH." \
		"Set \"version\" in $ExtensionManifest to the year and month the release ships and its PATCH, with" \
		"no leading zero in any part (2026.12.0, not 2026.12.00 or 2026.012.0)."
fi

# ⛔ THE CHANGELOG IS THE MARKETPLACE'S CHANGELOG TAB, PUBLISHED INSIDE THE `.vsix`. A version whose
# entry is still headed `## Unreleased`, or has no heading at all, ships a page that describes nothing
# under the number users see, and a published version cannot be corrected.
if ! changelog="$(git show "$at:$ExtensionChangelog" 2>/dev/null | tr -d '\r')"; then
	refuse "$ExtensionChangelog at $at does not exist." \
		"Write it, with a \`## $now\` heading over what this version changes."
else
	newest="$(printf '%s\n' "$changelog" | sed -n 's/^## //p' | head -n1)"

	if [ "$newest" = "$UnreleasedHeading" ]; then
		refuse "the newest heading of $ExtensionChangelog is \`## $UnreleasedHeading\`, not \`## $now\`." \
			"Rename \`## $UnreleasedHeading\` to \`## $now\`."
	elif [ "$newest" != "$now" ]; then
		refuse "the newest heading of $ExtensionChangelog is \`## ${newest:-(none)}\`, not \`## $now\`." \
			"Add \`## $now\` above it, over what this version changes."
	elif printf '%s\n' "$changelog" | grep -Fx "## $UnreleasedHeading" >/dev/null; then
		refuse "$ExtensionChangelog still has a \`## $UnreleasedHeading\` heading below \`## $now\`." \
			"Move its entries under \`## $now\` and delete the heading."
	fi
fi

if [ "$refusals" -gt 0 ]; then
	exit 1
fi

if [ -n "$previous" ]; then
	echo "extension-release-gate: $ExtensionDir/ changed since $previous and the version went $was -> $now" >&2
fi
echo "publish"
