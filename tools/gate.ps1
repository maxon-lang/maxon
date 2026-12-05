# The gate, tools/gate/ (tools/gate/README.md), started on Windows: every command of it, `.\tools\gate.ps1 <command> [arguments]`, as tools/gate.sh starts
# it on Linux and macOS. It builds tools/gate/ with the host's seed into bin\gate.exe when the fingerprint of what that build reads (the
# names, sizes and times of the files of tools/gate/, runtime/ and stdlib/, and the seed) is not the one bin\gate.fingerprint holds, then
# runs it in the repository's root with the arguments, a path in them taken from where it was started (MINIMAXON_LAUNCH_DIR). It
# holds no step of the gate: those are tools/gate/'s.
$ErrorActionPreference = 'Stop'
# Git for Windows' bash runs the scripts: the bash that PATH finds first may be WSL's, which would run them as Linux.
$gitCommand = Get-Command git -ErrorAction SilentlyContinue
if (-not $gitCommand) {
	'tools/gate.ps1: git was not found on PATH: install Git for Windows so tools/scripts/fetch-seed.sh can run'
	exit 1
}
$gitBash = Join-Path (Split-Path (Split-Path $gitCommand.Source)) 'bin\bash.exe'
if (-not (Test-Path -LiteralPath $gitBash)) {
	"tools/gate.ps1: git was found at $($gitCommand.Source), but '$gitBash' does not exist: install Git for Windows so tools/scripts/fetch-seed.sh can run"
	exit 1
}
$root = Split-Path $PSScriptRoot
$seed = '.\.bootstrap\maxon.exe'
$gate = '.\bin\gate.exe'
$stamp = '.\bin\gate.fingerprint'

# fingerprint is the digest of what a build of tools/gate/ reads, but a directory whose name starts with a dot, which holds no module
# (`maxon test` stages a copy of the sources it tests in `.maxon\`).
function Get-GateFingerprint {
	$text = [Text.StringBuilder]::new()
	$seedFile = [IO.FileInfo]::new((Join-Path $root $seed))
	[void]$text.Append($gate).Append("`n").Append($seed).Append(' ').Append($seedFile.Length).Append(' ').Append($seedFile.LastWriteTimeUtc.Ticks).Append("`n")
	foreach ($dir in 'tools\gate', 'runtime', 'stdlib') {
		foreach ($file in [IO.Directory]::EnumerateFiles((Join-Path $root $dir), '*', 'AllDirectories')) {
			$name = $file.Substring($root.Length)
			if ($name -match '\\\.') { continue }
			$info = [IO.FileInfo]::new($file)
			[void]$text.Append($name).Append(' ').Append($info.Length).Append(' ').Append($info.LastWriteTimeUtc.Ticks).Append("`n")
		}
	}
	$sha = [Security.Cryptography.SHA256]::Create()
	return [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($text.ToString()))).Replace('-', '')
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

# The seed is the release tools/scripts/seed-tag pins, checked and fetched by the script every host uses (bash from Git for Windows, an authenticated gh).
Push-Location $root
try { $fetch = Invoke-Native $gitBash @('tools/scripts/fetch-seed.sh', '--if-stale') } finally { Pop-Location }
if ($fetch.ExitCode -ne 0) { "tools/gate.ps1: tools/scripts/fetch-seed.sh failed (exit $($fetch.ExitCode))"; exit 1 }
$env:MINIMAXON_LAUNCH_DIR = (Get-Location).ProviderPath
Push-Location $root
try {
	$fingerprint = Get-GateFingerprint
	$kept = if (Test-Path -LiteralPath $stamp) { [IO.File]::ReadAllText((Join-Path $root $stamp)) } else { '' }
	if ($kept -ne $fingerprint -or -not (Test-Path -LiteralPath $gate)) {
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
		# A source changed while tools/gate/ was built leaves no stamp, so the next run builds it again.
		if ((Get-GateFingerprint) -eq $fingerprint) { [IO.File]::WriteAllText((Join-Path $root $stamp), $fingerprint) }
	}
	# PowerShell reads a bare word with commas (--part=main,fuzz) as an array, which it would hand on as several arguments: each is
	# given back as the one word it was written as. The list is kept a list when it holds one word, which is otherwise handed on as its letters.
	$words = @(foreach ($arg in $args) { if ($arg -is [array]) { $arg -join ',' } else { $arg } })
	& $gate @words
	exit $LASTEXITCODE
} finally {
	Pop-Location
}
