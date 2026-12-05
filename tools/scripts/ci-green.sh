#!/usr/bin/env bash
#
# Wait for CI's run of a commit and succeed only when the latest one concluded `success`.
#
# Usage: tools/scripts/ci-green.sh <commit-sha> [owner/repo]     (GH_TOKEN with `actions: read`)
#
# ⭐ A RELEASE RELIES ON CI'S RUN OF THE TAGGED COMMIT instead of running the suites again on each
# package runner: the same suites already ran there, on the same four architectures. This is the check
# that the reliance is true — a tag on a commit CI never ran, or ran red, would otherwise ship untested.
#
# The latest run decides, not the best one: a red run after a green one on the same commit is a re-run
# that found something. A run still queued or in progress is waited for; a cancelled run is not success.
# The timeout is longer than CI's longest run (about 40 minutes).

set -euo pipefail

sha="${1:?usage: ci-green.sh <commit-sha> [owner/repo]}"
repo="${2:-${GITHUB_REPOSITORY:?no repository given}}"
timeout_minutes="${CI_GREEN_TIMEOUT_MINUTES:-75}"
poll_seconds="${CI_GREEN_POLL_SECONDS:-60}"

deadline=$(( $(date +%s) + timeout_minutes * 60 ))

while :; do
	# Newest first; `--paginate` is not needed for one commit's runs of one workflow.
	runs="$(gh api "repos/$repo/actions/workflows/ci.yml/runs?head_sha=$sha&per_page=100" \
		--jq '[.workflow_runs[] | {id, status, conclusion, event, url: .html_url, created_at}] | sort_by(.created_at) | reverse')"
	count="$(jq 'length' <<<"$runs")"

	if [ "$count" -gt 0 ]; then
		unfinished="$(jq -r '[.[] | select(.status != "completed")] | first | .url // empty' <<<"$runs")"
		if [ -z "$unfinished" ]; then
			latest="$(jq -r '.[0] | "\(.conclusion) \(.url)"' <<<"$runs")"
			if [ "${latest%% *}" = "success" ]; then
				echo "CI is green for $sha: ${latest#* }"
				exit 0
			fi
			echo "::error title=CI was not green for the tagged commit::The latest ci.yml run for $sha concluded '${latest%% *}' (${latest#* }). A release relies on that run instead of re-running the suites. Fix it on release/X.Y.Z, wait for green CI there, and tag the new tip; or re-run the failed jobs if the failure was not the code's."
			exit 1
		fi
		echo "waiting for CI on $sha: $unfinished is not finished"
	else
		echo "no ci.yml run for $sha yet"
	fi

	if [ "$(date +%s)" -ge "$deadline" ]; then
		if [ "$count" -eq 0 ]; then
			echo "::error title=No CI run for the tagged commit::There is no ci.yml run for $sha. A release relies on CI's green run of the tagged commit. Push the commit to a branch CI runs on (main, release/X.Y.Z), or dispatch it: gh workflow run ci.yml --ref <branch>, then tag once it is green."
		else
			echo "::error title=CI did not finish::The ci.yml run for $sha did not finish within $timeout_minutes minutes: $unfinished"
		fi
		exit 1
	fi
	sleep "$poll_seconds"
done
