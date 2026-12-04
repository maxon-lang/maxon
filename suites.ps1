# The suites a compiler must pass, with the compiler at the first argument and the arguments after it going to
# `maxon corpus`: gate suites, which the gate and the seed renewal run.
& "$PSScriptRoot\gate.ps1" suites @args
exit $LASTEXITCODE
