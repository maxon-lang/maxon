#!/bin/sh
# The gate, tools/gate/ (tools/gate/README.md), started on Linux and macOS: every command of it, `./tools/gate.sh <command> [arguments]`, as
# tools/gate.ps1 starts it on Windows. It builds tools/gate/ with the host's seed, against the runtime/ and stdlib/ that the seed's release
# carries, into bin/gate when the content of what that build reads (the files of tools/gate/, that runtime/ and stdlib/, and the seed) is not
# what bin/gate.fingerprint says it was, unless bin/gate runs above it
# (MAXON_RUNNING_GATE, the list of gates that every gate gives what it starts). Then it runs it in the repository's root with the arguments, a path in
# them taken from where it was started (MAXON_LAUNCH_DIR). Standard output is the gate's alone, which a caller may read: what the launcher's own
# fetch and build say goes to standard error. The steps belong to tools/gate/.
set -e
MAXON_LAUNCH_DIR=$(pwd)
export MAXON_LAUNCH_DIR
cd "$(dirname "$0")/.."

. tools/scripts/lib/host-binaries.sh
seed_target=$(maxon_host_target)
if [ "$MAXON_HOST_IS_WINDOWS" = 1 ]; then
	# PowerShell holds the shared gate's build lock. The shell passes the user's arguments directly to the gate.
	powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/gate.ps1 --prepare-gate-only >&2
	exec "bin/gate$MAXON_EXE_EXT" "$@"
fi

bash tools/scripts/fetch-seed.sh --if-stale >&2 || { echo "tools/gate.sh: tools/scripts/fetch-seed.sh failed (exit $?)" >&2; exit 1; }
# Even for suites, the gate must compile against the seed's library. The supplied compiler runs the suites.
library=.bootstrap/lib-$(tr -d '[:space:]' < tools/scripts/seed-tag)-$seed_target
builder=$library/maxon
if [ ! -f "$builder" ]; then
	printf '%s\n' "tools/gate.sh: the pinned seed carries no runtime/ and stdlib/ ($library holds only its record), and tools/gate/ is built against no other library: renew the seed, ./tools/seed.sh (.\\tools\\seed.ps1 on Windows)" >&2
	exit 1
fi

gate=bin/gate
# Each executable has its stamp: a checkout that both Windows and WSL run has two gates.
stamp=$gate.fingerprint
# The gate names itself by the physical path the system gives its executable.
gate_path=$(pwd -P)/$gate
running_gates=${MAXON_RUNNING_GATE:-}
under_gate=
case ":$running_gates:" in
	*":$gate_path:"*) under_gate=1 ;;
esac

# inputs lists what a build of tools/gate/ reads, but a directory whose name starts with a dot, which holds no module (`maxon test`
# stages a copy of the sources it tests in `.maxon/`).
inputs() {
	find "$builder" tools/gate "$library/runtime" "$library/stdlib" -name '.?*' -prune -o -type f "$@" -print
}

. tools/scripts/lib/checksums.sh
sha256=$(sha256_command)

# content is the digest of the inputs' names and bytes, which decides whether the gate is built: a file written again as it was (the
# step `curve tables` puts the library's tables back) is newer than the stamp and is no change. It is the digest of a line `<name>
# <SHA-256>` for each input in the order of their names.
content() {
	inputs | LC_ALL=C sort | tr '\n' '\0' | xargs -0 $sha256 | sed 's/^\([0-9a-f]*\) [ *]\(.*\)$/\2 \1/' | $sha256 | cut -c1-64
}

gate_current() {
	listing=$( { echo "$gate $builder"; inputs | LC_ALL=C sort; } | cksum)
	kept_listing=
	kept_content=
	# A builder can invalidate the stamp during the unlocked check.
	[ -x "$gate" ] || return 1
	{ read -r kept_listing && read -r kept_content; } 2>/dev/null < "$stamp" || return 1
	[ "$kept_listing" = "$listing" ] || return 1
	newer=$(inputs -newer "$stamp" 2>/dev/null) || return 1
	[ -z "$newer" ]
}

prepare_gate() {
	# Descriptor 9 stays open in this shell after the locking process exits, only until the stamp is published.
	case "$(uname -s)" in
		Darwin) /usr/bin/perl -e 'flock(STDIN, 2) or die "flock: $!"' <&9 ;;
		*) flock -x 9 ;;
	esac
	if ! gate_current; then
		mkdir -p bin
		# Only the holder touches the lock. Its timestamp dates the stamp from before the content read, at filesystem precision.
		touch "$gate_lock"
		built=$(content)
		if [ ! -x "$gate" ] || [ "$kept_content" != "$built" ]; then
			rm -f "$stamp"
			build_status=0
			seed_flags=$(cat tools/gate/seed-build-flags)
			# Unquoted: the file holds one flag to a word.
			MAXON_RUN_CACHE_ROOT=off "$builder" build tools/gate $seed_flags --output="$gate" >&2 || build_status=$?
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
			pending=$(mktemp "$stamp.XXXXXXXX")
			trap 'rm -f "$pending"' EXIT
			printf '%s\n%s\n' "$listing" "$built" > "$pending"
			touch -r "$gate_lock" "$pending"
			mv -f "$pending" "$stamp"
			trap - EXIT
		fi
	fi
}

# A nested gate already runs this executable. A current one can start without waiting for another reader.
if [ -z "$under_gate" ] && ! gate_current; then
	mkdir -p .bootstrap
	gate_lock=.bootstrap/gate.lock
	prepare_gate 9>>"$gate_lock"
fi
exec "$gate" "$@"
