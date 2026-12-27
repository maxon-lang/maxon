#!/bin/sh
#
# Install Maxon on macOS or Linux:
#
#   curl -fsSL https://maxon.dev/install.sh | sh
#
# Downloads the release archive for this machine from GitHub, checks it against the release's
# SHA256SUMS, and installs it into ~/.maxon: the compiler in ~/.maxon/bin, beside the release's
# stdlib/, runtime/, examples/ and docs/. Running it again installs the latest
# release, or says the install is current.
# `usage` below lists the options.
#
# ⚠ A CHILD PROCESS CANNOT CHANGE ITS PARENT'S PATH, and `curl | sh` is one. So `maxon` is linked into
# ~/.local/bin or ~/bin when the caller's PATH already holds one, which the calling shell searches at
# once; only without either does this fall back to a shell-profile line, read by the next shell.
#
# ⛔ `maxon upgrade` RUNS THIS SCRIPT, SO ITS INTERFACE IS A CONTRACT WITH EVERY SHIPPED COMPILER:
# it honours MAXON_INSTALL and --no-modify-path, and exits 0 when the install is current and non-zero
# when it is not. Renaming or dropping any of those breaks `maxon upgrade` in every release that has it.
#
# The VS Code extension runs it with --print-root and takes its one line of stdout as the directory it
# offers to install into, before any download so it answers offline. It relies on an unknown option
# failing, so a script without --print-root fails the ask instead of installing.

# Everything is inside main, so a download cut off partway runs nothing.
main() {
	set -eu

	repo="maxon-lang/maxon"
	claude_plugin="maxon-lsp"
	install_entries="stdlib runtime examples docs"
	version=""
	modify_path=1
	force=0
	claude_plugin_choice="ask"
	print_root=0

	while [ $# -gt 0 ]; do
		case "$1" in
			--version)          [ $# -ge 2 ] || fail "--version needs a value"; version="${2#v}"; shift 2 ;;
			--version=*)        version="${1#--version=}"; version="${version#v}"; shift ;;
			--no-modify-path)   modify_path=0; shift ;;
			--force)            force=1; shift ;;
			--claude-plugin)    choose_claude_plugin install; shift ;;
			--no-claude-plugin) choose_claude_plugin skip; shift ;;
			--print-root)       print_root=1; shift ;;
			-h|--help)          usage; exit 0 ;;
			*)                  fail "unknown option '$1' (see --help)" ;;
		esac
	done

	if [ "$print_root" -eq 1 ]; then
		install_root
		exit 0
	fi

	if [ -n "$version" ]; then
		check_version "$version"
	fi

	need curl
	need tar
	need uname

	target="$(detect_target)"
	root="$(install_root)"
	bin_dir="$root/bin"

	pinned=1
	[ -n "$version" ] || pinned=0

	if [ -n "${MAXON_DOWNLOAD_BASE:-}" ]; then
		base="$MAXON_DOWNLOAD_BASE"
		latest_url="$base/latest"
		fetch() { download_get "$1" "$2"; }
	else
		base="https://github.com/$repo/releases/download"
		latest_url="https://github.com/$repo/releases/latest"
		# Only https, and only TLS 1.2 or later, for anything this script runs.
		fetch() { download_get "$1" "$2" --proto '=https' --tlsv1.2; }
	fi

	[ "$pinned" -eq 1 ] || version="$(latest_version)"

	if [ "$force" -eq 0 ] && [ -d "$root/stdlib" ] && [ "$(installed_version "$bin_dir/maxon")" = "$version" ]; then
		if [ "$pinned" -eq 1 ]; then
			say "Maxon $version is already installed in $root (--force reinstalls it)"
		else
			say "Maxon $version, the latest release, is already installed in $root (--force reinstalls it)"
		fi
		finish_path "$bin_dir" "$modify_path"
		offer_claude_plugin
		return 0
	fi

	# A directory that already holds any of $install_entries of its own is not ours to replace.
	if [ ! -e "$bin_dir/maxon" ]; then
		for entry in $install_entries; do
			if [ -e "$root/$entry" ]; then
				fail "$root/$entry exists and $root holds no bin/maxon, so it is not a Maxon install; set MAXON_INSTALL to a new directory"
			fi
		done
	fi

	asset="maxon-$version-$target.tar.gz"
	say "installing Maxon $version for $target into $root"

	tmp="$(mktemp -d 2>/dev/null || mktemp -d -t maxon-install)"
	# Staged beside the install so every rename below stays on one filesystem.
	mkdir -p "$bin_dir"
	staging="$root/.staging.$$"
	retired="$root/.retired.$$"
	# `retired` is only ever removed empty: after a kill mid-swap it holds the previous install.
	trap 'rm -rf "$tmp" "$staging"; rmdir "$retired" 2>/dev/null || true' EXIT INT TERM
	rm -rf "$staging"
	mkdir "$staging"

	# SHA256SUMS before the archive: it lists exactly the builds this release has, so a machine it does
	# not list is refused by name before its archive is requested. install-script.yml's mirror tests pin
	# that order.
	fetch "$base/v$version/SHA256SUMS" "$tmp/SHA256SUMS" \
		|| fail "could not download $base/v$version/SHA256SUMS ($(download_answer)): is $version a published release?"
	[ -n "$(expected_checksum "$tmp" "$asset")" ] || fail "Maxon v$version has no build for $target"
	fetch "$base/v$version/$asset" "$tmp/$asset" \
		|| fail "could not download $base/v$version/$asset ($(download_answer))"
	verify_checksum "$tmp" "$asset"

	tar -xzf "$tmp/$asset" -C "$staging"
	unpacked="$staging/maxon-$version-$target"
	if [ ! -x "$unpacked/maxon" ] || [ ! -d "$unpacked/stdlib" ] || [ ! -d "$unpacked/examples" ]; then
		fail "$asset does not hold maxon, stdlib/ and examples/ in maxon-$version-$target/"
	fi

	# 126 and 127 are the shell saying it could not execute the file at all, and 128 and up a signal —
	# a wrong architecture or a noexec mount. Any other status is the compiler running and answering,
	# and older releases answer `version` differently.
	rc=0
	"$unpacked/maxon" version >/dev/null 2>&1 || rc=$?
	if [ "$rc" -ge 126 ]; then
		fail "the downloaded compiler does not run on this machine (exit $rc)"
	fi

	mkdir "$retired"
	if ! swap_in "$root" "$unpacked" "$retired"; then
		roll_back "$root" "$retired"
		rm -rf "$retired"
		fail "could not move the new release into $root; the previous install is unchanged"
	fi
	rm -rf "$retired"

	say "installed Maxon $version in $root"
	finish_path "$bin_dir" "$modify_path"
	offer_claude_plugin
}

