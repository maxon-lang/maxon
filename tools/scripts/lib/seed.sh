# WHAT A BOOTSTRAP SEED IS CALLED AND WHERE ITS PIECES LIVE — written ONCE, for every script that
# freezes, proves, publishes, pins or fetches one, so no two of them disagree about a tag or a path.

# Sourced here, not left to the caller: `mac-host.sh` and benchrun's harnesses source this file alone.
. tools/scripts/lib/host-binaries.sh
. tools/scripts/lib/checksums.sh
. tools/scripts/lib/system-temp.sh
. tools/scripts/lib/download.sh

SeedTagPrefix="seed"
SeedPinFile="tools/scripts/seed-tag"
SeedRecordSuffix=".tag"
SeedExitNotCurrent=10
SeedStageSuffix=".partial"
SeedLockSuffix=".lock"
SeedLockOwnerFile="owner"
SeedLockPollSeconds="0.1"
SeedLockUnownedPolls=100
SeedHeldSuffix=".held"
SeedLibraryPrefix="lib-"
SeedCommitAbbreviation=12
SeedDateFormat="%Y-%m-%d"
SeedDatePattern="[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]"
SeedWorkDirectory="temp/seed"
SeedDistDirectory="$SeedWorkDirectory/dist"
SeedChecksumsFile="$SeedDistDirectory/$ChecksumsAsset"
SeedNotesFile="$SeedDistDirectory/NOTES.md"
SeedRepoApi="repos/{owner}/{repo}"
GhUploadHost="https://uploads.github.com"
SeedDownloadBase="https://github.com/maxon-lang/maxon/releases/download"
SeedExitNotPublished=44
SeedHttpNotFound=404
SeedCurlCannotRead=37
SeedDiscard="/dev/null"

# The commit in the tag keeps two freezes on one day apart.
seed_tag() {
	local date_stamp="$1" commit="$2"
	printf '%s-%s-%s' "$SeedTagPrefix" "$date_stamp" "${commit:0:$SeedCommitAbbreviation}"
}

seed_record_path() {
	printf '%s%s' "$1" "$SeedRecordSuffix"
}

seed_pinned_tag() {
	local caller="${1:-$(basename "$0")}" pin_file="${2:-$SeedPinFile}" tag

	[ -f "$pin_file" ] || { echo "$caller: $pin_file is missing — it names the seed release this tree is built with" >&2; return 1; }
	tag="$(tr -d '[:space:]' < "$pin_file")"
	[ -n "$tag" ] || { echo "$caller: $pin_file is empty" >&2; return 1; }
	printf '%s' "$tag"
}

seed_read_record() {
	local record line extra tag target rest

	record="$(seed_record_path "$1")"
	[ -f "$record" ] || return 1
	IFS= read -r line < "$record" || [ -n "$line" ] || return 1

	if { IFS= read -r _; IFS= read -r extra || [ -n "$extra" ]; } < "$record"; then
		return 1
	fi

	line="${line%$'\r'}"
	IFS=' ' read -r tag target rest <<< "$line"
	[ -n "$tag" ] && [ -n "$target" ] && [ -z "$rest" ] && [ "$line" = "$tag $target" ] || return 1
	printf '%s' "$line"
}

seed_is_current() {
	local seed="$1" expected_tag="$2" expected_target="$3" record

	[ -f "$seed" ] && [ -x "$seed" ] || return 1
	record="$(seed_read_record "$seed")" || return 1
	[ "$record" = "$expected_tag $expected_target" ]
}

# ⛔ A lock's owner file names the HOST's process id, which on Windows is the Windows pid and never the MSYS one:
# tools/scripts/fetch-seed.ps1 takes and reads the same locks, and a bash waiter must see its owner alive.
seed_process_id() {
	if [ "$MAXON_HOST_IS_WINDOWS" = 1 ]; then
		cat "/proc/$1/winpid"
	else
		printf '%s' "$1"
	fi
}

# `ps` lists MSYS processes alone, `ps -W` all, with the Windows pid in its fourth column.
seed_process_alive() {
	if [ "$MAXON_HOST_IS_WINDOWS" = 1 ]; then
		ps -W | awk -v pid="$1" '$4 == pid { found = 1 } END { exit !found }'
	else
		kill -0 "$1" 2>/dev/null
	fi
}

