# Writes specs/passed.txt again from a run of every spec test of specs/ as they are: gate specs --record, as on Linux, with
# maxon-bin\.maxon\maxon.exe, which it builds first when it is not of the sources as they are.
& "$PSScriptRoot\gate.ps1" specs --record
exit $LASTEXITCODE
