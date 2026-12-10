#!/usr/bin/env bash
#
# Holds every workflow of .github/workflows/ to the rule of docs/COMPILER.md, "Continuous integration": each workflow with runs
# of its own is named in the list of the one workflow_run workflow (ci-rerun.yml) and ends in the job `verdict`, the same lines
# everywhere, and every action is pinned at one version. A workflow that only another calls (workflow_call) has no run of its
# own and is neither. It reads the files line by line in the repository's own layout, so it runs on every host with nothing
# fetched; a layout it cannot read fails, naming the file.
#
# Usage: tools/scripts/test-workflows.sh [<workflows directory>]

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
workflows="${1:-.github/workflows}"

# The one workflow whose verdict job also posts the commit status ci/main-verdict and keeps the issue of a red main.
PublishingWorkflow="ci"
ReRunTrigger="workflow_run"
CalledTrigger="workflow_call"

failures=0

fail() {
	echo "test-workflows.sh: FAIL: $*" >&2
	failures=$((failures + 1))
}

# A file's facts, one a line: `name <name>`, `trigger <event>`, `job <id>`, `list <names>` (a workflow_run's `workflows:`),
# `uses <action> <version>` and `upload <line> <yes|no>` (whether an upload-artifact step overwrites).
facts() {
	awk '
		{ sub(/\r$/, "") }
		function indent(line) { match(line, /^ */); return RLENGTH }
		function close_step() {
			if (upload_line) print "upload", upload_line, (overwrite ? "yes" : "no")
			upload_line = 0; overwrite = 0; step_indent = -1
		}
		/^[^ #][^:]*:/ {
			section = $0; sub(/:.*/, "", section)
			if (section == "name") { value = $0; sub(/^name:[ ]*/, "", value); print "name", value }
			if (section == "on" && $0 !~ /^on:[ ]*$/) print "layout on: is not a block of events"
			next
		}
		section == "on" && /^  [A-Za-z_]+:/ { event = $0; sub(/^  /, "", event); sub(/:.*/, "", event); print "trigger", event }
		section == "on" && /^    workflows:/ {
			if ($0 !~ /^    workflows: \[[^]]*\][ ]*$/) { print "layout workflows: is not one flow list"; next }
			value = $0; sub(/^[^[]*\[/, "", value); sub(/\].*/, "", value); gsub(/,[ ]*/, " ", value); print "list", value
		}
		section == "jobs" && /^  [A-Za-z0-9_-]+:[ ]*$/ { job = $0; sub(/^  /, "", job); sub(/:.*/, "", job); print "job", job }
		/^ *- / || (step_indent >= 0 && $0 !~ /^ *$/ && indent($0) <= step_indent) { close_step() }
		/^ *- / { step_indent = indent($0) }
		/uses: / {
			action = $0; sub(/.*uses: */, "", action); sub(/[ ]+#.*/, "", action)
			if (action !~ /^\.\//) {
				version = action; sub(/@.*/, "", action); sub(/^[^@]*@/, "", version)
				print "uses", action, version
				if (action == "actions/upload-artifact") upload_line = NR
			}
		}
		/^ +overwrite: true[ ]*$/ { overwrite = 1 }
		END { close_step() }
	' "$1"
}

field() {
	awk -v kind="$1" '$1 == kind { $1 = ""; sub(/^ /, ""); print }'
}

# The job `verdict` as it must read, with `checkout` at whatever version the repository pins it.
verdict_job() {
	local needs="$1" command="$2" permission
	shift 2
	printf '%s\n' "  verdict:" "    if: always()" "    needs: [$needs]" "    runs-on: ubuntu-latest" "    timeout-minutes: 5" \
		"    permissions:" "      actions: read" "      contents: read"
	for permission in "$@"; do
		printf '      %s\n' "$permission"
	done
	# A workflow's `defaults` may name a directory the sparse checkout does not have, hence the step's own working directory.
	printf '%s\n' "    steps:" "      - uses: actions/checkout@PIN" "        with:" "          sparse-checkout: tools/scripts/ci-verdict.sh" \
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

shopt -s nullglob
files=("$workflows"/*.yml "$workflows"/*.yaml)
[ "${#files[@]}" -gt 0 ] || { echo "test-workflows.sh: no workflow in $workflows" >&2; exit 2; }

rerunners=() listed="" run_names="" pins=""
for file in "${files[@]}"; do
	file_facts="$(facts "$file")"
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
