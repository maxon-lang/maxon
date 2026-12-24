#!/usr/bin/env bash
#
# Holds every workflow of .github/workflows/ to the rule of docs/COMPILER.md, "Continuous integration": each workflow with runs
# of its own is named in the list of the one workflow_run workflow (ci-rerun.yml) and ends in the job `verdict`, the same lines
# everywhere, each lane a run of it can have maps to one job, whose time limit the verdict weighs it against, and every action
# is pinned at one version. A script that a workflow or an action runs by its path (`./<path>.sh`) is executable in git, since a
# runner refuses it otherwise. A workflow that only another calls (workflow_call) has no run of its own and is neither. It reads the
# files through tools/scripts/lib/workflow-facts.sh, the verdict's own reader; a layout it cannot read fails, naming the file. Run
# on the repository's workflows, it also runs itself on workflows that must be refused, and holds the nightly fuzz's jobs to their
# measured times (tools/fuzzshards/times.tsv), and to uploading all their shards wrote when a fuzz step hits its own bound.
#
# Usage: tools/scripts/test-workflows.sh [<workflows directory>|--fresh-clone]

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
. tools/scripts/lib/workflow-facts.sh
workflows="${1:-.github/workflows}"

# The one workflow whose verdict job also posts the commit status ci/main-verdict and keeps the issue of a red main.
PublishingWorkflow="ci"
# The one whose verdict job reports as every other's does and then keeps an issue for each of its jobs near its time limit.
NearLimitWorkflow="nightly-fuzz"
ReRunTrigger="workflow_run"
CalledTrigger="workflow_call"

failures=0

# The runner of every job that is no target's lane, which a workflow spells as it is.
ServicesRunner="$(tools/scripts/targets/matrix.sh list runner native roles=services)"
if [ "$(printf '%s\n' "$ServicesRunner" | wc -l)" -ne 1 ]; then
	echo "test-workflows.sh: tools/scripts/targets/targets.tsv must give the role services to exactly one native target, but its runners are: $ServicesRunner" >&2
	exit 2
fi

fail() {
	echo "test-workflows.sh: FAIL: $*" >&2
	failures=$((failures + 1))
}

field() {
	awk -v kind="$1" '$1 == kind { $1 = ""; sub(/^ /, ""); print }'
}

check_fresh_clone() {
	local ci=.github/workflows/ci.yml matrix=./tools/scripts/targets/matrix.sh lanes fresh expected actual line
	local args=(json --columns target,runner native)
	lanes="$(sed -n '/^  lanes:$/,/^  [^ ]/s/^ *//p' "$ci")"
	fresh="$(sed -n '/^  fresh-clone:$/,/^  [^ ]/s/^ *//p' "$ci")"
	for line in "fresh=\"\$($matrix ${args[*]})\"" 'echo "fresh=$fresh"' 'fresh: ${{ steps.matrix.outputs.fresh }}'; do
		[[ "$lanes" == *$'\n'"$line"$'\n'* ]] || fail "$ci job lanes must publish every native target for fresh-clone: missing $line"
	done
	for line in 'matrix: ${{ fromJSON(needs.lanes.outputs.fresh) }}' 'runs-on: ${{ matrix.runner }}'; do
		[[ "$fresh" == *$'\n'"$line"$'\n'* ]] || fail "$ci job fresh-clone must use the native matrix: missing $line"
	done

	actual="$("$matrix" "${args[@]}")"
	expected="$("$matrix" list target,runner native | awk -F '\t' '{printf "%s{\"target\":\"%s\",\"runner\":\"%s\"}", (NR == 1 ? "" : ","), $1, $2}')"
	[ "$actual" = "{\"include\":[$expected]}" ] || fail "fresh-clone must run once per native row: $actual (expected $expected)"
}

