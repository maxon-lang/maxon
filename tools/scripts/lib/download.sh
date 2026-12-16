# THE TRANSPORT OF EVERY DOWNLOAD THE SCRIPTS MAKE — written ONCE, so that no script reads a URL on its own terms.
# `download_get` fetches a URL into a file and RETRIES what a repeat can cure: a 5xx answer from the server, and a connection
# that was reset, cut short or timed out. Any other answer, a 404 and every other client error included, ends it at once.
# tools/scripts/lib/download.ps1 is its twin for PowerShell and holds the same policy.

DownloadAttempts=6
DownloadFirstBackoffSeconds=1
DownloadBackoffFactor=2
DownloadConnectTimeoutSeconds=30
DownloadHttpOk=200
DownloadHttpNone=000
DownloadHttpServerErrorFirst=500
DownloadHttpServerErrorLast=599
# curl's exits for a transfer cut short (18), a timeout (28), an empty reply (52) and a connection that failed in sending (55) or
# receiving (56).
DownloadTransientCurlExits="18 28 52 55 56"

# True when the last attempt's HTTP status or curl exit is one that another attempt can cure.
download_is_transient() {
	local status="$1" code="$2" transient

	if [ "$code" = 0 ]; then
		[ "$((10#$status))" -ge "$DownloadHttpServerErrorFirst" ] && [ "$((10#$status))" -le "$DownloadHttpServerErrorLast" ]
		return
	fi

	for transient in $DownloadTransientCurlExits; do
		[ "$code" != "$transient" ] || return 0
	done

	return 1
}

# download_get URL DESTINATION [curl argument...]
# Returns 0 when DESTINATION holds the body, and 1 otherwise with DownloadStatus (the HTTP status, 000 where there was none) and
# DownloadCurlExit describing the last attempt, for the caller to name. A failed attempt leaves its body in DESTINATION: the caller
# removes it.
download_get() {
	local url="$1" destination="$2" attempt=1 delay="$DownloadFirstBackoffSeconds" answer

	shift 2

	while :; do
		DownloadCurlExit=0
		DownloadStatus="$(curl --connect-timeout "$DownloadConnectTimeoutSeconds" "$@" -sSL -o "$destination" -w '%{http_code}' "$url")" || DownloadCurlExit=$?

		if [ "$DownloadCurlExit" = 0 ] && { [ "$DownloadStatus" = "$DownloadHttpOk" ] || [ "$DownloadStatus" = "$DownloadHttpNone" ]; }; then
			return 0
		fi

		download_is_transient "$DownloadStatus" "$DownloadCurlExit" && [ "$attempt" -lt "$DownloadAttempts" ] || return 1

		answer="HTTP $DownloadStatus"
		[ "$DownloadStatus" != "$DownloadHttpNone" ] || answer="curl exit $DownloadCurlExit"
		echo "$(basename "$0"): $url answered $answer; attempt $attempt of $DownloadAttempts, trying again in $delay s" >&2
		sleep "$delay"
		delay=$((delay * DownloadBackoffFactor))
		attempt=$((attempt + 1))
	done
}
