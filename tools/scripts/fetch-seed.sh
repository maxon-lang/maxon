#!/usr/bin/env bash
#
# Place the pinned seed compiler at `.bootstrap/maxon` (with its `.tag` record), the compiler that
# builds this tree, and stage the library its release carries in `.bootstrap/lib-<tag>-<target>/`.
#
# ⭐ THE SEED IS THE RELEASE `tools/scripts/seed-tag` NAMES. It is a compiler frozen by
# `tools/scripts/freeze-seed.sh` and published as a `seed-*` pre-release by `land.yml`, and it
# stays the seed until a commit moves the pin: a new release does not change what builds this tree.
# The pin is read from the checkout, so a commit and the seed that builds it travel together.
#
# ⛔ THE SEED'S SLOT HOLDS THE BINARY ALONE. An archive carries its own `stdlib/` and `runtime/`, and the
# compiler resolves both by walking UP from its own executable — so an archive unpacked into `.bootstrap/`
# would leave the release's stdlib and runtime beside the seed, and this checkout's own would never be read.
# The build would succeed and compile the wrong sources, silently. The archive is unpacked in a temporary
# directory and only the executable is copied into the slot.
#
# ⭐ THE RELEASE'S OWN LIBRARY IS STAGED APART, in `lib-<tag>-<target>/` beside the slot (`seed_install_library`):
# a second copy of the executable with the archive's `runtime/` and `stdlib/` beside it, which compiles
# against the library the seed was frozen with. A release whose archive carries none stages only the
# record that says so. `--if-stale` counts the staging as part of the slot, and `--copy-from` copies it
# with the seed where the other slot has it.
#
# ⛔ THE ARCHIVE IS CHECKED AGAINST THE `SHA256SUMS` BESIDE IT BEFORE IT IS UNPACKED, and a release
# or `--from` directory without one is refused: a pinned seed means exactly the bytes that were
# frozen.
#
# Usage:
#   tools/scripts/fetch-seed.sh                        # the pinned seed, for this host
#   tools/scripts/fetch-seed.sh seed-2026-10-20-0123456789ab
#                                                # that seed
#   tools/scripts/fetch-seed.sh v0.2.2                 # that release
#   tools/scripts/fetch-seed.sh --if-stale             # exit 0 without fetching when the slot already holds
#                                                # the tag and target (checked via `<seed>.tag`) and
#                                                # `lib-<tag>-<target>/` records their staging
#   tools/scripts/fetch-seed.sh --print-record         # print the slot's recorded `<tag> <target>` (or `none`)
#                                                # and exit 0 without fetching
#   tools/scripts/fetch-seed.sh --allow-none           # a pinned release this repository has not published is a
#                                                # notice, not a failure (a fork, before it publishes its own)
#   tools/scripts/fetch-seed.sh arm64-macos --output=PATH
#                                                # another target to PATH, leaving this host's slot untouched;
#                                                # a relative PATH is from the caller's directory
#   tools/scripts/fetch-seed.sh TAG --from=DIR         # from DIR's archives and SHA256SUMS, as
#                                                # freeze-seed.sh writes them to temp/seed/dist,
#                                                # before TAG is published, as land.yml's
#                                                # proofs do
#   tools/scripts/fetch-seed.sh TAG --copy-from=SEED   # the seed at SEED, whose `.tag` record must name TAG and the
#                                                # target, instead of a release's (exit 10
#                                                # when it names another); how the gate gives another tree
#                                                # the repository's seed
#
# A missing or empty `tools/scripts/seed-tag` is always a failure. A release is downloaded from its public URL
# (`seed_download_base` in `lib/seed.sh`: needs `curl`, no sign-in and no `gh`; MAXON_DOWNLOAD_BASE names another
# base laid out as `<base>/<tag>/<asset>`; `download_get` in `lib/download.sh` asks again after a 5xx answer or a cut connection),
# except with `--from` or `--copy-from`.

set -euo pipefail

caller_dir="$(pwd)"
repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
. tools/scripts/lib/seed.sh

tag=""
target=""
allow_none=0
if_stale=0
print_record=0
output=""
from=""
copy_from=""

