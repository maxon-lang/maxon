#!/usr/bin/env bash
#
# Tests for website/public/install.sh and install.ps1: each is run the way a user runs it, against a release host that stages a
# release and answers chosen paths with an error, and only the installers the host can run are run (install.sh refuses
# Windows, install.ps1 every other system).

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
. tools/scripts/lib/seed.sh
. tools/scripts/lib/archive.sh
. tools/scripts/lib/system-temp.sh
. tools/scripts/lib/test-harness.sh

temp_make dir test-install-scripts
work="$TempMade"

host_target="$(maxon_host_target)"
exe_ext="$(maxon_target_exe_ext "$host_target")"

trap 'stop_release_host; temp_remove_all' EXIT

# website/public/install.sh and install.ps1 read a release as the other scripts do: a gateway timeout is asked again and a 404
# fails at once, naming the URL. Each is run the way a user runs it, against a release host that answers 504 once to the
# release's checksums and to its archive. install.sh refuses Windows and install.ps1 every other system, so each runs on its own.
install_version="9.9.9"
install_missing_version="9.9.8"
install_mirror="$work/install-mirror"
install_binary=""
[ "$MAXON_HOST_IS_WINDOWS" != 1 ] || install_binary="$(cygpath -u "$SYSTEMROOT")/System32/whoami.exe"
stage_dummy_dist "$install_mirror/v$install_version" "$install_version" "$host_target" "maxon $install_version" "stdlib examples" "$install_binary"
install_asset="$(maxon_archive_file "$install_version" "$host_target")"

# install_run NAME ARGUMENT...: the installer's output and exit status go to $work/install-NAME.log and $install_rc.
install_run() {
	local name="$1"

	shift
	install_rc=0
	"$@" > "$work/install-$name.log" 2>&1 < /dev/null || install_rc=$?
}

# install_check KIND INSTALLER...: `INSTALLER... VERSION` installs that release from $release_url into $install_root.
install_check() {
	local kind="$1"

	shift
	start_release_host "install-$kind" "$install_mirror" --once "v$install_version/$ChecksumsAsset=504" --once "v$install_version/$install_asset=504"
	install_root="$work/install-root-$kind"

	install_run "$kind-retry" "$@" "$install_version"
	[ "$install_rc" -eq 0 ] || fail "$kind must retry a download whose first answers were 504: $(cat "$work/install-$kind-retry.log")"
	assert_file_contains "$work/install-$kind-retry.log" "$release_url/v$install_version/$ChecksumsAsset answered HTTP 504" "$kind names the URL and the answer of a retry"
	assert_file_contains "$work/install-$kind-retry.log" "$release_url/v$install_version/$install_asset answered HTTP 504" "$kind retries the archive too"
	assert_eq "$(release_requests 504)" 2 "the release host's gateway timeouts for $kind"
	assert_eq "$(grep -c "^200 /v$install_version/$install_asset\$" "$release_log" || true)" 1 "the archive downloads of $kind that succeeded"
	[ -f "$install_root/bin/maxon$exe_ext" ] || fail "$kind installed no compiler past a gateway timeout: $(cat "$work/install-$kind-retry.log")"
	[ -d "$install_root/stdlib" ] || fail "$kind installed no stdlib past a gateway timeout"

	: > "$release_log"
	install_run "$kind-404" "$@" "$install_missing_version"
	[ "$install_rc" -ne 0 ] || fail "$kind must fail on a release the host answers 404 for"
	assert_file_contains "$work/install-$kind-404.log" "$release_url/v$install_missing_version/$ChecksumsAsset" "$kind names the URL of a 404"
	assert_file_contains "$work/install-$kind-404.log" "404" "$kind names the answer of a 404"
	assert_eq "$(release_requests)" 1 "the requests a 404 earned $kind"
	stop_release_host

	# With no version the installer asks the host where <base>/latest leads, which is the same door: a gateway timeout is asked
	# again, and a 404 fails at once, naming the URL, with nothing installed.
	local latest_path="tag/v$install_version"

	start_release_host "install-$kind-latest" "$install_mirror" --once "latest=504" --redirect "latest=$latest_path" --always "$latest_path=200"
	install_root="$work/install-root-$kind-latest"
	install_run "$kind-latest" "$@"
	[ "$install_rc" -eq 0 ] || fail "$kind must retry a lookup of the latest release whose first answer was 504: $(cat "$work/install-$kind-latest.log")"
	assert_file_contains "$work/install-$kind-latest.log" "$release_url/latest answered HTTP 504" "$kind names the URL and the answer of a retried lookup"
	assert_eq "$(release_requests 504)" 1 "the gateway timeouts of the lookup for $kind"
	assert_eq "$(release_requests 302)" 1 "the redirects the lookup of $kind was given"
	assert_file_contains "$work/install-$kind-latest.log" "installing Maxon $install_version" "$kind installs the release the lookup named"
	[ -f "$install_root/bin/maxon$exe_ext" ] || fail "$kind installed no compiler past a gateway timeout of the lookup: $(cat "$work/install-$kind-latest.log")"
	stop_release_host

	start_release_host "install-$kind-missing" "$install_mirror" --always "latest=404"
	install_root="$work/install-root-$kind-missing"
	install_run "$kind-latest-404" "$@"
	[ "$install_rc" -ne 0 ] || fail "$kind must fail on a lookup the host answers 404 for"
	assert_file_contains "$work/install-$kind-latest-404.log" "$release_url/latest" "$kind names the URL of a 404 lookup"
	assert_file_contains "$work/install-$kind-latest-404.log" "404" "$kind names the answer of a 404 lookup"
	assert_eq "$(release_requests)" 1 "the requests a 404 lookup earned $kind"
	[ ! -e "$install_root/bin" ] || fail "$kind installed something after a lookup the host answered 404 for"
	stop_release_host
}

# install_sh [VERSION] and install_ps1 EDITION [VERSION]: no VERSION installs the release the host's /latest names.
install_sh() {
	MAXON_INSTALL="$install_root" MAXON_DOWNLOAD_BASE="$release_url" sh -s -- ${1:+--version "$1"} --force --no-modify-path --no-claude-plugin < website/public/install.sh
}

install_ps1() {
	local edition="$1"

	MAXON_INSTALL="$(cygpath -w "$install_root")" MAXON_DOWNLOAD_BASE="$release_url" "$edition" -NoProfile -NonInteractive -ExecutionPolicy Bypass \
		-Command "& '$(cygpath -w "$repo_root/website/public/install.ps1")' ${2:+-Version $2} -Force -NoPathUpdate -NoClaudePlugin; exit \$LASTEXITCODE"
}

if [ "$MAXON_HOST_IS_WINDOWS" != 1 ]; then
	install_check install.sh install_sh
else
	install_check install.ps1-windows-powershell install_ps1 powershell.exe

	if command -v pwsh > /dev/null 2>&1; then
		install_check install.ps1-powershell-7 install_ps1 pwsh
	fi
fi

echo "test-install-scripts.sh: all cases passed"
