# Freezes this tree's compiler as the bootstrap seed and publishes it: `gate seed [--date=YYYY-MM-DD] [--dry-run]` (tools/gate/seed), as
# tools/seed.sh does on Linux and macOS.
& "$PSScriptRoot\gate.ps1" seed @args
exit $LASTEXITCODE
