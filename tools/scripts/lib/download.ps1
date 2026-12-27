# THE TRANSPORT OF EVERY DOWNLOAD THE POWERSHELL SCRIPTS MAKE, dot-sourced: tools/scripts/lib/download.sh is its twin and holds the same
# policy. `Invoke-ReleaseRead` runs one read of a release host, a file (`Get-ReleaseAsset`) or where `releases/latest` leads
# (`Get-LatestReleaseLocation`), and RETRIES what a repeat can cure: a 5xx answer from the server, and a connection that was reset,
# cut short or timed out. Any other answer, a 404 and every other client error included, ends it at once.
# Only .NET types are used (HttpWebRequest), so the PowerShell module path cannot matter; Windows PowerShell 5.1 and PowerShell 7 both run it.

$DownloadAttempts = 6
$DownloadFirstBackoffSeconds = 1
$DownloadBackoffFactor = 2
$DownloadDefaultBase = 'https://github.com/maxon-lang/maxon/releases/download'
$DownloadDefaultLatest = 'https://github.com/maxon-lang/maxon/releases/latest'
$DownloadRedirectLimit = 10
# A transfer that moves nothing for this long has stalled, and is asked again, as download.sh has it; MAXON_DOWNLOAD_STALL_SECONDS
# names another time.
$DownloadStallSeconds = 30
if ($env:MAXON_DOWNLOAD_STALL_SECONDS) { $DownloadStallSeconds = [int]$env:MAXON_DOWNLOAD_STALL_SECONDS }
$DownloadStallMilliseconds = $DownloadStallSeconds * 1000
$DownloadBufferBytes = 65536
$DownloadServerErrorFirst = 500
$DownloadServerErrorLast = 599
$DownloadTransientStatuses = @(
	[Net.WebExceptionStatus]::Timeout,
	[Net.WebExceptionStatus]::ConnectionClosed,
	[Net.WebExceptionStatus]::ReceiveFailure,
	[Net.WebExceptionStatus]::SendFailure,
	[Net.WebExceptionStatus]::KeepAliveFailure
)

function Get-DownloadBase {
	$base = $env:MAXON_DOWNLOAD_BASE
	if (-not $base) { return $DownloadDefaultBase }
	return $base.TrimEnd('/')
}

function Get-ReleaseUrl([string]$ForTag, [string]$Asset) {
	return "$(Get-DownloadBase)/$ForTag/$Asset"
}

# A mirror names its newest release at <base>/latest, as GitHub does at /releases/latest.
function Get-LatestReleaseUrl {
	if ($env:MAXON_DOWNLOAD_BASE) { return "$(Get-DownloadBase)/latest" }
	return $DownloadDefaultLatest
}

function Test-TransientDownloadFailure([Net.WebException]$Failure) {
	$response = $Failure.Response
	if ($response -is [Net.HttpWebResponse]) {
		$code = [int]$response.StatusCode
		return $code -ge $DownloadServerErrorFirst -and $code -le $DownloadServerErrorLast
	}
	return $DownloadTransientStatuses -contains $Failure.Status
}

# What a failed read was answered with, as the line that asks again and the refusal name it.
function Get-DownloadAnswer([Net.WebException]$Failure) {
	if ($Failure.Response -is [Net.HttpWebResponse]) { return "HTTP $([int]$Failure.Response.StatusCode)" }
	return "$($Failure.Status)"
}

