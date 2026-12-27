# WHAT A BOOTSTRAP SEED IS CALLED AND WHERE ITS PIECES LIVE — written ONCE, for every script that
# pins, fetches or proves one, so no two of them disagree about a tag or a path.
#
# ⭐ A SEED IS ONE DIRECTORY, `lib-<tag>-<target>/`: the compiler, the `runtime/` and `stdlib/` of its release,
# which the compiler finds by walking up from itself, and beside the compiler the record `<tag> <target>`.
# It is put in place by a rename of the whole. Each target has its own: Windows and WSL share one
# checkout's `.bootstrap/`, and neither may replace the other's.

# Sourced here, not left to the caller: `mac-host.sh` and benchrun's harness source this file alone.
. tools/scripts/lib/host-binaries.sh
. tools/scripts/lib/checksums.sh
. tools/scripts/lib/download.sh

SeedPinFile="tools/scripts/seed-tag"
SeedDirectory=".bootstrap"
SeedLibraryPrefix="lib-"
SeedRecordSuffix=".tag"
SeedExitNotCurrent=10
SeedDownloadBase="https://github.com/maxon-lang/maxon/releases/download"
SeedExitNotPublished=44
SeedHttpNotFound=404
SeedCurlCannotRead=37

seed_pinned_tag() {
	local caller="${1:-${0##*/}}" pin_file="${2:-$SeedPinFile}" tag

	[ -f "$pin_file" ] || { echo "$caller: $pin_file is missing — it names the seed release this tree is built with" >&2; return 1; }
	tag="$(tr -d '[:space:]' < "$pin_file")"
	[ -n "$tag" ] || { echo "$caller: $pin_file is empty" >&2; return 1; }
	printf '%s' "$tag"
}

# Whether the record at $1 is the one line $2 and nothing after it. Another fetch may rename it away at any time, so one that
# cannot be opened is none.
seed_record_is() {
	local line="" extra=""

	{
		IFS= read -r line || [ -n "$line" ] || return 1
		! IFS= read -r extra && [ -z "$extra" ] || return 1
	} 2>/dev/null < "$1" || return 1

	[ "${line%$'\r'}" = "$2" ]
}

# The staging of the seed of a tag for a target below a directory.
seed_library_directory() {
	printf '%s/%s%s-%s' "$1" "$SeedLibraryPrefix" "$2" "$3"
}

# Whether the staging $1 holds the seed of the tag $2 for this host's target $3 installed whole: its record names them,
# and the compiler, runtime/ and stdlib/ are there.
seed_installed_whole() {
	local compiler="$1/maxon$MAXON_EXE_EXT" directory

	[ -f "$compiler" ] || return 1

	for directory in $MaxonLibraryDirectories; do
		[ -d "$1/$directory" ] || return 1
	done

	seed_record_is "$compiler$SeedRecordSuffix" "$2 $3"
}

# The staging in this checkout, from its root, of the seed that the pin file $1 names for this host; SeedExitNotCurrent
# where it is not installed whole.
seed_current_staging() {
	local tag target directory

	tag="$(seed_pinned_tag seed_current_staging "$1")" || return 1
	target="$(maxon_host_target)" || return 1
	directory="$(seed_library_directory "$SeedDirectory" "$tag" "$target")"
	seed_installed_whole "$directory" "$tag" "$target" || return "$SeedExitNotCurrent"
	printf '%s' "$directory"
}

# ⭐ A PUBLISHED RELEASE IS READ FROM ITS PUBLIC URL, `<base>/<tag>/<asset>`, with no credentials and no `gh`: a developer
# who has never signed in to GitHub builds the tree. MAXON_DOWNLOAD_BASE names another base (the variable of install.sh and
# install.ps1: a mirror, a fork, a test's `file://` directory); only the default is held to https and TLS 1.2.
seed_download_base() {
	local base="${MAXON_DOWNLOAD_BASE:-$SeedDownloadBase}"

	printf '%s' "${base%/}"
}

# Fetches the release's asset into destination, asking again after a 5xx answer or a cut connection (`download_get`). Returns 0
# when it was written, SeedExitNotPublished when the release holds none such, and 1, saying why, for any other failure: a refused
# connection says nothing about whether the release exists.
seed_release_get() {
	local tag="$1" asset="$2" destination="$3" url limits=()

	url="$(seed_release_url "$tag" "$asset")"
	[ -n "${MAXON_DOWNLOAD_BASE:-}" ] || limits=(--proto '=https' --tlsv1.2)

	if download_get "$url" "$destination" ${limits[@]+"${limits[@]}"}; then
		return 0
	fi

	rm -f "$destination"

	if [ "$DownloadCurlExit" = "$SeedCurlCannotRead" ] || { [ "$DownloadCurlExit" = 0 ] && [ "$DownloadStatus" = "$SeedHttpNotFound" ]; }; then
		return "$SeedExitNotPublished"
	fi

	echo "${0##*/}: cannot read $url ($(download_answer))" >&2
	return 1
}

# The archive a tag publishes for a target: a release's tag is `v<version>` and its archives are named by the version, a seed's
# archives by its own tag.
seed_archive_file() {
	local tag="$1" target="$2"

	case "$tag" in
		v[0-9]*) tag="${tag#v}" ;;
	esac

	maxon_archive_file "$tag" "$target"
}

seed_release_url() {
	printf '%s/%s/%s' "$(seed_download_base)" "$1" "$2"
}

# Downloads the release's SHA256SUMS and then its archive for the target into the directory. A release is published when its
# SHA256SUMS is: the archives are checked against it, so a release without one is not a seed.
seed_release_download() {
	local tag="$1" target="$2" directory="$3" asset found=0

	seed_release_get "$tag" "$ChecksumsAsset" "$directory/$ChecksumsAsset" || found=$?

	if [ "$found" = "$SeedExitNotPublished" ]; then
		echo "${0##*/}: $tag is not published in this repository (not found: $(seed_release_url "$tag" "$ChecksumsAsset"))" >&2
		return 1
	fi

	[ "$found" = 0 ] || return 1
	asset="$(seed_archive_file "$tag" "$target")" || return 1
	found=0
	seed_release_get "$tag" "$asset" "$directory/$asset" || found=$?

	if [ "$found" = "$SeedExitNotPublished" ]; then
		echo "${0##*/}: $tag publishes no $asset (not found: $(seed_release_url "$tag" "$asset"))" >&2
		return 1
	fi

	[ "$found" = 0 ]
}
