#!/bin/sh
# The gate, gate/ (gate/README.md), started on Linux and macOS: every command of it, `./gate.sh <command> [arguments]`, as
# gate.ps1 starts it on Windows. It builds gate/ with the host's seed into bin/gate when what that build reads (the files of gate/,
# runtime/ and stdlib/, and the seed) is not as bin/gate.fingerprint says it was: their list differs, or one is newer than the
# stamp. Then it runs it in the repository's root with the arguments, a path in them taken from where it was started
# (MINIMAXON_LAUNCH_DIR). arm64 Linux has no seed: there gate/ is built by the compiler that `./gate.sh suites <compiler>` names,
# as CI's arm64 job runs it. It holds no step of the gate: those are gate/'s.
set -e
MINIMAXON_LAUNCH_DIR=$(pwd)
export MINIMAXON_LAUNCH_DIR
cd "$(dirname "$0")"

exe=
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
	.bootstrap/*) bash scripts/fetch-seed.sh --if-stale || { echo "gate.sh: scripts/fetch-seed.sh failed (exit $?)" >&2; exit 1; } ;;
esac
if [ -z "$builder" ] || [ ! -f "$builder" ]; then
	echo "gate.sh: $(uname -s) $(uname -m) has no seed to build gate/ with ('$builder'); it runs the lanes of a compiler that another host built: ./gate.sh suites <compiler>" >&2
	exit 1
fi

gate=bin/gate$exe
stamp=bin/gate.fingerprint

# inputs lists what a build of gate/ reads, but a directory whose name starts with a dot, which holds no module (`maxon test`
# stages a copy of the sources it tests in `.maxon/`).
inputs() {
	find "$builder" gate runtime stdlib -name '.?*' -prune -o -type f "$@" -print
}

fingerprint=$( { echo "$gate $builder"; inputs | LC_ALL=C sort; } | cksum)
if [ ! -x "$gate" ] || [ ! -f "$stamp" ] || [ "$(cat "$stamp")" != "$fingerprint" ] || [ -n "$(inputs -newer "$stamp" | head -n 1)" ]; then
	mkdir -p bin
	# The stamp is written before the build, so that a file changed while gate/ is built is newer than it and builds it again.
	printf '%s\n' "$fingerprint" > "$stamp"
	build_status=0
	"$builder" build gate --output="$gate" || build_status=$?
	if [ "$build_status" -ne 0 ]; then
		rm -f "$stamp"
		seed_tag=$(bash scripts/fetch-seed.sh --print-record --output="$builder" 2>/dev/null) || seed_tag=none
		[ -n "$seed_tag" ] || seed_tag=none
		echo "gate.sh: $builder build gate failed (exit $build_status, seed $seed_tag)" >&2
		exit 1
	fi
fi
exec "$gate" "$@"
