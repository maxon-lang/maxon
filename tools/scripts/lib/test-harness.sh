# The helpers of the tests that stage a release under `$work` (the directory `temp_make` made) and serve it: the assertions,
# the wait for a condition, the dummy archive of a release and the HTTP host that answers chosen paths with an error.
# Source it after lib/seed.sh, lib/archive.sh and lib/system-temp.sh.

fail() {
	echo "$(basename "$0"): FAIL: $*" >&2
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

release_python=""
for candidate in python3 python; do
	if "$candidate" -I -c 'import http.server' 2> /dev/null; then
		release_python="$candidate"
		break
	fi
done
[ -n "$release_python" ] || fail "no python3 to serve a release over HTTP"

release_host=""
ReleaseHostStopSeconds=20

start_release_host() {
	local name="$1" root="$2"

	shift 2
	release_url=""
	release_log="$work/release-host-$name.log"
	: > "$release_log"
	"$release_python" -I tools/scripts/test-release-server.py "$root" "$work/release-host-$name.port" "$release_log" "$@" &
	release_host=$!
	wait_until "the release host listening" test -s "$work/release-host-$name.port"
	release_url="http://127.0.0.1:$(cat "$work/release-host-$name.port")"
}

# The host ends by itself, asked or not (test-release-server.py), so the wait is bounded.
stop_release_host() {
	[ -n "$release_host" ] || return 0
	[ -z "$release_url" ] || curl -sS --max-time "$ReleaseHostStopSeconds" -o /dev/null -X POST "$release_url/" || true
	wait "$release_host" || true
	release_host=""
}

# The number of requests the release host answered with a status, or with any when there is none.
release_requests() {
	local count

	count="$(grep -c "^${1:-[0-9]*} " "$release_log" || true)"
	printf '%s' "$count"
}
