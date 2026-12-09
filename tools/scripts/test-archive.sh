#!/usr/bin/env bash
#
# Tests for how an archive is unpacked and a .zip is made (`tools/scripts/lib/archive.sh`) on a host
# whose PATH has no `unzip` and no `zip`, as Git for Windows' bash may have neither: every format is
# packed and unpacked, and the pinned seed is fetched from a local directory (`fetch-seed.sh --from`),
# with both shadowed by stand-ins that record the call and fail as a missing command does. On Windows
# and macOS no stand-in may run; a host without a bsdtar packs and unpacks a .zip with the real ones.
# Stages everything under the system temp directory and never touches `.bootstrap/`.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
. tools/scripts/lib/seed.sh
. tools/scripts/lib/archive.sh
. tools/scripts/lib/checksums.sh
. tools/scripts/lib/system-temp.sh

MissingCommandExit=127
ArchiveFormats="zip tar.gz tar.xz"

fail() {
	echo "test-archive.sh: FAIL: $*" >&2
	exit 1
}

temp_make dir test-archive
work="$TempMade"

stand_ins="$work/stand-ins"
called="$work/stand-ins-called"
mkdir -p "$stand_ins"
: > "$called"

for missing in unzip zip; do
	printf '#!/bin/sh\necho "%s $*" >> "%s"\necho "%s: command not found" >&2\nexit %s\n' \
		"$missing" "$called" "$missing" "$MissingCommandExit" > "$stand_ins/$missing"
	chmod +x "$stand_ins/$missing"
done

real_path="$PATH"
without_zip_tools="$stand_ins:$PATH"

bsdtar="$(host_bsdtar)" || fail "host_bsdtar failed"

case "$(uname -s)" in
	MINGW*|MSYS*|CYGWIN*|Windows_NT|Darwin*)
		[ -n "$bsdtar" ] || fail "this host ships a bsdtar, and host_bsdtar found none" ;;
esac

echo "test-archive.sh: bsdtar here: ${bsdtar:-none}"

assert_no_stand_in_ran() {
	[ ! -s "$called" ] || fail "$1 ran a command the host may lack: $(cat "$called")"
}

# The path the PATH of a case is set to: a .zip on a host without a bsdtar needs the real zip and unzip.
path_for() {
	if [ "$1" = zip ] && [ -z "$bsdtar" ]; then
		printf '%s' "$real_path"
	else
		printf '%s' "$without_zip_tools"
	fi
}

stage="$work/stage/payload"
mkdir -p "$stage/sub"
printf 'binary\n' > "$stage/maxon"
chmod +x "$stage/maxon"
printf 'nested data\n' > "$stage/sub/data.txt"

pack() {
	local format="$1" archive="$2"

	case "$format" in
		zip|tar.gz) make_archive "$archive" "$stage" ;;
		tar.xz)     "${bsdtar:-tar}" -cJf "$(bsdtar_path "$archive")" -C "$(bsdtar_path "$(dirname "$stage")")" "$(basename "$stage")" ;;
		*)          fail "no case packs $format" ;;
	esac
}

for format in $ArchiveFormats; do
	archive="$work/out/payload.$format"
	into="$work/unpacked-$format"
	mkdir -p "$work/out"

	PATH="$(path_for "$format")"
	pack "$format" "$archive" || fail "packing a .$format failed"
	unpack_archive "$archive" "$into" || fail "unpacking a .$format failed"
	PATH="$real_path"

	[ "$(cat "$into/payload/sub/data.txt")" = "nested data" ] || fail ".$format lost payload/sub/data.txt"
	[ "$(cat "$into/payload/maxon")" = "binary" ] || fail ".$format lost payload/maxon"
	assert_no_stand_in_ran ".$format"
done

unknown_rc=0
unknown_err="$(unpack_archive "$work/out/payload.rar" "$work/unpacked-rar" 2>&1)" || unknown_rc=$?
[ "$unknown_rc" -ne 0 ] || fail "an archive no unpacker reads must fail"
case "$unknown_err" in
	*"no unpacker reads"*) ;;
	*) fail "an unknown archive must be named as one: got '$unknown_err'" ;;
esac

host_target="$(maxon_host_target)"
host_format="$(maxon_target_archive_ext "$host_target")"
exe_ext="$(maxon_target_exe_ext "$host_target")"
tag="seed-2026-01-01-aaaaaaaaaaaa"
stem="$(maxon_archive_stem "$tag" "$host_target")"
dist="$work/dist"
seed_stage="$work/seed-stage/$stem"
mkdir -p "$dist" "$seed_stage"
printf '#!/bin/sh\necho seed\n' > "$seed_stage/maxon$exe_ext"
chmod +x "$seed_stage/maxon$exe_ext"

PATH="$(path_for "$host_format")"
make_archive "$dist/$(maxon_archive_file "$tag" "$host_target")" "$seed_stage" || fail "packing the seed archive failed"
write_checksums "$dist" "$(maxon_archive_file "$tag" "$host_target")"
slot="$work/slot/maxon$exe_ext"
bash tools/scripts/fetch-seed.sh "$tag" --from="$dist" --output="$slot" || fail "fetch-seed.sh failed"
PATH="$real_path"

grep -q 'echo seed' "$slot" || fail "fetch-seed.sh placed the wrong binary"
assert_no_stand_in_ran "fetch-seed.sh"

echo "test-archive.sh: all cases passed"
