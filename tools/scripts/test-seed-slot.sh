#!/usr/bin/env bash
#
# Tests for the seed slot contract (`tools/scripts/fetch-seed.sh`, `tools/scripts/lib/seed.sh`,
# `tools/scripts/build-from-seed.sh`): stages dummy archives under the system temp directory
# and never touches `.bootstrap/`.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
. tools/scripts/lib/seed.sh
. tools/scripts/lib/archive.sh
. tools/scripts/lib/system-temp.sh

fail() {
	echo "test-seed-slot.sh: FAIL: $*" >&2
	exit 1
}

assert_eq() {
	local actual="$1" expected="$2" label="$3"
	[ "$actual" = "$expected" ] || fail "$label: got '$actual', expected '$expected'"
}

assert_contains() {
	local haystack="$1" needle="$2" label="$3"
	case "$haystack" in
		*"$needle"*) ;;
		*) fail "$label: expected '$needle' in '$haystack'" ;;
	esac
}

assert_file_contains() {
	local path="$1" needle="$2" label="$3"
	[ -f "$path" ] || fail "$label: $path does not exist"
	assert_contains "$(cat "$path")" "$needle" "$label"
}

stages_of() {
	find "$(dirname "$1")" -maxdepth 1 -name "$(basename "$1")$SeedStageSuffix*" | wc -l | tr -d ' '
}

assert_no_stage() {
	local slot="$1" label="$2"
	assert_eq "$(stages_of "$slot")" 0 "$label left a staged seed beside $slot"
	[ ! -e "$slot$SeedLockSuffix" ] || fail "$label left $slot$SeedLockSuffix behind"
}

# Polls for a condition that a held fetch reaches; a fetch with no hold point never does, and the case fails.
WaitPolls=300
WaitPollSeconds="0.1"

wait_until() {
	local label="$1" polls=0
	shift

	until "$@"; do
		polls=$((polls + 1))
		[ "$polls" -lt "$WaitPolls" ] || fail "$label never happened"
		sleep "$WaitPollSeconds"
	done
}

temp_make dir test-seed-slot
work="$TempMade"

host_target="$(maxon_host_target)"
exe_ext="$(maxon_target_exe_ext "$host_target")"
archive_ext="$(maxon_target_archive_ext "$host_target")"

other_target=""
for candidate in $MaxonTargets; do
	if [ "$candidate" != "$host_target" ]; then
		other_target="$candidate"
		break
	fi
done
[ -n "$other_target" ] || fail "could not find a second target besides $host_target"

tag_a="seed-2026-01-01-aaaaaaaaaaaa"
tag_b="seed-2026-01-02-bbbbbbbbbbbb"

# A fifth argument names the library directories the archive carries beside the binary, each holding one file that
# names the payload, and a sixth the file to ship as the binary in place of a script that prints the payload.
stage_dummy_dist() {
	local dir="$1" tag="$2" target="$3" payload="$4" library="${5:-}" binary="${6:-}"
	local stem archive target_exe stage directory

	stem="$(maxon_archive_stem "$tag" "$target")"
	archive="$dir/$(maxon_archive_file "$tag" "$target")"
	target_exe="$(maxon_target_exe_ext "$target")"
	stage="$work/stage-$(basename "$dir")-$tag-$target"

	mkdir -p "$dir" "$stage/$stem"

	if [ -n "$binary" ]; then
		cp "$binary" "$stage/$stem/maxon$target_exe"
	else
		printf '#!/bin/sh\necho %s\n' "$payload" > "$stage/$stem/maxon$target_exe"
	fi

	chmod +x "$stage/$stem/maxon$target_exe"

	for directory in $library; do
		mkdir -p "$stage/$stem/$directory"
		printf '%s\n' "$payload" > "$stage/$stem/$directory/files.txt"
	done

	make_archive "$archive" "$stage/$stem"
	write_checksums "$dir" "$(basename "$archive")"
}

stage_dummy_dist "$work/dist-a" "$tag_a" "$host_target" "seed-a"
stage_dummy_dist "$work/dist-b" "$tag_b" "$host_target" "seed-b"
stage_dummy_dist "$work/dist-other" "$tag_a" "$other_target" "seed-other"
stage_dummy_dist "$work/dist-lib-a" "$tag_a" "$host_target" "seed-lib-a" "$MaxonLibraryDirectories"
stage_dummy_dist "$work/dist-lib-b" "$tag_b" "$host_target" "seed-lib-b" "$MaxonLibraryDirectories"
stage_dummy_dist "$work/dist-lib-part" "$tag_b" "$host_target" "seed-lib-part" "stdlib"

mkdir -p "$work/dist-bad-sum"
cp "$work/dist-b/$(maxon_archive_file "$tag_b" "$host_target")" "$work/dist-bad-sum/"
printf '0000000000000000000000000000000000000000000000000000000000000000  %s\n' \
	"$(maxon_archive_file "$tag_b" "$host_target")" > "$work/dist-bad-sum/$ChecksumsAsset"

mkdir -p "$work/dist-no-bin" "$work/stage-no-bin/$(maxon_archive_stem "$tag_b" "$host_target")"
printf 'not a binary\n' > "$work/stage-no-bin/$(maxon_archive_stem "$tag_b" "$host_target")/README.txt"
no_bin_archive="$work/dist-no-bin/$(maxon_archive_file "$tag_b" "$host_target")"
case "$archive_ext" in
	zip)    make_zip "$no_bin_archive" "$work/stage-no-bin/$(maxon_archive_stem "$tag_b" "$host_target")" ;;
	tar.gz) tar -czf "$no_bin_archive" -C "$work/stage-no-bin" "$(maxon_archive_stem "$tag_b" "$host_target")" ;;
	*)      fail "unsupported archive extension $archive_ext" ;;
