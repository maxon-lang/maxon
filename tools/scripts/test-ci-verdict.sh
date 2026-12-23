#!/usr/bin/env bash
#
# Tests for tools/scripts/ci-verdict.sh: the verdict of an attempt's jobs, the state it publishes and whether ci-rerun.yml
# re-runs it. GitHub is a stub that answers from fixtures with the script's own jq, so the run asks nothing of the network.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
. tools/scripts/ci-verdict.sh
. tools/scripts/lib/system-temp.sh

fail() {
	echo "test-ci-verdict.sh: FAIL: $*" >&2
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

assert_lacks() {
	local haystack="$1" needle="$2" label="$3"
	case "$haystack" in
		*"$needle"*) fail "$label: expected no '$needle' in '$haystack'" ;;
	esac
}

temp_make dir test-ci-verdict
work="$TempMade"
calls="$work/calls"

# A job as the jobs API gives it: a runner id of 0 and no steps is how GitHub leaves a job its broker never placed. It starts at
# noon and runs <seconds>, ten minutes unless given.
job() {
	local name="$1" status="$2" conclusion="$3" runner="$4" steps="$5" seconds="${6:-600}" list="" i end
	for ((i = 0; i < steps; i++)); do
		list="$list${list:+,}{\"name\":\"step $i\"}"
	done
	end="$(printf '2026-12-11T%02d:%02d:%02dZ' $((12 + seconds / 3600)) $((seconds % 3600 / 60)) $((seconds % 60)))"
	printf '{"name":"%s","status":"%s","conclusion":%s,"runner_id":%s,"steps":[%s],"started_at":"2026-12-11T12:00:00Z","completed_at":"%s"}' \
		"$name" "$status" "$conclusion" "$runner" "$list" "$end"
}

lane() {
	job "$1" completed "\"$2\"" "$3" "$4" "${5:-600}"
}

never_acquired() {
	lane "$1" cancelled 0 0
}

# The verdict job is still running when it classifies its own attempt.
verdict_running() {
	job verdict in_progress null 1000023750 1
}

jobs_file() {
	local path="$work/$1" IFS=,
	shift
	printf '{"total_count":%d,"jobs":[%s]}\n' "$#" "$*" >"$path"
	echo "$path"
}

# An attempt's conclusion is empty while the job `verdict` classifies it from inside.
classified() {
	classify_jobs "${2:-}" <"$1"
}

green="$(jobs_file green.json "$(lane "gate-main (x64-linux)" success 1000023739 6)" "$(lane "gate-main (arm64-macos)" success 1000023559 6)" "$(lane "cross-built-lanes" skipped null 0)" "$(verdict_running)")"
failed="$(jobs_file failed.json "$(lane "gate-main (x64-linux)" failure 1000023739 6)" "$(lane "gate-main (arm64-macos)" success 1000023559 6)" "$(verdict_running)")"
timed_out="$(jobs_file timed-out.json "$(lane "gate-main (x64-linux)" timed_out 1000023739 6)" "$(verdict_running)")"
ran_then_cancelled="$(jobs_file ran-then-cancelled.json "$(lane "gate-main (x64-windows)" cancelled 1000023741 4)" "$(lane "gate-main (x64-linux)" success 1000023739 6)" "$(verdict_running)")"
runner_then_cancelled="$(jobs_file runner-then-cancelled.json "$(lane "gate-main (x64-windows)" cancelled 1000023741 0)" "$(verdict_running)")"
steps_then_cancelled="$(jobs_file steps-then-cancelled.json "$(lane "gate-main (x64-windows)" cancelled 0 2)" "$(verdict_running)")"
# The jobs of run 47948441834's first attempt, where GitHub never placed the arm64 macOS gate's part main, by this ci.yml's job names.
unplaced="$(jobs_file unplaced.json "$(never_acquired "gate-main (arm64-macos)")" "$(lane "gate-parts (x64-windows)" success 1000023740 6)" "$(lane "gate-parts (arm64-macos)" success 1000023745 6)" "$(lane "cross-built-compiler / build" success 1000023736 7)" "$(lane "gate-parts (x64-linux, fuzz)" success 1000023737 5)" "$(lane "gate-main (x64-windows)" success 1000023741 6)" "$(lane "gate-parts (x64-linux, cross)" success 1000023738 5)" "$(lane "gate-main (x64-linux)" success 1000023739 6)" "$(lane "cross-built-lanes" success 1000023744 8)" "$(verdict_running)")"
unplaced_both="$(jobs_file unplaced-both.json "$(never_acquired "gate-main (arm64-macos)")" "$(never_acquired "gate-parts (arm64-macos)")" "$(lane "gate-main (x64-linux)" success 1000023739 6)" "$(verdict_running)")"
unplaced_and_failed="$(jobs_file unplaced-and-failed.json "$(never_acquired "gate-main (arm64-macos)")" "$(lane "gate-main (x64-linux)" failure 1000023739 6)" "$(verdict_running)")"
unplaced_dependency="$(jobs_file unplaced-dependency.json "$(never_acquired "cross-built-compiler")" "$(lane "cross-built-lanes" skipped null 0)" "$(verdict_running)")"
unplaced_verdict_done="$(jobs_file unplaced-verdict-done.json "$(never_acquired "gate-main (arm64-macos)")" "$(lane verdict success 1000023750 3)")"
verdict_unplaced="$(jobs_file verdict-unplaced.json "$(lane "gate-main (x64-linux)" success 1000023739 6)" "$(lane "gate-main (arm64-macos)" success 1000023559 6)" "$(never_acquired verdict)")"
verdict_failed="$(jobs_file verdict-failed.json "$(lane "gate-main (x64-linux)" success 1000023739 6)" "$(lane verdict failure 1000023750 3)")"
no_verdict_job="$(jobs_file no-verdict-job.json "$(lane "gate-main (x64-linux)" success 1000023739 6)" "$(lane "cross-built-lanes" skipped null 0)")"
# The jobs of nightly-fuzz's first attempts of Dec 7, 9 and 10 (runs 47832141700, 48354358054 and 48615218196): GitHub never
# placed `prepare`, both lanes were skipped for it, and the workflow had no job `verdict`.
nightly="$(jobs_file nightly.json "$(never_acquired prepare)" "$(lane "fuzz (arm64-linux)" skipped null 0)" "$(lane "fuzz (arm64-macos)" skipped null 0)")"
unfinished="$(jobs_file unfinished.json "$(job "gate-main (x64-linux)" in_progress null 1000023739 2)" "$(verdict_running)")"
unhandled="$(jobs_file unhandled.json "$(lane "gate-main (x64-linux)" action_required 0 0)" "$(verdict_running)")"
only_verdict="$(jobs_file only-verdict.json "$(verdict_running)")"
# The jobs of run 48441299331's first attempt, which a newer push to main replaced while it waited.
no_job="$(jobs_file no-job.json)"

