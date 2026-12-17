#!/usr/bin/env bash
#
# Build every Maxon program directory under `tools/scripts/` and run none of them, so a script nobody runs in
# CI still fails the run that stops it compiling. A program directory is a tracked directory directly
# under `tools/scripts/` holding a `.maxon` file; the set is derived so a new one is built without anyone
# listing it. A directory holding a `compile-all.sh` builds its own programs and is left to that script.
# Every directory is built even after one fails, so one run names all of them. A failure keeps
# `temp/build-script-programs/` with each directory's log. `MAXON=<path>` builds with that compiler, as the drivers
# of `multicore-stress/` take it.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
. tools/scripts/lib/host-binaries.sh
. tools/scripts/lib/scratch-dir.sh
. tools/scripts/lib/script-programs.sh
. tools/scripts/lib/subject-loop.sh

compiler="${MAXON:-$(maxon_compiler_path .)}"
[ -x "$compiler" ] || { echo "build-script-programs.sh: no compiler at $compiler — run \`./tools/gate.sh build\` at the repo root" >&2; exit 1; }

out="temp/build-script-programs"
rm -rf "$out"
mkdir -p "$out"

trap 'scratch_dir_on_exit $? "$out" "build-script-programs.sh" 0' EXIT

programs="$(script_program_dirs)"

if [ -z "$programs" ]; then
	echo "build-script-programs.sh: no tracked directory under tools/scripts/ holds a .maxon file" >&2
	exit 1
fi

echo "program directories: $(printf '%s' "$programs" | tr '\n' ' ')"

SubjectScript="build-script-programs.sh"
SubjectDone="built"
SubjectRefusal="did not build"

for program in $programs; do
	subject_run "tools/scripts/$program" "$out/$program.log" "$compiler" build "tools/scripts/$program" --output="$out/$program"
done

subject_report
