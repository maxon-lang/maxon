#!/usr/bin/env bash
#
# Install the pinned seed compiler, which builds this tree, as `.bootstrap/lib-<tag>-<target>/maxon` beside the `runtime/`
# and `stdlib/` its release carries, and print that compiler's path: standard output is that path alone, and every message
# goes to standard error. On Windows, under Git Bash, this starts fetch-seed.ps1, so that each host has one implementation.
#
# ⭐ THE SEED IS THE RELEASE `tools/scripts/seed-tag` NAMES. It is a compiler frozen by `release freeze-seed` and published
# as a `seed-*` pre-release by `release publish-seed`, and it stays the seed until a commit moves the pin: a new release
# does not change what builds this tree. The pin is read from the checkout, so a commit and the seed that builds it travel
# together.
#
# ⭐ A SEED IS ONE DIRECTORY, put in place by one rename (lib/seed.sh), so no fetch takes a lock. What has the staging's name
# is set aside first, in `<staging>.replaced.<random>.<n>/`, and looked at again there, since another fetch may have put a
# whole seed in its place meanwhile: that one goes back, but for a repair, and nothing set aside is removed before a whole
# seed is in place. Between the two renames the staging has no name, which no order of renames avoids: whoever finds it so
# looks again for a moment before it refuses. A fetch that HUP, INT or TERM ends puts back what it set aside where nothing
# has the place; what one that is killed leaves, the gate removes. fetch-seed.ps1 takes the same steps.
#
# ⛔ THE ARCHIVE IS CHECKED AGAINST THE `SHA256SUMS` BESIDE IT BEFORE IT IS UNPACKED, and a release without one is refused:
# a pinned seed means exactly the bytes that were frozen.
#
# Usage:
#   tools/scripts/fetch-seed.sh [TAG] [TARGET] [--if-stale] [--output=PATH]
#     TAG            a seed-* or v* release, in place of the pin
#     TARGET         asserts this host's target; any other word is refused (exit 2)
#     --if-stale     fetch nothing where that seed is installed whole; without it the seed is installed again (the repair)
#     --output=PATH  stage beside PATH, from the caller's directory, in place of .bootstrap/; PATH itself is not written
#
# A released compiler runs `fetch-seed.sh TAG --output=PATH` in a checkout (maxon-bin/driver/repositorytasks.maxon), so those
# words and the staging's place, layout and record stay as they are.
#
# A release is downloaded from its public URL (`seed_download_base` in `lib/seed.sh`: needs `curl`, no sign-in and no `gh`;
# MAXON_DOWNLOAD_BASE names another base laid out as `<base>/<tag>/<asset>`; `download_get` in `lib/download.sh` asks again
# after a 5xx answer or a cut connection).

set -euo pipefail

