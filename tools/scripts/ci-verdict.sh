#!/usr/bin/env bash
#
# The verdict of an attempt of any workflow's run, read from its jobs, and whether the bounded re-run of the jobs that never got
# a runner is due. Every workflow's job `verdict` reports it (`report`; ci.yml's publishes it as the commit status ci/main-verdict
# too, `publish`) and ci-rerun.yml re-runs by it (`rerun`): one decision, so a verdict that says a re-run is coming and the
# workflow that makes it never disagree. docs/COMPILER.md, "Continuous integration".
#
# Usage:
#   ci-verdict.sh classify <jobs.json> <conclusion>        green, red, undecided or unstarted, a tab, and the lanes that decide
#                                                          it; <conclusion> is the attempt's, empty while it runs
#   ci-verdict.sh decide <verdict> <attempt> <eligible> <superseded>
#                                                          the state of the status: success, failure, pending or error
#   ci-verdict.sh state <owner/repo> <run id> <attempt>    that attempt's state, a tab, and its description
#   ci-verdict.sh report <owner/repo> <run id> <attempt>   the state as one workflow annotation, and as the step output `state`
#                                                          when GITHUB_OUTPUT is set; then each lane's time against its limit
#                                                          (margins); exits 0 whatever the verdict
#   ci-verdict.sh publish <owner/repo> <run id> <attempt>  report, which also posts the state as ci/main-verdict on the run's
#                                                          commit before the margins, but for a pull request's run, which tests
#                                                          a merge, not the commit
#   ci-verdict.sh rerun <owner/repo> <run id> <attempt>    re-runs the attempt's failed jobs when its state is pending
#   ci-verdict.sh status <owner/repo> <commit>             the commit's ci/main-verdict as "<state> <url>", or nothing
#   ci-verdict.sh last-decided <owner/repo> <commit>       the newest commit before <commit> whose verdict is decided, as "<sha> <state>"
#   ci-verdict.sh decided-after <owner/repo> <commit>      how many of main's commits after <commit> have a decided verdict
#   ci-verdict.sh covered <owner/repo> <commit>            the commits from the last decided one to <commit>, newest first, as a
#                                                          Markdown list
#   ci-verdict.sh open-issue <owner/repo> <title>          the oldest open issue an app opened with the title, or nothing
#
# Every <owner/repo> may be gh's `{owner}/{repo}` but last-decided's, decided-after's, covered's and open-issue's. GH_TOKEN
# needs `actions: read` (`actions: write` for rerun) and `statuses: write` for publish. report and publish read the run's workflow
# file, and each one it calls, at its path under the current directory: the job `verdict` checks them out.

set -euo pipefail

VerdictContext="ci/main-verdict"
# The job of every workflow that runs `report`. While it runs it classifies its own attempt and is no lane; once it has ended
# it is a lane like any other, so that a run whose verdict job never got a runner is undecided, not green.
VerdictJob="verdict"
# Three re-runs after the first attempt, and then an undecided verdict is final, so that no reader waits on it forever.
MaxAttempts=4
DescriptionLimit=140
HistoryDepth=100
# A lane over this share of its limit is near it. Runner speed is no property of the program, so it warns and never changes the
# verdict.
MarginPercent=75
NearLimitOutput="near-limit"
NearLimitDelimiter="NEAR_LIMIT_END"
SecondsPerMinute=60

# A job with no runner and no step never ran on one: GitHub skipped it, or its broker never placed it.
JobDefinitions='def runnerless: (.runner_id // 0) == 0 and ((.steps // []) | length) == 0;'

die() {
	echo "ci-verdict.sh: $*" >&2
	exit 2
}

need_number() {
	case "$1" in
		''|*[!0-9]*) die "$2 must be a number, not '$1'" ;;
	esac
}