usage() {
	cat <<'USAGE'
Install Maxon on macOS or Linux.

  curl -fsSL https://maxon.dev/install.sh | sh
  curl -fsSL https://maxon.dev/install.sh | sh -s -- [options]

Options:
  --version X.Y.Z     install that release instead of the latest
  --force             reinstall even when that release is already installed
  --no-modify-path    do not put maxon on PATH: no link in ~/.local/bin or ~/bin,
                      no line in your shell profile
  --claude-plugin     install Claude Code's maxon-lsp plugin without asking, when
                      claude is on PATH
  --no-claude-plugin  neither offer nor mention Claude Code's maxon-lsp plugin
  --print-root        print the directory Maxon would be installed in, and exit
                      without installing or downloading anything

Environment:
  MAXON_INSTALL       where Maxon is installed (default ~/.maxon)
  MAXON_DOWNLOAD_BASE a mirror of the release assets, laid out as <base>/v<version>/<asset>; <base>/latest
                      redirects to <base>/v<version> for an install with no --version
  MAXON_DOWNLOAD_STALL_SECONDS
                      how long a download may move nothing before it is ended and asked again (default 30)

Uninstall: rm -rf ~/.maxon, then remove what put it on PATH: the maxon link this
script made in ~/.local/bin or ~/bin, or the line it added to your shell profile.
USAGE
}

say() { printf 'maxon-install: %s\n' "$1"; }

warn() { printf 'maxon-install: %s\n' "$1" >&2; }

fail() {
	warn "$1"
	exit 1
}

need() {
	command -v "$1" >/dev/null 2>&1 || fail "this installer needs '$1', which is not on PATH"
}

DownloadCaller="maxon-install"

# >>> generated from tools/scripts/lib/download.sh by tools/sitesync: edit that file, never this block
DownloadAttempts=6
DownloadFirstBackoffSeconds=1
DownloadBackoffFactor=2
DownloadConnectTimeoutSeconds=30
# A transfer that moves less than this for this long has stalled: curl ends it with exit 28, which is asked again.
# MAXON_DOWNLOAD_STALL_SECONDS names another time.
DownloadStallBytesPerSecond=1
DownloadStallSeconds="${MAXON_DOWNLOAD_STALL_SECONDS:-30}"
DownloadHttpOk=200
DownloadHttpNone=000
DownloadHttpServerErrorFirst=500
DownloadHttpServerErrorLast=599
# curl's exits for a transfer cut short (18), a timeout (28), an empty reply (52) and a connection that failed in sending (55) or
# receiving (56).
DownloadTransientCurlExits="18 28 52 55 56"

