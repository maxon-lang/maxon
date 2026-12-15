# Place the pinned seed compiler at `.bootstrap\maxon.exe` (with its `.tag` record) and stage the library its release carries in
# `.bootstrap\lib-<tag>-x64-windows\`, as tools/scripts/fetch-seed.sh does for every host: this is its twin for the download of the
# pinned x64-windows seed, which tools/gate.ps1 runs so that a Windows machine needs no bash to build the tree. It needs Windows
# PowerShell 5.1 or PowerShell 7 and nothing else: no `gh`, no sign-in, no Git. fetch-seed.sh keeps every other use (`--from`,
# `--copy-from`, another target) and must accept every slot this script writes (compilers.SeedSlot.holdsParts in tools/gate/ re-reads it).
#
# ⛔ The slot's records, its library staging and its `<path>.lock` directories (with the owner's Windows pid in `owner`) are written
# exactly as tools/scripts/lib/seed.sh writes them, so that a bash fetch and this one never install one slot at once.
# ⛔ The archive is checked against the SHA256SUMS beside it before it is unpacked.
# ⛔ Only .NET types are used (WebClient, SHA256, ZipFile), so the PowerShell module path cannot matter.
#
# Usage:
#   tools\scripts\fetch-seed.ps1               # the pinned seed (tools\scripts\seed-tag)
#   tools\scripts\fetch-seed.ps1 -IfStale      # nothing when the slot already holds the tag and its library's staging
#   tools\scripts\fetch-seed.ps1 -PrintRecord  # the slot's recorded `<tag> <target>`, or `none`
#   tools\scripts\fetch-seed.ps1 seed-...      # that seed
#   tools\scripts\fetch-seed.ps1 -Output PATH  # the slot at PATH (from the root) instead of .bootstrap\maxon.exe, the library staged beside it
#
# A release is read from <base>/<tag>/<asset>, <base> being MAXON_DOWNLOAD_BASE (a mirror, a fork or a test's `file:///` directory)
# or https://github.com/maxon-lang/maxon/releases/download.
param(
	[Parameter(Position = 0)][string]$Tag,
	[switch]$IfStale,
	[switch]$PrintRecord,
	[string]$Output
)

$ErrorActionPreference = 'Stop'

$Target = 'x64-windows'
$ExeName = 'maxon.exe'
$DefaultBase = 'https://github.com/maxon-lang/maxon/releases/download'
$ChecksumsAsset = 'SHA256SUMS'
$RecordSuffix = '.tag'
$StageMarker = '.partial.'
$LockSuffix = '.lock'
$LockOwnerFile = 'owner'
$LockPollMilliseconds = 100
$LockUnownedPolls = 100
$LibraryPrefix = 'lib-'
$LibraryDirectories = @('runtime', 'stdlib')
$AlreadyExists = 183
$Caller = 'fetch-seed.ps1'

$root = Split-Path (Split-Path $PSScriptRoot)
$seed = if ($Output) { [IO.Path]::GetFullPath([IO.Path]::Combine($root, $Output)) } else { Join-Path $root ".bootstrap\$ExeName" }
$bootstrap = Split-Path $seed

function Get-StageName([string]$Path) {
	return "$Path$StageMarker$([guid]::NewGuid().ToString('N').Substring(0, 8))"
}

function Get-PinnedTag {
	$pin = Join-Path $root 'tools\scripts\seed-tag'
	if (-not [IO.File]::Exists($pin)) { throw "${Caller}: tools/scripts/seed-tag is missing: it names the seed release this tree is built with" }
	$pinned = ([IO.File]::ReadAllText($pin)) -replace '\s', ''
	if (-not $pinned) { throw "${Caller}: tools/scripts/seed-tag is empty" }
	return $pinned
}

