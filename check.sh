#!/bin/sh
# The gate on Linux and macOS: every check AGENTS.md requires, stopping at the first that fails. Its steps are gate/'s (gate check),
# which check.ps1 runs on Windows, so the hosts check the same things (docs/COMPILER.md, "Building on Linux" and "Building on
# macOS"). Arguments go to `maxon corpus`.
exec "$(dirname "$0")/gate.sh" check "$@"
