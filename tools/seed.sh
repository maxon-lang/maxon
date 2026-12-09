#!/bin/sh
# Freezes this tree's compiler as the bootstrap seed and publishes it, as tools/seed.ps1 does on Windows: gate chain (the seed that builds
# the tree reproduces itself), gate build (maxon-bin/.maxon/maxon through C1), tools/scripts/freeze-seed.sh (that compiler builds maxon-bin/
# for each target, packaged; this script's arguments go to it), tools/scripts/publish-seed.sh (the `seed-*` pre-release, and
# tools/scripts/seed-tag written for the caller to commit). No binary is committed. The first step that fails ends it with its exit
# code. Needs an authenticated gh.
set -e
cd "$(dirname "$0")/.."

./tools/gate.sh chain
./tools/gate.sh build
bash tools/scripts/freeze-seed.sh "$@"
exec bash tools/scripts/publish-seed.sh