esac
write_checksums "$work/dist-no-bin" "$(basename "$no_bin_archive")"

slot="$work/slot/maxon$exe_ext"
record="$slot.tag"
missing_from="$work/does-not-exist"

bash tools/scripts/fetch-seed.sh "$tag_a" --from="$work/dist-a" --output="$slot" --if-stale
assert_file_contains "$slot" "seed-a" "empty slot binary"
assert_eq "$(tr -d '\r\n' < "$record")" "$tag_a $host_target" "empty slot record"
assert_eq "$(tr -d '\r\n' < "$work/slot/lib-$tag_a-$host_target/maxon$exe_ext$SeedRecordSuffix")" "$tag_a $host_target" "an archive without a library records its staging"
[ ! -e "$work/slot/lib-$tag_a-$host_target/maxon$exe_ext" ] || fail "an archive without a library staged a copy of the seed"

# Passing a nonexistent --from proves --if-stale skips the fetch when current.
bash tools/scripts/fetch-seed.sh "$tag_a" --from="$missing_from" --output="$slot" --if-stale
assert_file_contains "$slot" "seed-a" "current slot binary unchanged"
assert_eq "$(tr -d '\r\n' < "$record")" "$tag_a $host_target" "current slot record unchanged"

bash tools/scripts/fetch-seed.sh "$tag_b" --from="$work/dist-b" --output="$slot" --if-stale
assert_file_contains "$slot" "seed-b" "another tag binary"
assert_eq "$(tr -d '\r\n' < "$record")" "$tag_b $host_target" "another tag record"

rm -f "$record"
del_rc=0
del_err="$(bash tools/scripts/fetch-seed.sh "$tag_b" --from="$missing_from" --output="$slot" --if-stale 2>&1)" || del_rc=$?
[ "$del_rc" -ne 0 ] || fail "deleted record must not be treated as current"
# Naming $missing_from proves the script attempted to fetch rather than failing earlier.
assert_contains "$del_err" "$missing_from" "deleted record attempted fetch"

bash tools/scripts/fetch-seed.sh "$tag_a" --from="$work/dist-a" --output="$slot" --if-stale
assert_file_contains "$slot" "seed-a" "record deleted refetched binary"
assert_eq "$(tr -d '\r\n' < "$record")" "$tag_a $host_target" "record deleted restored record"

printf '%s %s\n' "$tag_a" "$other_target" > "$record"
tgt_rc=0
tgt_err="$(bash tools/scripts/fetch-seed.sh "$tag_a" --from="$missing_from" --output="$slot" --if-stale 2>&1)" || tgt_rc=$?
[ "$tgt_rc" -ne 0 ] || fail "record of another target must not be treated as current"
assert_contains "$tgt_err" "$missing_from" "other target attempted fetch"

bash tools/scripts/fetch-seed.sh "$tag_a" --from="$work/dist-a" --output="$slot" --if-stale
assert_file_contains "$slot" "seed-a" "other target refetched binary"
assert_eq "$(tr -d '\r\n' < "$record")" "$tag_a $host_target" "other target fixed record"

if bash tools/scripts/fetch-seed.sh "$tag_b" --from="$work/dist-bad-sum" --output="$slot" --if-stale 2>/dev/null; then
	fail "bad checksum fetch must fail"
fi
assert_file_contains "$slot" "seed-a" "bad checksum kept old binary"
assert_eq "$(tr -d '\r\n' < "$record")" "$tag_a $host_target" "bad checksum kept old record"
assert_no_stage "$slot" "bad checksum"

if bash tools/scripts/fetch-seed.sh "$tag_b" --from="$work/dist-no-bin" --output="$slot" --if-stale 2>/dev/null; then
	fail "missing binary fetch must fail"
fi
assert_file_contains "$slot" "seed-a" "missing binary kept old binary"
assert_eq "$(tr -d '\r\n' < "$record")" "$tag_a $host_target" "missing binary kept old record"
assert_no_stage "$slot" "missing binary"

# A failing rename after record deletion proves the write order leaves no stale record behind.
if (seed_install_binary "$work/no-such-staged" "$slot" "$tag_b" "$host_target") 2>/dev/null; then
	fail "seed_install_binary with missing staged file must fail"
fi
assert_file_contains "$slot" "seed-a" "failed rename kept old binary"
[ ! -e "$record" ] || fail "failed rename must leave no record"

assert_eq "$(bash tools/scripts/fetch-seed.sh --print-record --output="$slot")" "none" "print-record missing"
bash tools/scripts/fetch-seed.sh "$tag_a" --from="$work/dist-a" --output="$slot" --if-stale
assert_eq "$(bash tools/scripts/fetch-seed.sh --print-record --output="$slot")" "$tag_a $host_target" "print-record valid"
printf 'malformed-single-token\n' > "$record"
assert_eq "$(bash tools/scripts/fetch-seed.sh --print-record --output="$slot")" "none" "print-record malformed single"
printf '%s %s extra\n' "$tag_a" "$host_target" > "$record"
assert_eq "$(bash tools/scripts/fetch-seed.sh --print-record --output="$slot")" "none" "print-record malformed extra"
printf '%s %s\nsecond-line\n' "$tag_a" "$host_target" > "$record"
assert_eq "$(bash tools/scripts/fetch-seed.sh --print-record --output="$slot")" "none" "print-record malformed multiline"