# download_is_transient STATUS CURL_EXIT: true when the last attempt's HTTP status or curl exit is one that another attempt can cure.
download_is_transient() {
	if [ "$2" = 0 ]; then
		[ "$1" -ge "$DownloadHttpServerErrorFirst" ] && [ "$1" -le "$DownloadHttpServerErrorLast" ]
		return
	fi

	for download_transient in $DownloadTransientCurlExits; do
		[ "$2" != "$download_transient" ] || return 0
	done

	return 1
}

# What the last attempt was answered with, for a message.
download_answer() {
	if [ "$DownloadCurlExit" = 0 ]; then
		echo "HTTP $DownloadStatus"
	else
		echo "curl exit $DownloadCurlExit"
	fi
}

# download_get URL DESTINATION [curl argument...]
# Returns 0 when DESTINATION holds the body, and 1 otherwise with DownloadStatus (the HTTP status, 000 where there was none) and
# DownloadCurlExit describing the last attempt, for the caller to name (`download_answer`). A failed attempt leaves its body in
# DESTINATION: the caller removes it. DownloadFinalUrl is where the last attempt ended after its redirects: a caller that asks where
# a URL leads (`/releases/latest`) passes /dev/null and reads it. DownloadCaller, when set, names the script in the line printed
# before each new attempt.
download_get() {
	download_url="$1"
	download_destination="$2"
	download_attempt=1
	download_delay="$DownloadFirstBackoffSeconds"

	shift 2

	while :; do
		DownloadCurlExit=0
		download_reply="$(curl --connect-timeout "$DownloadConnectTimeoutSeconds" --speed-limit "$DownloadStallBytesPerSecond" --speed-time "$DownloadStallSeconds" "$@" -sSL -o "$download_destination" -w '%{http_code} %{url_effective}' "$download_url")" || DownloadCurlExit=$?
		DownloadStatus="${download_reply%% *}"
		DownloadFinalUrl="${download_reply#* }"

		if [ "$DownloadCurlExit" = 0 ] && { [ "$DownloadStatus" = "$DownloadHttpOk" ] || [ "$DownloadStatus" = "$DownloadHttpNone" ]; }; then
			return 0
		fi

		download_is_transient "$DownloadStatus" "$DownloadCurlExit" && [ "$download_attempt" -lt "$DownloadAttempts" ] || return 1

		echo "${DownloadCaller:-$(basename "$0")}: $download_url answered $(download_answer); attempt $download_attempt of $DownloadAttempts, trying again in $download_delay s" >&2
		sleep "$download_delay"
		download_delay=$((download_delay * DownloadBackoffFactor))
		download_attempt=$((download_attempt + 1))
	done
}
# <<< generated

# A version is interpolated into URLs and file names, so anything but a version's own characters is refused.
check_version() {
	case "$1" in
		[0-9]*.[0-9]*.[0-9]*) ;;
		*) fail "'$1' is not a release version (expected X.Y.Z)" ;;
	esac
	case "$1" in
		*[!0-9A-Za-z.-]*) fail "'$1' is not a release version (expected X.Y.Z)" ;;
	esac
}

