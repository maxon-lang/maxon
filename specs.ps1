# Regenerates specs/ from maxon's spec tests, whose directory is the argument, and writes specs/passed.txt again: gate specs, as on
# Linux, with maxon-bin\.maxon\maxon.exe, which it builds first when it is not of the sources as they are.
& "$PSScriptRoot\gate.ps1" specs @args
exit $LASTEXITCODE