# The record is one line, `<tag> <target>`, and nothing after it.
function Read-SeedRecord([string]$Path) {
	$record = "$Path$RecordSuffix"
	if (-not [IO.File]::Exists($record)) { return $null }
	$text = [IO.File]::ReadAllText($record)
	if ($text.EndsWith("`n")) { $text = $text.Substring(0, $text.Length - 1) }
	if ($text.Contains("`n")) { return $null }
	if ($text.EndsWith("`r")) { $text = $text.Substring(0, $text.Length - 1) }
	if ($text -notmatch '^[^ ]+ [^ ]+$') { return $null }
	return $text
}

function Write-SeedRecord([string]$Path, [string]$ForTag) {
	$record = "$Path$RecordSuffix"
	[IO.File]::WriteAllText("$record.partial", "$ForTag $Target`n")
	[IO.File]::Move("$record.partial", $record)
}

function Get-LibraryDirectory([string]$ForTag) {
	return Join-Path $bootstrap "$LibraryPrefix$ForTag-$Target"
}

function Test-SeedCurrent([string]$ForTag) {
	return [IO.File]::Exists($seed) -and ((Read-SeedRecord $seed) -eq "$ForTag $Target")
}

function Test-LibraryCurrent([string]$ForTag) {
	return (Read-SeedRecord (Join-Path (Get-LibraryDirectory $ForTag) $ExeName)) -eq "$ForTag $Target"
}

# CreateDirectoryW fails when the directory exists, atomically, as `mkdir` does for tools/scripts/lib/seed.sh.
function New-LockDirectory([string]$Lock) {
	if (-not ('Maxon.SeedDirectories' -as [type])) {
		Add-Type -Namespace Maxon -Name SeedDirectories -MemberDefinition '[System.Runtime.InteropServices.DllImport("kernel32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode, SetLastError = true)] public static extern bool CreateDirectoryW(string path, System.IntPtr attributes);'
	}

	if ([Maxon.SeedDirectories]::CreateDirectoryW($Lock, [IntPtr]::Zero)) { return $true }
	$win32 = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
	if ($win32 -eq $AlreadyExists) { return $false }
	throw "${Caller}: cannot create $Lock (Win32 error $win32)"
}

function Enter-Lock([string]$Lock) {
	$unowned = 0
	while (-not (New-LockDirectory $Lock)) {
		$ownerFile = Join-Path $Lock $LockOwnerFile
		$owner = if ([IO.File]::Exists($ownerFile)) { ([IO.File]::ReadAllText($ownerFile)).Trim() } else { '' }

		if (-not $owner) {
			$unowned++
			if ($unowned -ge $LockUnownedPolls) { throw "${Caller}: $Lock names no owner process: remove $Lock and retry" }
		} elseif (-not (($owner -match '^\d+$') -and (Get-Process -Id ([int]$owner) -ErrorAction SilentlyContinue))) {
			throw "${Caller}: $Lock is held by process $owner, which has ended: remove $Lock and retry"
		}

		Start-Sleep -Milliseconds $LockPollMilliseconds
	}

	[IO.File]::WriteAllText((Join-Path $Lock $LockOwnerFile), "$PID`n")
}

function Invoke-UnderLock([string]$Lock, [scriptblock]$Action) {
	Enter-Lock $Lock
	try { & $Action } finally { Remove-Item -LiteralPath $Lock -Recurse -Force -ErrorAction SilentlyContinue }
}

# A slot already holding the release is kept; otherwise the record is deleted before the binary is replaced and written after, so a
# crash leaves no record and the slot reads as stale. The staged file is consumed either way.
function Install-SeedBinary([string]$Source, [string]$ForTag) {
	$staged = Get-StageName $seed
	[IO.File]::Copy($Source, $staged)
	try {
		Invoke-UnderLock "$seed$LockSuffix" {
			if (Test-SeedCurrent $ForTag) { return }
			if ([IO.File]::Exists("$seed$RecordSuffix")) { [IO.File]::Delete("$seed$RecordSuffix") }
			try {
				if ([IO.File]::Exists($seed)) { [IO.File]::Delete($seed) }
				[IO.File]::Move($staged, $seed)
			} catch {
				throw "${Caller}: cannot replace ${seed}: $($_.Exception.Message) (a likely cause is that the seed binary is in use, for example by another build or an editor's language server; stop it and retry)"
			}
			Write-SeedRecord $seed $ForTag
		}
	} finally {
		if ([IO.File]::Exists($staged)) { [IO.File]::Delete($staged) }
	}
}

