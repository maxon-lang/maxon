# HOW THIS PROJECT MAKES AND UNPACKS AN ARCHIVE — written ONCE, for every script that makes or reads
# one.
#
# `make_tar` and `make_zip` take the archive to write and a staged directory whose basename becomes the
# archive's single top-level entry, and `make_tar` requires that directory to hold the executable as
# `maxon`. Sourced by `tools/scripts/release.sh` (the release archives) and `tools/scripts/freeze-seed.sh` (the
# seed archives), so the two cannot disagree about the executable bit or the zip separators, and by
# `tools/scripts/fetch-seed.sh` and `tools/scripts/fetch-vendor.sh`, which unpack.

. tools/scripts/lib/host-binaries.sh
. tools/scripts/lib/system-temp.sh

# ⛔ THE EXECUTABLE BIT HAS TO BE PUT INTO THE ARCHIVE, NOT ASSUMED FROM THE FILE. A tar records the
# mode it reads off disk, and on Windows there is no POSIX mode to read — `chmod +x` in Git Bash
# changes nothing a native `tar` can see, so every Linux and macOS archive built here shipped `maxon`
# as 0644. MEASURED by extracting one under WSL: `bash: ./maxon: Permission denied`, on an archive
# whose own INSTALL.md blamed the extraction tool.
#
# So the binary is added in its own pass with an explicit mode, and the rest of the tree follows in a
# second pass that excludes it. `--mode` applies to everything in one invocation, which is why this is
# two.
#
# ⚠ `--mode` IS GNU TAR'S FLAG AND macOS SHIPS BSDTAR, WHICH REFUSES IT OUTRIGHT — so the override is
# asked for only where it is both supported and needed. It is needed exactly where the FILESYSTEM
# cannot carry a mode: on a POSIX host the `chmod +x` on the staged binary is real and a plain tar records
# it. The capability is PROBED rather than inferred from the platform, because "which tar is on PATH"
# is not a property of the OS.
tar_supports_mode() {
	local probe rc
	temp_make dir tar-probe
	probe="$TempMade"
	: > "$probe/f"
	if tar -cf /dev/null -C "$probe" --mode=0755 f >/dev/null 2>&1; then
		rc=0
	else
		rc=1
	fi
	rm -rf "$probe"
	return "$rc"
}

# ⛔ VERIFY, NEVER ASSUME — THIS BIT HAS SHIPPED WRONG TWICE. An archive whose `maxon` is 0644 looks
# perfectly normal until someone runs it and gets "Permission denied", and neither the build nor the
# upload notices. The listing is the only place the shipped mode can be read back.
require_executable_in_tar() {
	local archive="$1"
	local line
	line="$(tar -tvzf "$archive" | grep -E '/maxon$' | head -n1 || true)"
	[ -n "$line" ] || { echo "archive.sh: $archive contains no maxon binary" >&2; return 1; }
	case "$line" in
		-rwx*) return 0 ;;
		*) echo "archive.sh: $archive ships maxon as NOT EXECUTABLE — $line" >&2; return 1 ;;
	esac
}

make_tar() {
	local archive="$1" stage="$2"
	local dir base plain
	dir="$(dirname "$stage")"
	base="$(basename "$stage")"
	plain="${archive%.gz}"

	rm -f "$plain"
	if tar_supports_mode; then
		tar -cf "$plain" -C "$dir" --mode=0755 "$base/maxon"
		tar -rf "$plain" -C "$dir" --exclude="$base/maxon" "$base"
	else
		tar -cf "$plain" -C "$dir" "$base"
	fi
	gzip -f "$plain"
	require_executable_in_tar "$archive"
}