usage_exit=2
caller=$PWD
scripts=${0%/*}
[ "$scripts" != "$0" ] || scripts=.

tag=""
word=""
if_stale=0
output=""

for argument in "$@"; do
	case "$argument" in
		--if-stale)     if_stale=1 ;;
		--output=?*)    output="${argument#--output=}" ;;
		v[0-9]*|seed-?*) tag="$argument" ;;
		*)
			[ -z "$word" ] || { echo "fetch-seed.sh: unknown argument: $argument" >&2; exit "$usage_exit"; }
			word="$argument" ;;
	esac
done

# The one other word it takes is this host's target.
check_target_word() {
	[ -z "$word" ] || [ "$word" = "$1" ] \
		|| { echo "fetch-seed.sh: unknown argument: $word (the one TARGET it takes is this host's, $1)" >&2; exit "$usage_exit"; }
}

case "$OSTYPE" in
	msys*|cygwin*)
		if [ -n "$word" ]; then
			MAXON_TARGETS_TABLE="$scripts/targets/targets.tsv"
			. "$scripts/lib/host-binaries.sh"
			check_target_word "$(maxon_host_target)"
		fi

		words=()
		[ -z "$tag" ] || words+=("$tag")
		[ "$if_stale" = 0 ] || words+=(-IfStale)
		[ -z "$output" ] || words+=(-Output "$output")

		# Windows PowerShell builds its own module path, where one it inherited may be another edition's; and a path in a
		# word reaches it as Windows spells it.
		unset PSModulePath MSYS_NO_PATHCONV MSYS2_ARG_CONV_EXCL
		exec powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$scripts/fetch-seed.ps1" ${words[@]+"${words[@]}"}
		;;
esac

case "$output" in
	""|/*) ;;
	*)     output="$caller/$output" ;;
esac

# A CDPATH would have `cd` search it for a relative path, and print what it found.
CDPATH= cd -- "$scripts/../.."
. tools/scripts/lib/seed.sh

target="$(maxon_host_target)"
check_target_word "$target"
[ -n "$tag" ] || tag="$(seed_pinned_tag fetch-seed.sh)"
[ -n "$output" ] || output="$PWD/$SeedDirectory/maxon"
library="$(seed_library_directory "${output%/*}" "$tag" "$target")"
compiler="$library/maxon"

if [ "$if_stale" = 1 ] && seed_installed_whole "$library" "$tag" "$target"; then
	printf '%s\n' "$compiler"
	exit 0
fi

# Whether anything has the name $1, a link to nothing too.
present() {
	[ -e "$1" ] || [ -L "$1" ]
}

# `mv` moves into a directory that is there. A directory that has the compiler's name cannot go into one that holds a
# compiler, so its rename onto a whole seed is refused: a seed on its way to the staging's name, and one set aside, have it.
seat="maxon"

# How often, and at what pause in seconds, the staging is looked at again before a fetch refuses.
looks=50
look_pause=0.1

# Without --if-stale the staging that is there is replaced; one that another fetch puts there meanwhile is kept.
repair=0
[ "$if_stale" = 1 ] || ! present "$library" || repair=1

# Where this fetch stages, the directory it last set something aside in, and what goes back where nothing has the place, each
# empty where there is none.
partial=""
aside=""
set_asides=0
back=""
settled=0

# Renames what has the staging's name into a directory of its own.
set_aside() {
	set_asides=$((set_asides + 1))
	aside="$asides.$set_asides"
	{ mkdir "$aside" && mv -f "$library" "$aside/$seat"; } 2> "$refusal" || return 1
	choose_back
}

# The last whole seed set aside goes back, and the first thing set aside where none is whole.
choose_back() {
	[ -n "$aside" ] || return 0

	if seed_installed_whole "$aside/$seat" "$tag" "$target" || { [ -z "$back" ] && present "$aside/$seat"; }; then
		back="$aside/$seat"
	fi
}

# Renames $1 to the staging's name where nothing has it.
take_place() {
	! present "$library" || return 1
	mv -f "$1" "$library" 2> "$refusal" || return 1
	[ -d "$library/$seat" ] || return 0
	# It went into a staging with no compiler, which another fetch put back meanwhile.
	mv -f "$library/$seat" "$1" 2> "$refusal" || true
	return 1
}

# Puts back what a fetch that did not come to its end set aside, and removes what is aside once a whole seed has the place.
finish() {
	trap '' HUP INT TERM

	if [ "$settled" = 0 ]; then
		choose_back
		[ -z "$back" ] || take_place "$back" || true
	fi

	if [ "$settled" = 1 ] || seed_installed_whole "$library" "$tag" "$target"; then
		remove="rm -rf"
	else
		remove="rmdir"
	fi

	while [ "$set_asides" -gt 0 ]; do
		$remove "$asides.$set_asides" 2>/dev/null || true
		set_asides=$((set_asides - 1))
	done

	[ -z "$partial" ] || rm -rf "$partial"
}

. tools/scripts/lib/archive.sh

mkdir -p "${library%/*}"
trap finish EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
partial="$(mktemp -d "$library.partial.XXXXXX")"
asides="$library.replaced.${partial##*.}"
refusal="$partial/refusal"

work="$partial/fetch"
mkdir "$work"
seed_release_download "$tag" "$target" "$work"
archive_file="$(seed_archive_file "$tag" "$target")"
archive="$work/$archive_file"

# Every line of the archive's digest must give one digest, its digits compared without case.
expected=""
shopt -s nocasematch

while read -r digest name rest || [ -n "$digest" ]; do
	name="${name%$'\r'}"
	[ "${name#\*}" = "$archive_file" ] && [ -z "$rest" ] && [[ $digest =~ ^[0-9a-f]{64}$ ]] || continue

	if [ -n "$expected" ] && [[ $digest != "$expected" ]]; then
		echo "fetch-seed.sh: $ChecksumsAsset of $tag gives $archive_file two different digests" >&2
		exit 1
	fi

	expected="$digest"
done < "$work/$ChecksumsAsset"

[ -n "$expected" ] || { echo "fetch-seed.sh: $ChecksumsAsset of $tag does not list $archive_file" >&2; exit 1; }
actual="$(sha256_of "$archive")"
[[ $actual == "$expected" ]] || { echo "fetch-seed.sh: $archive_file does not match $ChecksumsAsset of $tag" >&2; exit 1; }
shopt -u nocasematch

unpack_archive "$archive" "$work/unpacked"

set -- "$work/unpacked"/*
[ $# = 1 ] && [ -d "$1" ] || { echo "fetch-seed.sh: $archive_file does not hold one top directory" >&2; exit 1; }
release="$1"
[ -f "$release/maxon" ] || { echo "fetch-seed.sh: no maxon binary in $tag's $target archive" >&2; exit 1; }

missing=""

for directory in $MaxonLibraryDirectories; do
	[ -d "$release/$directory" ] || missing="$missing $directory/"
done

if [ -n "$missing" ]; then
	echo "fetch-seed.sh: $tag's $target archive holds no$missing, and a seed carries the runtime/ and stdlib/ of its release beside its compiler: renew the seed, ./tools/seed.sh (.\\tools\\seed.ps1 on Windows)" >&2
	exit 1
fi

mkdir "$partial/$seat"
mv "$release/maxon" "$release/runtime" "$release/stdlib" "$partial/$seat/"
chmod +x "$partial/$seat/maxon"
printf '%s %s\n' "$tag" "$target" > "$partial/$seat/maxon$SeedRecordSuffix"
rm -rf "$work"

# A repair ends once its own seed was in place, and any other fetch once a whole one is.
while [ "$repair" = 1 ] || ! seed_installed_whole "$library" "$tag" "$target"; do
	! present "$library" || set_aside || true
	seed="$partial/$seat"

	# The whole seed that another fetch put there since this one looked.
	if [ "$repair" = 0 ] && [ -n "$back" ] && seed_installed_whole "$back" "$tag" "$target"; then
		seed="$back"
	fi

	if take_place "$seed"; then
		repair=0
		aside=""
		back=""
		continue
	fi

	# The place is not left empty while this waits.
	if [ -n "$back" ] && take_place "$back"; then
		aside=""
		back=""
	fi

	if [ "$looks" = 0 ]; then
		reason="$(cat "$refusal")"
		[ -d "$partial/$seat" ] || reason="the seed that this fetch put there is gone"
		echo "fetch-seed.sh: cannot replace $library: $reason" >&2
		exit 1
	fi

	looks=$((looks - 1))
	sleep "$look_pause"
done

settled=1
echo "fetch-seed.sh: installed $tag ($target) in $library" >&2
printf '%s\n' "$compiler"
