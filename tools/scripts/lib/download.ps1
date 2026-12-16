# THE TRANSPORT OF EVERY DOWNLOAD THE POWERSHELL SCRIPTS MAKE, dot-sourced: tools/scripts/lib/download.sh is its twin and holds the same
# policy. `Get-ReleaseAsset` fetches a release's asset and RETRIES what a repeat can cure: a 5xx answer from the server, and a
# connection that was reset, cut short or timed out. Any other answer, a 404 and every other client error included, ends it at once.
# Only .NET types are used (WebClient), so the PowerShell module path cannot matter; Windows PowerShell 5.1 and PowerShell 7 both run it.

$DownloadAttempts = 6
$DownloadFirstBackoffSeconds = 1
$DownloadBackoffFactor = 2
$DownloadDefaultBase = 'https://github.com/maxon-lang/maxon/releases/download'
$DownloadServerErrorFirst = 500
$DownloadServerErrorLast = 599
$DownloadTransientStatuses = @(
	[Net.WebExceptionStatus]::Timeout,
	[Net.WebExceptionStatus]::ConnectionClosed,
	[Net.WebExceptionStatus]::ReceiveFailure,
	[Net.WebExceptionStatus]::SendFailure,
	[Net.WebExceptionStatus]::KeepAliveFailure
)

function Get-ReleaseUrl([string]$ForTag, [string]$Asset) {
	$base = $env:MAXON_DOWNLOAD_BASE
	if (-not $base) { $base = $DownloadDefaultBase }
	return "$($base.TrimEnd('/'))/$ForTag/$Asset"
}

function Test-TransientDownloadFailure([Net.WebException]$Failure) {
	$response = $Failure.Response
	if ($response -is [Net.HttpWebResponse]) {
		$code = [int]$response.StatusCode
		return $code -ge $DownloadServerErrorFirst -and $code -le $DownloadServerErrorLast
	}
	return $DownloadTransientStatuses -contains $Failure.Status
}

# Downloads the asset of the release into $Destination; $false when the release holds none such, and a refusal naming the URL for any
# other failure: a refused connection says nothing about whether the release exists.
function Get-ReleaseAsset([string]$Caller, [string]$ForTag, [string]$Asset, [string]$Destination) {
	$url = Get-ReleaseUrl $ForTag $Asset
	$uri = [Uri]$url

	if ($uri.IsFile) {
		if (-not [IO.File]::Exists($uri.LocalPath)) { return $false }
		[IO.File]::Copy($uri.LocalPath, $Destination)
		return $true
	}

	# Windows PowerShell's default protocols include versions GitHub refuses.
	[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
	$delay = $DownloadFirstBackoffSeconds

	for ($attempt = 1; ; $attempt++) {
		$client = New-Object Net.WebClient
		try {
			$client.DownloadFile($url, $Destination)
			return $true
		} catch [Net.WebException] {
			$failure = $_.Exception
			while (-not ($failure -is [Net.WebException]) -and $failure.InnerException) { $failure = $failure.InnerException }
			if ([IO.File]::Exists($Destination)) { [IO.File]::Delete($Destination) }
			$response = $failure.Response
			if ($response -is [Net.HttpWebResponse] -and $response.StatusCode -eq [Net.HttpStatusCode]::NotFound) { return $false }
			if ($attempt -ge $DownloadAttempts -or -not (Test-TransientDownloadFailure $failure)) { throw "${Caller}: cannot read ${url}: $($failure.Message)" }
			$answer = if ($response -is [Net.HttpWebResponse]) { "HTTP $([int]$response.StatusCode)" } else { "$($failure.Status)" }
			[Console]::Error.WriteLine("${Caller}: $url answered $answer; attempt $attempt of $DownloadAttempts, trying again in $delay s")
		} finally {
			$client.Dispose()
		}

		Start-Sleep -Seconds $delay
		$delay = $delay * $DownloadBackoffFactor
	}
}