# ⛔ ONE TOOL UNPACKS EVERY ARCHIVE AND WRITES EVERY .ZIP ON WINDOWS: WINDOWS' OWN BSDTAR,
# `System32\tar.exe`, which every Windows since Windows 10 1803 ships. A script can count on nothing else
# there: Git for Windows need not ship `unzip` or `xz` (the CI image's ships neither), never ships `zip`,
# and the `tar` its bash finds first on PATH is GNU tar, which reads no zip — so Windows' own is named by
# its full path. (`make_tar` keeps GNU tar there, for `--mode`.)
# PowerShell's `Compress-Archive` is no substitute: it writes backslash separators, which extract on Linux
# and macOS as files with literal backslashes in their names.
#
# Elsewhere a bsdtar does the same where the host has one (macOS's `tar` is bsdtar); a host with none
# unpacks a tarball with its own `tar` and needs `zip` and `unzip` for a .zip. Prints the bsdtar, or
# nothing on a host other than Windows that has none; fails only on a Windows without one.
host_bsdtar() {
	local windows_tar

	if [ "$MAXON_HOST_IS_WINDOWS" = 1 ]; then
		windows_tar="$(cygpath -u "${SYSTEMROOT:?archive.sh: SYSTEMROOT is unset, so System32/tar.exe cannot be found}")/System32/tar.exe"
		[ -x "$windows_tar" ] || { echo "archive.sh: no $windows_tar, the bsdtar Windows 10 1803 and later ship, which packs and unpacks every archive here" >&2; return 1; }
		printf '%s' "$windows_tar"
	elif command -v bsdtar >/dev/null 2>&1; then
		printf 'bsdtar'
	elif tar --version 2>/dev/null | grep -q '^bsdtar'; then
		printf 'tar'
	fi
}

# Windows' bsdtar is a native program, so it is handed Windows paths rather than relying on MSYS's
# rewriting of arguments, which `MSYS_NO_PATHCONV` turns off.
bsdtar_path() {
	if [ "$MAXON_HOST_IS_WINDOWS" = 1 ]; then
		cygpath -w "$1"
	else
		printf '%s' "$1"
	fi
}

make_zip() {
	local archive="$1" stage="$2"
	local dir base target bsdtar
	dir="$(dirname "$stage")"
	base="$(basename "$stage")"
	target="$(cd "$(dirname "$archive")" && pwd)/$(basename "$archive")"
	bsdtar="$(host_bsdtar)" || return 1

	if [ -n "$bsdtar" ]; then
		( cd "$dir" && "$bsdtar" -a -c -f "$(bsdtar_path "$target")" "$base" )
	elif command -v zip >/dev/null 2>&1; then
		( cd "$dir" && zip -qr "$target" "$base" )
	else
		echo "archive.sh: nothing here writes $archive — install bsdtar (libarchive-tools) or zip" >&2
		return 1
	fi
}

# ⛔ AN ARCHIVE'S `runtime/` AND `stdlib/` ARE HEAD'S. Both ship as source beside the executable, which finds them
# by walking UP from itself, so `maxon`, `stdlib/` and `runtime/` side by side IS the contract, and an archive
# missing either holds a compiler that compiles nothing. They are taken from the commit, never copied from the
# working tree: a build cache (`.maxon/`) or any other file git ignores there is no part of what was built.
stage_library() {
	local stage="$1"

	git archive --format=tar HEAD -- $MaxonLibraryDirectories | tar -xf - -C "$stage"
}

make_archive() {
	local archive="$1" stage="$2"

	# `zip -qr` onto an existing archive adds to it, keeping entries the stage no longer holds.
	rm -f "$archive"

	case "$archive" in
		*.zip)    make_zip "$archive" "$stage" ;;
		*.tar.gz) make_tar "$archive" "$stage" ;;
		*) echo "archive.sh: no packer writes $archive" >&2; return 1 ;;
	esac
}

unpack_archive() {
	local archive="$1" into="$2" bsdtar

	case "$archive" in
		*.zip|*.tar.xz|*.tar.gz) ;;
		*) echo "archive.sh: no unpacker reads $archive" >&2; return 1 ;;
	esac

	mkdir -p "$into"
	bsdtar="$(host_bsdtar)" || return 1

	if [ -n "$bsdtar" ]; then
		"$bsdtar" -xf "$(bsdtar_path "$archive")" -C "$(bsdtar_path "$into")"
	elif [ "${archive%.zip}" = "$archive" ]; then
		tar -xf "$archive" -C "$into"
	elif command -v unzip >/dev/null 2>&1; then
		unzip -q -o "$archive" -d "$into"
	else
		echo "archive.sh: nothing here reads $archive — install bsdtar (libarchive-tools) or unzip" >&2
		return 1
	fi
}

archives_in() {
	local directory="$1" extensions extension
	local -a name_tests=()

	extensions="$(maxon_archive_extensions)" || return 1

	for extension in $extensions; do
		[ "${#name_tests[@]}" -eq 0 ] || name_tests+=(-o)
		name_tests+=(-name "*.$extension")
	done

	find "$directory" -maxdepth 1 -type f \( "${name_tests[@]}" \) | LC_ALL=C sort
}
