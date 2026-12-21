# What every driver in this directory needs, written once.
#
# ⛔ NO SCRIPT HERE SPELLS `.exe`. `tools/scripts/lib/host-binaries.sh` owns that fact; three different
# answers to it is how one driver reports "no compiler" about a tree holding a perfectly good one.

MULTICORE_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MULTICORE_REPO="$(cd "$MULTICORE_HERE/../../.." && pwd)"
MAXON_TARGETS_TABLE="${MAXON_TARGETS_TABLE:-$MULTICORE_REPO/tools/scripts/targets/targets.tsv}"
# shellcheck source=tools/scripts/lib/host-binaries.sh
. "$MULTICORE_REPO/tools/scripts/lib/host-binaries.sh"
. "$MULTICORE_REPO/tools/scripts/lib/word-lists.sh"
. "$MULTICORE_REPO/tools/scripts/lib/leak-check.sh"

# Every program here is built with the leak check (build_program), so a run that ends with anything live exits with this
# in every driver.
LEAK_EXIT="$(maxon_leak_exit_code "$MULTICORE_REPO")" || exit 1

# Overridable so the same driver can measure a compiler staged elsewhere, which is how a PARENT-commit
# reading is taken. The binary must sit inside a checkout: it locates `stdlib/` relative to itself.
MAXON="${MAXON:-$(maxon_compiler_path "$MULTICORE_REPO")}"

# ⭐⭐ WHICH PROGRAMS CREATE REAL GREEN THREADS — a `spawn` publishes to a P ring, an `async` to its
# caller's own coroutine queue. TWO things key off this one list: the worker-arrival prelude a program
# is compiled with, and the family `pin-matrix.sh` asserts for it. Kept here so a program added to the
# wrong one cannot inherit the other's expectation.
SPAWNING_PROGRAMS="${SPAWNING_PROGRAMS:-service-torture service-fanin-torture syscall-stack-torture}"

spawns_green_threads() {
	list_has "$SPAWNING_PROGRAMS" "$1"
}

# ⭐ WHICH PROGRAMS PRINT `monitor=` — the system monitor's three counters, which their one-processor pin is
# conditional on (`monitor-witness.maxon`). Each calls the prelude, so each is compiled with it.
#
# ⚠ **THE LIST IS NOT THE COMPLEMENT OF `SPAWNING_PROGRAMS`, AND `syscall-stack-torture` IS IN BOTH.** A
# coroutine program needs the reading because a monitor action is the only way it can reach a second M at one processor;
# that one needs it because its ~24,000 BLOCKING CALLS are retaken, and a retake's `__sched_handoffp` starts a
# machine on the processor it took — so its `workers` reading at ONE processor is the monitor's doing and not a
# green thread reaching a worker.
MONITOR_WITNESS_PROGRAMS="${MONITOR_WITNESS_PROGRAMS:-steal-torture drop-running-torture drop-sleeping-torture park-torture alloc-torture remote-free-torture refcount-torture service-torture service-fanin-torture syscall-stack-torture}"

# The programs that count their work in `harness.maxon`'s types: every program of the next two lists, and no other.
HARNESS_PROGRAMS="${HARNESS_PROGRAMS:-steal-torture drop-running-torture park-torture alloc-torture remote-free-torture refcount-torture class-churn-bench scavenge-race-torture service-async-strand-torture}"

# The programs that call `sumReplies`, and the programs that call `mixedSum`: each is a file of its own, because a function that
# a program does not call is an unused declaration in it (`maxon lint`).
SUM_REPLIES_PROGRAMS="${SUM_REPLIES_PROGRAMS:-steal-torture park-torture alloc-torture remote-free-torture refcount-torture class-churn-bench scavenge-race-torture service-async-strand-torture}"
MIXED_SUM_PROGRAMS="${MIXED_SUM_PROGRAMS:-steal-torture drop-running-torture park-torture}"

# The programs that call `printLeakReadings`, for the same reason.
LEAK_WITNESS_PROGRAMS="${LEAK_WITNESS_PROGRAMS:-drop-running-torture drop-sleeping-torture}"

# ⭐⭐ PROGRAMS THAT MUST NOT COMPILE, AND THE CODE EACH MUST BE REFUSED WITH.
# `refcount-torture.maxon` has twelve tasks read ONE module-level heap `String` — the
# shape its own header's 96-run table is about — and handing one box to two SERVICES is
# a compile-time refusal, because a send is a MOVE and the second one asks this frame
# to give up a reference the first one already took. That refusal is a fact about the
# transfer rule with nowhere else to live: no run can assert it, so a driver
# asserts the BUILD, and it asserts the CODE rather than merely "it failed" — a build
# that fails for an unrelated reason (a typo, a renamed builtin) would otherwise pass
# this check for ever.
#
# Each entry is `<program>:<code>`, because the code is a property of the PROGRAM
# and not of the list: two must-not-compile programs can be refused by two different
# rules, and one global code would silently accept the wrong one for the second.
REFUSED_PROGRAMS="${REFUSED_PROGRAMS:-refcount-service-refused:E3102}"

WORKER_ARRIVAL_PRELUDE=worker-arrival
MONITOR_WITNESS_PRELUDE=monitor-witness
HARNESS_PRELUDE=harness
SUM_REPLIES_PRELUDE=sum-replies
MIXED_SUM_PRELUDE=mixed-sum
LEAK_WITNESS_PRELUDE=leak-witness
PRELUDE_SOURCES="$WORKER_ARRIVAL_PRELUDE $MONITOR_WITNESS_PRELUDE $HARNESS_PRELUDE $SUM_REPLIES_PRELUDE $MIXED_SUM_PRELUDE $LEAK_WITNESS_PRELUDE"