assert_eq "$(classified "$green")" "green	" "every lane passed or was skipped"
assert_eq "$(classified "$failed")" "red	gate-main (x64-linux)" "a failed lane"
assert_eq "$(classified "$timed_out")" "red	gate-main (x64-linux)" "a lane that timed out"
assert_eq "$(classified "$ran_then_cancelled")" "red	gate-main (x64-windows)" "a lane cancelled after it ran steps"
assert_eq "$(classified "$runner_then_cancelled")" "red	gate-main (x64-windows)" "a lane cancelled after a runner took it"
assert_eq "$(classified "$steps_then_cancelled")" "red	gate-main (x64-windows)" "a lane cancelled with steps and no runner id"
assert_eq "$(classified "$unplaced")" "undecided	gate-main (arm64-macos)" "a lane GitHub never placed"
assert_eq "$(classified "$unplaced_both")" "undecided	gate-main (arm64-macos), gate-parts (arm64-macos)" "two lanes GitHub never placed"
assert_eq "$(classified "$unplaced_and_failed")" "red	gate-main (x64-linux)" "a lane never placed beside a failed one"
assert_eq "$(classified "$unplaced_dependency")" "undecided	cross-built-compiler" "a lane skipped because its dependency was never placed"
assert_eq "$(classified "$unplaced_verdict_done")" "undecided	gate-main (arm64-macos)" "a finished verdict job that passed changes nothing"
assert_eq "$(classified "$verdict_unplaced" failure)" "undecided	verdict" "a completed run whose verdict job was never placed has a gap"
assert_eq "$(classified "$verdict_failed" failure)" "red	verdict" "a finished verdict job that failed is a red lane"
assert_eq "$(classified "$no_verdict_job" success)" "green	" "a run with no verdict job is classified by its lanes"
assert_eq "$(classified "$nightly" failure)" "undecided	prepare" "a nightly whose prepare was never placed"
assert_eq "$(classified "$no_job" cancelled)" "unstarted	" "an attempt cancelled before any job was created"
assert_eq "$(classified "$unplaced" cancelled)" "undecided	gate-main (arm64-macos)" "a cancelled attempt that has jobs is classified by them"

for refused in "$unfinished" "$unhandled" "$only_verdict" "$no_job"; do
	if (classified "$refused") >/dev/null 2>&1; then
		fail "$(basename "$refused") must be refused, not classified"
	fi
done
for conclusion in startup_failure failure success; do
	if (classified "$no_job" "$conclusion") >/dev/null 2>&1; then
		fail "an attempt with no job that concluded $conclusion must be refused, not classified"
	fi
done
if (classified "$only_verdict" cancelled) >/dev/null 2>&1; then
	fail "a cancelled attempt whose only job is the verdict must be refused, not classified"
fi