# Stages the library of the seed in $Source (a directory holding maxon.exe and, where its release carries one, runtime\ and stdlib\):
# first, so that a release whose library is refused leaves the slot as it was. Returns whether the release carries one.
function Install-SeedLibrary([string]$Source, [string]$ForTag) {
	$library = Get-LibraryDirectory $ForTag
	$held = @($LibraryDirectories | Where-Object { [IO.Directory]::Exists((Join-Path $Source $_)) })
	$missing = @($LibraryDirectories | Where-Object { -not [IO.Directory]::Exists((Join-Path $Source $_)) })
	if ($held.Count -gt 0 -and $missing.Count -gt 0) {
		throw "${Caller}: the seed $ForTag ($Target) carries $(($held | ForEach-Object { "$_/" }) -join ' ') but not $(($missing | ForEach-Object { "$_/" }) -join ' ')"
	}

	$staged = Get-StageName $library
	[void][IO.Directory]::CreateDirectory($staged)
	try {
		if ($held.Count -gt 0) {
			foreach ($directory in $LibraryDirectories) { [IO.Directory]::Move((Join-Path $Source $directory), (Join-Path $staged $directory)) }
			[IO.File]::Copy((Join-Path $Source $ExeName), (Join-Path $staged $ExeName))
		}
		Write-SeedRecord (Join-Path $staged $ExeName) $ForTag

		Invoke-UnderLock "$library$LockSuffix" {
			if (Test-LibraryCurrent $ForTag) { return }
			try {
				if ([IO.Directory]::Exists($library)) { [IO.Directory]::Delete($library, $true) }
				[IO.Directory]::Move($staged, $library)
			} catch {
				throw "${Caller}: cannot replace ${library}: $($_.Exception.Message) (a likely cause is that its seed is in use; stop it and retry)"
			}

			foreach ($other in [IO.Directory]::GetDirectories($bootstrap, "$LibraryPrefix*")) {
				if ($other -eq $library -or $other.Contains($StageMarker) -or $other.EndsWith($LockSuffix)) { continue }
				if ((Read-SeedRecord (Join-Path $other $ExeName)) -notlike "* $Target") { continue }
				try { [IO.Directory]::Delete($other, $true) } catch { Write-Warning "${Caller}: cannot remove $other, the library of another seed: remove it once nothing runs from it" }
			}
		}
	} finally {
		if ([IO.Directory]::Exists($staged)) { [IO.Directory]::Delete($staged, $true) }
	}

	return $held.Count -gt 0
}