# A job that is cancelled with no runner and no step was never acquired: GitHub's hosted-runner broker gave up on it.
# A job cancelled after a runner took it ran out of time or was stopped by hand, which is red.
# An attempt cancelled before GitHub created any job, the job `verdict` included, ran nothing: its concurrency group replaced
# it while it waited, or it was cancelled by hand. It is unstarted; any other attempt with no lane is refused.
classify_jobs() {
	local conclusion="$1"
	jq -b -r --arg verdict "$VerdictJob" --arg conclusion "$conclusion" "$JobDefinitions"'
		def never_acquired: .conclusion == "cancelled" and runnerless;
		[.jobs[] | select(.name != $verdict or .status == "completed")] as $lanes
		| ($lanes | map(select(.status != "completed")) | map(.name)) as $open
		| ($lanes | map(select(.status == "completed" and (.conclusion | IN("success", "skipped", "neutral", "failure", "timed_out", "cancelled") | not))) | map("\(.name) (\(.conclusion))")) as $unhandled
		| if (.jobs | length) == 0 and $conclusion == "cancelled" then "unstarted\t"
		elif ($lanes | length) == 0 then error("the attempt has no lane (its conclusion: \(if $conclusion == "" then "none yet" else $conclusion end))")
		elif ($open | length) > 0 then error("lanes not finished: \($open | join(", "))")
		elif ($unhandled | length) > 0 then error("conclusions no verdict is defined for: \($unhandled | join(", "))")
		else
			($lanes | map(select(.conclusion == "failure" or .conclusion == "timed_out" or (.conclusion == "cancelled" and (never_acquired | not)))) | map(.name)) as $red
			| ($lanes | map(select(never_acquired)) | map(.name)) as $gaps
			| if ($red | length) > 0 then "red\t\($red | join(", "))"
			elif ($gaps | length) > 0 then "undecided\t\($gaps | join(", "))"
			else "green\t"
			end
		end'
}

# An undecided attempt is pending while ci-rerun.yml will still re-run it, and final (error) once it will not: a reader waits
# on pending and never on error, so the two must follow the rule ci-rerun.yml re-runs by. An unstarted attempt has nothing to
# re-run and is final at once: the run that replaced it decides.
decide() {
	local verdict="$1" attempt="$2" eligible="$3" superseded="$4"
	need_number "$attempt" "the attempt"
	case "$eligible" in yes|no) ;; *) die "eligible must be yes or no, not '$eligible'" ;; esac
	case "$superseded" in yes|no) ;; *) die "superseded must be yes or no, not '$superseded'" ;; esac

	case "$verdict" in
		green) echo success ;;
		red) echo failure ;;
		unstarted) echo error ;;
		undecided)
			if [ "$eligible" = yes ] && [ "$attempt" -lt "$MaxAttempts" ] && [ "$superseded" = no ]; then
				echo pending
			else
				echo error
			fi ;;
		*) die "no state for the verdict '$verdict'" ;;
	esac
}

# Whatever the event, a run of this repository's own commits gets the bounded re-run and a fork's never does: ci-rerun.yml's job
# runs by the same test.
rerun_eligible() {
	local same_repository="$1"
	case "$same_repository" in
		true) echo yes ;;
		false) echo no ;;
		*) die "same repository must be true or false, not '$same_repository'" ;;
	esac
}

# Sets Description, the commit status's text, and Level and Title, its workflow annotation's. A final undecided attempt names
# why no re-run follows, as each reason has its own fix.
describe() {
	local verdict="$1" state="$2" lanes="$3" attempt="$4" eligible="$5" superseded="$6" text
	case "$verdict/$state" in
		green/success)
			Level=notice Title="Green" text="green" ;;
		red/failure)
			Level=error Title="Red" text="red: $lanes" ;;
		undecided/pending)
			Level=warning Title="Never placed" text="undecided: $lanes got no runner; re-run $attempt of $((MaxAttempts - 1)) is due" ;;
		undecided/error)
			Level=error Title="Never placed"
			if [ "$superseded" = yes ]; then
				text="undecided: $lanes got no runner; a newer run or attempt decides, so no re-run follows"
			elif [ "$eligible" = no ]; then
				text="undecided: $lanes got no runner; a fork's run is not re-run: re-run the failed jobs"
			else
				text="undecided: $lanes got no runner after $((MaxAttempts - 1)) re-runs; re-run the failed jobs"
			fi ;;
		unstarted/error)
			Level=notice Title="No verdict" text="no verdict: cancelled before any job ran (a newer run replaced it, or it was cancelled by hand)" ;;
		*) die "no description for the verdict '$verdict' in the state '$state'" ;;
	esac
	Description="${text:0:$DescriptionLimit}"
}

