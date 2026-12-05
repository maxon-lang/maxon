#!/bin/sh
# The gate, tools/gate/ (tools/gate/README.md), started on Linux and macOS: every command of it, `./tools/gate.sh <command> [arguments]`, as
# tools/gate.ps1 starts it on Windows. It builds tools/gate/ with the host's seed into bin/gate when what that build reads (the files of tools/gate/,
# runtime/ and stdlib/, and the seed) is not as bin/gate.fingerprint says it was: their list differs, or one is newer than the
# stamp. Then it runs it in the repository's root with the arguments, a path in them taken from where it was started
# (MINIMAXON_LAUNCH_DIR). arm64 Linux has no seed: there tools/gate/ is built by the compiler that `./tools/gate.sh suites <compiler>` names,
# as CI's arm64 job runs it. It holds no step of the gate: those are tools/gate/'s.
set -e
MINIMAXON_LAUNCH_DIR=$(pwd)
export MINIMAXON_LAUNCH_DIR
cd "$(dirname "$0")/.."

exe=
builder_env=
case "$(uname -s)/$(uname -m)" in
	Linux/x86_64) builder=.bootstrap/maxon ;;
	Darwin/arm64) builder=.bootstrap/maxon ;;
	MINGW*|MSYS*) builder=.bootstrap/maxon.exe exe=.exe ;;
	*) builder= ;;
esac
if [ -z "$builder" ] && [ "${1:-}" = suites ]; then
	for arg in "$@"; do
		case "$arg" in
			suites|--*) ;;
			*) builder=$arg; break ;;
		esac
	done
fi
case "$builder" in
	.bootstrap/*)
		bash tools/scripts/fetch-seed.sh --if-stale || { echo "tools/gate.sh: tools/scripts/fetch-seed.sh failed (exit $?)" >&2; exit 1; }
		# The seed runs with the build cache off: a frozen compiler never reads or writes one (docs/COMPILER.md, "Build cache").
		builder_env=MAXON_RUN_CACHE_ROOT=off ;;
esac
if [ -z "$builder" ] || [ ! -f "$builder" ]; then
	echo "tools/gate.sh: $(uname -s) $(uname -m) has no seed to build tools/gate/ with ('$builder'); it runs the lanes of a compiler that another host built: ./tools/gate.sh suites <compiler>" >&2
	exit 1
fi

gate=bin/gate$exe
stamp=bin/gate.fingerprint

# inputs lists what a build of tools/gate/ reads, but a directory whose name starts with a dot, which holds no module (`maxon test`
# stages a copy of the sources it tests in `.maxon/`).
inputs() {
	find "$builder" tools/gate runtime stdlib -name '.?*' -prune -o -type f "$@" -print
}

fingerprint=$( { echo "$gate $builder"; inputs | LC_ALL=C sort; } | cksum)
if [ ! -x "$gate" ] || [ ! -f "$stamp" ] || [ "$(cat "$stamp")" != "$fingerprint" ] || [ -n "$(inputs -newer "$stamp" | head -n 1)" ]; then
	mkdir -p bin
	# The stamp is written before the build, so that a file changed while tools/gate/ is built is newer than it and builds it again.
	printf '%s\n' "$fingerprint" > "$stamp"
	build_status=0
	env $builder_env "$builder" build tools/gate --output="$gate" || build_status=$?
	if [ "$build_status" -ne 0 ]; then
		rm -f "$stamp"
		seed_tag=$(bash tools/scripts/fetch-seed.sh --print-record --output="$builder" 2>/dev/null) || seed_tag=none
		[ -n "$seed_tag" ] || seed_tag=none
		echo "tools/gate.sh: $builder build tools/gate failed (exit $build_status, seed $seed_tag)" >&2
		exit 1
	fi
fi
exec "$gate" "$@"
