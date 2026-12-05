#!/usr/bin/env bash
# PEAK RESIDENT SET SIZE of a child process — the ONE thing the compiler's own counters
# structurally cannot see.
#
# ⭐ WHY THIS EXISTS AS A SCRIPT. Until now this measurement lived only as DEAD COMMENT TEXT
# inside two ladder generators (`tests/ladders/genstringviews.sh:213`, `gentrim.sh:119`),
# which each told the reader to type a PowerShell one-liner by hand. Every number produced
# that way is unreproducible by anyone who has not read that comment.
#
# ⚠⚠ IT IS NOT A SUBSTITUTE FOR THE IN-PROCESS COUNTERS, AND THEY ARE NOT A SUBSTITUTE FOR IT.
# They answer different questions and BOTH are needed:
#
#   • `HeapStats.allocationsMade()` / `allocationsLive()` / `bytesAllocated()`, and the byte count
#     `HeapStats.scavenge()` returns, are EXACT, deterministic and bit-reproducible. They
#     count what the program ASKED FOR and what the allocator HANDED BACK.
#   • PEAK RSS (this script) is noisy and cannot be trended — but it is the only instrument that
#     can see whether DECOMMITTED PAGES ACTUALLY LEFT THE RESIDENT SET. A scavenger that
#     decommits correctly and one that only marks its bookkeeping produce the SAME released-byte
#     figure and different RSS. (Measured: 566.62 MB → 320.20 MB across a scavenge, against a
#     self-reported 247.06 MiB released — the two agree, which is the point of having both.)
#
# ⛔ This header previously cited `__slab_committed_bytes` / `__slab_committed_peak`. **Those
# counters were specified in the plan and never built.** A comment naming an instrument that does
# not exist sends the next reader looking for it; corrected here rather than left standing.
#
# ⚠ THE CHILD'S EXIT CODE IS REPORTED AND NEVER SWALLOWED. A program that crashed or tripped
# the leak gate (101) has not produced a valid memory measurement, and a harness that printed
# only a peak would read a crash as a very good result.
#
# ⚠ IT REFUSES RATHER THAN REPORTING 0. An unknown platform or an unreadable figure exits 3
# with a reason; 0 bytes would read as a perfect result.
#
# Usage:  tools/scripts/peak-rss.sh <command> [args...]
#         tools/scripts/peak-rss.sh --repeat N <command> [args...]   # reports the MAX across N runs
#
# Output (stable and greppable; the child's own stdout/stderr pass through unchanged):
#   Windows:  peak_commit_bytes/_mb, peak_working_set_bytes/_mb, exit=<code>
#   POSIX:    peak_rss_bytes/_mb, exit=<code>
#
# Exit status: this script exits with the CHILD's status, so it composes in a pipeline.
set -u

TempNamesTable="$(dirname "$0")/lib/temp-names.tsv"
. "$(dirname "$0")/lib/system-temp.sh"

repeat=1
if [ "${1:-}" = "--repeat" ]; then
	repeat="$2"; shift 2
fi

if [ "$#" -eq 0 ]; then
	echo "peak-rss.sh: no command given" >&2
	echo "usage: tools/scripts/peak-rss.sh [--repeat N] <command> [args...]" >&2
	exit 2
fi

uname_s="$(uname -s)"
best=0
best_commit=0
child_exit=0

# Single-quote a string for embedding in a PowerShell literal ('' escapes a quote).
psq() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/''/g")"; }

# A figure that is missing or not a decimal integer is a BROKEN measurement, never a 0.
require_bytes() {
	case "${2:-}" in
	''|*[!0-9]*|0)
		echo "peak-rss.sh: could not read $1 for '$3' (got '${2:-}')." >&2
		echo "peak-rss.sh: refusing rather than reporting 0, which would read as a perfect result." >&2
		exit 3
		;;
	esac
}

# Two decimals without bc: integer MiB arithmetic, exact at any size this reports.
report() {
	printf '%s_bytes=%s\n' "$1" "$2"
	printf '%s_mb=%d.%02d\n' "$1" "$(( $2 / 1048576 ))" "$(( ($2 % 1048576) * 100 / 1048576 ))"
}

