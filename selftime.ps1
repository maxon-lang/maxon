# Times a build of maxon-bin/ by the seed, C1 and C2 and adds one row to docs/self-compile-times.md: gate selftime, which every host
# runs and which `gate land` runs after each push that changes the compiler (docs/COMPILER.md, "Tests"). The arguments go to it:
#   .\selftime.ps1 [--tree=<dir>] [--commit=<rev>] [--note=<text>] [--table=<file>]
& "$PSScriptRoot\gate.ps1" selftime @args
exit $LASTEXITCODE
