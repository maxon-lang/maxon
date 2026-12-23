# shellcheck shell=bash
# Sourced. The one reader of a workflow file: test-workflows.sh holds every workflow to the rule of docs/COMPILER.md, "Continuous
# integration", by it, and ci-verdict.sh weighs each lane's run time against its limit by it, so a layout the rule accepts is one
# the verdict can map. It reads the files line by line in the repository's own layout, so it runs on every host with nothing
# fetched.

# GitHub's limit for a job with no timeout-minutes.
DefaultTimeoutMinutes=360

# The share of its limit that a lane may take before it counts as near it.
MarginPercent=75

# A file's facts, one a line: `name <name>`, `trigger <event>`, `job <id>`, `display <job> <name>` (the job's `name:`),
# `timeout <job> <minutes>` (a `${{ fromJSON(matrix.cap) }}` is the one `cap=<minutes>` line of the workflow), `calls <job> <path>` (a job that runs a workflow of this repository), `list <names>` (a
# workflow_run's `workflows:`), `uses <action> <version>`, `upload <line> <yes|no>` (whether an upload-artifact step overwrites)
# and `layout <problem>` for what it cannot read.
workflow_facts() {
	awk '
		BEGIN { apostrophe = sprintf("%c", 39); matrix_cap = "${{ fromJSON(matrix.cap) }}" }
		{ sub(/\r$/, "") }
		function indent(line) { match(line, /^ */); return RLENGTH }
		function close_step() {
			if (upload_line) print "upload", upload_line, (overwrite ? "yes" : "no")
			upload_line = 0; overwrite = 0; step_indent = -1
		}
		function scalar(line,    value, quote) {
			value = line; sub(/^[^:]*:[ ]*/, "", value); sub(/[ ]+#.*/, "", value); sub(/[ ]+$/, "", value)
			quote = substr(value, 1, 1)
			if (length(value) >= 2 && (quote == "\"" || quote == apostrophe) && substr(value, length(value), 1) == quote) value = substr(value, 2, length(value) - 2)
			return value
		}
		/^[^ #][^:]*:/ {
			section = $0; sub(/:.*/, "", section); job = ""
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
		section == "jobs" && job != "" && /^    name:/ {
			value = scalar($0)
			if (index(value, "${{")) print "layout the name: of the job " job " is an expression, so its lanes cannot be mapped to it: give it a fixed name"
			else print "display", job, value
		}
		section == "jobs" && job != "" && /^    timeout-minutes:/ {
			value = scalar($0)
			if (value ~ /^[0-9]+$/) print "timeout", job, value
			else if (value == matrix_cap) capped[++capped_count] = job
			else print "layout the timeout-minutes: of the job " job " is not a number of minutes"
		}
		/^ +cap=[0-9]+[ ]*$/ { cap = $0; sub(/^ +cap=/, "", cap); sub(/[ ]+$/, "", cap) }
		section == "jobs" && job != "" && /^    uses:/ {
			value = scalar($0)
			if (value ~ /^\.\//) print "calls", job, substr(value, 3)
			else print "layout the job " job " calls a workflow of another repository, whose jobs cannot be read here"
		}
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
		END {
			close_step()
			for (i = 1; i <= capped_count; i++) {
				if (cap == "") print "layout the timeout-minutes: of the job " capped[i] " is the matrix cap, and no line of the workflow gives it as cap=<minutes>"
				else print "timeout", capped[i], cap
			}
		}
	' "$1"
}

# The lanes a run of <file> can have, one a line: the name GitHub gives the job (its `name:`, else its key), a tab, and its limit
# in minutes. A job that calls a workflow is no lane of its own: the called workflow's jobs are, named `<caller> / <job>`. Called
# workflows are read at their paths under the current directory, the repository's root.
workflow_lanes() {
	local file="$1" prefix="${2:-}" rows kind name value
	[ -r "$file" ] || { echo "workflow-facts.sh: cannot read the workflow $file" >&2; return 1; }

	rows="$(workflow_facts "$file" | awk -v unlimited="$DefaultTimeoutMinutes" '
		$1 == "job" { jobs[++count] = $2; next }
		$1 == "display" || $1 == "timeout" || $1 == "calls" { value = $0; sub(/^[^ ]+ [^ ]+ /, "", value); fact[$1, $2] = value }
		END {
			for (i = 1; i <= count; i++) {
				job = jobs[i]
				name = (("display", job) in fact) ? fact["display", job] : job
				limit = (("timeout", job) in fact) ? fact["timeout", job] : unlimited
				if (("calls", job) in fact) printf "calls\t%s\t%s\n", name, fact["calls", job]
				else printf "lane\t%s\t%s\n", name, limit
			}
		}')" || return 1
	[ -n "$rows" ] || { echo "workflow-facts.sh: $file has no job" >&2; return 1; }

	while IFS=$'\t' read -r kind name value; do
		case "$kind" in
			lane) printf '%s%s\t%s\n' "$prefix" "$name" "$value" ;;
			calls) workflow_lanes "$value" "$prefix$name / " || return 1 ;;
			*) echo "workflow-facts.sh: no lane of the kind '$kind'" >&2; return 1 ;;
		esac
	done <<<"$rows"
}

# The declared lane of <lanes> (workflow_lanes' lines) that a run's lane <lane> is: GitHub names a lane by its declared name, and a
# matrix's by that name and the matrix's values in parentheses, which it truncates. Prints the declared name, a tab and the limit
# in minutes; a lane that is none of them, or more than one, fails.
workflow_lane_limit() {
	WORKFLOW_LANES="$1" WORKFLOW_LANE="$2" awk '
		BEGIN {
			lane = ENVIRON["WORKFLOW_LANE"]
			count = split(ENVIRON["WORKFLOW_LANES"], rows, "\n")
			for (i = 1; i <= count; i++) {
				split(rows[i], field, "\t")
				if (field[1] != "" && (lane == field[1] || index(lane, field[1] " (") == 1)) { hits++; declared = field[1]; limit = field[2] }
			}
			if (hits == 1) { printf "%s\t%s\n", declared, limit; exit 0 }
			printf "workflow-facts.sh: the lane \"%s\" matches %d of the workflow%cs jobs, not one\n", lane, hits, 39 > "/dev/stderr"
			exit 1
		}'
}
