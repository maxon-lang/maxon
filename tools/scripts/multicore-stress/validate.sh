#!/usr/bin/env bash
#
# The multi-core validation harness (x64-windows).
#
# Compiles three programs, then runs three checks that together prove the emitted per-thread heaps and
# green-thread scheduler are correct under more than one live P.
#
# ⭐ CHECK 2 NEEDS A PROGRAM THAT REACHES A WORKER M, WHICH IS WHY THREE ARE BUILT. An `async`
# frame is a COROUTINE of the green thread that called it — published to that thread's own queue,
# never to a P ring — so `alloc-torture`'s tasks never leave `main`'s strand and can witness neither
# a second worker nor a cross-thread free. `service-torture` and `service-fanin-torture` `spawn` real green threads
# and move tens of thousands of heap `String`s between Ms, which IS the free of another thread's box.
#
# ⇒ checks 1 and 3 span both kinds; check 2 belongs to the service programs alone.
#
# The only knob is MAXON_MAX_PROCS (the scheduler's P clamp; =1 forces a single M).
#
# Exits 0 iff every check passes; non-zero (and prints FAIL) otherwise.

set -u

# shellcheck source=tools/scripts/multicore-stress/lib.sh
. "$(cd "$(dirname "$0")" && pwd)/lib.sh"

WORK="$MULTICORE_HERE/.work"

ALLOC=alloc-torture
SERVICE=service-torture
FANIN=service-fanin-torture

# How many times each core-count config is run in the determinism sweep. >1 both proves determinism
# and re-exercises the multi-M spawn path, whose crash class is worker-count correlated.
REPS="${REPS:-15}"

hdr()  { echo; echo "== $1 =="; }

# ----------------------------------------------------------------------------
# Compile. Each program picks up the prelude it calls through `build_program`: the
# service programs the worker-arrival one, `alloc-torture` the monitor witness.
# ----------------------------------------------------------------------------
require_compiler