refused_program_names() {
	local entry
	for entry in $REFUSED_PROGRAMS; do
		printf '%s ' "${entry%%:*}"
	done
}

torture_programs() {
	local src name
	for src in "$MULTICORE_HERE"/*.maxon; do
		if [ ! -e "$src" ]; then
			continue
		fi

		name="$(basename "$src" .maxon)"
		if list_has "$PRELUDE_SOURCES" "$name" || list_has "$(refused_program_names)" "$name"; then
			continue
		fi
		printf '%s\n' "$name"
	done
}

FAILED=0
pass() { echo "  PASS: $1"; }
bad() { echo "  FAIL: $1"; FAILED=1; }

require_compiler() {
	if [ ! -x "$MAXON" ]; then
		echo "FAIL: no compiler binary at $MAXON (build it, or set MAXON=)"
		exit 1
	fi
}

# The parent is the script directory. Creating ancestors would require access outside the checkout.
require_work_dir() {
	[ -d "$WORK" ] || mkdir "$WORK" || exit 1
}

finish_checks() {
	echo
	if [ "$FAILED" = 0 ]; then
		echo "ALL CHECKS PASSED"
		exit 0
	else
		echo "ONE OR MORE CHECKS FAILED"
		exit 1
	fi
}

# The prelude sources <program> is compiled with, one path per line.
#
# ⚠ A PRELUDE GOES ONLY TO PROGRAMS THAT CALL IT. `RuntimeUsage.scanRuntimeUsage` filters only
# unreachable STDLIB functions, so an uncalled prelude would still install the scheduler queries into
# every binary here — changing programs whose readings are dated.
program_preludes() {
	local prog="$1"

	# The preludes are INDEPENDENT, because the lists are: a program may call any of them or none, and each is
	# compiled in exactly where it is called.
	if spawns_green_threads "$prog"; then
		printf '%s\n' "$MULTICORE_HERE/$WORKER_ARRIVAL_PRELUDE.maxon"
	fi
	if list_has "$MONITOR_WITNESS_PROGRAMS" "$prog"; then
		printf '%s\n' "$MULTICORE_HERE/$MONITOR_WITNESS_PRELUDE.maxon"
	fi
	if list_has "$HARNESS_PROGRAMS" "$prog"; then
		printf '%s\n' "$MULTICORE_HERE/$HARNESS_PRELUDE.maxon"
	fi
	if list_has "$SUM_REPLIES_PROGRAMS" "$prog"; then
		printf '%s\n' "$MULTICORE_HERE/$SUM_REPLIES_PRELUDE.maxon"
	fi
	if list_has "$MIXED_SUM_PROGRAMS" "$prog"; then
		printf '%s\n' "$MULTICORE_HERE/$MIXED_SUM_PRELUDE.maxon"
	fi
	if list_has "$LEAK_WITNESS_PROGRAMS" "$prog"; then
		printf '%s\n' "$MULTICORE_HERE/$LEAK_WITNESS_PRELUDE.maxon"
	fi
}

# program_source_dir <program> <output>: a directory beside the output holding the program and its preludes and nothing
# else, since a program is built from one path, the directory of its every file.
program_source_dir() {
	local prog="$1" out="$2" dir prelude
	dir="$out.src"

	rm -rf "$dir" || return 1
	mkdir "$dir" || return 1
	cp "$MULTICORE_HERE/$prog.maxon" "$dir/" || return 1
	for prelude in $(program_preludes "$prog"); do
		cp "$prelude" "$dir/" || return 1
	done
	printf '%s' "$dir"
}

#   build_program <program> <output> [extra compiler flags...]
build_program() {
	local prog="$1" out="$2" dir
	shift 2

	dir="$(program_source_dir "$prog" "$out")" || return 1
	"$MAXON" build "$MAXON_LEAK_CHECK_FLAG" "$@" "$dir" --output="$out"
}

#   lint_program <program> <output> [extra compiler flags...]: lints the program as build_program builds it, from the
#   directory of its source and preludes.
lint_program() {
	local prog="$1" out="$2" dir
	shift 2

	dir="$(program_source_dir "$prog" "$out")" || return 1
	"$MAXON" lint "$@" "$dir"
}

#   report_program <build|lint> <program> <output> <log> [extra compiler flags...]: the verb on the program, its output in
#   the log, which a failure shows.
report_program() {
	local verb="$1" prog="$2" out="$3" log="$4"
	shift 4

	if ! "${verb}_program" "$prog" "$out" "$@" >"$log" 2>&1; then
		bad "$prog did not $verb"
		cat "$log"
		return 1
	fi
}

# One field off a program's stdout, or "-" when the program does not print it. Each program prints a
# different subset, deliberately: a driver demanding all of them would pin the harness, not the runtime.
number_field() {
	local v
	v="$(grep -o "^$2=[0-9-]*" "$1" | grep -o -- '-\?[0-9]*$' | head -1)"
	printf '%s' "${v:--}"
}

# The same, for a field whose value is a WORD. Kept separate rather than widening `number_field`: a
# numeric reader that accepts words stops being able to say a numeric field was missing.
word_field() {
	local v
	v="$(grep -o "^$2=[A-Za-z]*" "$1" | sed "s/^$2=//" | head -1)"
	printf '%s' "${v:--}"
}