if [ "$#" -eq 0 ] || [ "$workflows" = --fresh-clone ]; then
	check_fresh_clone
	if [ "$workflows" = --fresh-clone ]; then
		[ "$failures" -eq 0 ] || exit 1
		echo "test-workflows.sh: fresh-clone covers every native row"
		exit 0
	fi
fi

# The job `verdict` as it must read, with `checkout` at whatever version the repository pins it.
verdict_job() {
	local needs="$1" command="$2" permission
	shift 2
	printf '%s\n' "  verdict:" "    if: always()" "    needs: [$needs]" "    runs-on: $ServicesRunner" "    timeout-minutes: 5" \
		"    permissions:" "      actions: read" "      contents: read"
	for permission in "$@"; do
		printf '      %s\n' "$permission"
	done
	# A workflow's `defaults` may name a directory the sparse checkout does not have, hence the step's own working directory.
	printf '%s\n' "    steps:" "      - uses: actions/checkout@PIN" "        with:" "          sparse-checkout: |" \
		"            tools/scripts/ci-verdict.sh" "            tools/scripts/lib/workflow-facts.sh" "            .github/workflows/" \
		"          sparse-checkout-cone-mode: false" "          persist-credentials: false" "      - name: Verdict" "        id: verdict" \
		"        working-directory: ." "        env:" "          GH_TOKEN: \${{ github.token }}" \
		"        run: bash tools/scripts/ci-verdict.sh $command \"\$GITHUB_REPOSITORY\" \"\$GITHUB_RUN_ID\" \"\$GITHUB_RUN_ATTEMPT\""
}

# The job `verdict` as the file has it: from its key to the end of the file, as it is the last job.
verdict_block() {
	sed -e 's/\r$//' "$1" | sed -n '/^  verdict:[ ]*$/,$p' | sed -e 's#actions/checkout@[^ ]*#actions/checkout@PIN#' \
		| awk '{ lines[NR] = $0 } /[^ ]/ { last = NR } END { for (i = 1; i <= last; i++) print lines[i] }'
}

check_verdict() {
	local file="$1" name="$2" jobs="$3" others expected actual
	others="$(printf '%s\n' "$jobs" | awk '$0 != "verdict"' | paste -sd, - | sed 's/,/, /g')"

	if [ "$(printf '%s\n' "$jobs" | tail -n 1)" != verdict ]; then
		fail "$file does not end in the job verdict: add it as the last job (docs/COMPILER.md, \"Continuous integration\")"
		return
	fi

	actual="$(verdict_block "$file")"
	if [ "$name" = "$PublishingWorkflow" ]; then
		expected="$(verdict_job "$others" publish "issues: write" "statuses: write")"
	elif [ "$name" = "$NearLimitWorkflow" ]; then
		expected="$(verdict_job "$others" report "issues: write")"
	else
		expected="$(verdict_job "$others" report)"
	fi

	# These two have steps of their own after the one every workflow has.
	case "$name" in
		"$PublishingWorkflow"|"$NearLimitWorkflow") actual="$(printf '%s\n' "$actual" | sed -n "1,$(( $(printf '%s\n' "$expected" | wc -l) ))p")" ;;
	esac

	if [ "$actual" != "$expected" ]; then
		fail "$file's job verdict is not the one every workflow has; it must read:"
		printf '%s\n' "$expected" | sed 's#actions/checkout@PIN#actions/checkout@<the pinned version>#' >&2
		echo "test-workflows.sh: it reads:" >&2
		printf '%s\n' "$actual" | sed 's#actions/checkout@PIN#actions/checkout@<its version>#' >&2
	fi
}

# A lane is its job's name, or that name and a matrix's values: each must map back to its own job alone.
check_lanes() {
	local file="$1" lanes name lane mapped
	if ! lanes="$(workflow_lanes "$file")"; then
		fail "$file: the lanes of its runs cannot be read (above)"
		return
	fi

	while IFS=$'\t' read -r name _; do
		for lane in "$name" "$name (matrix)"; do
			mapped="$(workflow_lane_limit "$lanes" "$lane" 2>/dev/null)" || mapped=""
			[ "${mapped%%$'\t'*}" = "$name" ] \
				|| fail "$file: a run's lane \"$lane\" does not map to the job named \"$name\" alone, so the verdict cannot weigh its time against a limit: rename one of the jobs"
		done
	done <<<"$lanes"
}

