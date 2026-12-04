# Builds the day-to-day compiler, maxon-bin\.maxon\maxon.exe: the seed builds C1, and C1 builds maxon-bin/ again, so that it carries
# today's code generator (gate build, which does nothing when it is already that build of the sources as they are).
& "$PSScriptRoot\gate.ps1" build @args
exit $LASTEXITCODE
