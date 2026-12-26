#!/usr/bin/env bash
#
# Download one asset of a published release into a directory, from the release's public URL
# (`<base>/<tag>/<asset>`, `seed_download_base` in `lib/seed.sh`: needs `curl`, no sign-in and no `gh`;
# MAXON_DOWNLOAD_BASE names another base). It is the door of the workflows' downloads of a release's
# archives and SHA256SUMS, and asks again after a 5xx answer or a cut connection as every download does
# (`download_get` in `lib/download.sh`); a 404 or another client error fails at once, naming the URL.
#
# Usage:
#   tools/scripts/fetch-release-asset.sh TAG ASSET DIRECTORY    # DIRECTORY/ASSET, DIRECTORY made when absent

set -euo pipefail

caller_dir="$(pwd)"
repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
. tools/scripts/lib/seed.sh

[ "$#" -eq 3 ] || { echo "fetch-release-asset.sh: usage: fetch-release-asset.sh TAG ASSET DIRECTORY" >&2; exit 2; }

tag="$1"
asset="$2"
directory="$3"

case "$directory" in
	/*|[A-Za-z]:*) ;;
	*) directory="$caller_dir/$directory" ;;
esac

mkdir -p "$directory"
found=0
seed_release_get "$tag" "$asset" "$directory/$asset" || found=$?

if [ "$found" = "$SeedExitNotPublished" ]; then
	echo "fetch-release-asset.sh: $tag publishes no $asset (not found: $(seed_release_url "$tag" "$asset"))" >&2
	exit 1
fi

exit "$found"