# Sets State, Description, Level, Title, Event, Sha, RunUrl, WorkflowFile and Jobs for the attempt. A newer run on the run's
# branch would be displaced by a re-run, which joins the branch's concurrency group, and a newer attempt has already re-run it:
# either makes an undecided attempt final.
attempt_state() {
	local repo="$1" id="$2" attempt="$3" run branch number latest workflow same conclusion classified newer verdict lanes superseded eligible
	need_number "$id" "the run id"
	need_number "$attempt" "the attempt"

	run="$(gh api "repos/$repo/actions/runs/$id" \
		--jq '[.event, .head_branch, .run_number, .run_attempt, .workflow_id, .head_sha, .html_url, (.head_repository.full_name == .repository.full_name), .path] | @tsv')"
	IFS=$'\t' read -r Event branch number latest workflow Sha RunUrl same WorkflowFile <<<"$run"
	need_number "$number" "the run number"
	need_number "$latest" "the run's attempt"
	need_number "$workflow" "the workflow id"

	conclusion="$(gh api "repos/$repo/actions/runs/$id/attempts/$attempt" --jq '.conclusion // ""')"
	Jobs="$(gh api "repos/$repo/actions/runs/$id/attempts/$attempt/jobs?per_page=100")"
	classified="$(classify_jobs "$conclusion" <<<"$Jobs")"
	IFS=$'\t' read -r verdict lanes <<<"$classified"

	newer="$(gh api -X GET "repos/$repo/actions/workflows/$workflow/runs" -f branch="$branch" -F per_page=100 \
		--jq "[.workflow_runs[] | select(.run_number > $number)] | length")"
	superseded=no
	if [ "$latest" -gt "$attempt" ] || [ "$newer" -gt 0 ]; then
		superseded=yes
	fi

	eligible="$(rerun_eligible "$same")"
	State="$(decide "$verdict" "$attempt" "$eligible" "$superseded")"
	describe "$verdict" "$State" "$lanes" "$attempt" "$eligible" "$superseded"
}

duration() {
	echo "$(($1 / SecondsPerMinute))m $(($1 % SecondsPerMinute))s"
}

