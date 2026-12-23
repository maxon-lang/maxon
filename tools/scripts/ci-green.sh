#!/usr/bin/env bash
#
# Wait for CI's verdict on a commit and succeed only when it is green.
#
# Usage: tools/scripts/ci-green.sh <commit-sha> [owner/repo]     (GH_TOKEN with `actions: read` and `statuses: read`)
#
# ⭐ A RELEASE RELIES ON CI'S RUN OF THE TAGGED COMMIT instead of running the suites again on each
# package runner: the same suites already ran there, on the same four architectures. This is the check
# that the reliance is true — a tag on a commit CI never ran, or ran red, would otherwise ship untested.
#
# The verdict is the commit status ci/main-verdict that ci.yml publishes for its latest attempt (tools/scripts/ci-verdict.sh),
# not the best one: a red attempt after a green one is a re-run that found something. A run still going, and a pending verdict
# (lanes GitHub never gave a runner, which ci-rerun.yml re-runs), are waited for; an undecided verdict no re-run will follow
# fails at once, as waiting cannot decide it. The timeout is longer than CI's longest run (about 40 minutes).

set -euo pipefail

sha="${1:?usage: ci-green.sh <commit-sha> [owner/repo]}"
repo="${2:-${GITHUB_REPOSITORY:?no repository given}}"
timeout_minutes="${CI_GREEN_TIMEOUT_MINUTES:-75}"
poll_seconds="${CI_GREEN_POLL_SECONDS:-60}"
verdict_script="$(dirname "$0")/ci-verdict.sh"

deadline=$(( $(date +%s) + timeout_minutes * 60 ))

undecided() {
	echo "::error title=CI is undecided for the tagged commit::CI's verdict on $sha is undecided and no re-run will follow: a lane never got a runner ($1). A release relies on CI's green run instead of re-running the suites: re-run the failed jobs or push again, and tag once it is green."
	exit 1
}

# A pending verdict is final once its run has finished and ci-verdict.sh, asked again, says no re-run will come: a newer run of
# the branch has appeared since the run published it.
pending_is_final() {
	local url="$1" id run run_status attempt state
	id="${url##*/runs/}"
	case "$id" in
		''|*[!0-9]*) echo "::error title=No run behind the verdict::The verdict on $sha names no run of ci.yml: $url"; exit 1 ;;
	esac
	run="$(gh api "repos/$repo/actions/runs/$id" --jq '"\(.status) \(.run_attempt)"')"
	run_status="${run%% *}"
	attempt="${run#* }"
	[ "$run_status" = completed ] || return 1
	state="$(bash "$verdict_script" state "$repo" "$id" "$attempt" | cut -f1)"
	[ "$state" = error ]
}

while :; do
	verdict="$(bash "$verdict_script" status "$repo" "$sha")"
	state="${verdict%% *}"
	url="${verdict#* }"

	case "$state" in
		success)
			echo "CI is green for $sha: $url"
			exit 0 ;;
		failure)
			echo "::error title=CI was not green for the tagged commit::CI's verdict on $sha is red ($url). A release relies on that run instead of re-running the suites. Fix it on release/X.Y.Z, wait for green CI there, and tag the new tip; or re-run the failed jobs if the failure was not the code's."
			exit 1 ;;
		error)
			undecided "$url" ;;
		pending)
			if pending_is_final "$url"; then
				undecided "$url"
			fi
			waiting="CI's verdict on $sha is pending: a re-run of the lanes that got no runner is due ($url)" ;;
		"")
			# `--paginate` is not needed for one commit's runs of one workflow. A pull request's run publishes no verdict.
			unfinished="$(gh api "repos/$repo/actions/workflows/ci.yml/runs?head_sha=$sha&per_page=100" \
				--jq '[.workflow_runs[] | select(.event != "pull_request")] | (map(select(.status != "completed")) | first | .html_url // ""), length')"
			runs="${unfinished##*$'\n'}"
			unfinished="${unfinished%$'\n'*}"
			if [ "$runs" -eq 0 ]; then
				waiting="no ci.yml run for $sha yet"
			elif [ -n "$unfinished" ]; then
				waiting="waiting for CI on $sha: $unfinished is not finished"
			else
				echo "::error title=No CI verdict for the tagged commit::ci.yml's runs of $sha finished without publishing ci/main-verdict. A release relies on CI's verdict on the tagged commit: push it to a branch CI runs on (main, release/X.Y.Z), or dispatch it: gh workflow run ci.yml --ref <branch>, then tag once it is green."
				exit 1
			fi ;;
		*)
			echo "::error title=Unknown CI verdict::ci/main-verdict on $sha is '$state', which no reader maps: $url"
			exit 1 ;;
	esac
	echo "$waiting"

	if [ "$(date +%s)" -ge "$deadline" ]; then
		echo "::error title=CI did not decide::CI gave no verdict on $sha within $timeout_minutes minutes: $waiting. Push the commit to a branch CI runs on (main, release/X.Y.Z), or dispatch it: gh workflow run ci.yml --ref <branch>, then tag once it is green."
		exit 1
	fi
	sleep "$poll_seconds"
done
