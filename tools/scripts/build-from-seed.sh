#!/usr/bin/env bash
#
# Build this tree's compiler from the pinned seed at `.bootstrap/maxon` (`tools/scripts/seed-tag`, placed by
# `tools/scripts/fetch-seed.sh`): the seed builds `C1` against its release's own `runtime/` and `stdlib/`, and `C1` builds
# the compiler into `maxon-bin/.maxon/` against the tree's, as `gate build` does. Prints the result's `maxon version`. It is the one build of the compiler that runs on every
# target, arm64 Linux included, where the gate has no seed: the seed also builds `tools/gate/` so that the arguments of
# both builds are the gate's own (`gate selfargs`: the version defines of HEAD and `--hash-env`), and the version the
# compiler reports is the one derived from the ref (a tag `v<version>` or a branch `release/<version>`).
#
# ⛔ A `maxon-bin/` OR `tools/gate/` USING WHAT THE PINNED SEED AND ITS LIBRARY DO NOT HAVE CANNOT BE BUILT BY IT: the cure
# is a new seed frozen from a commit the old seed builds (`tools/seed.ps1`, `tools/seed.sh`, maxon-bin/AGENTS.md), which the
# refused change then lands on. The tree's `runtime/` and `stdlib/` are compiled by `C1` alone.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
. tools/scripts/lib/seed.sh
. tools/scripts/lib/selfargs.sh

maxon_require_long_paths build-from-seed.sh || exit 1

seed="$(maxon_downloaded_path)"
built="$(maxon_compiler_path)"
seed_require_current build-from-seed.sh "$seed" || exit 1
# The gate and C1 are built by the copy of the seed beside its release's own runtime/ and stdlib/, as tools/gate.sh builds the gate.
tag="$(seed_pinned_tag build-from-seed.sh)"
target="$(maxon_host_target)"
seed_library_is_current "$seed" "$tag" "$target" || { echo "build-from-seed.sh: $(seed_library_directory "$seed" "$tag" "$target") records no staging of $tag $target — run tools/scripts/fetch-seed.sh" >&2; exit 1; }
library_seed="$(seed_library_seed "$seed" "$tag" "$target")"
[ -x "$library_seed" ] || { echo "build-from-seed.sh: $tag carries no runtime/ and stdlib/, and C1 and tools/gate/ are built against no other library: renew the seed, ./tools/seed.sh (tools/seed.ps1 on Windows)" >&2; exit 1; }

mkdir -p bin "$(dirname "$built")"
# The seed runs with the build cache off: a frozen compiler never reads or writes one (docs/COMPILER.md, "Build cache").
gate="bin/gate-from-seed$MAXON_EXE_EXT"
c1="bin/c1$MAXON_EXE_EXT"
# A build by the seed is given --bootstrap, and no other build is (docs/COMPILER.md, "Use").
MAXON_RUN_CACHE_ROOT=off "$library_seed" build tools/gate --no-debug-info --bootstrap --output="$gate"

build_with() {
	local compiler="$1" output="$2"
	shift 2
	maxon_selfargs build-from-seed.sh "$gate" selfargs "$compiler" "$output" "$@" || exit 1
	"$compiler" "${maxon_selfargs_out[@]}"
}

MAXON_RUN_CACHE_ROOT=off build_with "$library_seed" "$c1" --bootstrap
build_with "$c1" "$built"
rm -f "$c1" "$gate"
"$built" version