# Waits while another process holds the lock. A lock whose owner has ended (killed outright, so its
# trap never ran) is refused with the fix rather than taken: two waiters that both took it would race.
seed_lock_acquire() {
	local lock="$1" owner unowned_polls=0

	until mkdir "$lock" 2>/dev/null; do
		owner="$(cat "$lock/$SeedLockOwnerFile" 2>/dev/null)" || owner=""

		if [ -z "$owner" ]; then
			unowned_polls=$((unowned_polls + 1))
			[ "$unowned_polls" -lt "$SeedLockUnownedPolls" ] \
				|| { echo "$(basename "$0"): $lock names no owner process — remove $lock and retry" >&2; return 1; }
		elif ! seed_process_alive "$owner"; then
			echo "$(basename "$0"): $lock is held by process $owner, which has ended — remove $lock and retry" >&2
			return 1
		fi

		sleep "$SeedLockPollSeconds"
	done

	printf '%s\n' "$(seed_process_id "$$")" > "$lock/$SeedLockOwnerFile"
}

# test-seed-slot.sh holds an install here, inside the lock, to order a concurrent fetch against it.
seed_install_hold() {
	[ -n "${MAXON_SEED_INSTALL_HOLD:-}" ] || return 0
	: > "$MAXON_SEED_INSTALL_HOLD$SeedHeldSuffix"

	until [ -e "$MAXON_SEED_INSTALL_HOLD" ]; do
		sleep "$SeedLockPollSeconds"
	done
}

# Runs the command with its arguments in a subshell that holds lock (seed_lock_acquire) and releases it however
# the subshell ends.
seed_under_lock() {
	local lock="$1"
	shift

	(
		held=0
		trap '[ "$held" = 0 ] || rm -rf "$lock"' EXIT
		trap 'exit 129' HUP
		trap 'exit 130' INT
		trap 'exit 143' TERM
		seed_lock_acquire "$lock" || exit 1
		held=1
		"$@"
	)
}

# Installs under the slot's lock, so that callers fetching into one slot at once (a launcher and the
# gate's `librarySeed` on a fresh tree) never interleave. A slot already holding the release is kept:
# its bytes are that release's, and replacing them would open a window with no record, in which a
# concurrent reader sees the slot as stale (and on Windows the rename fails while the seed runs).
# Otherwise the record is deleted before the rename and written after, so a crash leaves no record
# and the slot reads as stale. The staged file is consumed either way.
seed_install_binary() {
	mkdir -p "$(dirname "$2")" || return 1
	seed_under_lock "$2$SeedLockSuffix" seed_replace_binary "$@"
}

seed_replace_binary() {
	local staged="$1" seed="$2" tag="$3" target="$4" record

	record="$(seed_record_path "$seed")"
	seed_install_hold

	if seed_is_current "$seed" "$tag" "$target"; then
		rm -f "$staged"
		return 0
	fi

	rm -f "$record" || return 1

	if ! mv -f "$staged" "$seed"; then
		if [ "$MAXON_HOST_IS_WINDOWS" = 1 ] && [ -f "$staged" ] && [ -e "$seed" ]; then
			echo "$(basename "$0"): cannot replace $seed — on Windows a likely cause is that the seed binary is in use (for example by another build or an editor's language server); stop it and retry" >&2
		fi

		return 1
	fi

	printf '%s %s\n' "$tag" "$target" > "$record.partial" || { rm -f "$record.partial"; return 1; }
	mv -f "$record.partial" "$record" || { rm -f "$record.partial"; return 1; }
}

# Each call stages its own copy beside the seed (a rename crosses no file system), so concurrent
# callers never write, rename or clean up each other's.
seed_install_from() {
	local source="$1" seed="$2" tag="$3" target="$4" staged

	mkdir -p "$(dirname "$seed")" || return 1
	staged="$(mktemp "$seed$SeedStageSuffix.XXXXXX")" || return 1
	temp_register "$staged"
	cp "$source" "$staged" && chmod +x "$staged" && seed_install_binary "$staged" "$seed" "$tag" "$target"
}

# Installs another slot's seed, which its record must say is the release, into the seed's slot, and its library's
# staging with it where the other slot has one.
seed_install_copy() {
	local source="$1" seed="$2" tag="$3" target="$4" record

	[ -f "$source" ] && record="$(seed_read_record "$source")" && [ "$record" = "$tag $target" ] || return "$SeedExitNotCurrent"
	seed_install_from "$source" "$seed" "$tag" "$target" || return 1
	seed_library_is_current "$source" "$tag" "$target" || return 0
	seed_install_library "$(seed_library_directory "$source" "$tag" "$target")" "$seed" "$tag" "$target"
}