# The mode is git's, as a checkout on Windows has none of its own.
check_executables() {
	local file="$1" script mode
	while IFS= read -r script; do
		[ -n "$script" ] || continue
		mode="$(git ls-files -s -- "$script" | cut -d' ' -f1)"
		[ "$mode" = 100755 ] \
			|| fail "$file runs ./$script, which is not an executable file in git (mode ${mode:-none}): git update-index --chmod=+x $script"
	done <<<"$(grep -v '^ *#' "$file" | grep -oE '(^|[^A-Za-z0-9_.])\./[A-Za-z0-9_/.-]+\.sh' | sed 's#^.*\./##' | sort -u)"
}

# The fuzz jobs of <workflow> that run on the services runner itself, and not as one lane for each target of the table.
services_fuzz_jobs() {
	sed -e 's/\r$//' "$1" | awk -v runner="$ServicesRunner" '
		/^  [A-Za-z0-9_-]+:[ ]*$/ { job = $1; sub(/:$/, "", job) }
		/^    runs-on: / && $2 == runner && job ~ /^fuzz(-|$)/ { print job }'
}

# The problems of <times>, the measured minutes of each fuzz job on each target, against <lanes> (workflow_lanes' lines) and
# <targets>, one a line: a row's minutes are at most MarginPercent of its job's limit, and every fuzz job has one row a target,
# but each of <services jobs> (services_fuzz_jobs) one row, of <services target>. The minutes are `-` until a night has measured it.
fuzz_time_problems() {
	TIMES="$1" LANES="$2" TARGETS="$3" SERVICES_JOBS="${4:-}" SERVICES_TARGET="${5:-}" awk -v margin="$MarginPercent" '
		BEGIN {
			lane_count = split(ENVIRON["LANES"], lanes, "\n")
			for (i = 1; i <= lane_count; i++) {
				split(lanes[i], field, "\t")
				if (field[1] ~ /^fuzz(-|$)/) { jobs[++job_count] = field[1]; limit[field[1]] = field[2] }
			}
			if (job_count == 0) print "the nightly has no fuzz job"
			target_count = split(ENVIRON["TARGETS"], targets, "\n")
			services_count = split(ENVIRON["SERVICES_JOBS"], services, "\n")
			for (i = 1; i <= services_count; i++) on_services[services[i]] = 1
			for (i = 1; i <= job_count; i++) {
				if (jobs[i] in on_services) wanted[jobs[i], ENVIRON["SERVICES_TARGET"]] = 1
				else for (k = 1; k <= target_count; k++) wanted[jobs[i], targets[k]] = 1
			}
			row_count = split(ENVIRON["TIMES"], rows, "\n")
			if (rows[1] != "job\ttarget\tminutes") print "its first line is not the header job, target, minutes"
			for (i = 2; i <= row_count; i++) {
				if (rows[i] == "") continue
				if (split(rows[i], field, "\t") != 3 || field[3] !~ /^([1-9][0-9]*|-)$/) { print "line " i " is not a job, a target and whole minutes or -: " rows[i]; continue }
				name = field[1] " on " field[2]
				if (!((field[1], field[2]) in wanted)) { print name " is no job of the nightly"; continue }
				if ((field[1], field[2]) in seen) print name " has two rows"
				seen[field[1], field[2]] = 1
				if (field[3] != "-" && field[3] * 100 > margin * limit[field[1]])
					print name " takes " field[3] " of its " limit[field[1]] " minutes, over " margin "%: split the job\x27s seeds over more jobs, one after another on a lane with few runners, and drop no seed"
			}
			for (i = 1; i <= job_count; i++) {
				if (jobs[i] in on_services) {
					if (!((jobs[i], ENVIRON["SERVICES_TARGET"]) in seen)) print jobs[i] " on " ENVIRON["SERVICES_TARGET"] " has no row"
				} else for (k = 1; k <= target_count; k++)
					if (!((jobs[i], targets[k]) in seen)) print jobs[i] " on " targets[k] " has no row"
			}
		}'
}