assert_eq "$(decide green 1 yes no)" success "green"
assert_eq "$(decide red 1 yes no)" failure "red"
assert_eq "$(decide red 4 no yes)" failure "red, whatever the bound"
assert_eq "$(decide undecided 1 yes no)" pending "undecided at the first attempt"
assert_eq "$(decide undecided 3 yes no)" pending "undecided at the third attempt"
assert_eq "$(decide undecided 4 yes no)" error "undecided at the fourth attempt"
assert_eq "$(decide undecided 1 yes yes)" error "undecided with a newer run"
assert_eq "$(decide undecided 1 no no)" error "undecided where no re-run comes"
assert_eq "$(decide unstarted 1 yes no)" error "unstarted, whatever the bound"
for refused in "amber 1 yes no" "green x yes no" "green 1 maybe no" "green 1 yes maybe"; do
	# shellcheck disable=SC2086
	if (decide $refused) >/dev/null 2>&1; then
		fail "decide $refused must be refused"
	fi
done

assert_eq "$(rerun_eligible true)" yes "a run of this repository's commits"
assert_eq "$(rerun_eligible false)" no "a fork's run"
if (rerun_eligible maybe) >/dev/null 2>&1; then
	fail "rerun_eligible maybe must be refused"
fi

# GitHub, from fixtures, first on PATH so that ci-green.sh's calls reach it too: a GET and an issue's view answer with their
# fixture through the caller's jq, a POST and an issue's opening or comment are recorded. The stub runs jq with -b, as every script does.
mkdir -p "$work/bin"
# shellcheck disable=SC2016
printf '%s\n' '#!/usr/bin/env bash
set -euo pipefail
endpoint="" expression="" method=GET fields="" pages=first
case "$1 ${2:-}" in
	"issue view") endpoint="issue view"; shift 3 ;;
	"issue create"|"issue comment") printf "%s\n" "$*" >>"$STUB_CALLS"; exit 0 ;;
	"api "*) shift ;;
	*) echo "unexpected gh $*" >&2; exit 3 ;;
esac
while [ $# -gt 0 ]; do
	case "$1" in
		-X) method="$2"; shift 2 ;;
		--jq) expression="$2"; shift 2 ;;
		-f|-F) fields="$fields $2"; shift 2 ;;
		-R|--json) shift 2 ;;
		--paginate) pages=all; shift ;;
		--silent) shift ;;
		*) endpoint="$1"; shift ;;
	esac
done
if [ "$method" = POST ]; then
	echo "POST $endpoint$fields" >>"$STUB_CALLS"
	exit 0
