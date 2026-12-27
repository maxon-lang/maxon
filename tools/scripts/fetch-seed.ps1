# Install the pinned seed compiler as `.bootstrap\lib-<tag>-x64-windows\maxon.exe` beside the runtime\ and stdlib\ its release
# carries, and print that compiler's path: standard output is that path alone, with forward slashes and ended by a line feed,
# and every message goes to standard error. It is tools/scripts/fetch-seed.sh's twin for Windows, which that script starts
# under Git Bash, so that a Windows machine needs no bash to build the tree. It needs Windows PowerShell 5.1 or PowerShell 7
# and nothing else: no `gh`, no sign-in, no Git.
#
# A seed is one directory, put in place by one rename, its record `<tag> <target>` beside its compiler, as tools/scripts/lib/seed.sh
# names it (the gate reads it again: tools/gate/compilers). What has the staging's name is set aside first, as
# `<staging>.replaced.<random>`, and looked at again there, by the same steps as fetch-seed.sh, whose head says why. Windows renames
# a directory whose program runs and deletes no running program's file, so what stays of one is the gate's to remove. A fetch that
# Ctrl+C ends puts back what it set aside. A released compiler runs `fetch-seed.ps1 TAG -Output PATH` in a checkout
# (maxon-bin/driver/repositorytasks.maxon), so those words and the staging's place, layout and record stay as they are.
# The archive is checked against the SHA256SUMS beside it before it is unpacked. Only .NET types read and unpack it, so the
# PowerShell module path cannot matter.
#
# Usage:
#   tools\scripts\fetch-seed.ps1 [TAG] [-IfStale] [-Output PATH]
#     TAG          a seed-* or v* release, in place of the pin (tools\scripts\seed-tag)
#     -IfStale     fetch nothing where that seed is installed whole; without it the seed is installed again (the repair)
#     -Output PATH stage beside PATH, from the caller's directory, in place of .bootstrap\; PATH itself is not written
#
# A release is read from <base>/<tag>/<asset>, <base> being MAXON_DOWNLOAD_BASE (a mirror, a fork or a test's `file:///` directory)
# or https://github.com/maxon-lang/maxon/releases/download. `lib\download.ps1` reads it, asking again after a 5xx answer or a cut connection.
param(
	[Parameter(Position = 0)][string]$Tag,
	[switch]$IfStale,
	[string]$Output
)

$ErrorActionPreference = 'Stop'

$Target = 'x64-windows'
$ExeName = 'maxon.exe'
$ChecksumsAsset = 'SHA256SUMS'
$RecordSuffix = '.tag'
$StageMarker = '.partial.'
$AsideMarker = '.replaced.'
$LibraryPrefix = 'lib-'
$LibraryDirectories = @('runtime', 'stdlib')
$UsageExit = 2
$Caller = 'fetch-seed.ps1'

. (Join-Path $PSScriptRoot 'lib\download.ps1')

$root = Split-Path (Split-Path $PSScriptRoot)

# A name beside $Path that nothing has.
function Get-NameBeside([string]$Path, [string]$Marker) {
	return "$Path$Marker$([guid]::NewGuid().ToString('N').Substring(0, 8))"
}

function Get-PinnedTag {
	$pin = Join-Path $root 'tools\scripts\seed-tag'
	if (-not [IO.File]::Exists($pin)) { throw "${Caller}: tools/scripts/seed-tag is missing: it names the seed release this tree is built with" }
	$pinned = ([IO.File]::ReadAllText($pin)) -replace '\s', ''
	if (-not $pinned) { throw "${Caller}: tools/scripts/seed-tag is empty" }
	return $pinned
}

# The record is one line, `<tag> <target>`, and nothing after it. Another fetch may rename it away at any time, so one that
# cannot be read is none.
function Read-SeedRecord([string]$Path) {
	try { $text = [IO.File]::ReadAllText("$Path$RecordSuffix") } catch [IO.IOException], [UnauthorizedAccessException] { return $null }
	if ($text.EndsWith("`n")) { $text = $text.Substring(0, $text.Length - 1) }
	if ($text.Contains("`n")) { return $null }
	if ($text.EndsWith("`r")) { $text = $text.Substring(0, $text.Length - 1) }
	return $text
}

