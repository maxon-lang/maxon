# Writes the library's one generated file, the curves' CombTables.maxon, again: gate stdlib, as on Linux, with
# maxon-bin\.maxon\maxon.exe, which it builds first when it is not of the sources as they are. `.\stdlib.ps1 --check` only fails
# when that differs from what is committed, leaving the file as it was.
& "$PSScriptRoot\gate.ps1" stdlib @args
exit $LASTEXITCODE
