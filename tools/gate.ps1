# The gate, tools/gate/ (tools/gate/README.md), started on Windows: every command of it, `.\tools\gate.ps1 <command> [arguments]`, as tools/gate.sh starts
# it on Linux and macOS. It builds tools/gate/ with the host's seed into bin\gate.exe when the content of what that build reads (the files
# of tools/gate/, runtime/ and stdlib/, and the seed) is not what bin\gate.exe.fingerprint says it was, unless it was started under a
# running gate (MINIMAXON_RUNNING_GATE), then runs it in the repository's root with the arguments, a path in them taken from where it
# was started (MINIMAXON_LAUNCH_DIR). It holds no step of the gate: those are tools/gate/'s.
$ErrorActionPreference = 'Stop'
# Git for Windows' bash runs the scripts: the bash that PATH finds first may be WSL's, which would run them as Linux. PATH holds the
# installation's cmd\ from a Windows shell and its mingw64\bin\ from Git Bash, so bin\bash.exe is looked for above git.exe.
$gitCommand = Get-Command git -ErrorAction SilentlyContinue
if (-not $gitCommand) {
	'tools/gate.ps1: git was not found on PATH: install Git for Windows so tools/scripts/fetch-seed.sh can run'
	exit 1
}
$gitBash = $null
for ($dir = Split-Path $gitCommand.Source; $dir -and -not $gitBash; $dir = Split-Path $dir) {
	$candidate = Join-Path $dir 'bin\bash.exe'
	if (Test-Path -LiteralPath $candidate) { $gitBash = $candidate }
}
if (-not $gitBash) {
	"tools/gate.ps1: git was found at $($gitCommand.Source), but no bin\bash.exe is above it: install Git for Windows so tools/scripts/fetch-seed.sh can run"
	exit 1
}
$root = Split-Path $PSScriptRoot
$seed = '.\.bootstrap\maxon.exe'
$gate = '.\bin\gate.exe'
$stamp = '.\bin\gate.exe.fingerprint'

$runningGateVariable = 'MINIMAXON_RUNNING_GATE'

# Get-GateInputs are the names, from the root and with forward slashes, of what a build of tools/gate/ reads: the seed and the files of
# tools/gate/, runtime/ and stdlib/ but those below a directory whose name starts with a dot, which holds no module (`maxon test` stages
# a copy of the sources it tests in `.maxon\`). They are in the order of their names: Windows PowerShell and PowerShell 7 enumerate a
# directory in different orders, and each host would otherwise see the other's fingerprint as a change.
function Get-GateInputs {
	$names = [Collections.Generic.List[string]]::new()
	$names.Add(($seed.Substring(2)).Replace('\', '/'))
	foreach ($dir in 'tools\gate', 'runtime', 'stdlib') {
		foreach ($file in [IO.Directory]::EnumerateFiles((Join-Path $root $dir), '*', 'AllDirectories')) {
			$name = $file.Substring($root.Length + 1)
			if ($name -notmatch '(^|\\)\.') { $names.Add($name.Replace('\', '/')) }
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
# for each input, which tools/gate.sh writes as well, so that the two scripts keep one stamp of bin\gate.exe.
function Get-GateContent($inputs) {
	$lines = foreach ($name in $inputs) { "$name $(Get-Digest ([IO.File]::ReadAllBytes((Join-Path $root $name))))`n" }
	return Get-Digest ([Text.Encoding]::UTF8.GetBytes(-join $lines))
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
	# Started from a command, which reads a bare word with commas (--part=main,fuzz) as an array: each is given back as the one word it
	# was written as.
	return @(foreach ($arg in $bound) { if ($arg -is [array]) { $arg -join ',' } else { "$arg" } })
}

# The seed is the release tools/scripts/seed-tag pins, checked and fetched by the script every host uses (bash from Git for Windows, an authenticated gh).
Push-Location $root
try { $fetch = Invoke-Native $gitBash @('tools/scripts/fetch-seed.sh', '--if-stale') } finally { Pop-Location }
if ($fetch.ExitCode -ne 0) { "tools/gate.ps1: tools/scripts/fetch-seed.sh failed (exit $($fetch.ExitCode))"; exit 1 }
$env:MINIMAXON_LAUNCH_DIR = (Get-Location).ProviderPath
Push-Location $root
$runningGate = [IO.Path]::GetFullPath((Join-Path $root $gate))
$outerGate = [Environment]::GetEnvironmentVariable($runningGateVariable)
try {
	# Started under a running gate (a step of it runs this script, as the gate's own tests do), the gate is the executable that runs, which
	# a build would write over: it is run as it is.
	if ($outerGate -ine $runningGate) {
		$inputs = Get-GateInputs
		$kept = @(if (Test-Path -LiteralPath $stamp) { [IO.File]::ReadAllLines((Join-Path $root $stamp)) }) + @('', '')
		$built = Test-Path -LiteralPath $gate
		# The listing is taken before the content is read, so that a file written from then on is a change of the listing the stamp keeps.
		$listing = Get-GateListing $inputs
		if (-not $built -or $kept[0] -ne $listing) {
			$content = Get-GateContent $inputs
			if (-not $built -or $kept[1] -ne $content) {
				[void](New-Item -ItemType Directory -Force bin)
				if (Test-Path -LiteralPath $stamp) { Remove-Item -LiteralPath $stamp }
				# The seed runs with the build cache off, for this run alone: a frozen compiler never reads or writes one (docs/COMPILER.md, "Build cache").
				$cacheRoot = $env:MAXON_RUN_CACHE_ROOT
				$env:MAXON_RUN_CACHE_ROOT = 'off'
				try { $build = Invoke-Native $seed @('build', 'tools/gate', "--output=$gate") -Capture } finally { $env:MAXON_RUN_CACHE_ROOT = $cacheRoot }
				if ($build.ExitCode -ne 0) {
					foreach ($line in $build.Output) { "$line" }
					$rec = Invoke-Native $gitBash @('tools/scripts/fetch-seed.sh', '--print-record') -Capture
					$seedTag = if ($rec.ExitCode -eq 0 -and $rec.Output.Count -gt 0) { ("$($rec.Output[0])").Trim() } else { 'none' }
					if (-not $seedTag) { $seedTag = 'none' }
					"tools/gate.ps1: $seed build tools/gate failed (exit $($build.ExitCode), seed $seedTag)"
					exit 1
				}
				$inputs = Get-GateInputs
				$listing = Get-GateListing $inputs
				# A source changed while tools/gate/ was built leaves no stamp, so the next run builds it again.
				if ((Get-GateContent $inputs) -ne $content) { $content = $null }
			}
			if ($content) { [IO.File]::WriteAllText((Join-Path $root $stamp), "$listing`n$content") }
		}
	}
	$words = @(Get-LaunchWords $args)
	# The variable is put back after the run: a script run from an interactive session sets the session's own environment.
	[Environment]::SetEnvironmentVariable($runningGateVariable, $runningGate)
	& $gate @words
	exit $LASTEXITCODE
} finally {
	[Environment]::SetEnvironmentVariable($runningGateVariable, $outerGate)
	Pop-Location
}