# Two fetches into one empty slot, as a launcher and the gate's librarySeed make on a fresh tree: the first is held inside the
# install's lock while the second stages its own copy and waits for it. Neither renames, chmods or removes the other's staged
# file, and the second finds the slot holding the release and keeps it.
race_slot="$work/race/maxon$exe_ext"
race_hold="$work/race-hold"
MAXON_SEED_INSTALL_HOLD="$race_hold" bash tools/scripts/fetch-seed.sh "$tag_a" --from="$work/dist-a" --output="$race_slot" > "$work/race-first.log" 2>&1 &
race_first=$!
trap ': > "$race_hold"; temp_remove_all' EXIT
wait_until "the first fetch holding the slot's lock" test -e "$race_hold$SeedHeldSuffix"
bash tools/scripts/fetch-seed.sh "$tag_a" --from="$work/dist-a" --output="$race_slot" > "$work/race-second.log" 2>&1 &
race_second=$!
two_stages() { [ "$(stages_of "$race_slot")" = 2 ]; }
wait_until "the second fetch staging a copy of its own" two_stages
kill -0 "$race_second" 2>/dev/null || fail "the second fetch did not wait for the first's lock: $(cat "$work/race-second.log")"
[ ! -e "$race_slot" ] || fail "a seed was installed while the first fetch held the lock"
: > "$race_hold"
wait "$race_first" || fail "the held fetch failed: $(cat "$work/race-first.log")"
wait "$race_second" || fail "the waiting fetch failed: $(cat "$work/race-second.log")"
temp_install_traps
assert_file_contains "$race_slot" "seed-a" "concurrent fetches binary"
assert_eq "$(tr -d '\r\n' < "$race_slot$SeedRecordSuffix")" "$tag_a $host_target" "concurrent fetches record"
assert_no_stage "$race_slot" "concurrent fetches"

# A copy of another slot's seed, as the gate gives a tree the repository's, installs the same way, and only a seed of the release.
copy_slot="$work/copy/maxon$exe_ext"
copy_rc=0
bash tools/scripts/fetch-seed.sh "$tag_b" --copy-from="$race_slot" --output="$copy_slot" > "$work/copy-other.log" 2>&1 || copy_rc=$?
assert_eq "$copy_rc" "$SeedExitNotCurrent" "a copy of a seed of another release"
assert_file_contains "$work/copy-other.log" "not $tag_b $host_target" "a copy of a seed of another release names it"
[ ! -e "$copy_slot" ] || fail "a seed of another release was copied"
bash tools/scripts/fetch-seed.sh "$tag_a" --copy-from="$race_slot" --output="$copy_slot" > "$work/copy.log" 2>&1 || fail "the copy failed: $(cat "$work/copy.log")"
assert_file_contains "$copy_slot" "seed-a" "copied binary"
assert_eq "$(tr -d '\r\n' < "$copy_slot$SeedRecordSuffix")" "$tag_a $host_target" "copied record"
assert_no_stage "$copy_slot" "a copy"

# An archive that carries runtime/ and stdlib/ stages them in lib-<tag>-<target>/ beside the slot with a copy of the seed, and never
# beside the slot itself, where the seed would compile against them.
lib_slot="$work/lib/maxon$exe_ext"
bash tools/scripts/fetch-seed.sh "$tag_a" --from="$work/dist-lib-a" --output="$lib_slot" --if-stale > "$work/lib-a.log" 2>&1 || fail "the fetch of a library failed: $(cat "$work/lib-a.log")"
assert_file_contains "$lib_slot" "seed-lib-a" "a seed with a library"
assert_file_contains "$work/lib/lib-$tag_a-$host_target/maxon$exe_ext" "seed-lib-a" "the staged copy of the seed"
assert_eq "$(tr -d '\r\n' < "$work/lib/lib-$tag_a-$host_target/maxon$exe_ext$SeedRecordSuffix")" "$tag_a $host_target" "the staged library's record"
for directory in $MaxonLibraryDirectories; do
	assert_file_contains "$work/lib/lib-$tag_a-$host_target/$directory/files.txt" "seed-lib-a" "the staged $directory/"
	[ ! -e "$work/lib/$directory" ] || fail "the library's $directory/ was put beside the slot"
done
assert_eq "$(find "$work/lib" -maxdepth 1 -name "lib-$tag_a-$host_target$SeedStageSuffix*" | wc -l | tr -d ' ')" 0 "a staged library left behind"

# Passing a nonexistent --from proves --if-stale counts the library's staging as current, and then as stale without its record.
bash tools/scripts/fetch-seed.sh "$tag_a" --from="$missing_from" --output="$lib_slot" --if-stale
rm -f "$work/lib/lib-$tag_a-$host_target/maxon$exe_ext$SeedRecordSuffix"
lib_rc=0
lib_err="$(bash tools/scripts/fetch-seed.sh "$tag_a" --from="$missing_from" --output="$lib_slot" --if-stale 2>&1)" || lib_rc=$?
[ "$lib_rc" -ne 0 ] || fail "a staging without its record must not be treated as current"
assert_contains "$lib_err" "$missing_from" "a staging without its record attempted fetch"
bash tools/scripts/fetch-seed.sh "$tag_a" --from="$work/dist-lib-a" --output="$lib_slot" --if-stale > "$work/lib-a2.log" 2>&1 || fail "the refetch of a library failed: $(cat "$work/lib-a2.log")"
assert_eq "$(tr -d '\r\n' < "$work/lib/lib-$tag_a-$host_target/maxon$exe_ext$SeedRecordSuffix")" "$tag_a $host_target" "the restaged library's record"

# An archive that carries a part of the library is refused before the slot changes.
if bash tools/scripts/fetch-seed.sh "$tag_b" --from="$work/dist-lib-part" --output="$lib_slot" > "$work/lib-part.log" 2>&1; then
	fail "an archive with stdlib/ and no runtime/ must be refused"
fi
assert_file_contains "$work/lib-part.log" "carries stdlib/ but not runtime/" "a partial library names what it lacks"
assert_file_contains "$lib_slot" "seed-lib-a" "a partial library kept the old binary"
[ ! -e "$work/lib/lib-$tag_b-$host_target" ] || fail "a partial library was staged"

