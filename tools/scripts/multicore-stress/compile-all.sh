#!/usr/bin/env bash
#
# The compiler's verb on every program here, `build` or `lint`, each from the directory that holds it and its preludes:
#
#   compile-all.sh [build|lint]     (build when none is given)
#
# `build` also holds the must-not-compile entries to being refused with their declared codes.

set -u

. "$(cd "$(dirname "$0")" && pwd)/lib.sh"

WORK="$MULTICORE_HERE/.compile-all"
verb="${1:-build}"

case "$verb" in
	build | lint) ;;
	*) echo "usage: compile-all.sh [build|lint]" >&2; exit 2 ;;
esac

require_compiler

mkdir -p "$WORK"
echo "compiler: $MAXON"

done_count=0

for prog in $(torture_programs); do
	if report_program "$verb" "$prog" "$WORK/$prog" "$WORK/$prog.$verb.log"; then
		pass "$prog ${verb}s"
		done_count=$((done_count + 1))
	fi
done

if [ "$done_count" -eq 0 ]; then
	bad "no program passed $verb"
fi

if [ "$verb" = "build" ]; then
	for entry in $REFUSED_PROGRAMS; do
		prog="${entry%%:*}"
		code="${entry##*:}"
		log="$WORK/$prog.build.log"

		if build_program "$prog" "$WORK/$prog" >"$log" 2>&1; then
			bad "$prog COMPILED, and it must be refused with $code"
		elif grep -q "^error $code:" "$log" && [ "$(grep -c '^error ' "$log")" -eq 1 ]; then
			pass "$prog refused with $code"
		else
			bad "$prog was not refused with $code as its only error"
			cat "$log"
		fi
	done
fi

finish_checks
