# Compares the release scripts with the program tools/release on Windows. Run in PowerShell 7 from the root of a clean checkout
# of this branch, with tags fetched and gh signed in. It publishes, tags and dispatches nothing. It deletes nothing that it did not
# make: it stops where dist\ exists, and everything it writes goes to a new directory under %TEMP%, which it names at the end.
$ErrorActionPreference = 'Stop'

if (Test-Path dist) { throw 'dist\ exists: move it away first, this script packages into it' }
if (git status --porcelain) { throw 'the checkout has uncommitted changes, which the preflight would report' }

.\tools\gate.ps1 build
if ($LASTEXITCODE) { throw 'gate build failed' }
.\tools\gate.ps1 program tools/release
if ($LASTEXITCODE) { throw 'gate program tools/release failed' }

$bash = .\tools\scripts\git-bash.ps1
$tar = "$env:SystemRoot\System32\tar.exe"
$work = Join-Path $env:TEMP "release-compare-$(Get-Random)"
New-Item -ItemType Directory $work | Out-Null

function Show-Difference($title, $old, $new) {
	$difference = Compare-Object @($old) @($new)
	if ($difference) { "DIFFERENT  $title  (<= old only, => new only)"; $difference | Format-Table -AutoSize | Out-String -Width 250 }
	else { "SAME       $title" }
}

# Verbs that only read: the old script's lines, with its name for a prefix made the program's, beside the new verb's.
function Compare-Verb($title, $script, $scriptArguments, $verbArguments) {
	$old = & $bash "tools/scripts/$script.sh" @scriptArguments 2>&1 | ForEach-Object { "$_" -replace '(release-notes|release-preflight|release-postflight|extension-release-gate)\.sh:', 'release:' -replace 'extension-release-gate:', 'release:' }
	$oldExit = $LASTEXITCODE
	$new = & .\bin\release.exe @verbArguments 2>&1 | ForEach-Object { "$_" }
	$newExit = $LASTEXITCODE
	$old | Set-Content "$work\$title.old.txt"
	$new | Set-Content "$work\$title.new.txt"
	Show-Difference "$title (exit $oldExit, $newExit)" ($old + "exit $oldExit") ($new + "exit $newExit")
}

$PSNativeCommandUseErrorActionPreference = $false
$ErrorActionPreference = 'Continue'
Compare-Verb 'notes' 'release-notes' @('--section=0.7.0') @('notes', '--section=0.7.0')
Compare-Verb 'extension' 'extension-release-gate' @('--at=v0.7.0') @('extension', '--at=v0.7.0')
Compare-Verb 'postflight' 'release-postflight' @('0.7.0') @('postflight', '0.7.0')
Compare-Verb 'preflight' 'release-preflight' @('0.7.0') @('preflight', '0.7.0')

'== asset, live, against the release''s SHA256SUMS'
foreach ($name in 'SHA256SUMS', 'maxon-0.7.0-x64-windows.zip') {
	.\bin\release.exe asset v0.7.0 $name "$work\asset"
	if ($LASTEXITCODE) { "FAILED     asset $name" }
}
$hash = (Get-FileHash "$work\asset\maxon-0.7.0-x64-windows.zip").Hash.ToLower()
if (Select-String -Quiet -SimpleMatch $hash "$work\asset\SHA256SUMS") { 'SAME       the archive and its line of SHA256SUMS' } else { "DIFFERENT  the archive has $hash" }

$ErrorActionPreference = 'Stop'
& $bash tools/scripts/release.sh --package --skip-tests
if ($LASTEXITCODE) { throw 'old native package failed' }
& $bash tools/scripts/release.sh --package --target=x64-linux
if ($LASTEXITCODE) { throw 'old cross package failed' }
Move-Item dist "$work\old"
.\bin\release.exe package --skip-tests
if ($LASTEXITCODE) { throw 'new native package failed' }
.\bin\release.exe package --target=x64-linux
if ($LASTEXITCODE) { throw 'new cross package failed' }
Move-Item dist "$work\new"

foreach ($archive in (Get-ChildItem "$work\old" | Where-Object { $_.Name -match '\.(zip|tar\.gz)$' })) {
	$name = $archive.Name
	$list = @{}
	$content = @{}
	foreach ($side in 'old', 'new') {
		$into = "$work\unpacked\$side\$name"
		New-Item -ItemType Directory -Force $into | Out-Null
		& $tar -xf "$work\$side\$name" -C $into
		$list[$side] = & $tar -tvf "$work\$side\$name" | ForEach-Object { $f = $_ -split '\s+'; "$($f[0]) $($f[-1])" } | Sort-Object
		$base = (Resolve-Path $into).Path
		$content[$side] = Get-ChildItem -Recurse -File -Force $into | ForEach-Object { "$($_.FullName.Substring($base.Length)) $((Get-FileHash $_.FullName).Hash)" } | Sort-Object
	}
	Show-Difference "$name, entries and modes" $list.old $list.new
	Show-Difference "$name, contents" $content.old $content.new
}
"everything is kept in $work"