# ⭐ A SEED'S OWN LIBRARY IS STAGED IN `lib-<tag>-<target>/` BESIDE ITS SLOT: a second copy of the seed with the `runtime/` and
# `stdlib/` its archive carries beside it, where that copy finds them by walking up from itself, as the seed in the
# slot finds the tree's. It is a directory below the slot's, never the slot's own directory: a `stdlib/` beside the
# slot would be the one the seed in it compiles against. The copy's record says that the staging of the tag and
# target is complete; a release whose archive carries no library leaves that record alone, without the copy. Each target
# has its own: Windows and WSL share one checkout's slot directory, and neither may replace the other's staging.
seed_library_directory() {
	printf '%s/%s%s-%s' "$(dirname "$1")" "$SeedLibraryPrefix" "$2" "$3"
}

seed_library_seed() {
	printf '%s/maxon%s' "$(seed_library_directory "$1" "$2" "$3")" "$(maxon_target_exe_ext "$3")"
}

seed_library_is_current() {
	local record

	record="$(seed_read_record "$(seed_library_seed "$1" "$2" "$3")")" || return 1
	[ "$record" = "$2 $3" ]
}

# Stages the library of the seed in source, a directory holding it and, where its release carries one, the library
# beside it, for the slot seed; a source holding a part of the library and not the rest is refused.
seed_install_library() {
	local source="$1" seed="$2" tag="$3" target="$4" library name staged directory held="" missing=""

	library="$(seed_library_directory "$seed" "$tag" "$target")"
	name="$(basename "$(seed_library_seed "$seed" "$tag" "$target")")"

	for directory in $MaxonLibraryDirectories; do
		if [ -d "$source/$directory" ]; then
			held="$held $directory/"
		else
			missing="$missing $directory/"
		fi
	done

	if [ -n "$held" ] && [ -n "$missing" ]; then
		echo "$(basename "$0"): the seed $tag ($target) carries$held but not$missing" >&2
		return 1
	fi

	mkdir -p "$(dirname "$seed")" || return 1
	staged="$(mktemp -d "$library$SeedStageSuffix.XXXXXX")" || return 1
	temp_register "$staged"

	if [ -n "$held" ]; then
		for directory in $MaxonLibraryDirectories; do
			cp -R "$source/$directory" "$staged/$directory" || return 1
		done

		cp "$source/$name" "$staged/$name" && chmod +x "$staged/$name" || return 1
	fi

	printf '%s %s\n' "$tag" "$target" > "$(seed_record_path "$staged/$name")" || return 1
	seed_under_lock "$library$SeedLockSuffix" seed_replace_library "$staged" "$seed" "$tag" "$target"
}

# Replaces the staging of the tag with staged, under its lock, and removes every other staging of the target beside the slot.
seed_replace_library() {
	local staged="$1" seed="$2" tag="$3" target="$4" library name other record

	library="$(seed_library_directory "$seed" "$tag" "$target")"
	name="$(basename "$(seed_library_seed "$seed" "$tag" "$target")")"

	if seed_library_is_current "$seed" "$tag" "$target"; then
		rm -rf "$staged"
		return 0
	fi

	if ! { rm -rf "$library" && mv "$staged" "$library"; }; then
		echo "$(basename "$0"): cannot replace $library — on Windows a likely cause is that its seed is in use; stop it and retry" >&2
		return 1
	fi

	for other in "$(dirname "$seed")/$SeedLibraryPrefix"*; do
		case "$other" in
			"$library" | *"$SeedStageSuffix".* | *"$SeedLockSuffix") continue ;;
		esac

		record="$(seed_read_record "$other/$name")" || continue
		[ "${record##* }" = "$target" ] || continue
		rm -rf "$other" || echo "$(basename "$0"): cannot remove $other, the library of another seed — remove it once nothing runs from it" >&2
	done
}