# Another release's staging replaces the one before it.
bash tools/scripts/fetch-seed.sh "$tag_b" --from="$work/dist-lib-b" --output="$lib_slot" > "$work/lib-b.log" 2>&1 || fail "the fetch of another library failed: $(cat "$work/lib-b.log")"
assert_file_contains "$work/lib/lib-$tag_b-$host_target/stdlib/files.txt" "seed-lib-b" "another release's library"
[ ! -e "$work/lib/lib-$tag_a-$host_target" ] || fail "the staging of the release before was kept"

# A copy of a slot copies its library's staging with it.
lib_copy_slot="$work/lib-copy/maxon$exe_ext"
bash tools/scripts/fetch-seed.sh "$tag_b" --copy-from="$lib_slot" --output="$lib_copy_slot" > "$work/lib-copy.log" 2>&1 || fail "the copy of a library failed: $(cat "$work/lib-copy.log")"
assert_file_contains "$work/lib-copy/lib-$tag_b-$host_target/maxon$exe_ext" "seed-lib-b" "the copied staging's seed"
assert_file_contains "$work/lib-copy/lib-$tag_b-$host_target/runtime/files.txt" "seed-lib-b" "the copied staging's runtime/"
bash tools/scripts/fetch-seed.sh "$tag_b" --from="$missing_from" --output="$lib_copy_slot" --if-stale

# Two targets' slots in one directory, as Windows and WSL keep in one checkout, each keep their own staging of a release.
stage_dummy_dist "$work/dist-lib-other" "$tag_b" "$other_target" "seed-lib-other" "$MaxonLibraryDirectories"
bash tools/scripts/fetch-seed.sh "$tag_b" "$other_target" --from="$work/dist-lib-other" --output="$work/lib/other-maxon" > "$work/lib-other.log" 2>&1 || fail "the fetch of another target's library failed: $(cat "$work/lib-other.log")"
assert_file_contains "$work/lib/lib-$tag_b-$other_target/stdlib/files.txt" "seed-lib-other" "the other target's library"
assert_file_contains "$work/lib/lib-$tag_b-$host_target/stdlib/files.txt" "seed-lib-b" "the host's library beside another target's"
bash tools/scripts/fetch-seed.sh "$tag_b" --from="$missing_from" --output="$lib_slot" --if-stale

# A release is fetched from its public URL, <base>/<tag>/<asset>, with no `gh` and no credentials: MAXON_DOWNLOAD_BASE points the
# fetch at a directory laid out like the release downloads, and a `gh` that fails on PATH proves none is run.
mirror="$work/mirror"
mkdir -p "$mirror/$tag_a" "$mirror/$tag_b" "$work/no-gh"
cp "$work/dist-lib-a/"* "$mirror/$tag_a/"
cp "$work/dist-bad-sum/"* "$mirror/$tag_b/"
printf '#!/bin/sh\necho gh was run >> "%s"\nexit 99\n' "$work/gh-ran" > "$work/no-gh/gh"
chmod +x "$work/no-gh/gh"

mirror_url="$mirror"
if [ "$MAXON_HOST_IS_WINDOWS" = 1 ]; then
	mirror_url="/$(cygpath -m "$mirror")"
fi
mirror_url="file://$mirror_url"

download_slot="$work/download/maxon$exe_ext"
PATH="$work/no-gh:$PATH" MAXON_DOWNLOAD_BASE="$mirror_url" bash tools/scripts/fetch-seed.sh "$tag_a" --output="$download_slot" --if-stale > "$work/download.log" 2>&1 \
	|| fail "the download of a release failed: $(cat "$work/download.log")"
[ ! -e "$work/gh-ran" ] || fail "the download of a release ran gh"
assert_file_contains "$download_slot" "seed-lib-a" "a downloaded seed"
assert_eq "$(tr -d '\r\n' < "$download_slot$SeedRecordSuffix")" "$tag_a $host_target" "a downloaded seed's record"
assert_file_contains "$work/download/lib-$tag_a-$host_target/stdlib/files.txt" "seed-lib-a" "a downloaded seed's library"
assert_no_stage "$download_slot" "a download"

dl_rc=0
dl_err="$(PATH="$work/no-gh:$PATH" MAXON_DOWNLOAD_BASE="$mirror_url" bash tools/scripts/fetch-seed.sh "$tag_b" --output="$download_slot" 2>&1)" || dl_rc=$?
[ "$dl_rc" -ne 0 ] || fail "a download whose archive does not match its SHA256SUMS must fail"
assert_contains "$dl_err" "does not match $ChecksumsAsset" "a downloaded archive is checked against its SHA256SUMS"
assert_file_contains "$download_slot" "seed-lib-a" "a refused download kept the old binary"

unpublished_tag="seed-2026-01-03-cccccccccccc"
dl_rc=0
dl_err="$(PATH="$work/no-gh:$PATH" MAXON_DOWNLOAD_BASE="$mirror_url" bash tools/scripts/fetch-seed.sh "$unpublished_tag" --output="$download_slot" 2>&1)" || dl_rc=$?
[ "$dl_rc" -ne 0 ] || fail "a release that is not published must fail"
assert_contains "$dl_err" "$unpublished_tag is not published" "an unpublished release is named"
PATH="$work/no-gh:$PATH" MAXON_DOWNLOAD_BASE="$mirror_url" bash tools/scripts/fetch-seed.sh "$unpublished_tag" --allow-none --output="$download_slot" > "$work/allow-none.log" 2>&1 \
	|| fail "--allow-none must accept a release that is not published: $(cat "$work/allow-none.log")"
assert_contains "$(cat "$work/allow-none.log")" "$unpublished_tag is not published" "--allow-none names the release"
[ ! -e "$work/gh-ran" ] || fail "an unpublished release ran gh"