# A read is no closure: one is a module of its own, which sees neither this file's variables nor the functions of a script
# that another script calls.
# Runs $Read, one attempt at $Url, until it answers: its output is the result, and $false when the host answers 404 (the release
# holds none such). Any other failure is a refusal naming the URL, a refused connection included: it says nothing about whether the
# release exists.
function Invoke-ReleaseRead([string]$Caller, [string]$Url, [scriptblock]$Read) {
	# Windows PowerShell's default protocols include versions GitHub refuses.
	[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
	$delay = $DownloadFirstBackoffSeconds

	for ($attempt = 1; ; $attempt++) {
		try {
			return (& $Read)
		} catch [Net.WebException] {
			$failure = $_.Exception
			while (-not ($failure -is [Net.WebException]) -and $failure.InnerException) { $failure = $failure.InnerException }
			$response = $failure.Response
			if ($response -is [Net.HttpWebResponse] -and $response.StatusCode -eq [Net.HttpStatusCode]::NotFound) { return $false }
			$answer = Get-DownloadAnswer $failure
			if ($attempt -ge $DownloadAttempts -or -not (Test-TransientDownloadFailure $failure)) { throw "${Caller}: cannot read ${Url} (${answer}): $($failure.Message)" }
			[Console]::Error.WriteLine("${Caller}: $Url answered $answer; attempt $attempt of $DownloadAttempts, trying again in $delay s")
		}

		Start-Sleep -Seconds $delay
		$delay = $delay * $DownloadBackoffFactor
	}
}

# A response's body into $Destination. A body that stalls or is cut short is the failure of a connection, which is asked
# again. Each read is waited for here: .NET Core holds no stream of a response to ReadWriteTimeout.
function Save-ResponseBody($Request, $Response, [string]$Destination) {
	$file = [IO.File]::Create($Destination)
	try {
		$status = [Net.WebExceptionStatus]::ConnectionClosed
		$failed = $null
		try {
			$body = $Response.GetResponseStream()
			$buffer = New-Object byte[] $DownloadBufferBytes
			while ($true) {
				$read = $body.ReadAsync($buffer, 0, $buffer.Length)
				if (-not $read.Wait($DownloadStallMilliseconds)) {
					$status = [Net.WebExceptionStatus]::Timeout
					$failed = "no byte of the body came for $DownloadStallSeconds s"
					# Closing a response reads what is left of it, which a stalled one never gives.
					$Request.Abort()
					break
				}
				if ($read.Result -eq 0) { break }
				$file.Write($buffer, 0, $read.Result)
			}
		} catch {
			$failed = $_.Exception.Message
		}
		if (-not $failed -and $Response.ContentLength -gt $file.Length) { $failed = "the body ended after $($file.Length) of $($Response.ContentLength) bytes" }
		if ($failed) { throw (New-Object Net.WebException($failed, $status)) }
	} finally {
		$file.Dispose()
	}
}

# One read of $Url into $Destination, its redirects followed by hand: with the default base every hop must be https, as
# the sh scripts hold curl to it.
function Save-DownloadBody([string]$Caller, [string]$Url, [string]$Destination) {
	$next = [Uri]$Url
	for ($hop = 0; $hop -le $DownloadRedirectLimit; $hop++) {
		if (-not $env:MAXON_DOWNLOAD_BASE -and $next.Scheme -ne 'https') { throw "${Caller}: $Url leads to $next, which is not https" }
		$request = [Net.HttpWebRequest]::Create($next)
		$request.AllowAutoRedirect = $false
		$request.Timeout = $DownloadStallMilliseconds
		$response = $request.GetResponse()
		try {
			$location = $response.Headers['Location']
			if (-not $location) {
				Save-ResponseBody $request $response $Destination
				return
			}
			$next = New-Object Uri($next, [string]$location)
		} finally {
			$response.Close()
		}
	}
	throw "${Caller}: $Url redirects more than $DownloadRedirectLimit times"
}

# Downloads the asset of the release into $Destination; $false when the release holds none such.
function Get-ReleaseAsset([string]$Caller, [string]$ForTag, [string]$Asset, [string]$Destination) {
	$url = Get-ReleaseUrl $ForTag $Asset
	$uri = [Uri]$url

	if ($uri.IsFile) {
		if (-not [IO.File]::Exists($uri.LocalPath)) { return $false }
		[IO.File]::Copy($uri.LocalPath, $Destination)
		return $true
	}

	$downloaded = $false
	try {
		$downloaded = Invoke-ReleaseRead $Caller $url { Save-DownloadBody $Caller $url $Destination; $true }
		return $downloaded
	} finally {
		if (-not $downloaded -and [IO.File]::Exists($Destination)) { [IO.File]::Delete($Destination) }
	}
}

# The Location the release host answers for the latest release, which names the release it leads to: it is read without following
# it, so no page is fetched and no API is called.
function Get-LatestReleaseLocation([string]$Caller) {
	$url = Get-LatestReleaseUrl
	$location = Invoke-ReleaseRead $Caller $url {
		$request = [Net.HttpWebRequest]::Create($url)
		$request.Method = 'HEAD'
		$request.AllowAutoRedirect = $false
		$request.UserAgent = 'maxon-install'
		$request.Timeout = $DownloadStallMilliseconds
		$response = $request.GetResponse()
		try { $response.Headers['Location'] } finally { $response.Close() }
	}

	if ($location -is [bool]) { throw "${Caller}: cannot read ${url}: the host answers 404 (not found)" }
	return $location
}