seed_require_current() {
	local caller="$1" seed="$2" expected_target expected_tag record

	expected_tag="$(seed_pinned_tag "$caller")" || return 1
	expected_target="${3:-$(maxon_host_target)}" || return 1

	if seed_is_current "$seed" "$expected_tag" "$expected_target"; then
		return 0
	fi

	if [ ! -f "$seed" ] || [ ! -x "$seed" ]; then
		echo "$caller: no seed at $seed (recorded: none; pinned: $expected_tag $expected_target) — run tools/scripts/fetch-seed.sh" >&2
		return 1
	fi

	if ! record="$(seed_read_record "$seed")"; then
		echo "$caller: seed at $seed has no valid record (recorded: none; pinned: $expected_tag $expected_target) — run tools/scripts/fetch-seed.sh" >&2
		return 1
	fi

	echo "$caller: seed at $seed is $record, not the pinned $expected_tag $expected_target — run tools/scripts/fetch-seed.sh" >&2
	return 1
}

seed_copy_if_current() {
	local source_root="$1" dest_root="$2" dest_tag host_target source_seed dest_seed

	dest_tag="$(seed_pinned_tag seed_copy_if_current "$dest_root/$SeedPinFile")" || return 1
	host_target="$(maxon_host_target)" || return 1
	source_seed="$(maxon_downloaded_path "$source_root")"
	dest_seed="$(maxon_downloaded_path "$dest_root")"
	seed_install_copy "$source_seed" "$dest_seed" "$dest_tag" "$host_target" || return
	echo "$dest_seed is $dest_tag ($host_target), copied from $source_seed"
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

	[ "$destination" = "$SeedDiscard" ] || rm -f "$destination"

	if [ "$DownloadCurlExit" = "$SeedCurlCannotRead" ] || { [ "$DownloadCurlExit" = 0 ] && [ "$DownloadStatus" = "$SeedHttpNotFound" ]; }; then
		return "$SeedExitNotPublished"
	fi

	echo "$(basename "$0"): cannot read $url ($(download_answer))" >&2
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

# A release is published when its SHA256SUMS is: the archives are checked against it, so a release without one is not a seed.
# Sets SeedReleaseTag for seed_release_download.
seed_release_published() {
	local tag="$1" found=0

	seed_release_get "$tag" "$ChecksumsAsset" "$SeedDiscard" || found=$?
	[ "$found" != "$SeedExitNotPublished" ] || return 1
	[ "$found" = 0 ] || exit 1
	SeedReleaseTag="$tag"
}

seed_release_require_assets() {
	local tag="$1" target archive file

	seed_release_assets=()

	for target in $MaxonTargets; do
		archive="$(maxon_archive_file "$tag" "$target")"
		seed_release_assets+=("$SeedDistDirectory/$archive")
	done

	seed_release_assets+=("$SeedChecksumsFile")

	for file in "$SeedNotesFile" "${seed_release_assets[@]}"; do
		[ -s "$file" ] || { echo "$(basename "$0"): $file is missing or empty — $tag cannot be published" >&2; exit 1; }
	done
}

seed_release_create() {
	local tag="$1" repository file

	gh api "$SeedRepoApi/git/ref/tags/$tag" --silent \
		|| { echo "$(basename "$0"): the tag $tag is not on the remote — $tag cannot be published" >&2; return 1; }
	repository="$(gh api "$SeedRepoApi" --jq .full_name)" || return 1
	SeedReleaseId="$(gh api "$SeedRepoApi/releases" -f tag_name="$tag" -F prerelease=true \
		-f name="Maxon bootstrap seed ${tag#"$SeedTagPrefix-"}" -F body=@"$SeedNotesFile" --jq .id)" || return 1

	for file in "${seed_release_assets[@]}"; do
		gh api --method POST -H "Content-Type: application/octet-stream" --input "$file" --silent \
			"$GhUploadHost/repos/$repository/releases/$SeedReleaseId/assets?name=$(basename "$file")" || return 1
	done
}

seed_release_delete() {
	gh api --method DELETE "$SeedRepoApi/releases/$SeedReleaseId" --silent
}

seed_release_download() {
	local target="$1" directory="$2" asset found

	for asset in "$(seed_archive_file "$SeedReleaseTag" "$target")" "$ChecksumsAsset"; do
		found=0
		seed_release_get "$SeedReleaseTag" "$asset" "$directory/$asset" || found=$?

		if [ "$found" = "$SeedExitNotPublished" ]; then
			echo "$(basename "$0"): $SeedReleaseTag publishes no $asset (not found: $(seed_release_url "$SeedReleaseTag" "$asset"))" >&2
			return 1
		fi

		[ "$found" = 0 ] || return 1
	done
}
