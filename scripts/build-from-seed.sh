#!/usr/bin/env bash
#
# Build this tree's compiler from the pinned seed at `.bootstrap/maxon` (`scripts/seed-tag`, placed by
# `scripts/fetch-seed.sh`): the seed builds `C1`, and `C1` builds the compiler into `maxon-bin/.maxon/`, as
# `gate build` does. Prints the result's `maxon version`. It is the one build of the compiler that runs on every
# target, arm64 Linux included, where the gate has no seed: the seed also builds `gate/` so that the arguments of
# both builds are the gate's own (`gate selfargs`: the version defines of HEAD and `--hash-env`), and the version the
# compiler reports is the one derived from the ref (a tag `v<version>` or a branch `release/<version>`).
#
# ⛔ A TREE DECLARING WHAT THE PINNED SEED DOES NOT KNOW CANNOT BE BUILT BY IT: the cure is a new seed frozen from
# a commit the old seed builds (`seed.ps1`, maxon-bin/AGENTS.md), which the refused change then lands on.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$repo_root"
. scripts/lib/host-binaries.sh

maxon_require_long_paths build-from-seed.sh || exit 1

seed="$(maxon_downloaded_path)"
built="$(maxon_compiler_path)"
[ -x "$seed" ] || { echo "build-from-seed.sh: no seed at $seed — run scripts/fetch-seed.sh" >&2; exit 1; }

mkdir -p bin "$(dirname "$built")"
gate="bin/gate-from-seed$MAXON_EXE_EXT"
c1="bin/c1$MAXON_EXE_EXT"
"$seed" build gate --output="$gate"

build_with() {
	local compiler="$1" output="$2" args=()
	mapfile -t args < <("$gate" selfargs "$compiler" "$output" | tr -d '\r')
	[ "${#args[@]}" -gt 0 ] || { echo "build-from-seed.sh: gate selfargs gave no arguments" >&2; exit 1; }
	"$compiler" "${args[@]}"
}

build_with "$seed" "$c1"
build_with "$c1" "$built"
rm -f "$c1" "$gate"
"$built" version