# Downloads the asset of the release into $Destination; $false when the release holds none such, and a refusal for any other
# failure: a refused connection says nothing about whether the release exists.
function Get-ReleaseAsset([string]$ForTag, [string]$Asset, [string]$Destination) {
	$base = $env:MAXON_DOWNLOAD_BASE
	if (-not $base) { $base = $DefaultBase }
	$url = "$($base.TrimEnd('/'))/$ForTag/$Asset"
	$uri = [Uri]$url

	if ($uri.IsFile) {
		if (-not [IO.File]::Exists($uri.LocalPath)) { return $false }
		[IO.File]::Copy($uri.LocalPath, $Destination)
		return $true
	}

	# Windows PowerShell's default protocols include versions GitHub refuses.
	[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
	$client = New-Object Net.WebClient
	try {
		$client.DownloadFile($url, $Destination)
		return $true
	} catch [Net.WebException] {
		$exception = $_.Exception
		while (-not ($exception -is [Net.WebException]) -and $exception.InnerException) { $exception = $exception.InnerException }
		$response = $exception.Response
		if ([IO.File]::Exists($Destination)) { [IO.File]::Delete($Destination) }
		if ($response -is [Net.HttpWebResponse] -and $response.StatusCode -eq [Net.HttpStatusCode]::NotFound) { return $false }
		throw "${Caller}: cannot read ${url}: $($exception.Message)"
	} finally {
		$client.Dispose()
	}
}

function Get-FileDigest([string]$Path) {
	$stream = [IO.File]::OpenRead($Path)
	try {
		$sha = [Security.Cryptography.SHA256]::Create()
		try { return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-', '').ToLowerInvariant() } finally { $sha.Dispose() }
	} finally {
		$stream.Dispose()
	}
}

function Install-ReleaseSeed([string]$ForTag) {
	$archiveName = "maxon-$ForTag-$Target.zip"
	[void][IO.Directory]::CreateDirectory($bootstrap)
	$work = Get-StageName (Join-Path $bootstrap 'fetch')
	[void][IO.Directory]::CreateDirectory($work)
	try {
		$sums = Join-Path $work $ChecksumsAsset
		if (-not (Get-ReleaseAsset $ForTag $ChecksumsAsset $sums)) { throw "${Caller}: $ForTag is not published in this repository" }
		$archive = Join-Path $work $archiveName
		if (-not (Get-ReleaseAsset $ForTag $archiveName $archive)) { throw "${Caller}: $ForTag publishes no $archiveName" }

		$expected = $null
		foreach ($line in [IO.File]::ReadAllLines($sums)) {
			if ($line -match '^([0-9a-fA-F]{64})\s+\*?(.+?)\s*$' -and $Matches[2] -eq $archiveName) { $expected = $Matches[1].ToLowerInvariant() }
		}
		if (-not $expected) { throw "${Caller}: $ChecksumsAsset of $ForTag does not list $archiveName" }
		if ($expected -ne (Get-FileDigest $archive)) { throw "${Caller}: $archiveName does not match $ChecksumsAsset of $ForTag" }

		Add-Type -AssemblyName System.IO.Compression.FileSystem
		$unpacked = Join-Path $work 'unpacked'
		[IO.Compression.ZipFile]::ExtractToDirectory($archive, $unpacked)

		$found = @([IO.Directory]::GetDirectories($unpacked) | Where-Object { [IO.File]::Exists((Join-Path $_ $ExeName)) })
		if ($found.Count -eq 0) { throw "${Caller}: no maxon binary in ${ForTag}'s $Target archive" }
		$source = $found[0]

		if (Install-SeedLibrary $source $ForTag) {
			Write-Host "${Caller}: $(Get-LibraryDirectory $ForTag) holds the seed with the runtime/ and stdlib/ of $ForTag"
		} else {
			Write-Host "${Caller}: $ForTag carries no runtime/ and stdlib/, so $(Get-LibraryDirectory $ForTag) records only that"
		}

		Install-SeedBinary (Join-Path $source $ExeName) $ForTag
		Write-Host "${Caller}: $seed is $ForTag ($Target)"
	} finally {
		Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
	}
}

function Invoke-Fetch {
	if ($PrintRecord) {
		$recorded = Read-SeedRecord $seed
		if ($recorded) { $recorded } else { 'none' }
		return
	}

	if (-not $Tag) { $script:Tag = Get-PinnedTag }
	if ($IfStale -and (Test-SeedCurrent $Tag) -and (Test-LibraryCurrent $Tag)) { return }

	Install-ReleaseSeed $Tag
}

try {
	Invoke-Fetch
} catch {
	[Console]::Error.WriteLine($_.Exception.Message)
	exit 1
}
exit 0
