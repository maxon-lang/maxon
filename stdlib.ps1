# Regenerates stdlib/ from maxon's standard library, whose stdlib directory is the argument: gate stdlib, as on Linux, with
# maxon-bin\.maxon\maxon.exe, which it builds first when it is not of the sources as they are. `.\stdlib.ps1 --check <directory>` only
# fails when the regeneration differs from what is committed, leaving stdlib/ as it was.
& "$PSScriptRoot\gate.ps1" stdlib @args
exit $LASTEXITCODE
