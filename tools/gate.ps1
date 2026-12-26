# The gate, tools/gate/ (tools/gate/README.md), started on Windows: every command of it, `.\tools\gate.ps1 <command> [arguments]`, as tools/gate.sh starts
# it on Linux and macOS. It builds tools/gate/ with the host's seed, against the runtime/ and stdlib/ that the seed's release carries, into
# bin\gate.exe when the content of what that build reads (the files of tools/gate/, that runtime/ and stdlib/, and the seed) is not what
# bin\gate.exe.fingerprint says it was, unless bin\gate.exe runs above
# it (MAXON_RUNNING_GATE, the list of gates that every gate gives what it starts), then runs it in the repository's root with the arguments, a path in
# them taken from where it was started (MAXON_LAUNCH_DIR). Standard output is the gate's alone, which a caller may read: what the launcher
# itself says goes to standard error. It holds no step of the gate: those are tools/gate/'s.

# Before the first cmdlet, which loads its module from this path: PowerShell 7 gives a Windows PowerShell its own module path back
# only when it starts it itself, so one started by a program under PowerShell 7 would find that edition's modules first.
if ($PSVersionTable.PSEdition -eq 'Desktop') { $env:PSModulePath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\Modules" }
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$gate = '.\bin\gate.exe'
$stamp = Join-Path $root 'bin\gate.exe.fingerprint'

# Get-GateInputs are the names, from the root and with forward slashes, of what a build of tools/gate/ reads: the seed and the files of
# tools/gate/ and of the seed's runtime/ and stdlib/ but those below a directory whose name starts with a dot, which holds no module
# (`maxon test` stages a copy of the sources it tests in `.maxon\`). They are in the order of their names: Windows PowerShell and
# PowerShell 7 enumerate a directory in different orders, and each host would otherwise see the other's fingerprint as a change.
function Get-GateInputs {
	$names = [Collections.Generic.List[string]]::new()
	$names.Add($seed.Replace('\', '/'))
	foreach ($dir in 'tools\gate', "$library\runtime", "$library\stdlib") {
		$base = Join-Path $root $dir
		foreach ($file in [IO.Directory]::EnumerateFiles($base, '*', 'AllDirectories')) {
			$below = $file.Substring($base.Length + 1)
			if ($below -notmatch '(^|\\)\.') { $names.Add("$dir\$below".Replace('\', '/')) }
		}
	}
	$names.Sort([StringComparer]::Ordinal)
	return $names
}

function Get-Digest([byte[]]$bytes) {
	return [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($bytes)).Replace('-', '').ToLowerInvariant()
}

# Get-GateListing is the digest of the inputs' names, sizes and times, which every write moves: when it is the one the stamp keeps,
# nothing changed, and it costs nothing measurable.
function Get-GateListing($inputs) {
	$lines = foreach ($name in $inputs) { $info = [IO.FileInfo]::new((Join-Path $root $name)); "$name $($info.Length) $($info.LastWriteTimeUtc.Ticks)`n" }
	return Get-Digest ([Text.Encoding]::UTF8.GetBytes(-join $lines))
}

# Get-GateContent is the digest of the inputs' names and bytes, which decides whether the gate is built: a file written again as it was
# (the step `curve tables` puts the library's tables back) moves the listing and not this. It is the digest of a line `<name> <SHA-256>`
# for each input.
function Get-GateContent($inputs) {
	$lines = foreach ($name in $inputs) { "$name $(Get-Digest ([IO.File]::ReadAllBytes((Join-Path $root $name))))`n" }
	return Get-Digest ([Text.Encoding]::UTF8.GetBytes(-join $lines))
}

# Readers of the fast path must let a builder invalidate the stamp while they read it.
function Get-GateStamp {
	try {
		$stream = [IO.File]::Open($stamp, 'Open', 'Read', [IO.FileShare]::Read -bor [IO.FileShare]::Delete)
		try {
			$reader = [IO.StreamReader]::new($stream)
			try { return @([string]$reader.ReadLine(), [string]$reader.ReadLine()) } finally { $reader.Dispose() }
		} finally { $stream.Dispose() }
	} catch [IO.IOException], [UnauthorizedAccessException] {
		return @('', '')
	}
}

function Get-GateState {
	$inputs = Get-GateInputs
	# The listing precedes the content read so a write during the build invalidates the next check.
	$listing = Get-GateListing $inputs
	$kept = Get-GateStamp
	$built = Test-Path -LiteralPath $gate
	return @{ Inputs = $inputs; Listing = $listing; Current = $built -and $kept[0] -eq $listing; Built = $built; Content = $kept[1] }
}

# Only an open handle owns the lock. An interrupted build leaves the file free for the next launcher.
function Enter-GateBuildLock {
	$lock = Join-Path $root '.bootstrap\gate.exe.lock'
	$sharingViolation = 32
	$pollMilliseconds = 50
	while ($true) {
		try {
			return [IO.File]::Open($lock, 'OpenOrCreate', 'ReadWrite', 'None')
		} catch [IO.IOException] {
			if (($_.Exception.GetBaseException().HResult -band 0xffff) -ne $sharingViolation) { throw }
			Start-Sleep -Milliseconds $pollMilliseconds
		}
	}
}

function Update-GateBinary {
	$state = Get-GateState
	if ($state.Current) { return }
	$listing = $state.Listing
	$content = Get-GateContent $state.Inputs
	[void](New-Item -ItemType Directory -Force bin)
	# A reader may still have the old stamp open. Rename it first so its pending deletion cannot hide the new name.
	$previous = Join-Path $root ".bootstrap\gate.exe.fingerprint.$([Guid]::NewGuid())"
	try {
		[IO.File]::Move($stamp, $previous)
	} catch [IO.FileNotFoundException] {
		# A cold build has no stamp.
	}
	[IO.File]::Delete($previous)
	if (-not $state.Built -or $state.Content -ne $content) {
		$seedFlags = @(-split (Get-Content -Raw -LiteralPath (Join-Path $root 'tools/gate/seed-build-flags')))
		# The seed runs with the build cache off, for this run alone: a frozen compiler never reads or writes one (docs/COMPILER.md, "Build cache").
		$cacheRoot = $env:MAXON_RUN_CACHE_ROOT
		$env:MAXON_RUN_CACHE_ROOT = 'off'
		try { $build = Invoke-Native (Join-Path $root $seed) (@('build', 'tools/gate') + $seedFlags + "--output=$gate") -Capture } finally { $env:MAXON_RUN_CACHE_ROOT = $cacheRoot }
		if ($build.ExitCode -ne 0) {
			foreach ($line in $build.Output) { [Console]::Error.WriteLine("$line") }
			$seedTag = "$(& "$PSScriptRoot\scripts\fetch-seed.ps1" -PrintRecord -Output $seed)".Trim()
			if (-not $seedTag) { $seedTag = 'none' }
			[Console]::Error.WriteLine("tools/gate.ps1: $seed build tools/gate failed (exit $($build.ExitCode), seed $seedTag)")
			exit 1
		}
		$inputs = Get-GateInputs
		$listing = Get-GateListing $inputs
		# A source changed while tools/gate/ was built leaves no stamp, so the next run builds it again.
		if ((Get-GateContent $inputs) -ne $content) { return }
	}
	$pending = Join-Path $root ".bootstrap\gate.exe.fingerprint.$([Guid]::NewGuid())"
	try {
		[IO.File]::WriteAllText($pending, "$listing`n$content")
		[IO.File]::Move($pending, $stamp)
	} finally {
		[IO.File]::Delete($pending)
	}
}

# Windows PowerShell turns a native command's first stderr line into a terminating error under
# $ErrorActionPreference = 'Stop' when stderr is redirected (2>&1), dropping the rest of its output.
function Invoke-Native($file, $arguments, [switch]$Capture) {
	$prev = $ErrorActionPreference
	$ErrorActionPreference = 'Continue'
	try {
		if ($Capture) {
			$output = & $file @arguments 2>&1
			return @{ ExitCode = $LASTEXITCODE; Output = @(if ($null -ne $output) { $output }) }
		}
		& $file @arguments
		return @{ ExitCode = $LASTEXITCODE; Output = @() }
	} finally {
		$ErrorActionPreference = $prev
	}
}

# Get-LaunchWords are the words the gate was started with, as they were typed, each a string of its own: Windows PowerShell hands a
# native program a word of `-File` that starts with a dash and holds a space unquoted, unless it is copied. `pwsh -File` hands a script
# a word that starts with a dash and holds a colon in two, split at the colon and without it (`--table=C:\x` is `--table=C` and `\x`),
# so a script that the host started from its own command line reads its words from there, as the process was given them.
function Get-LaunchWords($bound) {
	$given = [Environment]::GetCommandLineArgs()
	$switchesOnly = $true
	for ($i = 1; $i -lt $given.Count; $i++) {
		$named = try { [IO.Path]::GetFullPath($given[$i]) -ieq $PSCommandPath } catch { $false }
		if ($named -and ($switchesOnly -or $given[$i - 1] -match '^[-/]f(i(l(e)?)?)?$')) {
			return @(foreach ($word in ($given | Select-Object -Skip ($i + 1))) { "$word" })
		}
		if (-not $given[$i].StartsWith('-')) { $switchesOnly = $false }
	}
	# Started from a command, which reads a bare word with commas (--worker-counts=1,2 among the corpus arguments) as an array: each is given back as the one word it
	# was written as.
	return @(foreach ($arg in $bound) { if ($arg -is [array]) { $arg -join ',' } else { "$arg" } })
}

# The seed is the release tools/scripts/seed-tag pins, checked and fetched from its public URL by PowerShell alone: a machine that builds the
# tree has no bash, no Git for Windows and no gh to need. What the fetch says of itself, on the host (stream 6) or as a warning (stream 3),
# would otherwise be on this process's standard output.
& "$PSScriptRoot\scripts\fetch-seed.ps1" -IfStale 3>&1 6>&1 | ForEach-Object { [Console]::Error.WriteLine("$_") }
if ($LASTEXITCODE -ne 0) { [Console]::Error.WriteLine("tools/gate.ps1: tools/scripts/fetch-seed.ps1 failed (exit $LASTEXITCODE)"); exit 1 }
# The copy of the seed that tools/scripts/fetch-seed.ps1 stages beside its release's library builds the gate, never the slot's seed, which
# compiles against the tree's: the generators must write the tree's generated files from its tables whatever the tree's runtime reads.
$library = ".bootstrap\lib-$(([IO.File]::ReadAllText((Join-Path $root 'tools\scripts\seed-tag'))).Trim())-x64-windows"
$seed = "$library\maxon.exe"
if (-not (Test-Path -LiteralPath (Join-Path $root $seed))) {
	[Console]::Error.WriteLine("tools/gate.ps1: the pinned seed carries no runtime/ and stdlib/ ($library holds only its record), and tools/gate/ is built against no other library: renew the seed, .\tools\seed.ps1 (./tools/seed.sh on Linux and macOS)")
	exit 1
}
$env:MAXON_LAUNCH_DIR = (Get-Location).ProviderPath
Push-Location $root
$gatePath = [IO.Path]::GetFullPath((Join-Path $root $gate))
$runningGates = @("$env:MAXON_RUNNING_GATE" -split ';')
try {
	# Started under a running gate (a step of it runs this script, as the gate's own tests do), the gate is the executable that runs, which
	# a build would write over: it is run as it is.
	if ($runningGates -notcontains $gatePath) {
		if (-not (Get-GateState).Current) {
			$buildLock = Enter-GateBuildLock
			try {
				Update-GateBinary
			} finally {
				$buildLock.Dispose()
			}
		}
	}
	$words = @(Get-LaunchWords $args)
	# The MSYS launcher prepares this same executable here and passes the original argument vector itself.
	if ($words.Count -eq 1 -and $words[0] -ceq '--prepare-gate-only') { exit 0 }
	& $gate @words
	exit $LASTEXITCODE
} finally {
	Pop-Location
}
