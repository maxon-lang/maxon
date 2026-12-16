# THE TRANSPORT OF EVERY DOWNLOAD THE POWERSHELL SCRIPTS MAKE, dot-sourced: tools/scripts/lib/download.sh is its twin and holds the same
# policy. `Invoke-ReleaseRead` runs one read of a release host, a file (`Get-ReleaseAsset`) or where `releases/latest` leads
# (`Get-LatestReleaseLocation`), and RETRIES what a repeat can cure: a 5xx answer from the server, and a connection that was reset,
# cut short or timed out. Any other answer, a 404 and every other client error included, ends it at once.
# Only .NET types are used (WebClient), so the PowerShell module path cannot matter; Windows PowerShell 5.1 and PowerShell 7 both run it.

$DownloadAttempts = 6
$DownloadFirstBackoffSeconds = 1
$DownloadBackoffFactor = 2
$DownloadDefaultBase = 'https://github.com/maxon-lang/maxon/releases/download'
$DownloadDefaultLatest = 'https://github.com/maxon-lang/maxon/releases/latest'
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
			if ($attempt -ge $DownloadAttempts -or -not (Test-TransientDownloadFailure $failure)) { throw "${Caller}: cannot read ${Url}: $($failure.Message)" }
			$answer = if ($response -is [Net.HttpWebResponse]) { "HTTP $([int]$response.StatusCode)" } else { "$($failure.Status)" }
			[Console]::Error.WriteLine("${Caller}: $Url answered $answer; attempt $attempt of $DownloadAttempts, trying again in $delay s")
		}

		Start-Sleep -Seconds $delay
		$delay = $delay * $DownloadBackoffFactor
	}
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
		$downloaded = Invoke-ReleaseRead $Caller $url ({
			$client = New-Object Net.WebClient
			try { $client.DownloadFile($url, $Destination); $true } finally { $client.Dispose() }
		}).GetNewClosure()
		return $downloaded
	} finally {
		if (-not $downloaded -and [IO.File]::Exists($Destination)) { [IO.File]::Delete($Destination) }
	}
}

# The Location the release host answers for the latest release, which names the release it leads to: it is read without following
# it, so no page is fetched and no API is called.
function Get-LatestReleaseLocation([string]$Caller) {
	$url = Get-LatestReleaseUrl
	$location = Invoke-ReleaseRead $Caller $url ({
		$request = [Net.HttpWebRequest]::Create($url)
		$request.Method = 'HEAD'
		$request.AllowAutoRedirect = $false
		$request.UserAgent = 'maxon-install'
		$response = $request.GetResponse()
		try { $response.Headers['Location'] } finally { $response.Close() }
	}).GetNewClosure()

	if ($location -is [bool]) { throw "${Caller}: cannot read ${url}: the host answers 404 (not found)" }
	return $location
}
