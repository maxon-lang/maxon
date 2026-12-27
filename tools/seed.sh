#!/bin/sh
# Freezes this tree's compiler as the bootstrap seed and publishes it: `gate seed [--date=YYYY-MM-DD] [--dry-run]` (tools/gate/seed), as
# tools/seed.ps1 does on Windows.
exec sh "$(dirname "$0")/gate.sh" seed "$@"
