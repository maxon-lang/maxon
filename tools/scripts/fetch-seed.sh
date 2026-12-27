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
# ⭐ A SEED IS ONE DIRECTORY, put in place by one rename (lib/seed.sh), so no fetch takes a lock: of two at once one wins
# and the other drops its own. A staging it replaces is set aside first, as `<staging>.replaced.<random>`, which the gate
# removes where this does not.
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

cd "$scripts/../.."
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

# Without --if-stale the staging that is there is replaced; one that another fetch puts there meanwhile is kept.
replace=0
[ "$if_stale" = 1 ] || [ ! -e "$library" ] || replace=1

. tools/scripts/lib/archive.sh

mkdir -p "${library%/*}"
partial="$(mktemp -d "$library.partial.XXXXXX")"
aside=""
trap 'rm -rf "$partial" ${aside:+"$aside"}' EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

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

mv "$release/maxon" "$release/runtime" "$release/stdlib" "$partial/"
chmod +x "$partial/maxon"
printf '%s %s\n' "$tag" "$target" > "$partial/maxon$SeedRecordSuffix"
rm -rf "$work"

if [ "$replace" = 1 ] || ! seed_installed_whole "$library" "$tag" "$target"; then
	if [ -e "$library" ]; then
		# A name of its own, which no directory has: `mv` would move into one that is there. Another fetch may set the
		# staging aside first.
		aside="$(mktemp -d "$library.replaced.XXXXXX")"
		rmdir "$aside"
		mv "$library" "$aside" || [ ! -e "$library" ] || { echo "fetch-seed.sh: cannot replace $library" >&2; exit 1; }
	fi

	if ! mv "$partial" "$library"; then
		# A gate's sweep may have taken what was set aside; a second fetch installs the seed then.
		[ -z "$aside" ] || [ ! -e "$aside" ] || mv "$aside" "$library"
		echo "fetch-seed.sh: cannot put the seed at $library" >&2
		exit 1
	fi

	# `mv` moves into a directory that is there, which another fetch put there first.
	rm -rf "$library/${partial##*/}"
fi

seed_installed_whole "$library" "$tag" "$target" || { echo "fetch-seed.sh: $library is not whole after the fetch" >&2; exit 1; }
echo "fetch-seed.sh: installed $tag ($target) in $library" >&2
printf '%s\n' "$compiler"
