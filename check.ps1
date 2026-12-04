# The gate: every check AGENTS.md requires, stopping at the first that fails. Its steps are gate/'s (gate check), which ./check.sh
# runs on Linux and macOS, so the hosts check the same things (docs/COMPILER.md, "Tests"). Arguments go to `maxon corpus`.
& "$PSScriptRoot\gate.ps1" check @args
exit $LASTEXITCODE