# A release host that answers a gateway timeout is asked again and a host that answers a client error is not: a 5xx is the host's
# trouble and the same request succeeds a moment later, while a 404 or a 403 says the request itself is wrong. The mirror is served
# over HTTP by a host that answers 504 to the first request for each of the seed's two files.
release_python=""
for candidate in python3 python; do
	if "$candidate" -I -c 'import http.server' 2> /dev/null; then
		release_python="$candidate"
		break
	fi
done
[ -n "$release_python" ] || fail "no python3 to serve a release over HTTP"

release_host=""
trap 'stop_release_host; temp_remove_all' EXIT

start_release_host() {
	local name="$1" root="$2"

	shift 2
	release_log="$work/release-host-$name.log"
	: > "$release_log"
	"$release_python" -I tools/scripts/test-release-server.py "$root" "$work/release-host-$name.port" "$release_log" "$@" &
	release_host=$!
	wait_until "the release host listening" test -s "$work/release-host-$name.port"
	release_url="http://127.0.0.1:$(cat "$work/release-host-$name.port")"
}

stop_release_host() {
	[ -z "$release_host" ] || kill "$release_host" 2> /dev/null || true
	[ -z "$release_host" ] || wait "$release_host" 2> /dev/null || true
	release_host=""
}

# The number of requests the release host answered with a status, or with any when there is none.
release_requests() {
	local count

	count="$(grep -c "^${1:-[0-9]*} " "$release_log" || true)"
	printf '%s' "$count"
}

forbidden_tag="seed-2026-01-04-dddddddddddd"
archive_a="$(maxon_archive_file "$tag_a" "$host_target")"
printf 'the asset\n' > "$mirror/$tag_a/extra-asset.txt"
start_release_host bash "$mirror" --once "$tag_a/$ChecksumsAsset=504" --once "$tag_a/$archive_a=504" --once "$tag_a/extra-asset.txt=504" --always "$forbidden_tag/$ChecksumsAsset=403"

# The workflows' downloads of a release's assets go through the same door.
MAXON_DOWNLOAD_BASE="$release_url" bash tools/scripts/fetch-release-asset.sh "$tag_a" extra-asset.txt "$work/asset-out" > "$work/asset.log" 2>&1 || fail "fetch-release-asset.sh must retry a 504: $(cat "$work/asset.log")"
assert_file_contains "$work/asset-out/extra-asset.txt" "the asset" "an asset downloaded past a gateway timeout"
assert_eq "$(release_requests 504)" 1 "the gateway timeouts of the asset"
: > "$release_log"

retry_slot="$work/retry/maxon$exe_ext"
retry_rc=0
PATH="$work/no-gh:$PATH" MAXON_DOWNLOAD_BASE="$release_url" bash tools/scripts/fetch-seed.sh "$tag_a" --output="$retry_slot" > "$work/retry.log" 2>&1 || retry_rc=$?
[ "$retry_rc" -eq 0 ] || fail "a download whose first answers were 504 must be retried and succeed: $(cat "$work/retry.log")"
assert_file_contains "$retry_slot" "seed-lib-a" "a seed downloaded past a gateway timeout"
assert_file_contains "$work/retry.log" "$release_url/$tag_a/$archive_a answered HTTP 504" "a retry names the URL and the answer"
assert_eq "$(release_requests 504)" 2 "the release host's gateway timeouts"
assert_eq "$(grep -c "^200 /$tag_a/$archive_a\$" "$release_log" || true)" 1 "the archive's downloads that succeeded"

: > "$release_log"
dl_rc=0
dl_err="$(PATH="$work/no-gh:$PATH" MAXON_DOWNLOAD_BASE="$release_url" bash tools/scripts/fetch-seed.sh "$unpublished_tag" --output="$work/retry/not-published" 2>&1)" || dl_rc=$?
[ "$dl_rc" -ne 0 ] || fail "a release the host answers 404 for must fail"
assert_contains "$dl_err" "$release_url/$unpublished_tag/$ChecksumsAsset" "a 404 names the URL"
assert_eq "$(release_requests)" 1 "the requests a 404 earned"

: > "$release_log"
dl_rc=0
dl_err="$(PATH="$work/no-gh:$PATH" MAXON_DOWNLOAD_BASE="$release_url" bash tools/scripts/fetch-seed.sh "$forbidden_tag" --output="$work/retry/forbidden" 2>&1)" || dl_rc=$?
[ "$dl_rc" -ne 0 ] || fail "a release the host answers 403 for must fail"
assert_contains "$dl_err" "$release_url/$forbidden_tag/$ChecksumsAsset" "a 403 names the URL"
assert_contains "$dl_err" "HTTP 403" "a 403 names the answer"
assert_eq "$(release_requests)" 1 "the requests a 403 earned"
stop_release_host

# A lock left by a process that ended without releasing it is refused with the fix, not waited on forever or taken.
rm -rf "$race_slot" "$race_slot$SeedRecordSuffix"
sleep 0.2 &
ended=$!
ended_id="$(seed_process_id "$ended")"
wait "$ended"
mkdir "$race_slot$SeedLockSuffix"
printf '%s\n' "$ended_id" > "$race_slot$SeedLockSuffix/$SeedLockOwnerFile"
stale_rc=0
stale_err="$(bash tools/scripts/fetch-seed.sh "$tag_a" --from="$work/dist-a" --output="$race_slot" 2>&1)" || stale_rc=$?
[ "$stale_rc" -ne 0 ] || fail "a fetch into a slot whose lock outlived its owner must fail"
assert_contains "$stale_err" "remove $race_slot$SeedLockSuffix" "an ended owner's lock names the fix"
[ ! -e "$race_slot" ] || fail "a fetch past an ended owner's lock installed a seed"
rm -rf "$race_slot$SeedLockSuffix"

