#!/usr/bin/env bash
# The macOS run of three changes to the runtime, and a timing. Not for main. See macos-run.md.
#   macos-run.sh tests               in the checkout of wip/718-mac-run, after ./tools/gate.sh build
#   macos-run.sh times <dir>...      each <dir> a built checkout, the first the one to compare with; on a quiet machine
set -u
M=./maxon-bin/.maxon/maxon
failed=0

step() {
	local name=$1 log; shift
	log="$PWD/mac-run-$name.log"
	if "$@" < /dev/null > "$log" 2>&1; then echo "ok    $name: $(grep -E 'passed|tests? across' "$log" | tail -1)"
	else echo "FAIL  $name, exit $?: see $log"; grep -E '^FAIL|^ *✗|panic|failed' "$log" | head -20; failed=1; fi
}

run_tests() {
	local cases
	cases=$(ls tests/runtime/*.maxon | grep -E '/(stack-switch|green-preempt|a-stop|an-ask|a-return-that|a-nearer|a-walk-through|a-green-thread-with-less|a-green-thread-just|a-call-that-leaves|a-quit-signal|a-signal-at-any|a-fault|a-clock|a-dump)')
	step corpus $M corpus $cases
	step backend $M test maxon-bin/backend
	step debugger $M test maxon-bin/debugger
	step driver $M test maxon-bin/driver --filter=panictrace.maxtest --filter=heapprofile.maxtest --filter=profile.maxtest --filter=codemap.maxtest
	step hello $M test tests/servers/cli --filter=a-hello-world-links-only
	# A compiler that is stopped again and again must build what one that is not builds, under one name.
	step fast-build $M build maxon-bin --fast-preemption --output=mac-run-fast
	step plain $M build maxon-bin --output=mac-run-out
	local want got; want=$(shasum -a 256 mac-run-out | cut -d' ' -f1)
	for i in 1 2 3; do
		step "fast-$i" ./mac-run-fast build maxon-bin --output=mac-run-out
		got=$(shasum -a 256 mac-run-out | cut -d' ' -f1)
		if [ "$want" = "$got" ]; then echo "ok    fast-$i: the same image"; else echo "FAIL  fast-$i: another image"; failed=1; fi
	done
	rm -f mac-run-fast mac-run-out
	exit $failed
}

now() { perl -MTime::HiRes=time -e 'printf "%d", time * 1000'; }

run_times() {
	local rounds=${ROUNDS:-7} out d p name args t0 t1 round order code
	out=$(mktemp -d); export MAXON_RUN_CACHE_ROOT=off
	local programs=${PROGRAMS:-"examples/nbody:20000000 examples/fannkuch-redux:11 examples/spectral-norm:2000 examples/binary-trees:18 bench/concurrency/thread-ring:5000000 bench/concurrency/ping-pong:2000000 bench/concurrency/shared-counter:20000 bench/concurrency/spawn-many:1000000"}
	local n=0
	for d in "$@"; do
		n=$((n + 1))
		for p in $programs; do
			name=$(basename "${p%%:*}")
			(cd "$d" && $M build "${p%%:*}.maxon" --output="$out/$n-$name") > "$out/build.log" 2>&1 || { echo "FAIL  build of $name in $d"; cat "$out/build.log"; exit 1; }
		done
	done
	for round in $(seq 0 "$rounds"); do
		order=$(seq 1 $n); [ $((round % 2)) = 1 ] && order=$(seq $n -1 1)
		for p in $programs self:0; do
			name=$(basename "${p%%:*}"); args=${p##*:}
			for d in $order; do
				t0=$(now)
				code=0
				if [ "$name" = self ]; then (cd "${!d}" && $M check maxon-bin) > /dev/null 2>&1 || code=$?
				else "$out/$d-$name" "$args" > /dev/null 2>&1 || code=$?; fi
				t1=$(now)
				# A program may end with its answer (fannkuch-redux): a code is a failure where another run of it gave another one, where a
				# signal or the shell gave it, and any but 0 of the compiler.
				[ -f "$out/$name.code" ] || echo "$code" > "$out/$name.code"
				if [ "$code" != "$(cat "$out/$name.code")" ] || [ "$code" -ge 126 ] || { [ "$name" = self ] && [ "$code" != 0 ]; }; then
					echo "FAIL  $name of arm $d ended with $code, the first run with $(cat "$out/$name.code")"; exit 1
				fi
				[ "$round" = 0 ] || echo "$((t1 - t0))" >> "$out/$name.$d.ms"
			done
		done
	done
	for p in $programs self:0; do
		name=$(basename "${p%%:*}")
		for d in $(seq 1 $n); do
			sort -n "$out/$name.$d.ms" | awk -v who="$name" -v arm="$(basename "${!d}")" -v code="$(cat "$out/$name.code")" '{ v[NR] = $1 } END { printf "%-16s %-10s median %6d  min %6d  max %6d%s\n", who, arm, v[int((NR + 1) / 2)], v[1], v[NR], code ? "  exit " code : "" }'
		done
	done
	rm -rf "$out"
}

case "${1:-}" in
	tests) run_tests ;;
	times) shift; run_times "$@" ;;
	*) sed -n 2,5p "$0"; exit 2 ;;
esac