# Whether the directory holds the seed of the tag installed whole: its record names the tag and target, and the compiler,
# runtime\ and stdlib\ are there.
function Test-SeedInstalled([string]$Library, [string]$ForTag) {
	$compiler = Join-Path $Library $ExeName
	if (-not [IO.File]::Exists($compiler)) { return $false }
	foreach ($directory in $LibraryDirectories) {
		if (-not [IO.Directory]::Exists((Join-Path $Library $directory))) { return $false }
	}
	return (Read-SeedRecord $compiler) -ceq "$ForTag $Target"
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

# Every line of the archive's digest must give one digest, its digits compared without case.
function Get-ListedDigest([string]$Sums, [string]$Name, [string]$ForTag) {
	$listed = $null
	foreach ($line in [IO.File]::ReadAllLines($Sums)) {
		if (-not (($line -match '^([0-9a-fA-F]{64})\s+\*?(\S+)\s*$') -and $Matches[2] -ceq $Name)) { continue }
		if ($listed -and $listed -ne $Matches[1]) { throw "${Caller}: $ChecksumsAsset of $ForTag gives $Name two different digests" }
		$listed = $Matches[1]
	}
	if (-not $listed) { throw "${Caller}: $ChecksumsAsset of $ForTag does not list $Name" }
	return $listed
}

# Downloads the release's archive into $Work, checks it and gives the directory it holds.
function Expand-Release([string]$ForTag, [string]$Work) {
	# As in seed_archive_file, a release archive uses the version, while a seed keeps its whole tag.
	$version = $ForTag -creplace '^v(?=[0-9])', ''
	$archiveName = "maxon-$version-$Target.zip"
	$sums = Join-Path $Work $ChecksumsAsset
	if (-not (Get-ReleaseAsset $Caller $ForTag $ChecksumsAsset $sums)) { throw "${Caller}: $ForTag is not published in this repository (not found: $(Get-ReleaseUrl $ForTag $ChecksumsAsset))" }
	$archive = Join-Path $Work $archiveName
	if (-not (Get-ReleaseAsset $Caller $ForTag $archiveName $archive)) { throw "${Caller}: $ForTag publishes no $archiveName (not found: $(Get-ReleaseUrl $ForTag $archiveName))" }
	if ((Get-ListedDigest $sums $archiveName $ForTag) -ne (Get-FileDigest $archive)) { throw "${Caller}: $archiveName does not match $ChecksumsAsset of $ForTag" }

	Add-Type -AssemblyName System.IO.Compression.FileSystem
	$unpacked = Join-Path $Work 'unpacked'
	[IO.Compression.ZipFile]::ExtractToDirectory($archive, $unpacked)

	$entries = @([IO.Directory]::GetFileSystemEntries($unpacked))
	if ($entries.Count -ne 1 -or -not [IO.Directory]::Exists($entries[0])) { throw "${Caller}: $archiveName does not hold one top directory" }
	$release = $entries[0]
	if (-not [IO.File]::Exists((Join-Path $release $ExeName))) { throw "${Caller}: no maxon binary in ${ForTag}'s $Target archive" }
	$missing = @($LibraryDirectories | Where-Object { -not [IO.Directory]::Exists((Join-Path $release $_)) })
	if ($missing.Count -gt 0) {
		throw "${Caller}: ${ForTag}'s $Target archive holds no $(($missing | ForEach-Object { "$_/" }) -join ' '), and a seed carries the runtime/ and stdlib/ of its release beside its compiler: renew the seed, .\tools\seed.ps1 (./tools/seed.sh on Linux and macOS)"
	}
	return $release
}

# Whether anything has the name, a link to nothing too: the attributes are the entry's own.
function Test-Present([string]$Path) {
	try { [void][IO.File]::GetAttributes($Path); return $true } catch [IO.FileNotFoundException], [IO.DirectoryNotFoundException] { return $false }
}

# Renames the entry, a link as itself, to a name that nothing has, and says whether it did.
function Move-Entry([string]$From, [string]$To) {
	try {
		[IO.Directory]::Move($From, $To)
		return $true
	} catch {
		$script:Refusal = $_.Exception.GetBaseException().Message
		return $false
	}
}

# Removes an entry set aside: a link alone, never what it names, and a seed its compiler first, so that one whose compiler
# Windows will not delete, as it runs, stays whole for the gate's sweep.
function Remove-Entry([string]$Path) {
	try {
		$attributes = [IO.File]::GetAttributes($Path)
		if (($attributes -band [IO.FileAttributes]::Directory) -eq 0) { [IO.File]::Delete($Path); return }
		$isLink = ($attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
		if (-not $isLink) { [IO.File]::Delete((Join-Path $Path $ExeName)) }
		[IO.Directory]::Delete($Path, -not $isLink)
	} catch [IO.FileNotFoundException], [IO.DirectoryNotFoundException] {
		# The gate's sweep took it.
		return
	} catch {
		[Console]::Error.WriteLine("${Caller}: $Path stays for a later command of the gate: $($_.Exception.GetBaseException().Message)")
	}
}

# How often, and at what pause, the staging is looked at again before a fetch refuses.
$Looks = 50
$LookPauseMilliseconds = 100

function Install-Seed([string]$ForTag, [string]$Library) {
	# Without -IfStale the staging that is there is replaced; one that another fetch puts there meanwhile is kept.
	$repair = -not $IfStale -and (Test-Present $Library)
	$staged = Get-NameBeside $Library $StageMarker
	$asides = [Collections.Generic.List[string]]::new()
	$settled = $false
	$script:Refusal = ''

	# What was last set aside, and what goes back where nothing has the place: the last whole seed set aside, and the first
	# thing set aside where none is whole.
	$aside = $null
	$back = $null
	$chooseBack = {
		if (-not $aside) { return $back }
		if ((Test-SeedInstalled $aside $ForTag) -or (-not $back -and (Test-Present $aside))) { return $aside }
		return $back
	}

	try {
		$work = Join-Path $staged 'fetch'
		[void][IO.Directory]::CreateDirectory($work)
		$release = Expand-Release $ForTag $work
		[IO.File]::Move((Join-Path $release $ExeName), (Join-Path $staged $ExeName))
		foreach ($directory in $LibraryDirectories) { [IO.Directory]::Move((Join-Path $release $directory), (Join-Path $staged $directory)) }
		[IO.Directory]::Delete($work, $true)
		[IO.File]::WriteAllText((Join-Path $staged "$ExeName$RecordSuffix"), "$ForTag $Target`n")

		# A repair ends once its own seed was in place, and any other fetch once a whole one is.
		for ($look = 0; $repair -or -not (Test-SeedInstalled $Library $ForTag); $look++) {
			if (Test-Present $Library) {
				$aside = Get-NameBeside $Library $AsideMarker
				$asides.Add($aside)
				[void](Move-Entry $Library $aside)
				$back = & $chooseBack
			}

			# The whole seed that another fetch put there since this one looked.
			$seed = if (-not $repair -and $back -and (Test-SeedInstalled $back $ForTag)) { $back } else { $staged }
			if (-not (Test-Present $Library) -and (Move-Entry $seed $Library)) {
				$repair = $false
				$aside = $null
				$back = $null
				continue
			}

			# The place is not left empty while this waits.
			if ($back -and -not (Test-Present $Library) -and (Move-Entry $back $Library)) {
				$aside = $null
				$back = $null
			}

			if ($look -ge $Looks) {
				if (-not [IO.Directory]::Exists($staged)) { throw "${Caller}: cannot replace ${Library}: the seed that this fetch put there is gone" }
				throw "${Caller}: cannot replace ${Library}: $script:Refusal (a likely cause is that a program has it as its current directory or holds a file of it open; end that and retry)"
			}
			[Threading.Thread]::Sleep($LookPauseMilliseconds)
		}
		$settled = $true
	} finally {
		if (-not $settled) {
			$back = & $chooseBack
			if ($back -and -not (Test-Present $Library)) { [void](Move-Entry $back $Library) }
		}
		if ($settled -or (Test-SeedInstalled $Library $ForTag)) {
			foreach ($entry in $asides) { if (Test-Present $entry) { Remove-Entry $entry } }
		}
		if ([IO.Directory]::Exists($staged)) { Remove-Item -LiteralPath $staged -Recurse -Force -ErrorAction SilentlyContinue }
	}
	[Console]::Error.WriteLine("${Caller}: installed $ForTag ($Target) in $Library")
}

if ($Tag -and $Tag -cnotmatch '^(v[0-9]|seed-.)') {
	[Console]::Error.WriteLine("${Caller}: unknown argument: $Tag")
	exit $UsageExit
}

try {
	$beside = if ($Output) { Split-Path ([IO.Path]::GetFullPath([IO.Path]::Combine((Get-Location).ProviderPath, $Output))) } else { Join-Path $root '.bootstrap' }
	if (-not $Tag) { $Tag = Get-PinnedTag }
	$library = Join-Path $beside "$LibraryPrefix$Tag-$Target"
	if (-not ($IfStale -and (Test-SeedInstalled $library $Tag))) { Install-Seed $Tag $library }
	[Console]::Out.Write("$((Join-Path $library $ExeName).Replace('\', '/'))`n")
} catch {
	[Console]::Error.WriteLine($_.Exception.Message)
	exit 1
}
exit 0