# The problems of <times> against a nightly of one fuzz job of 100 minutes on one target must be <expected>, or none.
expect_fuzz_times() {
	local label="$1" times="$2" expected="$3" actual
	actual="$(fuzz_time_problems "job"$'\t'"target"$'\t'"minutes"$'\n'"$times" "fuzz"$'\t'"100"$'\n'"verdict"$'\t'"5" "x64-linux")"
	case "$actual" in
		"$expected"*) [ -n "$expected" ] || [ -z "$actual" ] || fail "self-test, $label: refused: $actual" ;;
		*) fail "self-test, $label: the problems are '$actual', not '$expected'" ;;
	esac
}

# The problems of <times> against a nightly of one fuzz job of 100 minutes on the services runner, of two targets, must be
# <expected>, or none.
expect_services_fuzz_times() {
	local label="$1" times="$2" expected="$3" actual
	actual="$(fuzz_time_problems "job"$'\t'"target"$'\t'"minutes"$'\n'"$times" "fuzz-services"$'\t'"100" "x64-linux"$'\n'"arm64-macos" \
		"fuzz-services" "x64-linux")"
	[ "$actual" = "$expected" ] || fail "self-test, $label: the problems are '$actual', not '$expected'"
}

# The problems of the fuzz jobs of <workflow>, the text of one, one a line. A night that runs long must end at the fuzz step's own
# bound, under the job's, and upload FUZZ_OUT whole, which holds what the shards had logged and kept: fuzzshards writes
# failures/ only when the last shard has ended.
fuzz_artifact_problems() {
	printf '%s\n' "$1" | awk '
		function report() {
			if (job == "") return
			if (step_minutes == "" || step_minutes + 0 >= job_minutes + 0) print job ": its fuzz step has no timeout-minutes under the job\x27s, whose bound would cancel the upload"
			if (out == "") print job ": its fuzz step names no FUZZ_OUT"
			else if (uploaded != out) print job ": it uploads \x27" uploaded "\x27 and not its FUZZ_OUT whole, \x27" out "\x27"
			if (condition != "failure()") print job ": its upload is not under if: failure()"
		}
		/^jobs:[ ]*$/ { in_jobs = 1; next }
		in_jobs && /^  [A-Za-z0-9_-]+:[ ]*$/ {
			report()
			name = $1; sub(/:$/, "", name)
			job = (name ~ /^fuzz(-|$)/) ? name : ""
			job_minutes = step_minutes = out = uploaded = condition = step = ""
			next
		}
		job == "" { next }
		/^    timeout-minutes:/ { job_minutes = $2 }
		/^      - / { step = $0 }
		step ~ /name: Fuzz$/ && /^        timeout-minutes:/ { step_minutes = $2 }
		step ~ /name: Fuzz$/ && /^          FUZZ_OUT:/ { out = $0; sub(/^ *FUZZ_OUT: */, "", out) }
		step ~ /uses: actions\/upload-artifact@/ && /^        if:/ { condition = $0; sub(/^ *if: */, "", condition) }
		step ~ /uses: actions\/upload-artifact@/ && /^          path:/ { uploaded = $0; sub(/^ *path: */, "", uploaded) }
		END { report() }'
}