# Each lane that ran on a runner, weighed against the limit of its job in <workflow file>: a table in the log and the job's
# summary, a warning for each lane near its limit, and those lanes as the step output near-limit. A lane that maps to no job is
# an error annotation naming it and is not weighed; neither changes the verdict.
margins() {
	local workflow="$1" jobs="$2" lanes weighed lane seconds mapped limit share table near="" annotations=""
	# ci-rerun.yml's checkout has this script and not the library, and never weighs a lane.
	. "$(dirname "${BASH_SOURCE[0]}")/lib/workflow-facts.sh"

	if ! lanes="$(workflow_lanes "$workflow")"; then
		printf '::error title=Lanes not weighed::the jobs of the workflow %s could not be read, so no lane is weighed against its limit\n' "$workflow"
		return
	fi

	weighed="$(jq -b -r "$JobDefinitions"'
		.jobs[] | select(.status == "completed" and (runnerless | not))
		| [.name, ((.completed_at | fromdateiso8601) - (.started_at | fromdateiso8601))] | @tsv' <<<"$jobs")"
	table="## Time against the limit"$'\n\n'"| Lane | Time | Limit | Share |"$'\n'"| --- | --- | --- | --- |"
	while IFS=$'\t' read -r lane seconds; do
		[ -n "$lane" ] || continue
		if ! mapped="$(workflow_lane_limit "$lanes" "$lane")"; then
			annotations="$annotations::error title=Lane not weighed::the lane \"$lane\" matches no single job of $workflow, so its time is not weighed against a limit"$'\n'
			continue
		fi
		limit="${mapped##*$'\t'}"
		share=$((seconds * 100 / (limit * SecondsPerMinute)))
		table="$table"$'\n'"| $lane | $(duration "$seconds") | ${limit}m | $share% |"
		if [ $((seconds * 100)) -gt $((MarginPercent * limit * SecondsPerMinute)) ]; then
			annotations="$annotations::warning title=Near its time limit::$lane took $(duration "$seconds") of its ${limit}m limit ($share%), over the $MarginPercent% margin"$'\n'
			near="$near- \`$lane\`: $(duration "$seconds") of its ${limit}m limit ($share%)"$'\n'
		fi
	done <<<"$weighed"

	printf '%s\n%s' "$table" "$annotations"
	if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
		printf '%s\n' "$table" >>"$GITHUB_STEP_SUMMARY"
	fi
	if [ -n "$near" ] && [ -n "${GITHUB_OUTPUT:-}" ]; then
		printf '%s<<%s\n%s%s\n' "$NearLimitOutput" "$NearLimitDelimiter" "$near" "$NearLimitDelimiter" >>"$GITHUB_OUTPUT"
	fi
}

# The lanes' own conclusions already make the run red, so a red verdict fails no step of its own.
announce() {
	printf '::%s title=%s::%s\n' "$Level" "$Title" "$Description"
	if [ -n "${GITHUB_OUTPUT:-}" ]; then
		echo "state=$State" >>"$GITHUB_OUTPUT"
	fi
}

report() {
	attempt_state "$@"
	announce
	margins "$WorkflowFile" "$Jobs"
}

# The status is posted before the margins are weighed, so that nothing the margins meet can keep a verdict from its readers.
publish() {
	local repo="$1"
	attempt_state "$@"
	announce
	if [ "$Event" = pull_request ]; then
		echo "No $VerdictContext for a pull request's run" >&2
	else
		gh api -X POST "repos/$repo/statuses/$Sha" -f state="$State" -f context="$VerdictContext" \
			-f target_url="$RunUrl" -f description="$Description" --silent
		echo "$VerdictContext of $Sha: $State ($Description)" >&2
	fi
	margins "$WorkflowFile" "$Jobs"
}

rerun() {
	local repo="$1" id="$2" attempt="$3"
	attempt_state "$repo" "$id" "$attempt"
	if [ "$State" != pending ]; then
		echo "No re-run of attempt $attempt of $RunUrl: $State ($Description)"
		return
	fi
	gh api -X POST "repos/$repo/actions/runs/$id/rerun-failed-jobs" --silent
	echo "Re-ran the failed jobs of attempt $attempt of $RunUrl: $Description"
}

commit_status() {
	local repo="$1" commit="$2"
	gh api "repos/$repo/commits/$commit/status?per_page=100" \
		--jq ".statuses[] | select(.context == \"$VerdictContext\") | \"\(.state) \(.target_url)\""
}

# Each commit of <expression>'s history, newest first, as "<sha> <state>", the state in GraphQL's capitals or NONE.
history_verdicts() {
	local repo="$1" expression="$2"
	# shellcheck disable=SC2016
	gh api graphql -f owner="${repo%%/*}" -f name="${repo#*/}" -f expression="$expression" -F depth="$HistoryDepth" -f query='
		query($owner: String!, $name: String!, $expression: String!, $depth: Int!) {
			repository(owner: $owner, name: $name) {
				object(expression: $expression) {
					... on Commit { history(first: $depth) { nodes { oid status { context(name: "'"$VerdictContext"'") { state } } } } }
				}
			}
		}' --jq '.data.repository.object.history.nodes[] | "\(.oid) \(.status.context.state // "NONE")"'
}

