#!/usr/bin/env bash
#
# Holds every workflow of .github/workflows/ to the rule of docs/COMPILER.md, "Continuous integration": each workflow with runs
# of its own is named in the list of the one workflow_run workflow (ci-rerun.yml) and ends in the job `verdict`, the same lines
# everywhere, each lane a run of it can have maps to one job, whose time limit the verdict weighs it against, and every action
# is pinned at one version. A script that a workflow or an action runs by its path (`./<path>.sh`) is executable in git, since a
# runner refuses it otherwise. A workflow that only another calls (workflow_call) has no run of its own and is neither. It reads the
# files through tools/scripts/lib/workflow-facts.sh, the verdict's own reader; a layout it cannot read fails, naming the file. Run
# on the repository's workflows, it also runs itself on workflows that must be refused.
#
# Usage: tools/scripts/test-workflows.sh [<workflows directory>]

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
. tools/scripts/lib/workflow-facts.sh
workflows="${1:-.github/workflows}"

# The one workflow whose verdict job also posts the commit status ci/main-verdict and keeps the issue of a red main.
PublishingWorkflow="ci"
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
		actual="$(printf '%s\n' "$actual" | sed -n "1,$(( $(printf '%s\n' "$expected" | wc -l) ))p")"
	else
		expected="$(verdict_job "$others" report)"
	fi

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