# fetch-seed.ps1, the Windows download of the pinned seed, writes the slot, the library's staging and the lock that fetch-seed.sh
# reads, from the same release URL, and refuses what fetch-seed.sh refuses. It is run by Windows PowerShell, which every Windows has.
if [ "$MAXON_HOST_IS_WINDOWS" = 1 ]; then
	ps_repo="$work/ps-repo"
	mkdir -p "$ps_repo/tools/scripts"
	cp tools/scripts/fetch-seed.sh tools/scripts/fetch-seed.ps1 "$ps_repo/tools/scripts/"
	cp -R tools/scripts/lib tools/scripts/targets "$ps_repo/tools/scripts/"
	printf '%s\n' "$tag_a" > "$ps_repo/tools/scripts/seed-tag"
	ps_slot="$ps_repo/.bootstrap/maxon$exe_ext"

	ps_download_base=""

	ps_fetch() {
		MAXON_DOWNLOAD_BASE="${ps_download_base:-$mirror_url}" powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$(cygpath -w "$ps_repo/tools/scripts/fetch-seed.ps1")" "$@"
	}

	ps_fetch -IfStale > "$work/ps.log" 2>&1 || fail "fetch-seed.ps1 failed: $(cat "$work/ps.log")"
	assert_file_contains "$ps_slot" "seed-lib-a" "fetch-seed.ps1's seed"
	assert_eq "$(tr -d '\r\n' < "$ps_slot$SeedRecordSuffix")" "$tag_a $host_target" "fetch-seed.ps1's record"
	assert_file_contains "$ps_repo/.bootstrap/lib-$tag_a-$host_target/stdlib/files.txt" "seed-lib-a" "fetch-seed.ps1's library"
	assert_file_contains "$ps_repo/.bootstrap/lib-$tag_a-$host_target/maxon$exe_ext" "seed-lib-a" "fetch-seed.ps1's staged copy of the seed"
	assert_eq "$(tr -d '\r\n' < "$ps_repo/.bootstrap/lib-$tag_a-$host_target/maxon$exe_ext$SeedRecordSuffix")" "$tag_a $host_target" "fetch-seed.ps1's library record"
	assert_eq "$(find "$ps_repo/.bootstrap" -maxdepth 1 \( -name '*.partial.*' -o -name '*.lock' \) | wc -l | tr -d ' ')" 0 "fetch-seed.ps1 left a stage or a lock behind"
	assert_eq "$(ps_fetch -PrintRecord | tr -d '\r')" "$tag_a $host_target" "fetch-seed.ps1's print-record"

	# What it wrote is current to fetch-seed.sh, which then installs nothing.
	(cd "$ps_repo" && bash tools/scripts/fetch-seed.sh --if-stale --from="$missing_from" "$tag_a") || fail "fetch-seed.sh does not accept the slot fetch-seed.ps1 wrote"
	MAXON_DOWNLOAD_BASE="file:///nowhere" ps_fetch -IfStale > "$work/ps-current.log" 2>&1 || fail "fetch-seed.ps1 does not accept a slot it wrote: $(cat "$work/ps-current.log")"

	ps_rc=0
	printf '%s\n' "$tag_b" > "$ps_repo/tools/scripts/seed-tag"
	ps_fetch > "$work/ps-bad.log" 2>&1 || ps_rc=$?
	[ "$ps_rc" -ne 0 ] || fail "fetch-seed.ps1 must refuse an archive that does not match its SHA256SUMS"
	assert_file_contains "$work/ps-bad.log" "does not match $ChecksumsAsset" "fetch-seed.ps1 names the checksum refusal"
	assert_file_contains "$ps_slot" "seed-lib-a" "fetch-seed.ps1 kept the old seed"
	assert_eq "$(find "$ps_repo/.bootstrap" -maxdepth 1 -name '*.partial.*' | wc -l | tr -d ' ')" 0 "a refused fetch-seed.ps1 left a stage behind"

	ps_rc=0
	ps_fetch "$unpublished_tag" > "$work/ps-unpublished.log" 2>&1 || ps_rc=$?
	[ "$ps_rc" -ne 0 ] || fail "fetch-seed.ps1 must refuse a release that is not published"
	assert_file_contains "$work/ps-unpublished.log" "$unpublished_tag is not published" "fetch-seed.ps1 names an unpublished release"

	# It asks again after a gateway timeout and not after a client error, as fetch-seed.sh does, naming the URL.
	printf '%s\n' "$tag_a" > "$ps_repo/tools/scripts/seed-tag"
	rm -rf "$ps_repo/.bootstrap"
	start_release_host powershell "$mirror" --once "$tag_a/$ChecksumsAsset=504" --once "$tag_a/$archive_a=504" --always "$forbidden_tag/$ChecksumsAsset=403"
	ps_download_base="$release_url"
	ps_rc=0
	ps_fetch > "$work/ps-retry.log" 2>&1 || ps_rc=$?
	[ "$ps_rc" -eq 0 ] || fail "fetch-seed.ps1 must retry a download whose first answers were 504: $(cat "$work/ps-retry.log")"
	assert_file_contains "$ps_slot" "seed-lib-a" "fetch-seed.ps1's seed downloaded past a gateway timeout"
	assert_file_contains "$work/ps-retry.log" "$release_url/$tag_a/$archive_a answered HTTP 504" "fetch-seed.ps1 names the URL and the answer of a retry"
	assert_eq "$(release_requests 504)" 2 "the release host's gateway timeouts for fetch-seed.ps1"

	: > "$release_log"
	ps_rc=0
	ps_fetch "$unpublished_tag" > "$work/ps-404.log" 2>&1 || ps_rc=$?
	[ "$ps_rc" -ne 0 ] || fail "fetch-seed.ps1 must refuse a release the host answers 404 for"
	assert_file_contains "$work/ps-404.log" "$release_url/$unpublished_tag/$ChecksumsAsset" "fetch-seed.ps1 names the URL of a 404"
	assert_eq "$(release_requests)" 1 "the requests a 404 earned fetch-seed.ps1"

	: > "$release_log"
	ps_rc=0
	ps_fetch "$forbidden_tag" > "$work/ps-403.log" 2>&1 || ps_rc=$?
	[ "$ps_rc" -ne 0 ] || fail "fetch-seed.ps1 must refuse a release the host answers 403 for"
	assert_file_contains "$work/ps-403.log" "$release_url/$forbidden_tag/$ChecksumsAsset" "fetch-seed.ps1 names the URL of a 403"
	assert_file_contains "$work/ps-403.log" "403" "fetch-seed.ps1 names the answer of a 403"
	assert_eq "$(release_requests)" 1 "the requests a 403 earned fetch-seed.ps1"
	stop_release_host
	ps_download_base=""

	# A lock held by a live process is waited on, and one left by an ended process is refused with the fix, as fetch-seed.sh does.
	printf '%s\n' "$tag_a" > "$ps_repo/tools/scripts/seed-tag"
	rm -rf "$ps_repo/.bootstrap"
	mkdir -p "$ps_repo/.bootstrap"
	sleep 30 &
	holder=$!
	mkdir "$ps_slot$SeedLockSuffix"
	printf '%s\n' "$(seed_process_id "$holder")" > "$ps_slot$SeedLockSuffix/$SeedLockOwnerFile"
	ps_fetch > "$work/ps-wait.log" 2>&1 &
	waiter=$!
	sleep 3
	kill -0 "$waiter" 2>/dev/null || fail "fetch-seed.ps1 did not wait for a live owner's lock: $(cat "$work/ps-wait.log")"
	[ ! -e "$ps_slot" ] || fail "fetch-seed.ps1 installed a seed while a live process held the lock"
	rm -rf "$ps_slot$SeedLockSuffix"
	wait "$waiter" || fail "fetch-seed.ps1 failed once the lock was released: $(cat "$work/ps-wait.log")"
	assert_file_contains "$ps_slot" "seed-lib-a" "fetch-seed.ps1 installed after the lock was released"
	kill "$holder" 2>/dev/null || true

	rm -rf "$ps_repo/.bootstrap"
	mkdir -p "$ps_repo/.bootstrap"
	mkdir "$ps_slot$SeedLockSuffix"
	printf '%s\n' "$ended_id" > "$ps_slot$SeedLockSuffix/$SeedLockOwnerFile"
	ps_rc=0
	ps_fetch > "$work/ps-ended.log" 2>&1 || ps_rc=$?
	[ "$ps_rc" -ne 0 ] || fail "fetch-seed.ps1 must refuse a lock whose owner has ended"
	assert_file_contains "$work/ps-ended.log" "which has ended" "fetch-seed.ps1 names an ended owner"
	[ ! -e "$ps_slot" ] || fail "fetch-seed.ps1 installed past an ended owner's lock"
