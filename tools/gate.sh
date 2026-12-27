#!/bin/sh
# The gate, tools/gate/ (tools/gate/README.md), started on Linux and macOS, and under Git Bash: every command of it, `./tools/gate.sh <command>
# [arguments]`, as tools/gate.ps1 starts it on Windows. It has bin/gate prepare itself (`gate prepare`, which builds it where its sources changed)
# and then runs it in the repository's root with the arguments, a path in them taken from where it was started (MAXON_LAUNCH_DIR). A bin/gate that
# cannot prepare itself, one that is missing, crashes or knows no `prepare`, is replaced by the gate of the sources: the seed builds a starter, which
# runs `prepare --anew`. Standard output is the gate's alone, which a caller may read, and the shell writes neither bin/gate nor its stamp.
set -e
# Builtins alone until the gate runs: a start of a prepared gate starts no other program.
MAXON_LAUNCH_DIR=$PWD
export MAXON_LAUNCH_DIR
here=${0%[/\\]*}
[ "$here" != "$0" ] || here=.
# A CDPATH would have `cd` search it for a relative path, and print what it found.
CDPATH= cd -- "$here/.."

exe=
[ "${OS:-}" != Windows_NT ] || exe=.exe
gate=bin/gate$exe

# Any end of `prepare` but 0 leads here: a stale gate's failure is not the verdict, since its rules may be older than the tree's.
if ! { [ -s "$gate" ] && "$gate" prepare </dev/null >&2; }; then
	builder=$(bash tools/scripts/fetch-seed.sh --if-stale) || { echo "tools/gate.sh: tools/scripts/fetch-seed.sh failed (exit $?)" >&2; exit 1; }
	# Its own directory, so that all the build leaves beside its output goes with it. Windows and WSL, which can run one checkout,
	# number their processes apart.
	starter=.bootstrap/gate-starter$exe.$$
	trap 'rm -rf "$starter"' EXIT
	trap 'exit 129' HUP
	trap 'exit 130' INT
	trap 'exit 143' TERM
	mkdir -p "$starter"
	seed_flags=$(cat tools/gate/seed-build-flags)
	build_status=0
	# Unquoted: the file holds one flag to a word. The build cache is off: a frozen compiler never reads or writes one.
	MAXON_RUN_CACHE_ROOT=off "$builder" build tools/gate $seed_flags --output="$starter/gate$exe" >&2 || build_status=$?
	if [ "$build_status" -ne 0 ]; then
		seed_tag=$(cat "$builder.tag" 2>/dev/null) || seed_tag=none
		echo "tools/gate.sh: $builder build tools/gate failed (exit $build_status, seed $seed_tag)" >&2
		exit 1
	fi
	"$starter/gate$exe" prepare --anew </dev/null >&2
	rm -rf "$starter"
	trap - EXIT HUP INT TERM
fi
exec "$gate" "$@"
