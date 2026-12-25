#!/usr/bin/env bash
# Times programs, and one compile, of two built checkouts beside each other. Not for main. Runs on macOS, Linux, and in Git Bash.
#   p4-times.sh <dir> <dir>     each a checkout after `gate build`, the first the one to compare with; on a quiet machine
# ROUNDS=9 by default, one more is run first and not counted. The arms take turns in who goes first.
set -u
M=./maxon-bin/.maxon/maxon
rounds=${ROUNDS:-9}
programs=${PROGRAMS:-"examples/nbody:20000000 examples/fannkuch-redux:11 examples/spectral-norm:2000 examples/binary-trees:18 bench/concurrency/thread-ring:5000000 bench/concurrency/ping-pong:2000000 bench/concurrency/shared-counter:20000 bench/concurrency/spawn-many:20000"}
compiled=bench/crypto/aes-gcm.maxon
now() { perl -MTime::HiRes=time -e 'printf "%d", time * 1000'; }
export MAXON_RUN_CACHE_ROOT=off
rm -rf p4-times-out && mkdir p4-times-out && out="$PWD/p4-times-out"
n=0
for d in "$@"; do
	n=$((n + 1)); mkdir -p "$d/p4-times-exe"
	for p in $programs; do
		name=$(basename "${p%%:*}")
		(cd "$d" && $M build "${p%%:*}.maxon" "--output=p4-times-exe/$name") > "$out/build.log" 2>&1 || { echo "FAIL  build of $name in $d"; cat "$out/build.log"; exit 1; }
	done
done
[ $n = 2 ] || { sed -n 2,4p "$0"; exit 2; }
for round in $(seq 0 "$rounds"); do
	order="1 2"; [ $((round % 2)) = 1 ] && order="2 1"
	for p in $programs compile:0; do
		name=$(basename "${p%%:*}"); args=${p##*:}
		for d in $order; do
			code=0; t0=$(now)
			if [ "$name" = compile ]; then (cd "${!d}" && $M build $compiled --output=p4-times-exe/compiled) > /dev/null 2>&1 || code=$?
			else "${!d}/p4-times-exe/$name" "$args" > /dev/null 2>&1 || code=$?; fi
			t1=$(now)
			# A program may end with its answer (fannkuch-redux): a code is a failure where another run gave another one.
			[ -f "$out/$name.code" ] || echo "$code" > "$out/$name.code"
			if [ "$code" != "$(cat "$out/$name.code")" ] || [ "$code" -ge 126 ]; then echo "FAIL  $name of $d ended with $code, before with $(cat "$out/$name.code")"; exit 1; fi
			[ "$round" = 0 ] || echo "$((t1 - t0))" >> "$out/$name.$d.ms"
		done
	done
done
for p in $programs compile:0; do
	name=$(basename "${p%%:*}")
	for d in 1 2; do sort -n "$out/$name.$d.ms" | awk '{ v[NR] = $1 } END { print v[int((NR + 1) / 2)], v[1], v[NR] }'; done | tr '\n' ' ' |
		awk -v who="$name" -v code="$(cat "$out/$name.code")" '{ printf "%-16s before: median %6d min %6d max %6d   after: median %6d min %6d max %6d   median %+5.1f%% min %+5.1f%%%s\n", who, $1, $2, $3, $4, $5, $6, ($4 / $1 - 1) * 100, ($5 / $2 - 1) * 100, code ? "  exit " code : "" }'
done