fi

# website/public/install.sh and install.ps1 read a release as the other scripts do: a gateway timeout is asked again and a 404
# fails at once, naming the URL. Each is run the way a user runs it, against a release host that answers 504 once to the
# release's checksums and to its archive. install.sh refuses Windows and install.ps1 every other system, so each runs on its own.
install_version="9.9.9"
install_missing_version="9.9.8"
install_mirror="$work/install-mirror"
install_binary=""
[ "$MAXON_HOST_IS_WINDOWS" != 1 ] || install_binary="$(cygpath -u "$SYSTEMROOT")/System32/whoami.exe"
stage_dummy_dist "$install_mirror/v$install_version" "$install_version" "$host_target" "maxon $install_version" "stdlib examples" "$install_binary"
install_asset="$(maxon_archive_file "$install_version" "$host_target")"

# install_run NAME ARGUMENT...: the installer's output and exit status go to $work/install-NAME.log and $install_rc.
install_run() {
	local name="$1"

	shift
	install_rc=0
	"$@" > "$work/install-$name.log" 2>&1 < /dev/null || install_rc=$?
}

# install_check KIND INSTALLER...: `INSTALLER... VERSION` installs that release from $release_url into $install_root.
install_check() {
	local kind="$1"

	shift
	start_release_host "install-$kind" "$install_mirror" --once "v$install_version/$ChecksumsAsset=504" --once "v$install_version/$install_asset=504"
	install_root="$work/install-root-$kind"

	install_run "$kind-retry" "$@" "$install_version"
	[ "$install_rc" -eq 0 ] || fail "$kind must retry a download whose first answers were 504: $(cat "$work/install-$kind-retry.log")"
	assert_file_contains "$work/install-$kind-retry.log" "$release_url/v$install_version/$ChecksumsAsset answered HTTP 504" "$kind names the URL and the answer of a retry"
	assert_file_contains "$work/install-$kind-retry.log" "$release_url/v$install_version/$install_asset answered HTTP 504" "$kind retries the archive too"
	assert_eq "$(release_requests 504)" 2 "the release host's gateway timeouts for $kind"
	assert_eq "$(grep -c "^200 /v$install_version/$install_asset\$" "$release_log" || true)" 1 "the archive downloads of $kind that succeeded"
	[ -f "$install_root/bin/maxon$exe_ext" ] || fail "$kind installed no compiler past a gateway timeout: $(cat "$work/install-$kind-retry.log")"
	[ -d "$install_root/stdlib" ] || fail "$kind installed no stdlib past a gateway timeout"

	: > "$release_log"
	install_run "$kind-404" "$@" "$install_missing_version"
	[ "$install_rc" -ne 0 ] || fail "$kind must fail on a release the host answers 404 for"
	assert_file_contains "$work/install-$kind-404.log" "$release_url/v$install_missing_version/$ChecksumsAsset" "$kind names the URL of a 404"
	assert_file_contains "$work/install-$kind-404.log" "404" "$kind names the answer of a 404"
	assert_eq "$(release_requests)" 1 "the requests a 404 earned $kind"
	stop_release_host
}