fi
case "$endpoint" in
	repos/o/r/actions/runs/7) fixture="$STUB_DIR/run.json" ;;
	repos/o/r/actions/runs/7/attempts/*/jobs\?per_page=100) fixture="$STUB_JOBS" ;;
	repos/o/r/actions/runs/7/attempts/*) fixture="$STUB_DIR/attempt.json" ;;
	repos/o/r/actions/workflows/99/runs) fixture="$STUB_DIR/runs.json" ;;
	repos/o/r/actions/workflows/ci.yml/runs\?head_sha=abc123\&per_page=100) fixture="$STUB_DIR/commit-runs.json" ;;
	repos/o/r/commits/abc123/status\?per_page=100) fixture="$STUB_DIR/status.json" ;;
	repos/o/r/compare/c1...abc123) fixture="$STUB_DIR/compare.json" ;;
	graphql) fixture="$STUB_DIR/history.json" ;;
	"issue view") fixture="$STUB_DIR/issue.json" ;;
	repos/o/r/issues\?state=open\&sort=created\&direction=asc\&per_page=100)
		fixture="$STUB_DIR/issues.json"
		if [ "$pages" = first ]; then head -n 1 "$fixture" >"$STUB_DIR/page.json"; fixture="$STUB_DIR/page.json"; fi ;;
	*) echo "no fixture for GET $endpoint" >&2; exit 3 ;;
esac
if [ -n "$expression" ]; then
	jq -b -r "$expression" "$fixture"
else
	cat "$fixture"
fi' >"$work/bin/gh"
chmod +x "$work/bin/gh"
export PATH="$work/bin:$PATH" STUB_DIR="$work" STUB_CALLS="$calls"

# The run's workflow file is ci.yml unless given, which report reads under the current directory, the repository's root.
stage_run() {
	local event="$1" branch="$2" latest="$3" head_repository="$4" newer="$5" status="${6:-in_progress}" path="${7:-.github/workflows/ci.yml}"
	printf '{"event":"%s","head_branch":"%s","status":"%s","run_number":12,"run_attempt":%s,"workflow_id":99,"head_sha":"abc123","html_url":"https://github.com/o/r/actions/runs/7","head_repository":{"full_name":"%s"},"repository":{"full_name":"o/r"},"path":"%s"}\n' \
		"$event" "$branch" "$status" "$latest" "$head_repository" "$path" >"$work/run.json"
	stage_attempt null
	if [ "$newer" = yes ]; then
		printf '{"workflow_runs":[{"run_number":13},{"run_number":12},{"run_number":11}]}\n' >"$work/runs.json"
	else
		printf '{"workflow_runs":[{"run_number":12},{"run_number":11}]}\n' >"$work/runs.json"
	fi
	: >"$calls"
}

# The conclusion of the attempt asked about, as JSON: null while it runs.
stage_attempt() {
	printf '{"conclusion":%s}\n' "$1" >"$work/attempt.json"
}

expect_state() {
	local attempt="$1" want="$2" label="$3"
	attempt_state o/r 7 "$attempt"
	assert_eq "$State" "$want" "$label"
}

export STUB_JOBS="$unplaced"
stage_run push main 1 o/r no
expect_state 1 pending "never placed, first attempt, nothing newer"
assert_eq "$Description" "undecided: gate-main (arm64-macos) got no runner; re-run 1 of 3 is due" "the description of a pending attempt"
assert_eq "$Sha" "abc123" "the run's commit"
stage_run push main 3 o/r no
expect_state 3 pending "never placed, third attempt"
stage_run push main 4 o/r no
expect_state 4 error "never placed, fourth attempt"
assert_eq "$Description" "undecided: gate-main (arm64-macos) got no runner after 3 re-runs; re-run the failed jobs" "the description of an attempt past the bound"
stage_run push main 1 o/r yes
expect_state 1 error "never placed, a newer run on the branch"
assert_eq "$Description" "undecided: gate-main (arm64-macos) got no runner; a newer run or attempt decides, so no re-run follows" "the description of a superseded attempt"
stage_run push main 2 o/r no
expect_state 1 error "never placed, a newer attempt of the run"
stage_run push release/0.3.0 1 o/r no
expect_state 1 pending "never placed on a release branch"
stage_run push cloud/x 1 o/r no
expect_state 1 pending "never placed in a push to a cloud branch"
stage_run schedule main 1 o/r no
expect_state 1 pending "never placed in a scheduled run"
stage_run workflow_dispatch main 1 o/r no
expect_state 1 pending "never placed in a dispatched run"
stage_run release v0.3.0 1 o/r no
expect_state 1 pending "never placed in a release's run"
stage_run pull_request cloud/x 1 o/r no
expect_state 1 pending "never placed in a pull request from a branch of this repository"
stage_run pull_request patch-1 1 fork/r no
expect_state 1 error "never placed in a fork's pull request"
assert_eq "$Description" "undecided: gate-main (arm64-macos) got no runner; a fork's run is not re-run: re-run the failed jobs" "the description of a fork's undecided attempt"
stage_run push main 1 fork/r no
expect_state 1 error "never placed in another repository's push"

export STUB_JOBS="$nightly"
stage_run schedule main 1 o/r no completed
stage_attempt '"failure"'
expect_state 1 pending "a nightly whose prepare was never placed, first attempt"
assert_eq "$Description" "undecided: prepare got no runner; re-run 1 of 3 is due" "the description of the nightly's first attempt"
stage_run schedule main 3 o/r no completed
stage_attempt '"failure"'
expect_state 3 pending "the nightly's third attempt"
stage_run schedule main 4 o/r no completed
stage_attempt '"failure"'
expect_state 4 error "the nightly's fourth attempt"
stage_run schedule main 1 o/r yes completed
stage_attempt '"failure"'
expect_state 1 error "a nightly that a newer night supersedes"
rerun o/r 7 1 >/dev/null
assert_eq "$(cat "$calls")" "" "a superseded nightly is not re-run"
stage_run schedule main 1 o/r no completed
stage_attempt '"failure"'
rerun o/r 7 1 >/dev/null
assert_eq "$(cat "$calls")" "POST repos/o/r/actions/runs/7/rerun-failed-jobs" "a nightly whose prepare was never placed is re-run"

export STUB_JOBS="$unplaced_and_failed"
stage_run push main 1 o/r no
expect_state 1 failure "never placed beside a failure"
assert_eq "$Description" "red: gate-main (x64-linux)" "the description of a red attempt"
export STUB_JOBS="$green"
stage_run push main 1 o/r no
expect_state 1 success "green"
assert_eq "$Description" "green" "the description of a green attempt"

outputs="$work/outputs"

# The verdict's annotation is the first line report writes; the margins follow it.
first_line() {
	printf '%s\n' "${1%%$'\n'*}"
}

# The annotation `report` writes and the step output it leaves; every lane of ci.yml's maps to its job.
expect_report() {
	local attempt="$1" want="$2" state="$3" label="$4" output
	: >"$outputs"
	output="$(GITHUB_OUTPUT="$outputs" bash tools/scripts/ci-verdict.sh report o/r 7 "$attempt")"
	assert_eq "$(first_line "$output")" "$want" "$label"
	assert_contains "$output" "| gate-main (x64-linux) | 10m 0s | 40m | 25% |" "$label: the margins"
	assert_lacks "$output" "title=Lane" "$label: the margins"
	assert_eq "$(cat "$outputs")" "state=$state" "$label: the step output"
	assert_eq "$(cat "$calls")" "" "$label: report posts nothing"
}

export STUB_JOBS="$unplaced_and_failed"
stage_run push main 1 o/r no
expect_report 1 "::error title=Red::red: gate-main (x64-linux)" failure "report of a red attempt"
export STUB_JOBS="$unplaced"
stage_run push main 1 o/r no
expect_report 1 "::warning title=Never placed::undecided: gate-main (arm64-macos) got no runner; re-run 1 of 3 is due" pending "report of an attempt whose re-run is due"
stage_run push main 4 o/r no
expect_report 4 "::error title=Never placed::undecided: gate-main (arm64-macos) got no runner after 3 re-runs; re-run the failed jobs" error "report of an attempt past the bound"
export STUB_JOBS="$green"
stage_run push main 1 o/r no
expect_report 1 "::notice title=Green::green" success "report of a green attempt"
stage_run push main 1 o/r no
assert_eq "$(first_line "$(env -u GITHUB_OUTPUT bash tools/scripts/ci-verdict.sh report o/r 7 1)")" "::notice title=Green::green" "report outside Actions"

export STUB_JOBS="$unplaced"
stage_run push main 1 o/r no
: >"$outputs"
assert_eq "$(first_line "$(GITHUB_OUTPUT="$outputs" bash tools/scripts/ci-verdict.sh publish o/r 7 1 2>/dev/null)")" "::warning title=Never placed::undecided: gate-main (arm64-macos) got no runner; re-run 1 of 3 is due" "publish reports"
assert_eq "$(cat "$outputs")" "state=pending" "publish leaves the step output"
assert_eq "$(cat "$calls")" "POST repos/o/r/statuses/abc123 state=pending context=ci/main-verdict target_url=https://github.com/o/r/actions/runs/7 description=undecided: gate-main (arm64-macos) got no runner; re-run 1 of 3 is due" "publish posts the status"
stage_run pull_request cloud/x 1 o/r no
assert_eq "$(first_line "$(publish o/r 7 1 2>/dev/null)")" "::warning title=Never placed::undecided: gate-main (arm64-macos) got no runner; re-run 1 of 3 is due" "publish reports a pull request's run"
assert_eq "$(cat "$calls")" "" "publish posts no status for a pull request's run"

stage_run push main 1 o/r no
rerun o/r 7 1 >/dev/null
assert_eq "$(cat "$calls")" "POST repos/o/r/actions/runs/7/rerun-failed-jobs" "a pending attempt is re-run"
stage_run push main 4 o/r no
rerun o/r 7 4 >/dev/null
assert_eq "$(cat "$calls")" "" "the fourth attempt is not re-run"
stage_run push main 1 o/r yes
rerun o/r 7 1 >/dev/null
assert_eq "$(cat "$calls")" "" "an attempt with a newer run is not re-run"
export STUB_JOBS="$unplaced_and_failed"
stage_run push main 1 o/r no
rerun o/r 7 1 >/dev/null
assert_eq "$(cat "$calls")" "" "a red attempt is not re-run"

export STUB_JOBS="$no_job"
stage_run push main 1 o/r yes completed
stage_attempt '"cancelled"'
expect_state 1 error "an attempt a newer push replaced before any job ran"
assert_eq "$Description" "no verdict: cancelled before any job ran (a newer run replaced it, or it was cancelled by hand)" "the description of an unstarted attempt"
rerun o/r 7 1 >/dev/null
assert_eq "$(cat "$calls")" "" "an unstarted attempt is not re-run"
stage_run push main 1 o/r no completed
stage_attempt '"cancelled"'
expect_state 1 error "an attempt cancelled by hand before any job ran"
stage_attempt '"startup_failure"'
if (attempt_state o/r 7 1) >/dev/null 2>&1; then
	fail "an attempt with no job that did not start must be refused, not given a state"
fi

stage_status() {
	if [ -z "$1" ]; then
		printf '{"statuses":[{"context":"other","state":"success","target_url":"x"}]}\n' >"$work/status.json"
	else
		printf '{"statuses":[{"context":"other","state":"failure","target_url":"x"},{"context":"ci/main-verdict","state":"%s","target_url":"https://github.com/o/r/actions/runs/7"}]}\n' "$1" >"$work/status.json"
	fi
}

stage_commit_runs() {
	printf '{"workflow_runs":[%s]}\n' "$1" >"$work/commit-runs.json"
}

# ci-green.sh with no time to wait: one look, then its answer.
green_says() {
	local rc=0 out
	out="$(CI_GREEN_TIMEOUT_MINUTES=0 CI_GREEN_POLL_SECONDS=0 bash tools/scripts/ci-green.sh abc123 o/r 2>&1)" || rc=$?
	printf '%s %s' "$rc" "$out"
}

stage_commit_runs '{"event":"push","status":"completed","html_url":"u"}'
export STUB_JOBS="$unplaced"
stage_run push main 1 o/r no completed
stage_status success
assert_contains "$(green_says)" "0 CI is green for abc123" "ci-green.sh on a green verdict"
stage_status failure
assert_contains "$(green_says)" "1 ::error title=CI was not green" "ci-green.sh on a red verdict"
stage_status error
assert_contains "$(green_says)" "1 ::error title=CI is undecided" "ci-green.sh fails at once on a final undecided verdict"
stage_status pending
assert_contains "$(green_says)" "re-run of the lanes that got no runner is due" "ci-green.sh waits on a pending verdict whose re-run is due"
assert_contains "$(green_says)" "title=CI did not decide" "ci-green.sh gives up on a pending verdict at its timeout"
stage_run push main 1 o/r yes completed
assert_contains "$(green_says)" "1 ::error title=CI is undecided" "ci-green.sh fails at once on a pending verdict a newer run made final"
stage_run push main 1 o/r yes in_progress
assert_contains "$(green_says)" "re-run of the lanes that got no runner is due" "ci-green.sh waits on a pending verdict while its run goes on"
export STUB_JOBS="$no_job"
stage_run push main 2 o/r no completed
stage_attempt '"cancelled"'
assert_contains "$(green_says)" "1 ::error title=CI is undecided" "ci-green.sh fails at once on a pending verdict whose re-run was cancelled before it started"
export STUB_JOBS="$unplaced"
stage_status ""
stage_commit_runs ""
assert_contains "$(green_says)" "no ci.yml run for abc123 yet" "ci-green.sh before any run"
stage_commit_runs '{"event":"pull_request","status":"completed","html_url":"p"},{"event":"push","status":"in_progress","html_url":"u"}'
assert_contains "$(green_says)" "waiting for CI on abc123: u is not finished" "ci-green.sh while a run goes on"
stage_commit_runs '{"event":"pull_request","status":"completed","html_url":"p"}'
assert_contains "$(green_says)" "no ci.yml run for abc123 yet" "ci-green.sh passes over a pull request's run"
stage_commit_runs '{"event":"push","status":"completed","html_url":"u"}'
assert_contains "$(green_says)" "1 ::error title=No CI verdict" "ci-green.sh on finished runs that published no verdict"

history="c5 NONE
c4 ERROR
c3 PENDING
c2 FAILURE
c1 SUCCESS"
assert_eq "$(first_decided_before <<<"$history")" "c2 failure" "the newest decided commit before the first"
assert_eq "$(first_decided_before <<<"c2 SUCCESS
c1 FAILURE")" "c1 failure" "the commit itself is not its own base"
assert_eq "$(first_decided_before <<<"c5 NONE
c4 ERROR")" "" "no decided commit"
assert_eq "$(decided_before_commit c4 <<<"$history")" 0 "only undecided commits after c4"
assert_eq "$(decided_before_commit c1 <<<"$history")" 1 "one decided commit after c1"
assert_eq "$(decided_before_commit c0 <<<"$history")" 2 "a commit older than the history"

printf '{"data":{"repository":{"object":{"history":{"nodes":[%s]}}}}}\n' \
	'{"oid":"abc123","status":null},{"oid":"c2","status":{"context":{"state":"PENDING"}}},{"oid":"c1","status":{"context":{"state":"SUCCESS"}}}' \
	>"$work/history.json"
printf '%s\n' '{"commits":[{"sha":"c2c2c2c2c2c2c2","commit":{"message":"The second\n\nIts body"}},{"sha":"abc123abc123abc123","commit":{"message":"The third"}}]}' \
	>"$work/compare.json"
assert_eq "$(covered_commits o/r abc123)" "- \`abc123abc1\` The third
- \`c2c2c2c2c2\` The second" "the commits since the last decided one, newest first"
printf '{"data":{"repository":{"object":{"history":{"nodes":[%s]}}}}}\n' '{"oid":"abc123","status":null},{"oid":"c2","status":null}' \
	>"$work/history.json"
assert_eq "$(covered_commits o/r abc123)" "- \`abc123\`" "no decided commit before: the run covers its own"
assert_eq "$(bash tools/scripts/ci-verdict.sh covered o/r abc123)" "- \`abc123\`" "covered by the command line, as ci.yml's steps ask"

near_title="A CI lane is near its time limit"
# One line is one page of GitHub's answer.
printf '[%s]\n' "{\"number\":1,\"title\":\"CI is red on main\",\"user\":{\"type\":\"Bot\"}},{\"number\":2,\"title\":\"$near_title\",\"user\":{\"type\":\"User\"}}" \
	"{\"number\":3,\"title\":\"$near_title\",\"user\":{\"type\":\"Bot\"}},{\"number\":5,\"title\":\"$near_title\",\"user\":{\"type\":\"Bot\"}}" >"$work/issues.json"
assert_eq "$(open_issue o/r "$near_title")" 3 "the oldest open issue an app opened with the title, on the second page"
assert_eq "$(bash tools/scripts/ci-verdict.sh open-issue o/r "CI is red on main")" 1 "the issue of a red main, beside one of another title"
printf '[%s]\n' "{\"number\":2,\"title\":\"$near_title\",\"user\":{\"type\":\"User\"}},{\"number\":4,\"title\":\"$near_title\",\"user\":{\"type\":\"Bot\"},\"pull_request\":{}}" >"$work/issues.json"
assert_eq "$(open_issue o/r "$near_title")" "" "no open issue an app opened with the title"

near_lanes="- \`fuzz (arm64-macos, macos-15)\`: 104m 58s of its 120m limit (87%)
- \`fuzz (x64-linux, ubuntu-latest)\`: 91m 0s of its 120m limit (75%)
- \`fuzz-waits (arm64-macos, macos-15)\`: 150m 0s of its 180m limit (83%)"
printf '[%s]\n' '{"number":8,"title":"The job fuzz-waits of nightly-fuzz is near its time limit","user":{"type":"Bot"}}' >"$work/issues.json"
printf '%s\n' '{"body":"The run at c1 has lanes of this job near their time limit: https://earlier","comments":[]}' >"$work/issue.json"
: >"$calls"
NEAR_LIMIT="$near_lanes" bash tools/scripts/ci-verdict.sh near-limit-issues o/r nightly-fuzz abc123 https://run
assert_eq "$(cat "$calls")" "issue create -R o/r --title The job fuzz of nightly-fuzz is near its time limit --body The run at abc123 has lanes of this job near their time limit: https://run

- \`fuzz (arm64-macos, macos-15)\`: 104m 58s of its 120m limit (87%)
- \`fuzz (x64-linux, ubuntu-latest)\`: 91m 0s of its 120m limit (75%)
issue comment 8 -R o/r --body Near its limit again at abc123: https://run

- \`fuzz-waits (arm64-macos, macos-15)\`: 150m 0s of its 180m limit (83%)" "one issue a job: opened with all the job's lanes, and an open one commented on"
waits_lane="- \`fuzz-waits (arm64-macos, macos-15)\`: 150m 0s of its 180m limit (83%)"
jq -n --arg said "Near its limit again at abc123: https://run"$'\n\n'"$waits_lane" '{body: "opened", comments: [{body: $said}]}' >"$work/issue.json"
: >"$calls"
NEAR_LIMIT="$waits_lane" bash tools/scripts/ci-verdict.sh near-limit-issues o/r nightly-fuzz abc123 https://run >/dev/null
assert_eq "$(cat "$calls")" "" "a re-run of a night adds no second comment of the same lanes"
: >"$calls"
if NEAR_LIMIT="$waits_lane"$'\n'"- no lane" bash tools/scripts/ci-verdict.sh near-limit-issues o/r nightly-fuzz abc123 https://run 2>/dev/null; then
	fail "a NEAR_LIMIT with a line that is no lane must be refused"
fi
assert_eq "$(cat "$calls")" "" "a refused NEAR_LIMIT opens nothing"

# The margins: a workflow of lanes with and without a limit, a matrix and a called workflow, read under the directory report
# runs in, as a job verdict reads its checkout.
flows="$work/margins/.github/workflows"
mkdir -p "$flows"
printf '%s\n' "name: lanes" "" "on:" "  push:" "" "jobs:" \
	"  under:" "    runs-on: ubuntu-latest" "    timeout-minutes: 40" \
	"  over:" "    runs-on: ubuntu-latest" "    timeout-minutes: 20" \
	"  edge:" "    runs-on: ubuntu-latest" "    timeout-minutes: \"20\"" \
	"  unlimited:" "    runs-on: ubuntu-latest" \
	"  install:" "    name: Install" "    strategy:" "      matrix:" "        os: [a, b]" "    runs-on: ubuntu-latest" "    timeout-minutes: 10" \
	"  compiler:" "    uses: ./.github/workflows/called.yml" \
	"  later:" "    runs-on: ubuntu-latest" >"$flows/lanes.yml"
printf '%s\n' "name: called" "" "on:" "  workflow_call:" "" "jobs:" "  build:" "    runs-on: ubuntu-latest" "    timeout-minutes: 15" \
	>"$flows/called.yml"

margins_jobs="$(jobs_file margins.json "$(lane under success 1000023801 3 600)" "$(lane over success 1000023802 3 960)" "$(lane edge success 1000023803 3 900)" "$(lane unlimited success 1000023804 3 5400)" "$(lane "Install (a, x)" success 1000023805 3 540)" "$(never_acquired "Install (b, y)")" "$(lane "compiler / build" success 1000023806 3 360)" "$(lane later skipped null 0)" "$(verdict_running)")"
near_green="$(jobs_file near-green.json "$(lane under success 1000023801 3 600)" "$(lane over success 1000023802 3 960)" "$(verdict_running)")"
stray="$(jobs_file stray.json "$(lane under success 1000023801 3 600)" "$(lane stray success 1000023809 3 600)" "$(verdict_running)")"
table_head="## Time against the limit

| Lane | Time | Limit | Share |
| --- | --- | --- | --- |"
over_warning="::warning title=Near its time limit::over took 16m 0s of its 20m limit (80%), over the 75% margin"
summary="$work/summary"

# report run from the margins' directory, as the job verdict runs it from its checkout, with GITHUB_STEP_SUMMARY.
report_in_checkout() {
	: >"$outputs"
	: >"$summary"
	(cd "$work/margins" && GITHUB_OUTPUT="$outputs" GITHUB_STEP_SUMMARY="$summary" bash "$repo_root/tools/scripts/ci-verdict.sh" "${1:-report}" o/r 7 1)
}

export STUB_JOBS="$margins_jobs"
stage_run push main 1 o/r no in_progress .github/workflows/lanes.yml
assert_eq "$(report_in_checkout)" "::warning title=Never placed::undecided: Install (b, y) got no runner; re-run 1 of 3 is due
$table_head
| under | 10m 0s | 40m | 25% |
| over | 16m 0s | 20m | 80% |
| edge | 15m 0s | 20m | 75% |
| unlimited | 90m 0s | 360m | 25% |
| Install (a, x) | 9m 0s | 10m | 90% |
| compiler / build | 6m 0s | 15m | 40% |
$over_warning
::warning title=Near its time limit::Install (a, x) took 9m 0s of its 10m limit (90%), over the 75% margin" \
	"the margins: under, over and at the threshold, no limit (360), a matrix lane and a called workflow's; the lanes with no runner are not weighed"
assert_eq "$(cat "$summary")" "$table_head
| under | 10m 0s | 40m | 25% |
| over | 16m 0s | 20m | 80% |
| edge | 15m 0s | 20m | 75% |
| unlimited | 90m 0s | 360m | 25% |
| Install (a, x) | 9m 0s | 10m | 90% |
| compiler / build | 6m 0s | 15m | 40% |" "the margins in the job's summary"
assert_eq "$(cat "$outputs")" "state=pending
near-limit<<NEAR_LIMIT_END
- \`over\`: 16m 0s of its 20m limit (80%)
- \`Install (a, x)\`: 9m 0s of its 10m limit (90%)
NEAR_LIMIT_END" "the lanes near their limits as the step output"

export STUB_JOBS="$near_green"
assert_eq "$(classified "$near_green")" "green	" "a lane near its limit is classified as any other"
stage_run push main 1 o/r no in_progress .github/workflows/lanes.yml
assert_eq "$(report_in_checkout)" "::notice title=Green::green
$table_head
| under | 10m 0s | 40m | 25% |
| over | 16m 0s | 20m | 80% |
$over_warning" "a lane near its limit leaves the verdict green"
assert_eq "$(cat "$outputs")" "state=success
near-limit<<NEAR_LIMIT_END
- \`over\`: 16m 0s of its 20m limit (80%)
NEAR_LIMIT_END" "the step output of a green attempt with a lane near its limit"

export STUB_JOBS="$stray"
stage_run push main 1 o/r no in_progress .github/workflows/lanes.yml
assert_eq "$(report_in_checkout 2>/dev/null)" "::notice title=Green::green
$table_head
| under | 10m 0s | 40m | 25% |
::error title=Lane not weighed::the lane \"stray\" matches no single job of .github/workflows/lanes.yml, so its time is not weighed against a limit" \
	"a lane that matches no job is named, and the verdict stays green"
assert_eq "$(cat "$outputs")" "state=success" "a lane that matches no job leaves only the state"

stage_run push main 1 o/r no in_progress .github/workflows/gone.yml
assert_eq "$(report_in_checkout publish 2>/dev/null)" "::notice title=Green::green
::error title=Lanes not weighed::the jobs of the workflow .github/workflows/gone.yml could not be read, so no lane is weighed against its limit" \
	"a workflow file the checkout lacks weighs no lane, and the verdict stays green"
assert_eq "$(cat "$calls")" "POST repos/o/r/statuses/abc123 state=success context=ci/main-verdict target_url=https://github.com/o/r/actions/runs/7 description=green" \
	"publish posts the status whatever the margins meet"

echo "test-ci-verdict.sh: all cases passed"