require_work_dir
rm -f "$WORK"/*torture"$MAXON_EXE_EXT" "$WORK"/*-ds"$MAXON_EXE_EXT" "$WORK"/*.mxdbg

echo "compiler: $MAXON"

report_program build "$ALLOC" "$WORK/$ALLOC" "$WORK/build.log" || exit 1
report_program build "$ALLOC" "$WORK/$ALLOC-ds" "$WORK/build.log" --debugstream || exit 1
report_program build "$SERVICE" "$WORK/$SERVICE" "$WORK/build.log" || exit 1
report_program build "$FANIN" "$WORK/$FANIN" "$WORK/build.log" || exit 1
echo "built:    $ALLOC (plain + --debugstream), $SERVICE, $FANIN"

BIN_ALLOC="$WORK/$ALLOC$MAXON_EXE_EXT"
BIN_DS="$WORK/$ALLOC-ds$MAXON_EXE_EXT"
BIN_SERVICE="$WORK/$SERVICE$MAXON_EXE_EXT"
BIN_FANIN="$WORK/$FANIN$MAXON_EXE_EXT"

# ----------------------------------------------------------------------------
# Run one program at one processor count, capturing every field it prints.
#   run_program <binary> <procs|"">
# `env -u` rather than "just don't prefix it": the unset case must be measurable
# even when this script's own caller has MAXON_MAX_PROCS in the environment.
# ----------------------------------------------------------------------------
run_program() {
	if [ -n "$2" ]; then
		MAXON_MAX_PROCS="$2" "$1" >"$WORK/out.txt" 2>"$WORK/err.txt"
	else
		env -u MAXON_MAX_PROCS "$1" >"$WORK/out.txt" 2>"$WORK/err.txt"
	fi
	RC=$?
	AGG="$(grep '^aggregate=' "$WORK/out.txt")"
	WK="$(number_field "$WORK/out.txt" workers)"
	CPU="$(number_field "$WORK/out.txt" cpucount)"
	PROCS="$(number_field "$WORK/out.txt" procs)"
	WAIT="$(word_field "$WORK/out.txt" workerwait)"
}

# Detect ncpu from an unclamped run's printed cpucount.
run_program "$BIN_ALLOC" ""
NCPU="$CPU"
: "${NCPU:=1}"
echo "cpucount: $NCPU"

# The sweep: {1, 2, 7, ncpu}, clamping 7->ncpu when ncpu<7, de-duplicated in order.
RAW_PROCS=(1 2 $(( NCPU < 7 ? NCPU : 7 )) "$NCPU")
PROCS_SWEEP=()
for p in "${RAW_PROCS[@]}"; do
	seen=0
	for q in "${PROCS_SWEEP[@]:-}"; do [ "$q" = "$p" ] && seen=1; done
	[ "$seen" = 0 ] && PROCS_SWEEP+=("$p")
done

# ============================================================================
# CHECK 1 — Determinism / byte-identity across core counts (+ stability).
# ============================================================================
hdr "Check 1: determinism across MAXON_MAX_PROCS in {${PROCS_SWEEP[*]}} (x$REPS each)"

# Each result is an order-independent function of its inputs, so a difference between two core counts
# is work that ran twice, not at all, or on top of other work.
#
# ⭐ BOTH KINDS OF PROGRAM ARE SWEPT. A sweep of `alloc-torture` alone proves determinism of
# SINGLE-THREADED execution across processor counts, which is a much weaker statement than it reads
# as; `service-torture` is the one whose work actually crosses machines.
sweep_determinism() {
	local binary="$1" label="$2" ref_agg ref_rc ok=1 p i

	run_program "$binary" 1
	ref_agg="$AGG"; ref_rc="$RC"
	echo "  $label serial(1): $ref_agg exit=$ref_rc"

	for p in "${PROCS_SWEEP[@]}"; do
		i=0
		while [ "$i" -lt "$REPS" ]; do
			run_program "$binary" "$p"

			if [ "$AGG" != "$ref_agg" ]; then
				bad "$label procs=$p produced [$AGG] != serial [$ref_agg]"; ok=0; break
			fi
			if [ "$RC" != "$ref_rc" ]; then
				bad "$label procs=$p exit=$RC != serial exit=$ref_rc"; ok=0; break
			fi
			# Free observations: many more chances to catch a starved box than check 2 alone gets.
			if [ "$WAIT" = timeout ]; then
				bad "$label procs=$p read workerwait=timeout — no second worker M arrived within the budget"; ok=0; break
			fi

			i=$((i+1))
		done
		[ "$ok" = 1 ] && echo "  $label procs=$p : $REPS runs all [$ref_agg] exit=$ref_rc"
	done

	[ "$ok" = 1 ] && pass "$label: aggregate + exit code byte-identical across all core counts and equal to serial"
}

sweep_determinism "$BIN_ALLOC" "$ALLOC"
sweep_determinism "$BIN_SERVICE" "$SERVICE"

# ============================================================================
# CHECK 2 — A second worker actually ran (multi-core, not cooperative single-M).
# ============================================================================
hdr "Check 2: a spawned green thread reaches a worker M"

# ⭐ BLOCKED ON, NOT SAMPLED. The program waits for `Scheduler.counters().maxActiveWorkers >= 2` with a bounded
# budget and reports `workerwait`, so a box too busy to start the M in time is a NAMED timeout rather
# than a reading of 1 that looks exactly like the coroutine pin.
run_program "$BIN_SERVICE" ""; U_WK="$WK"; U_PROCS="$PROCS"; U_WAIT="$WAIT"
run_program "$BIN_SERVICE" 1;  S_WK="$WK"; S_WAIT="$WAIT"
echo "  unclamped: procs=$U_PROCS workers=$U_WK workerwait=$U_WAIT"
echo "  procs=1:   workers=$S_WK workerwait=$S_WAIT"

if [ "$U_WAIT" = timeout ]; then
	bad "unclamped workerwait=timeout — the wait expired before a second worker M arrived"
elif [ "${U_PROCS:-1}" -lt 2 ]; then
	pass "this host resolves to $U_PROCS processor: workers=$U_WK is the correct reading and no second M can exist"
elif [ "${U_WK:-0}" -ge 2 ]; then
	pass "unclamped maxActiveWorkers=$U_WK over $U_PROCS processors (a spawned green thread reached a worker M)"
else
	bad "unclamped workers=$U_WK with workerwait=ok — the wait observed a second worker and the counter denies it"
fi

if [ "${S_WK:-0}" -eq 1 ] && [ "$S_WAIT" = ok ]; then
	pass "MAXON_MAX_PROCS=1 workers=1, workerwait=ok (the clamp forces a single M and the wait short-circuits)"
elif [ "$S_WAIT" != ok ]; then
	bad "MAXON_MAX_PROCS=1 workerwait=$S_WAIT — the one-processor arm must not wait at all"
else
	bad "MAXON_MAX_PROCS=1 workers=$S_WK (expected 1)"
fi

# ============================================================================
# CHECK 3 — Leak-clean (the leak check's exit), untraced and traced under the monitor.
# ============================================================================
hdr "Check 3: leak-clean, and leak-clean with a complete trace under the monitor"

# 3a: no run of any program exits $LEAK_EXIT, the exact runtime leak oracle. The fan-in program earns its
# place here specifically: 48,000 heap `String`s are built by twelve green threads and dropped by a
# thirteenth, and a single lost decref is the only thing it reports.
leak_seen=0
for binary in "$BIN_ALLOC" "$BIN_SERVICE" "$BIN_FANIN"; do
	for p in "" "${PROCS_SWEEP[@]}"; do
		run_program "$binary" "$p"
		if [ "$RC" = "$LEAK_EXIT" ]; then
			bad "$(basename "$binary") procs=${p:-unclamped} exited $LEAK_EXIT (memory leak)"
			leak_seen=1
		fi
	done
done
[ "$leak_seen" = 0 ] && pass "no run exited $LEAK_EXIT across three programs and every core count"

# 3b: the `--debugstream` build under `maxon monitor`: every allocation is freed while the producer writes to the ring,
# and the trace is complete. The debug stream carries the log family alone (docs/DIFFERENCES.md, "There is no
# per-allocation trace"), so the balance is the leak check's, read through the monitor, which exits with the program's
# code: the traced run's exit is the untraced one's. Completeness is `alloc-torture`'s one `alloc-task` event a task:
# every one decoded, and the monitor's summary counting as many with none dropped.
run_program "$BIN_ALLOC" 1; PLAIN_RC="$RC"; TASKS="$(number_field "$WORK/out.txt" tasks)"
MAXON_MAX_PROCS=1 "$MAXON" monitor --filter=log "$BIN_DS" >"$WORK/mon.txt" 2>"$WORK/mon.err"
MRC=$?
MEVENTS="$(grep -c 'log_event alloc-task ' "$WORK/mon.txt")"
MSUMMARY="$(grep -o '^\[debugstream\] [0-9]* events, [0-9]* dropped' "$WORK/mon.err" | head -1)"
MTOTAL="$(printf '%s' "$MSUMMARY" | sed 's/^\[debugstream\] \([0-9]*\) events.*/\1/')"
MDROP="$(printf '%s' "$MSUMMARY" | sed 's/.* \([0-9]*\) dropped$/\1/')"
echo "  monitor: exit=$MRC (untraced $PLAIN_RC)  tasks=$TASKS  alloc-task events=$MEVENTS  summary=[${MSUMMARY:-none}]"

if [ "$MRC" = "$LEAK_EXIT" ]; then
	bad "monitored run exited $LEAK_EXIT (leak under tracing)"
	sed 's/^/       /' "$WORK/mon.err" | grep -v '^       \[debugstream\]' | head -5
elif [ "$MRC" != "$PLAIN_RC" ]; then
	bad "monitored run exited $MRC, the untraced run $PLAIN_RC"
elif [ -z "$MSUMMARY" ]; then
	bad "the monitor printed no summary — the traced program never attached to the debug stream"
elif [ "$TASKS" = "-" ] || [ "$MEVENTS" != "$TASKS" ] || [ "$MTOTAL" != "$TASKS" ] || [ "$MDROP" != 0 ]; then
	bad "trace incomplete: $MEVENTS alloc-task events decoded, $MTOTAL counted, $MDROP dropped, for $TASKS tasks"
else
	pass "traced run leak-clean (exit=$MRC) with a complete trace: $MEVENTS of $TASKS task events, 0 dropped"
fi

# ----------------------------------------------------------------------------
finish_checks
