# WHAT A BOOTSTRAP SEED IS CALLED AND WHERE ITS PIECES LIVE — written ONCE, for every script that
# freezes, proves, publishes, pins or fetches one, so no two of them disagree about a tag or a path.

# Sourced here, not left to the caller: `mac-host.sh` sources this file alone.
. tools/scripts/lib/host-binaries.sh
. tools/scripts/lib/checksums.sh

SeedTagPrefix="seed"
SeedPinFile="tools/scripts/seed-tag"
SeedRecordSuffix=".tag"
SeedExitNotCurrent=10
SeedCommitAbbreviation=12
SeedDateFormat="%Y-%m-%d"
SeedDatePattern="[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]"
SeedWorkDirectory="temp/seed"
SeedDistDirectory="$SeedWorkDirectory/dist"
SeedChecksumsFile="$SeedDistDirectory/$ChecksumsAsset"
SeedNotesFile="$SeedDistDirectory/NOTES.md"
SeedRepoApi="repos/{owner}/{repo}"
GhUploadHost="https://uploads.github.com"
GhNotFound="(HTTP 404)"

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

# Delete the record before renaming the binary and write it after, so a crash leaves no record
# and the slot reads as stale.
seed_install_binary() {
	local staged="$1" seed="$2" tag="$3" target="$4" record

	record="$(seed_record_path "$seed")"
	mkdir -p "$(dirname "$seed")" || return 1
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
	seed_is_current "$source_seed" "$dest_tag" "$host_target" || return "$SeedExitNotCurrent"

	dest_seed="$(maxon_downloaded_path "$dest_root")"
	mkdir -p "$(dirname "$dest_seed")" || return 1
	cp "$source_seed" "$dest_seed.partial" || { rm -f "$dest_seed.partial"; return 1; }
	chmod +x "$dest_seed.partial" || { rm -f "$dest_seed.partial"; return 1; }
	seed_install_binary "$dest_seed.partial" "$dest_seed" "$dest_tag" "$host_target" || { rm -f "$dest_seed.partial"; return 1; }
	echo "$dest_seed is $dest_tag ($host_target), copied from $source_seed"
}

# ⚠ Only a 404 answers no. Any other failure of `gh` — no network, no authentication — says nothing about
# whether the release exists, so it stops the script. Every call here is REST, because `gh release` needs
# GitHub GraphQL, which some sessions cannot reach. Sets SeedReleaseId.
seed_release_published() {
	local tag="$1" lookup

	lookup="$(gh api "$SeedRepoApi/releases/tags/$tag" --jq .id 2>&1)" && { SeedReleaseId="$lookup"; return 0; }
	[[ "$lookup" != *"$GhNotFound"* ]] || return 1

	echo "$(basename "$0"): cannot read the release $tag: $lookup" >&2
	exit 1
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
	local target="$1" directory="$2" listing asset_id name

	listing="$(gh api "$SeedRepoApi/releases/$SeedReleaseId" --jq '.assets[] | "\(.id)\t\(.name)"')" || return 1

	while IFS=$'\t' read -r asset_id name; do
		case "$name" in
			*"$target"* | "$ChecksumsAsset")
				gh api -H "Accept: application/octet-stream" "$SeedRepoApi/releases/assets/$asset_id" > "$directory/$name" || return 1
				;;
		esac
	done < <(printf '%s\n' "$listing")
}
