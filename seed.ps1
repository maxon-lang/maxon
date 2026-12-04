# Freezes this tree's compiler as the bootstrap seed and publishes it: gate chain (the seed that builds the tree reproduces itself),
# gate build (maxon-bin\.maxon\maxon.exe through C1), scripts/freeze-seed.sh (that compiler builds maxon-bin/ for each target, packaged), scripts/publish-seed.sh (the `seed-*` pre-release,
# and scripts/seed-tag written for the caller to commit). No binary is committed. Needs bash from Git for Windows and an authenticated gh.
$ErrorActionPreference = 'Stop'
# Git for Windows' bash runs the scripts: the bash that PATH finds first may be WSL's, which would run them as Linux.
$gitBash = Join-Path (Split-Path (Split-Path (Get-Command git).Source)) 'bin\bash.exe'
Push-Location $PSScriptRoot
try {
	& "$PSScriptRoot\gate.ps1" chain
	if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
	& "$PSScriptRoot\gate.ps1" build
	if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
	& $gitBash scripts/freeze-seed.sh @args
	if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
	& $gitBash scripts/publish-seed.sh
	exit $LASTEXITCODE
} finally {
	Pop-Location
}