# The problems of a nightly of one fuzz job of 100 minutes, whose fuzz step is bounded at <minutes> and writes to `out`, and
# whose upload is of <path> under <condition>, must be <expected>, or none.
expect_fuzz_artifact() {
	local label="$1" minutes="$2" condition="$3" path="$4" expected="$5" actual
	actual="$(fuzz_artifact_problems "$(printf '%s\n' "jobs:" "  fuzz:" "    timeout-minutes: 100" "    steps:" "      - name: Fuzz" \
		"        timeout-minutes: $minutes" "        env:" "          FUZZ_OUT: out" "      - uses: actions/upload-artifact@v6" \
		"        if: $condition" "        with:" "          path: $path" "  verdict:" "    timeout-minutes: 5")")"
	case "$actual" in
		"$expected"*) [ -n "$expected" ] || [ -z "$actual" ] || fail "self-test, $label: refused: $actual" ;;
		*) fail "self-test, $label: the problems are '$actual', not '$expected'" ;;
	esac
}

# Runs this script on a directory of <workflow name> with <jobs>, before its job verdict, and a workflow_run workflow listing it;
# the run must fail, saying <refusal>.
expect_refused() {
	local label="$1" refusal="$2" jobs="$3" dir output rc=0
	temp_make dir test-workflows
	dir="$TempMade"
	printf '%s\n' "name: rerun" "" "on:" "  workflow_run:" "    workflows: [refused]" "" "jobs:" "  rerun:" "    runs-on: ubuntu-latest" \
		>"$dir/rerun.yml"
	{
		printf '%s\n' "name: refused" "" "on:" "  push:" "" "jobs:" "$jobs"
		verdict_job "$(printf '%s\n' "$jobs" | sed -n 's/^  \([A-Za-z0-9_-]*\):[ ]*$/\1/p' | paste -sd, - | sed 's/,/, /g')" report \
			| sed 's#actions/checkout@PIN#actions/checkout@v5#'
	} >"$dir/refused.yml"

	output="$(bash "$repo_root/tools/scripts/test-workflows.sh" "$dir" 2>&1)" || rc=$?
	[ "$rc" -eq 1 ] || fail "self-test, $label: the run exited $rc, not 1: $output"
	case "$output" in
		*"$refusal"*) ;;
		*) fail "self-test, $label: the run did not say '$refusal': $output" ;;
	esac
}

