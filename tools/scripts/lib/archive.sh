# HOW THE SCRIPTS UNPACK AN ARCHIVE — written ONCE, for every script that reads one: sourced by
# `tools/scripts/fetch-seed.sh` and `tools/scripts/fetch-vendor.sh`. `tools/release` packs the release archives and
# the seed's.

. tools/scripts/lib/host-binaries.sh

# ⛔ ONE TOOL UNPACKS EVERY ARCHIVE ON WINDOWS: WINDOWS' OWN BSDTAR,
# `System32\tar.exe`, which every Windows since Windows 10 1803 ships. A script can count on nothing else
# there: Git for Windows need not ship `unzip` or `xz` (the CI image's ships neither), never ships `zip`,
# and the `tar` its bash finds first on PATH is GNU tar, which reads no zip — so Windows' own is named by
# its full path.
#
# Elsewhere a bsdtar does the same where the host has one (macOS's `tar` is bsdtar); a host with none
# unpacks a tarball with its own `tar` and needs `unzip` for a .zip. Prints the bsdtar, or nothing on a
# host other than Windows that has none; fails only on a Windows without one.
host_bsdtar() {
	local windows_tar

	if [ "$MAXON_HOST_IS_WINDOWS" = 1 ]; then
		windows_tar="$(cygpath -u "${SYSTEMROOT:?archive.sh: SYSTEMROOT is unset, so System32/tar.exe cannot be found}")/System32/tar.exe"
		[ -x "$windows_tar" ] || { echo "archive.sh: no $windows_tar, the bsdtar Windows 10 1803 and later ship, which unpacks every archive here" >&2; return 1; }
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
