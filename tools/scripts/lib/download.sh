# THE TRANSPORT OF EVERY DOWNLOAD THE SCRIPTS MAKE — written ONCE, so that no script reads a URL on its own terms.
# `download_get` reads a URL, into a file or only to learn where it leads, and RETRIES what a repeat can cure: a 5xx answer from the server, and a connection
# that was reset, cut short or timed out. Any other answer, a 404 and every other client error included, ends it at once.
# tools/scripts/lib/download.ps1 is its twin for PowerShell and holds the same policy.
#
# ⛔ POSIX sh, and no `local`: website/public/install.sh is served on its own and cannot source this file, so `tools/sitesync/`
# copies everything below this header into it (and `gate site --check` fails when the copy differs). The names this file
# creates all start with `Download` or `download_`, because a bash caller's `local` is visible to what it calls.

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
