#!/bin/sh
# The gate, tools/gate/ (tools/gate/README.md), started on Linux and macOS: every command of it, `./tools/gate.sh <command> [arguments]`, as
# tools/gate.ps1 starts it on Windows. It builds tools/gate/ with the host's seed, against the runtime/ and stdlib/ that the seed's release
# carries, into bin/gate when the content of what that build reads (the files of tools/gate/, that runtime/ and stdlib/, and the seed) is not
# what bin/gate.fingerprint says it was, unless bin/gate runs above it
# (MINIMAXON_RUNNING_GATE, the list of gates that every gate gives what it starts). Then it runs it in the repository's root with the arguments, a path in
# them taken from where it was started (MINIMAXON_LAUNCH_DIR). arm64 Linux has no seed: there tools/gate/ is built by the compiler that `./tools/gate.sh suites <compiler>` names,
# as CI's arm64 job runs it. It holds no step of the gate: those are tools/gate/'s.
set -e
MINIMAXON_LAUNCH_DIR=$(pwd)
export MINIMAXON_LAUNCH_DIR
cd "$(dirname "$0")/.."

exe=
builder=
builder_env=
# builder_flags gives a build by the seed --bootstrap (docs/COMPILER.md, "Use"), and a build by another compiler nothing.
builder_flags=
seed_target=
# library holds the runtime/ and stdlib/ that the builder compiles against; empty, it is the tree.
library=
case "$(uname -s)/$(uname -m)" in
	Linux/x86_64) seed_target=x64-linux ;;
	Darwin/arm64) seed_target=arm64-macos ;;
	MINGW*|MSYS*) seed_target=x64-windows exe=.exe ;;
esac
if [ -n "$seed_target" ]; then
	bash tools/scripts/fetch-seed.sh --if-stale || { echo "tools/gate.sh: tools/scripts/fetch-seed.sh failed (exit $?)" >&2; exit 1; }
	# The copy of the seed that tools/scripts/fetch-seed.sh stages beside its release's library builds the gate, never the slot's seed, which
	# compiles against the tree's: the generators must write the tree's generated files from its tables whatever the tree's runtime reads.
	library=.bootstrap/lib-$(tr -d '[:space:]' < tools/scripts/seed-tag)-$seed_target
	builder=$library/maxon$exe
	if [ ! -f "$builder" ]; then
		printf '%s\n' "tools/gate.sh: the pinned seed carries no runtime/ and stdlib/ ($library holds only its record), and tools/gate/ is built against no other library: renew the seed, ./tools/seed.sh (.\\tools\\seed.ps1 on Windows)" >&2
		exit 1
	fi
	# The seed runs with the build cache off: a frozen compiler never reads or writes one (docs/COMPILER.md, "Build cache").
	builder_env=MAXON_RUN_CACHE_ROOT=off
	builder_flags=--bootstrap
elif [ "${1:-}" = suites ]; then
	for arg in "$@"; do
		case "$arg" in
			suites|--*) ;;
			*) builder=$arg; break ;;
		esac
	done
fi
if [ -z "$builder" ] || [ ! -f "$builder" ]; then
	echo "tools/gate.sh: $(uname -s) $(uname -m) has no seed to build tools/gate/ with ('$builder'); it runs the lanes of a compiler that another host built: ./tools/gate.sh suites <compiler>" >&2
	exit 1
fi

gate=bin/gate$exe
# Each executable has its stamp: a checkout that both Windows and WSL run has two gates.
stamp=$gate.fingerprint
# The gate names itself by the path the system gives its executable: a physical one, and on Windows a Windows path, whose case the
# system ignores.
gate_path=$(pwd -P)/$gate
running_gates=${MINIMAXON_RUNNING_GATE:-}
gates_separator=:
if [ -n "$exe" ]; then
	gate_path=$(cygpath -w "$gate_path" | tr '[:upper:]' '[:lower:]')
	running_gates=$(printf '%s' "$running_gates" | tr '[:upper:]' '[:lower:]')
	gates_separator=';'
fi
under_gate=
case "$gates_separator$running_gates$gates_separator" in
	*"$gates_separator$gate_path$gates_separator"*) under_gate=1 ;;
esac

# inputs lists what a build of tools/gate/ reads, but a directory whose name starts with a dot, which holds no module (`maxon test`
# stages a copy of the sources it tests in `.maxon/`).
inputs() {
	find "$builder" tools/gate "${library:+$library/}runtime" "${library:+$library/}stdlib" -name '.?*' -prune -o -type f "$@" -print
}

. tools/scripts/lib/checksums.sh
sha256=$(sha256_command)

# content is the digest of the inputs' names and bytes, which decides whether the gate is built: a file written again as it was (the
# step `curve tables` puts the library's tables back) is newer than the stamp and is no change. It is the digest of a line `<name>
# <SHA-256>` for each input in the order of their names, which tools/gate.ps1 writes as well, so that on Windows the two scripts keep
# one stamp of bin/gate.exe.
content() {
	inputs | LC_ALL=C sort | tr '\n' '\0' | xargs -0 $sha256 | sed 's/^\([0-9a-f]*\) [ *]\(.*\)$/\2 \1/' | $sha256 | cut -c1-64
}

# Started under a running gate (a step of it runs this script, as the gate's own tests do), the gate is the executable that runs, which
# a build would write over: it is run as it is.
if [ -z "$under_gate" ]; then
	# The listing, the inputs' names, and no input newer than the stamp say that nothing changed, at no measurable cost.
	listing=$( { echo "$gate $builder"; inputs | LC_ALL=C sort; } | cksum)
	kept_listing=
	kept_content=
	if [ -f "$stamp" ]; then
		{ read -r kept_listing || true; read -r kept_content || true; } < "$stamp"
	fi
	if [ ! -x "$gate" ] || [ "$kept_listing" != "$listing" ] || [ -n "$(inputs -newer "$stamp" | head -n 1)" ]; then
		mkdir -p bin
		# The stamp is dated from before the content is read, so that a file written from then on is newer than it. The time is UTC's,
		# which no change of the clocks moves.
		read_at=$(TZ=UTC0 date '+%Y%m%d%H%M.%S')
		built=$(content)
		if [ ! -x "$gate" ] || [ "$kept_content" != "$built" ]; then
			rm -f "$stamp"
			build_status=0
			env $builder_env "$builder" build tools/gate --no-debug-info $builder_flags --output="$gate" || build_status=$?
			if [ "$build_status" -ne 0 ]; then
				seed_tag=$(bash tools/scripts/fetch-seed.sh --print-record --output="$builder" 2>/dev/null) || seed_tag=none
				[ -n "$seed_tag" ] || seed_tag=none
				echo "tools/gate.sh: $builder build tools/gate failed (exit $build_status, seed $seed_tag)" >&2
				exit 1
			fi
			# A source changed while tools/gate/ was built leaves no stamp, so the next run builds it again.
			[ "$(content)" = "$built" ] || built=
		fi
		if [ -n "$built" ]; then
			printf '%s\n%s\n' "$listing" "$built" > "$stamp"
			TZ=UTC0 touch -t "$read_at" "$stamp"
		fi
	fi
fi
exec "$gate" "$@"
