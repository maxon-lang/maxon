# The gate, gate/ (gate/README.md), started on Windows: every command of it, `.\gate.ps1 <command> [arguments]`, as gate.sh starts
# it on Linux and macOS. It builds gate/ with the host's seed into bin\gate.exe when the fingerprint of what that build reads (the
# names, sizes and times of the files of gate/, runtime/ and stdlib/, and the seed) is not the one bin\gate.fingerprint holds, then
# runs it in the repository's root with the arguments, a path in them taken from where it was started (MINIMAXON_LAUNCH_DIR). It
# holds no step of the gate: those are gate/'s.
$ErrorActionPreference = 'Stop'
# Git for Windows' bash runs the scripts: the bash that PATH finds first may be WSL's, which would run them as Linux.
$gitBash = Join-Path (Split-Path (Split-Path (Get-Command git).Source)) 'bin\bash.exe'
$root = $PSScriptRoot
$seed = '.\.bootstrap\maxon.exe'
$gate = '.\bin\gate.exe'
$stamp = '.\bin\gate.fingerprint'

# fingerprint is the digest of what a build of gate/ reads, but a directory whose name starts with a dot, which holds no module
# (`maxon test` stages a copy of the sources it tests in `.maxon\`).
function Get-GateFingerprint {
	$text = [Text.StringBuilder]::new()
	$seedFile = [IO.FileInfo]::new((Join-Path $root $seed))
	[void]$text.Append($gate).Append("`n").Append($seed).Append(' ').Append($seedFile.Length).Append(' ').Append($seedFile.LastWriteTimeUtc.Ticks).Append("`n")
	foreach ($dir in 'gate', 'runtime', 'stdlib') {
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

# The seed is the release scripts/seed-tag pins, fetched by the script every host uses (bash from Git for Windows, an authenticated gh).
if (-not (Test-Path -LiteralPath (Join-Path $root $seed))) {
	Push-Location $root
	try { & $gitBash scripts/fetch-seed.sh } finally { Pop-Location }
	if ($LASTEXITCODE -ne 0) { Write-Host 'gate.ps1: scripts/fetch-seed.sh failed'; exit 1 }
}
$env:MINIMAXON_LAUNCH_DIR = (Get-Location).ProviderPath
Push-Location $root
try {
	$fingerprint = Get-GateFingerprint
	$kept = if (Test-Path -LiteralPath $stamp) { [IO.File]::ReadAllText((Join-Path $root $stamp)) } else { '' }
	if ($kept -ne $fingerprint -or -not (Test-Path -LiteralPath $gate)) {
		[void](New-Item -ItemType Directory -Force bin)
		if (Test-Path -LiteralPath $stamp) { Remove-Item -LiteralPath $stamp }
		$built = & $seed build gate "--output=$gate" 2>&1
		if ($LASTEXITCODE -ne 0) {
			$built | Out-Host
			Write-Host "gate.ps1: $seed build gate failed"
			exit 1
		}
		# A source changed while gate/ was built leaves no stamp, so the next run builds it again.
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