caller_path() {
	case "$1" in
		/*|[A-Za-z]:*) printf '%s' "$1" ;;
		*)             printf '%s/%s' "$caller_dir" "$1" ;;
	esac
}

for argument in "$@"; do
	if maxon_is_target "$argument"; then
		target="$argument"
		continue
	fi

	case "$argument" in
		--allow-none)                               allow_none=1 ;;
		--if-stale)                                 if_stale=1 ;;
		--print-record)                             print_record=1 ;;
		--from=?*)                                  from="$(caller_path "${argument#--from=}")" ;;
		--copy-from=?*)                             copy_from="$(caller_path "${argument#--copy-from=}")" ;;
		--output=?*)                                output="$(caller_path "${argument#--output=}")" ;;
		v[0-9]*|seed-?*)                            tag="$argument" ;;
		*) echo "fetch-seed.sh: unknown argument: $argument" >&2; exit 2 ;;
	esac
done

seed="$(maxon_downloaded_path)"
[ -z "$output" ] || seed="$output"

if [ "$print_record" = 1 ]; then
	[ -z "$from" ] && [ -z "$copy_from" ] && [ "$allow_none" = 0 ] && [ "$if_stale" = 0 ] && [ -z "$tag" ] && [ -z "$target" ] \
		|| { echo "fetch-seed.sh: --print-record accepts only --output=PATH" >&2; exit 2; }

	if record="$(seed_read_record "$seed")"; then
		printf '%s\n' "$record"
	else
		printf 'none\n'
	fi

	exit 0
fi

host_target="$(maxon_host_target)"
[ -n "$target" ] || target="$host_target"
[ -z "$from" ] || [ "$allow_none" = 0 ] || { echo "fetch-seed.sh: --from and --allow-none cannot be combined — a local directory either holds the seed or does not" >&2; exit 2; }
[ -z "$copy_from" ] || { [ -z "$from" ] && [ "$allow_none" = 0 ]; } || { echo "fetch-seed.sh: --copy-from takes a seed, not a release, so it cannot be combined with --from or --allow-none" >&2; exit 2; }
[ -z "$from" ] || [ -n "$tag" ] || { echo "fetch-seed.sh: --from needs the tag its archives were frozen as" >&2; exit 2; }
[ "$target" = "$host_target" ] || [ -n "$output" ] || { echo "fetch-seed.sh: target $target is not this host ($host_target) — pass --output=PATH so the host's seed slot is not overwritten" >&2; exit 2; }

if [ -z "$tag" ]; then
	tag="$(seed_pinned_tag fetch-seed.sh)"
fi

if [ "$if_stale" = 1 ] && seed_is_current "$seed" "$tag" "$target" && seed_library_is_current "$seed" "$tag" "$target"; then
	exit 0
fi

if [ -n "$copy_from" ]; then
	copied=0
	seed_install_copy "$copy_from" "$seed" "$tag" "$target" || copied=$?
	[ "$copied" != "$SeedExitNotCurrent" ] || echo "fetch-seed.sh: $copy_from is $(seed_read_record "$copy_from" || echo unrecorded), not $tag $target" >&2
	[ "$copied" = 0 ] || exit "$copied"
	echo "fetch-seed.sh: $seed is $tag ($target), copied from $copy_from"
	exit 0
fi

. tools/scripts/lib/archive.sh

download_release() {
	local missing

	if ! seed_release_published "$tag"; then
		missing="$tag is not published in this repository (not found: $(seed_release_url "$tag" "$ChecksumsAsset"))"

		if [ "$allow_none" = 1 ]; then
			echo "fetch-seed.sh: $missing — no seed to build with"
			exit 0
		fi

		echo "fetch-seed.sh: $missing" >&2
		exit 1
	fi

	seed_release_download "$target" "$work"
}

copy_local_release() {
	local archive_file archive

	[ -d "$from" ] || { echo "fetch-seed.sh: --from=$from is not a directory" >&2; exit 1; }

	archive_file="$(maxon_archive_file "$tag" "$target")"
	archive="$from/$archive_file"
	[ -f "$archive" ] || { echo "fetch-seed.sh: $from holds no $(basename "$archive") — no $target archive frozen as $tag" >&2; exit 1; }
	[ -f "$from/$ChecksumsAsset" ] || { echo "fetch-seed.sh: $from holds no $ChecksumsAsset" >&2; exit 1; }

	cp "$archive" "$from/$ChecksumsAsset" "$work"
}

temp_make dir fetch-seed
work="$TempMade"

if [ -n "$from" ]; then
	copy_local_release
else
	download_release
fi

archive_ext="$(maxon_target_archive_ext "$target")"
archive="$(find "$work" -maxdepth 1 -type f -name "*-$target.$archive_ext" | head -n1)"
[ -n "$archive" ] || { echo "fetch-seed.sh: $tag publishes no archive for $target" >&2; exit 1; }
[ -f "$work/$ChecksumsAsset" ] || { echo "fetch-seed.sh: $tag publishes no $ChecksumsAsset" >&2; exit 1; }

expected="$(awk -v name="$(basename "$archive")" '$2 == name || $2 == "*" name { print $1 }' "$work/$ChecksumsAsset")"
[ -n "$expected" ] || { echo "fetch-seed.sh: $ChecksumsAsset of $tag does not list $(basename "$archive")" >&2; exit 1; }
actual="$(sha256_of "$archive")"
[ "$expected" = "$actual" ] || { echo "fetch-seed.sh: $(basename "$archive") does not match $ChecksumsAsset of $tag" >&2; exit 1; }

unpack_archive "$archive" "$work/unpacked"

exe_ext="$(maxon_target_exe_ext "$target")"
binary_name="maxon$exe_ext"
found="$(find "$work/unpacked" -mindepth 2 -maxdepth 2 -type f -name "$binary_name")"
[ -n "$found" ] || { echo "fetch-seed.sh: no maxon binary in $tag's $target archive" >&2; exit 1; }

# The library is staged first, so that an archive whose library is refused leaves the slot as it was.
seed_install_library "$(dirname "$found")" "$seed" "$tag" "$target"

# -f, not -x: Git Bash answers -x from a file's extension or its first bytes (#! or MZ), which the ELF or Mach-O seed
# of another target fetched there lacks.
if [ -f "$(seed_library_seed "$seed" "$tag" "$target")" ]; then
	echo "fetch-seed.sh: $(seed_library_directory "$seed" "$tag" "$target") holds the seed with the runtime/ and stdlib/ of $tag"
else
	echo "fetch-seed.sh: $tag carries no runtime/ and stdlib/, so $(seed_library_directory "$seed" "$tag" "$target") records only that"
fi

seed_install_from "$found" "$seed" "$tag" "$target"
echo "fetch-seed.sh: $seed is $tag ($target)"
