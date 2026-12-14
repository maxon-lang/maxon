#!/bin/sh
#
# Tests for tools/scripts/targets/matrix.sh: `json --each`, `json --columns` and `list`, over a table of their own
# (MAXON_TARGETS_TABLE), so no row of the real table is assumed. Run: sh tools/scripts/test-matrix.sh

set -eu

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
. tools/scripts/lib/system-temp.sh

matrix="$repo_root/tools/scripts/targets/matrix.sh"
tab="$(printf '\t')"

fail() {
	echo "test-matrix.sh: FAIL: $*" >&2
	exit 1
}

assert_eq() {
	[ "$1" = "$2" ] || fail "$3: got '$1', expected '$2'"
}

assert_contains() {
	case "$1" in
		*"$2"*) ;;
		*) fail "$3: expected '$2' in '$1'" ;;
	esac
}

# Runs matrix.sh over the test table; sets Output (stdout) and Status.
run_matrix() {
	Status=0
	Output="$(MAXON_TARGETS_TABLE="$table" sh "$matrix" "$@" 2>"$work/stderr")" || Status=$?
	Errors="$(cat "$work/stderr")"
}

temp_make dir test-matrix
work="$TempMade"
table="$work/targets.tsv"

printf '%s\n' \
	"target${tab}runner${tab}roles${tab}parts" \
	"alpha${tab}run-a${tab}gate,services${tab}one,two,three" \
	"beta${tab}run-b${tab}gate${tab}solo" \
	"gamma${tab}run-c${tab}gate${tab}-" \
	"delta${tab}-${tab}-${tab}-" > "$table"

run_matrix json --each part=parts native
assert_eq "$Status" 0 "each: status"
assert_eq "$Output" '{"include":[{"target":"alpha","runner":"run-a","roles":"gate,services","parts":"one,two,three","part":"one"},{"target":"alpha","runner":"run-a","roles":"gate,services","parts":"one,two,three","part":"two"},{"target":"alpha","runner":"run-a","roles":"gate,services","parts":"one,two,three","part":"three"},{"target":"beta","runner":"run-b","roles":"gate","parts":"solo","part":"solo"}]}' "each: a list gives one entry per item, a single item one entry, \`-\` none"

run_matrix json --columns target,parts --each part=parts native roles=gate
assert_eq "$Status" 0 "each with columns: status"
assert_eq "$Output" '{"include":[{"target":"alpha","parts":"one,two,three","part":"one"},{"target":"alpha","parts":"one,two,three","part":"two"},{"target":"alpha","parts":"one,two,three","part":"three"},{"target":"beta","parts":"solo","part":"solo"}]}' "each with columns: columns come first"

run_matrix json --each part=roles --columns target native roles=gate
assert_eq "$Output" '{"include":[{"target":"alpha","part":"gate"},{"target":"alpha","part":"services"},{"target":"beta","part":"gate"},{"target":"gamma","part":"gate"}]}' "each over roles, with --columns after it"

run_matrix json --each part=parts --each other=roles --columns target native roles=services
assert_eq "$Output" '{"include":[{"target":"alpha","part":"one","other":"gate"},{"target":"alpha","part":"one","other":"services"},{"target":"alpha","part":"two","other":"gate"},{"target":"alpha","part":"two","other":"services"},{"target":"alpha","part":"three","other":"gate"},{"target":"alpha","part":"three","other":"services"}]}' "two --each dimensions cross"

run_matrix json --each part=parts native roles=none
assert_eq "$Status" 1 "no row matches: status"
assert_contains "$Errors" "no row of" "no row matches: message"

run_matrix json --columns runner,target native
assert_eq "$Status" 0 "columns: status"
assert_eq "$Output" '{"include":[{"runner":"run-a","target":"alpha"},{"runner":"run-b","target":"beta"},{"runner":"run-c","target":"gamma"}]}' "columns: only these, in this order"

run_matrix json --columns target,nonesuch native
assert_eq "$Status" 2 "unknown column: status"
assert_contains "$Errors" "\`nonesuch\`" "unknown column: names it"

run_matrix json --each part=nonesuch native
assert_eq "$Status" 2 "unknown --each column: status"
assert_contains "$Errors" "\`nonesuch\`" "unknown --each column: names it"

run_matrix json --columns target,target native
assert_eq "$Status" 2 "repeated column: status"
assert_contains "$Errors" "\`target\`" "repeated column: names it"

run_matrix json --columns target --each target=parts native
assert_eq "$Status" 2 "dimension named as an emitted column: status"
assert_contains "$Errors" "\`target\`" "dimension named as an emitted column: names it"

run_matrix json --each part=parts --each part=roles native
assert_eq "$Status" 2 "dimension given twice: status"

run_matrix json --count shard=parts native
assert_eq "$Status" 1 "--count is gone: status"

run_matrix list runner native roles=services
assert_eq "$Status" 0 "list: status"
assert_eq "$Output" "run-a" "list: the runner of the services row"

run_matrix list target native
assert_eq "$Output" "$(printf 'alpha\nbeta\ngamma')" "list: native targets"

run_matrix list target cross
assert_eq "$Output" "delta" "list: cross targets"

echo "test-matrix.sh: ok"