install_root() {
	dir="${MAXON_INSTALL:-$HOME/.maxon}"
	case "$dir" in
		/*) ;;
		*) fail "MAXON_INSTALL must be an absolute path, not '$dir'" ;;
	esac

	while [ "${dir%/}" != "$dir" ]; do
		dir="${dir%/}"
	done
	[ -n "$dir" ] || fail "MAXON_INSTALL cannot be /"
	echo "$dir"
}

# The version an installed compiler reports, or nothing when there is no compiler or it answers in a
# form this script does not know.
installed_version() {
	[ -x "$1" ] || return 0
	"$1" version 2>/dev/null | awk 'NR == 1 && $1 == "maxon" { print $2 }' || true
}

# Each entry is renamed aside before the new one takes its place, and the binary goes last as one
# rename(2): a running compiler keeps its inode, and the old binary stays until the new one is whole.
swap_in() {
	root="$1"
	unpacked="$2"
	retired="$3"
	# ⚠ THE ARCHIVE DECIDES WHICH TIERS EXIST. `runtime/` is absent from releases that predate it, and
	# this script installs any version, so an entry the archive does not carry is only retired.
	for entry in $install_entries; do
		if [ -e "$root/$entry" ]; then
			mv "$root/$entry" "$retired/$entry" || return 1
		fi
		[ -d "$unpacked/$entry" ] || continue
		mv "$unpacked/$entry" "$root/$entry" || return 1
		: > "$retired/$entry.placed" || return 1
	done
	mv -f "$unpacked/maxon" "$root/bin/maxon" || return 1
}

choose_claude_plugin() {
	if [ "$claude_plugin_choice" != ask ] && [ "$claude_plugin_choice" != "$1" ]; then
		fail "--claude-plugin and --no-claude-plugin cannot both be given"
	fi
	claude_plugin_choice="$1"
}

# A subshell, because a failed redirection on `:` exits a non-interactive shell, failing the install.
has_terminal() {
	(: < /dev/tty) 2>/dev/null
}

# The plugin starts `maxon lsp`, which a release older than the language server lacks, so a pinned
# older install gets a plugin whose server does not start. Nothing here asks the installed compiler.
offer_claude_plugin() {
	[ "$claude_plugin_choice" != skip ] || return 0
	claude="$(command -v claude 2>/dev/null || true)"
	if [ -z "$claude" ]; then
		if [ "$claude_plugin_choice" = install ]; then
			warn "--claude-plugin: claude is not on PATH, so Claude Code's $claude_plugin plugin was not installed"
		fi
		return 0
	fi
	# Under `curl | sh` stdin is this script, so `claude` is given the terminal or nothing.
	if "$claude" plugin list --json < /dev/null 2>/dev/null | grep -q "\"$claude_plugin@"; then
		return 0
	fi

	install_line="claude plugin install $claude_plugin --marketplace $repo"
	if [ "$claude_plugin_choice" = install ]; then
		install_claude_plugin
		return 0
	fi

	if [ -t 1 ] && has_terminal; then
		printf 'maxon-install: Claude Code is installed. Install its %s plugin, which gives it the Maxon language server? [Y/n] ' "$claude_plugin"
		answer=""
		read -r answer < /dev/tty || answer="n"
		case "$answer" in
			""|[Yy]|[Yy][Ee][Ss])
				install_claude_plugin
				return 0
				;;
		esac
	fi

	say "to give Claude Code the Maxon language server, run: $install_line"
}

install_claude_plugin() {
	terminal=/dev/null
	if has_terminal; then
		terminal=/dev/tty
	fi
	if ! "$claude" plugin install "$claude_plugin" --marketplace "$repo" < "$terminal"; then
		warn "could not install the Claude Code plugin; the Maxon install itself is complete. To try again: $install_line"
	fi
}

roll_back() {
	root="$1"
	retired="$2"
	for entry in $install_entries; do
		if [ -e "$retired/$entry.placed" ]; then
			rm -rf "${root:?}/$entry"
		fi
		if [ -e "$retired/$entry" ]; then
			mv "$retired/$entry" "$root/$entry"
		fi
	done
}

detect_target() {
	os="$(uname -s)"
	arch="$(uname -m)"
	case "$os" in
		Darwin)
			os="macos"
			# A shell running under Rosetta reports x86_64 on Apple silicon; the hardware is what matters.
			if [ "$arch" = "x86_64" ] && [ "$(sysctl -n hw.optional.arm64 2>/dev/null || echo 0)" = "1" ]; then
				arch="arm64"
			fi
			;;
		Linux)
			os="linux"
			;;
		MINGW*|MSYS*|CYGWIN*)
			fail "on Windows, install with: powershell -c \"irm https://maxon.dev/install.ps1 | iex\""
			;;
		*)
			os="$(printf '%s' "$os" | tr '[:upper:]' '[:lower:]')"
			;;
	esac
	case "$arch" in
		x86_64|amd64)  arch="x64" ;;
		aarch64|arm64) arch="arm64" ;;
		*)             arch="$(printf '%s' "$arch" | tr '[:upper:]' '[:lower:]')" ;;
	esac
	echo "$arch-$os"
}

# The newest release, from where GitHub redirects /releases/latest — no API call, so no rate limit.
latest_version() {
	fetch "$latest_url" /dev/null || fail "could not ask $latest_url for the latest release ($(download_answer))"
	tag="${DownloadFinalUrl##*/}"
	case "$tag" in
		v[0-9]*) check_version "${tag#v}"; echo "${tag#v}" ;;
		*)       fail "could not read a version from $DownloadFinalUrl" ;;
	esac
}

expected_checksum() {
	# `*` before a name is sha256sum's binary-mode marker.
	awk -v f="$2" '{ name = $2; sub(/^\*/, "", name) } name == f { print $1 }' "$1/SHA256SUMS"
}

