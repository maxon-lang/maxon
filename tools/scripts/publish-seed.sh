#!/usr/bin/env bash
#
# Publish what `tools/scripts/freeze-seed.sh` wrote as the `seed-*` pre-release it names, and pin it: the tag is cut at HEAD and pushed, the
# release is created through the REST API (some sessions cannot reach GraphQL), the four archives and SHA256SUMS are uploaded, and
# `tools/scripts/seed-tag` is written. The pin is left for the caller to commit. Needs an authenticated `gh`.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
. tools/scripts/lib/host-binaries.sh
. tools/scripts/lib/archive.sh
. tools/scripts/lib/checksums.sh
. tools/scripts/lib/seed.sh

tag_file="$SeedWorkDirectory/tag"
[ -s "$tag_file" ] || { echo "publish-seed.sh: $tag_file is missing — run tools/scripts/freeze-seed.sh first" >&2; exit 1; }
tag="$(cat "$tag_file")"

seed_release_require_assets "$tag"
seed_release_published "$tag" && { echo "publish-seed.sh: $tag is already published" >&2; exit 1; }

# HEAD is what is tagged, and in the middle of a rebase or the like it may hold a part of the branch.
sh ./tools/gate.sh settled
case "$(git rev-parse HEAD)" in
	"${tag##*-}"*) ;;
	*) echo "publish-seed.sh: HEAD is not the commit that $tag was frozen from — run tools/scripts/freeze-seed.sh again" >&2; exit 1 ;;
esac

git tag "$tag" HEAD
git push origin "refs/tags/$tag"
seed_release_create "$tag" || { echo "publish-seed.sh: creating the release $tag failed" >&2; exit 1; }
printf '%s\n' "$tag" > "$SeedPinFile"
echo "publish-seed.sh: published $tag and wrote $SeedPinFile; commit the pin"