if [ $# -eq 0 ]; then
	. tools/scripts/lib/system-temp.sh
	expect_refused "a job name that is an expression" "the name: of the job build is an expression" \
		"$(printf '%s\n' "  build:" "    name: Build \${{ matrix.os }}" "    runs-on: ubuntu-latest")"
	expect_refused "a job name that another job's lanes begin with" "does not map to the job named \"build (x64)\" alone" \
		"$(printf '%s\n' "  build:" "    runs-on: ubuntu-latest" "  pinned:" "    name: build (x64)" "    runs-on: ubuntu-latest")"

	expect_refused "a cap with no line that gives it" "is the matrix cap, and no line of the workflow gives it as cap=<minutes>" \
		"$(printf '%s\n' "  build:" "    runs-on: ubuntu-latest" "    timeout-minutes: \${{ fromJSON(matrix.cap) }}")"

	expect_refused "a script that git has as no executable" "runs ./tools/scripts/lib/seed.sh, which is not an executable file in git (mode 100644)" \
		"$(printf '%s\n' "  build:" "    runs-on: ubuntu-latest" "    steps:" "      - run: ./tools/scripts/lib/seed.sh")"

	for action in .github/actions/*/action.yml; do
		check_executables "$action"
	done

	expect_fuzz_times "a time at the margin" "fuzz"$'\t'"x64-linux"$'\t'"75" ""
	expect_fuzz_times "a time not measured yet" "fuzz"$'\t'"x64-linux"$'\t'"-" ""
	expect_fuzz_times "a time over the margin" "fuzz"$'\t'"x64-linux"$'\t'"76" "fuzz on x64-linux takes 76 of its 100 minutes, over 75%"
	expect_fuzz_times "a lane with no row" "" "fuzz on x64-linux has no row"
	expect_fuzz_times "a row of no lane" "fuzz"$'\t'"x64-linux"$'\t'"9"$'\n'"fuzz"$'\t'"wasm32-wasi"$'\t'"9" "fuzz on wasm32-wasi is no job of the nightly"
	expect_fuzz_times "a lane with two rows" "fuzz"$'\t'"x64-linux"$'\t'"9"$'\n'"fuzz"$'\t'"x64-linux"$'\t'"8" "fuzz on x64-linux has two rows"
	case "$(fuzz_time_problems "fuzz"$'\t'"x64-linux"$'\t'"9" "fuzz"$'\t'"100" "x64-linux")" in
		"its first line is not the header"*) ;;
		*) fail "self-test, a table with no header: not refused" ;;
	esac
	expect_fuzz_times "minutes that are no number" "fuzz"$'\t'"x64-linux"$'\t'"many" "line 2 is not a job, a target and whole minutes or -"
	expect_services_fuzz_times "a job on the services runner with its one row" "fuzz-services"$'\t'"x64-linux"$'\t'"9" ""
	expect_services_fuzz_times "a job on the services runner with no row" "" "fuzz-services on x64-linux has no row"
	expect_services_fuzz_times "a row of another target for a job on the services runner" \
		"fuzz-services"$'\t'"x64-linux"$'\t'"9"$'\n'"fuzz-services"$'\t'"arm64-macos"$'\t'"9" "fuzz-services on arm64-macos is no job of the nightly"

	while IFS= read -r problem; do
		[ -z "$problem" ] || fail "tools/fuzzshards/times.tsv: $problem"
	done <<<"$(fuzz_time_problems "$(tr -d '\r' <tools/fuzzshards/times.tsv)" "$(workflow_lanes .github/workflows/nightly-fuzz.yml)" \
		"$(tools/scripts/targets/matrix.sh list target native roles=nightly-fuzz)" \
		"$(services_fuzz_jobs .github/workflows/nightly-fuzz.yml)" "$(tools/scripts/targets/matrix.sh list target native roles=services)")"

	expect_fuzz_artifact "a bounded step that uploads all it wrote" 90 "failure()" out ""
	expect_fuzz_artifact "an upload of the failures alone" 90 "failure()" out/failures "fuzz: it uploads 'out/failures' and not its FUZZ_OUT whole, 'out'"
	expect_fuzz_artifact "a step bound no lower than the job's" 100 "failure()" out "fuzz: its fuzz step has no timeout-minutes under the job's"
	expect_fuzz_artifact "an upload that a failed step leaves out" 90 "success()" out "fuzz: its upload is not under if: failure()"

	while IFS= read -r problem; do
		[ -z "$problem" ] || fail ".github/workflows/nightly-fuzz.yml: $problem"
	done <<<"$(fuzz_artifact_problems "$(tr -d '\r' <.github/workflows/nightly-fuzz.yml)")"

	ci_lanes="$(workflow_lanes .github/workflows/ci.yml)"
	gate_cap="$(sed -n 's/^ *cap=\([0-9][0-9]*\)[ ]*$/\1/p' .github/workflows/ci.yml)"
	[ -n "$gate_cap" ] && [ "$(printf '%s\n' "$gate_cap" | wc -l)" -eq 1 ] \
		|| fail "ci.yml gives the cap of its gate jobs on one line, cap=<minutes>, in the job lanes: $gate_cap"
	for gate_job in gate-main gate-parts cross-built-lanes; do
		grep -qx "$gate_job"$'\t'"$gate_cap" <<<"$ci_lanes" || fail "the lanes of ci.yml have no '$gate_job' with the cap of $gate_cap minutes that the job lanes gives every gate job: $ci_lanes"
	done
	grep -q "^cross-built-compiler / build"$'\t'"[0-9][0-9]*$" <<<"$ci_lanes" \
		|| fail "the lanes of ci.yml have no 'cross-built-compiler / build', the job of the workflow it calls: $ci_lanes"
	grep -q "^fresh-clone"$'\t'"[0-9][0-9]*$" <<<"$ci_lanes" \
		|| fail "the lanes of ci.yml have no 'fresh-clone', the job that builds a clone with the latest release alone: $ci_lanes"
	grep -qx "verdict"$'\t'"5" <<<"$ci_lanes" || fail "the lanes of ci.yml have no 'verdict' with its 5 minutes: $ci_lanes"
fi

shopt -s nullglob
files=("$workflows"/*.yml "$workflows"/*.yaml)
[ "${#files[@]}" -gt 0 ] || { echo "test-workflows.sh: no workflow in $workflows" >&2; exit 2; }

rerunners=() listed="" run_names="" pins=""
for file in "${files[@]}"; do
	file_facts="$(workflow_facts "$file")"
	name="$(field name <<<"$file_facts")"
	triggers="$(field trigger <<<"$file_facts")"
	jobs="$(field job <<<"$file_facts")"

	while IFS= read -r problem; do
		[ -z "$problem" ] || fail "$file: $problem"
	done <<<"$(field layout <<<"$file_facts")"
	[ -n "$name" ] || fail "$file has no name: at its top level"
	[ -n "$triggers" ] || fail "$file has no event under on:"
	[ -n "$jobs" ] || fail "$file has no job under jobs:"
	pins="$pins$(field uses <<<"$file_facts")"$'\n'
	check_executables "$file"

	while IFS=' ' read -r line overwrites; do
		[ "$overwrites" != no ] || fail "$file:$line: the upload-artifact step has no 'overwrite: true', so a re-run of its job fails on the artifact its first attempt kept"
	done <<<"$(field upload <<<"$file_facts")"

	if grep -qx "$ReRunTrigger" <<<"$triggers"; then
		rerunners+=("$file")
		listed="$(field list <<<"$file_facts")"
		if grep -qx verdict <<<"$jobs"; then
			fail "$file is the workflow_run workflow, which nothing re-runs: it has no job verdict, as its own failure is the red signal"
		fi
	elif [ "$triggers" = "$CalledTrigger" ]; then
		if grep -qx verdict <<<"$jobs"; then
			fail "$file only runs when another workflow calls it, inside that run: it has no job verdict"
		fi
	else
		run_names="$run_names$name"$'\n'
		check_verdict "$file" "$name" "$jobs"
		check_lanes "$file"
	fi
done

if [ "${#rerunners[@]}" -ne 1 ]; then
	fail "exactly one workflow re-runs the others (on: workflow_run), not ${#rerunners[@]}: ${rerunners[*]:-none}"
else
	[ -n "$listed" ] || fail "${rerunners[0]} names no workflow under workflow_run: workflows:"
	while IFS= read -r name; do
		[ -z "$name" ] || grep -qxF "$name" <<<"$(tr ' ' '\n' <<<"$listed")" \
			|| fail "the workflow '$name' is missing from ${rerunners[0]}'s workflow_run list, so its jobs that got no runner are never re-run: add it"
	done <<<"$run_names"
	for name in $listed; do
		grep -qxF "$name" <<<"$run_names" || fail "${rerunners[0]}'s workflow_run list names '$name', which no workflow with runs of its own is called"
	done
fi

while IFS= read -r action; do
	[ -z "$action" ] && continue
	versions="$(awk -v action="$action" '$1 == action { print $2 }' <<<"$pins" | sort -u | paste -sd' ' -)"
	case "$versions" in
		*' '*) fail "$action is pinned at more than one version ($versions): pin every use at the same one" ;;
	esac
done <<<"$(awk 'NF { print $1 }' <<<"$pins" | sort -u)"

if [ "$failures" -gt 0 ]; then
	echo "test-workflows.sh: $failures failures" >&2
	exit 1
fi
echo "test-workflows.sh: ${#files[@]} workflows hold the rule"