install_sh() {
	MAXON_INSTALL="$install_root" MAXON_DOWNLOAD_BASE="$release_url" sh -s -- --version "$1" --force --no-modify-path --no-claude-plugin < website/public/install.sh
}

install_ps1() {
	local edition="$1" version="$2"

	MAXON_INSTALL="$(cygpath -w "$install_root")" MAXON_DOWNLOAD_BASE="$release_url" "$edition" -NoProfile -NonInteractive -ExecutionPolicy Bypass \
		-Command "& '$(cygpath -w "$repo_root/website/public/install.ps1")' -Version $version -Force -NoPathUpdate -NoClaudePlugin; exit \$LASTEXITCODE"
}

if [ "$MAXON_HOST_IS_WINDOWS" != 1 ]; then
	install_check install.sh install_sh
else
	install_check install.ps1-windows-powershell install_ps1 powershell.exe

	if command -v pwsh > /dev/null 2>&1; then
		install_check install.ps1-powershell-7 install_ps1 pwsh
	fi
fi

other_rc=0
other_err="$(bash tools/scripts/fetch-seed.sh "$tag_a" "$other_target" --from="$work/dist-other" 2>&1)" || other_rc=$?
[ "$other_rc" -eq 2 ] || fail "non-host target without --output must exit 2, got $other_rc ($other_err)"
assert_contains "$other_err" "--output=" "non-host target refusal names --output"

fake_repo="$work/fake-repo"
mkdir -p "$fake_repo/tools/scripts"
cp tools/scripts/fetch-seed.sh tools/scripts/build-from-seed.sh "$fake_repo/tools/scripts/"
cp -R tools/scripts/lib tools/scripts/targets "$fake_repo/tools/scripts/"
printf '%s\n' "$tag_a" > "$fake_repo/tools/scripts/seed-tag"
if [ "$MAXON_HOST_IS_WINDOWS" = 1 ]; then
	git -C "$fake_repo" init -q
	git -C "$fake_repo" config core.longpaths true
fi

(cd "$fake_repo" && bash tools/scripts/fetch-seed.sh "$tag_a" --from="$work/dist-a" --if-stale)
default_slot="$fake_repo/.bootstrap/maxon$exe_ext"
assert_file_contains "$default_slot" "seed-a" "default slot binary"
assert_eq "$(tr -d '\r\n' < "$default_slot.tag")" "$tag_a $host_target" "default slot record"
assert_eq "$(cd "$fake_repo" && bash tools/scripts/fetch-seed.sh --print-record)" "$tag_a $host_target" "default slot print-record"
(cd "$fake_repo" && bash tools/scripts/fetch-seed.sh "$tag_a" --from="$missing_from" --if-stale)

printf '%s\n' "$tag_b" > "$fake_repo/tools/scripts/seed-tag"
bfs_rc=0
bfs_err="$(cd "$fake_repo" && bash tools/scripts/build-from-seed.sh 2>&1)" || bfs_rc=$?
[ "$bfs_rc" -ne 0 ] || fail "build-from-seed.sh must refuse mismatched tag"
assert_contains "$bfs_err" "$tag_a" "build-from-seed mismatch names recorded tag"
assert_contains "$bfs_err" "$tag_b" "build-from-seed mismatch names pinned tag"
assert_contains "$bfs_err" "tools/scripts/fetch-seed.sh" "build-from-seed mismatch names fetch-seed.sh"

printf '%s %s\n' "$tag_b" "$other_target" > "$default_slot.tag"
bfs_tgt_rc=0
bfs_tgt_err="$(cd "$fake_repo" && bash tools/scripts/build-from-seed.sh 2>&1)" || bfs_tgt_rc=$?
[ "$bfs_tgt_rc" -ne 0 ] || fail "build-from-seed.sh must refuse wrong target"
assert_contains "$bfs_tgt_err" "$other_target" "build-from-seed wrong target names recorded target"
assert_contains "$bfs_tgt_err" "$host_target" "build-from-seed wrong target names host target"
assert_contains "$bfs_tgt_err" "tools/scripts/fetch-seed.sh" "build-from-seed wrong target names fetch-seed.sh"

rm -f "$default_slot.tag"
bfs_norec_rc=0
bfs_norec_err="$(cd "$fake_repo" && bash tools/scripts/build-from-seed.sh 2>&1)" || bfs_norec_rc=$?
[ "$bfs_norec_rc" -ne 0 ] || fail "build-from-seed.sh must refuse deleted record"
assert_contains "$bfs_norec_err" "none" "build-from-seed deleted record names none"
assert_contains "$bfs_norec_err" "$tag_b" "build-from-seed deleted record names pinned tag"
assert_contains "$bfs_norec_err" "tools/scripts/fetch-seed.sh" "build-from-seed deleted record names fetch-seed.sh"

rm -rf "$fake_repo/.bootstrap"
bfs_empty_rc=0
bfs_empty_err="$(cd "$fake_repo" && bash tools/scripts/build-from-seed.sh 2>&1)" || bfs_empty_rc=$?
[ "$bfs_empty_rc" -ne 0 ] || fail "build-from-seed.sh must refuse empty slot"
assert_contains "$bfs_empty_err" "none" "build-from-seed empty slot names none"
assert_contains "$bfs_empty_err" "$tag_b" "build-from-seed empty slot names pinned tag"
assert_contains "$bfs_empty_err" "tools/scripts/fetch-seed.sh" "build-from-seed empty slot names fetch-seed.sh"

echo "test-seed-slot.sh: all cases passed"