for _ in $(seq 1 "$repeat"); do
	bytes=0
	commit_bytes=0
	case "$uname_s" in
	MINGW*|MSYS*|CYGWIN*)
		# Windows: a JOB OBJECT, because every spelling of `$p.PeakWorkingSet64` reads EMPTY once
		# the child has exited. See `tools/scripts/lib/peak-rss.ps1` for the measurement and the three
		# spellings that were tried first.
		#
		# ⚠ Paths reach PowerShell via `cygpath -m` (Windows drive, FORWARD slashes), never `-w`.
		# A backslash path has to survive two layers of quoting, and getting that wrong is a
		# silent wrong path rather than an error.
		temp_make dir peak-rss
		tmpdir="$TempMade"
		exe="$1"; shift
		[ -f "$exe" ] && exe="$(cygpath -m "$(cd "$(dirname "$exe")" && pwd)/$(basename "$exe")")"
		helper="$(cygpath -m "$(cd "$(dirname "$0")" && pwd)/lib/peak-rss.ps1")"
		# Arguments go through a FILE, one per line — see the helper's own note. A dash-led word in a
		# PowerShell array argument binds as a PARAMETER NAME, so a child command line carrying one
		# would break the harness rather than the child.
		printf '%s\n' "$@" > "$tmpdir/args.txt"
		out="$(powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$helper" \
			-Exe "$exe" -OutFile "$(cygpath -m "$tmpdir/out.txt")" \
			-ErrFile "$(cygpath -m "$tmpdir/err.txt")" \
			-ArgsFile "$(cygpath -m "$tmpdir/args.txt")" 2>&1 | tr -d '\r')"
		[ -f "$tmpdir/out.txt" ] && cat "$tmpdir/out.txt"
		[ -f "$tmpdir/err.txt" ] && cat "$tmpdir/err.txt" >&2
		commit_bytes="$(printf '%s' "$out" | sed -n 's/^COMMIT=//p' | tail -1)"
		bytes="$(printf '%s' "$out" | sed -n 's/^WORKINGSET=//p' | tail -1)"
		child_exit="$(printf '%s' "$out" | sed -n 's/^EXIT=//p' | tail -1)"
		# Surface the helper's own diagnostics when it produced no figure — otherwise a broken
		# measurement is indistinguishable from a quiet one.
		{ [ -z "${bytes:-}" ] || [ -z "${commit_bytes:-}" ]; } && printf '%s\n' "$out" >&2
		set -- "$exe" "$@"
		rm -rf "$tmpdir"
		;;
	Linux)
		# GNU time reports "Maximum resident set size (kbytes)"; its own exit status is the
		# child's, which is what we propagate.
		temp_make file peak-rss
		tmpf="$TempMade"
		/usr/bin/time -v -o "$tmpf" "$@"
		child_exit=$?
		bytes="$(( $(sed -n 's/.*Maximum resident set size (kbytes): *//p' "$tmpf" | tail -1) * 1024 ))"
		rm -f "$tmpf"
		;;
	Darwin)
		# BSD `time -l` reports "maximum resident set size" in BYTES on macOS.
		temp_make file peak-rss
		tmpf="$TempMade"
		/usr/bin/time -l "$@" 2>"$tmpf"
		child_exit=$?
		grep -v 'maximum resident set size' "$tmpf" >&2 || true
		bytes="$(sed -n 's/^ *\([0-9][0-9]*\)  *maximum resident set size.*/\1/p' "$tmpf" | tail -1)"
		rm -f "$tmpf"
		;;
	*)
		echo "peak-rss.sh: unsupported platform '$uname_s' — no peak-RSS source known here." >&2
		echo "peak-rss.sh: refusing rather than reporting 0, which would read as a perfect result." >&2
		exit 3
		;;
	esac

	require_bytes "a peak working-set figure" "${bytes:-}" "$*"
	[ "$bytes" -gt "$best" ] && best="$bytes"

	case "$uname_s" in
	MINGW*|MSYS*|CYGWIN*)
		require_bytes "a peak commit figure" "${commit_bytes:-}" "$*"
		[ "$commit_bytes" -gt "$best_commit" ] && best_commit="$commit_bytes"
		;;
	esac
done

case "$uname_s" in
MINGW*|MSYS*|CYGWIN*)
	report peak_commit "$best_commit"
	report peak_working_set "$best"
	;;
*)
	report peak_rss "$best"
	;;
esac
printf 'exit=%s\n' "$child_exit"
exit "$child_exit"
