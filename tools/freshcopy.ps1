# Copy-Fresh copies an executable for one timed run into a new directory beside it, under its own file name, and gives the
# copy's path; Remove-Fresh takes that directory away. Windows keeps one load address and one set of cached pages for each
# executable FILE, so every run of one file has the same placement of its code: a bias of up to ~8% that more rounds and
# pairing cannot cancel. A fresh copy is placed anew. Linux and macOS place each process anew, so run.sh needs none.
# Dot-sourced by tools/bench.ps1 and by run.ps1 of a benchrun batch; tools/gate/selftouch's FreshCopy is the gate's own.
function Copy-Fresh([string]$exe) {
	$dir = Join-Path (Split-Path -Parent $exe) ('fresh-' + [guid]::NewGuid().ToString('N'))
	$null = New-Item -ItemType Directory $dir
	$copy = Join-Path $dir (Split-Path -Leaf $exe)
	Copy-Item -LiteralPath $exe -Destination $copy
	return $copy
}

function Remove-Fresh([string]$copy) {
	Remove-Item -LiteralPath (Split-Path -Parent $copy) -Recurse -Force
}