# The readers below take every line: under pipefail a reader that stops early can kill gh with SIGPIPE.

# From history_verdicts' lines, the first commit after the first line whose verdict is decided, as "<sha> <state>".
first_decided_before() {
	awk 'NR > 1 && !found && ($2 == "SUCCESS" || $2 == "FAILURE") { print $1, tolower($2); found = 1 }'
}

# From history_verdicts' lines, how many commits before <commit> have a decided verdict.
decided_before_commit() {
	local commit="$1"
	awk -v commit="$commit" '$1 == commit { reached = 1 } !reached && ($2 == "SUCCESS" || $2 == "FAILURE") { n++ } END { print n + 0 }'
}

covered_commits() {
	local repo="$1" commit="$2" base
	base="$(history_verdicts "$repo" "$commit" | first_decided_before)"
	base="${base%% *}"
	if [ -z "$base" ]; then
		echo "- \`$commit\`"
		return
	fi
	# shellcheck disable=SC2016
	gh api "repos/$repo/compare/$base...$commit" \
		--jq '.commits | reverse | .[] | "- `\(.sha[0:10])` \(.commit.message | split("\n")[0])"'
}

# The search behind --author finds no issue of the Actions bot, so the author is matched here.
open_issue() {
	local repo="$1" title="$2"
	gh issue list -R "$repo" --state open --limit 100 --json number,title,author \
		--jq "[.[] | select(.title == \"$title\" and .author.is_bot)] | sort_by(.number)[0].number // empty"
}

main() {
	local command="${1:-}"
	[ -n "$command" ] || die "name a command (see the head of tools/scripts/ci-verdict.sh)"
	shift
	case "$command" in
		classify)
			[ $# -eq 2 ] || die "usage: ci-verdict.sh classify <jobs.json> <conclusion>"
			classify_jobs "$2" <"$1" ;;
		decide)
			[ $# -eq 4 ] || die "usage: ci-verdict.sh decide <verdict> <attempt> <eligible> <superseded>"
			decide "$@" ;;
		state)
			[ $# -eq 3 ] || die "usage: ci-verdict.sh state <owner/repo> <run id> <attempt>"
			attempt_state "$@"
			printf '%s\t%s\n' "$State" "$Description" ;;
		report)
			[ $# -eq 3 ] || die "usage: ci-verdict.sh report <owner/repo> <run id> <attempt>"
			report "$@" ;;
		publish)
			[ $# -eq 3 ] || die "usage: ci-verdict.sh publish <owner/repo> <run id> <attempt>"
			publish "$@" ;;
		rerun)
			[ $# -eq 3 ] || die "usage: ci-verdict.sh rerun <owner/repo> <run id> <attempt>"
			rerun "$@" ;;
		status)
			[ $# -eq 2 ] || die "usage: ci-verdict.sh status <owner/repo> <commit>"
			commit_status "$@" ;;
		last-decided)
			[ $# -eq 2 ] || die "usage: ci-verdict.sh last-decided <owner/repo> <commit>"
			history_verdicts "$1" "$2" | first_decided_before ;;
		decided-after)
			[ $# -eq 2 ] || die "usage: ci-verdict.sh decided-after <owner/repo> <commit>"
			history_verdicts "$1" main | decided_before_commit "$2" ;;
		covered)
			[ $# -eq 2 ] || die "usage: ci-verdict.sh covered <owner/repo> <commit>"
			covered_commits "$@" ;;
		open-issue)
			[ $# -eq 2 ] || die "usage: ci-verdict.sh open-issue <owner/repo> <title>"
			open_issue "$@" ;;
		*) die "no command '$command' (see the head of tools/scripts/ci-verdict.sh)" ;;
	esac
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
	main "$@"
fi