verify_checksum() {
	dir="$1"
	file="$2"
	expected="$(expected_checksum "$dir" "$file")"
	[ -n "$expected" ] || fail "SHA256SUMS lists no $file"

	if command -v sha256sum >/dev/null 2>&1; then
		actual="$(sha256sum "$dir/$file" | awk '{ print $1 }')"
	elif command -v shasum >/dev/null 2>&1; then
		actual="$(shasum -a 256 "$dir/$file" | awk '{ print $1 }')"
	else
		fail "this installer needs sha256sum or shasum to check the download"
	fi

	[ "$actual" = "$expected" ] || fail "$file does not match its published checksum — nothing was installed"
}

finish_path() {
	dir="$1"
	modify="$2"
	case ":$PATH:" in
		*":$dir:"*) ;;
		*)
			if [ "$modify" -eq 1 ]; then
				if ! link_into_path "$dir"; then
					add_to_path "$dir"
					return 0
				fi
			# `maxon upgrade` passes --no-modify-path, and an install it upgrades may be on PATH by its link.
			elif ! runs_install "$(command -v maxon 2>/dev/null || true)" "$dir"; then
				say "$dir is not on your PATH; add it to run \`maxon\` by name"
				return 0
			fi
			;;
	esac

	found="$(command -v maxon 2>/dev/null || true)"
	if [ -n "$found" ] && ! runs_install "$found" "$dir"; then
		say "warning: $found comes first on your PATH, so \`maxon\` runs that one$(owner_hint "$found")"
	fi
}

# Whether the `maxon` at $1 is the one in $2, directly or through the link `link_into_path` makes.
runs_install() {
	[ "$1" = "$2/maxon" ] || { [ -L "$1" ] && [ "$(readlink "$1")" = "$2/maxon" ]; }
}

# Only ~/.local/bin and ~/bin, because any other directory under $HOME on PATH belongs to some other
# tool. A `maxon` already there that is not this install's link is left alone.
link_into_path() {
	link_target="$1/maxon"
	saved_ifs="$IFS"
	IFS=:
	set -f
	linked=1
	for entry in $PATH; do
		entry="${entry%/}"
		case "$entry" in
			"$HOME/.local/bin"|"$HOME/bin") ;;
			*) continue ;;
		esac
		if [ ! -d "$entry" ] || [ ! -w "$entry" ]; then
			continue
		fi

		if runs_install "$entry/maxon" "$1"; then
			linked=0
			break
		fi
		if [ ! -e "$entry/maxon" ] && [ ! -L "$entry/maxon" ] && ln -s "$link_target" "$entry/maxon"; then
			say "linked $entry/maxon to $link_target; this terminal's PATH already searches $entry"
			linked=0
			break
		fi
	done
	set +f
	IFS="$saved_ifs"
	return "$linked"
}

owner_hint() {
	case "$1" in
		/opt/homebrew/*|/home/linuxbrew/.linuxbrew/*|"$HOME"/.linuxbrew/*)
			echo " (Homebrew's; \`brew uninstall maxon-lang/tap/maxon\` removes it)"
			;;
	esac
}

# One line in the profile the user's login shell reads, written once however often this runs.
add_to_path() {
	dir="$1"
	# Written with $HOME unexpanded, so the profile keeps working if the home directory moves.
	case "$dir" in
		"$HOME"/*) shown="\$HOME${dir#"$HOME"}" ;;
		*)         shown="$dir" ;;
	esac

	shell_name="$(basename "${SHELL:-sh}")"
	case "$shell_name" in
		zsh)  profile="${ZDOTDIR:-$HOME}/.zshrc" ;;
		bash)
			if [ "$(uname -s)" = "Darwin" ]; then
				profile="$HOME/.bash_profile"
			else
				profile="$HOME/.bashrc"
			fi
			;;
		fish) profile="$HOME/.config/fish/conf.d/maxon.fish" ;;
		*)    profile="$HOME/.profile" ;;
	esac

	if [ "$shell_name" = "fish" ]; then
		line="fish_add_path \"$shown\""
	else
		line="export PATH=\"$shown:\$PATH\""
	fi

	mkdir -p "$(dirname "$profile")"
	if [ -f "$profile" ] && grep -qxF "$line" "$profile"; then
		:
	else
		printf '\n# Added by the Maxon installer\n%s\n' "$line" >> "$profile"
		say "added $dir to PATH in $profile"
	fi
	say "open a new terminal, or run this to use maxon now:  $line"
}

main "$@"
