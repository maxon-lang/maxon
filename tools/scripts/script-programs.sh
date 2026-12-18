#!/usr/bin/env bash
#
# Run the compiler's verb, `build` or `lint`, on every Maxon program directory under `tools/scripts/` and run none of
# them, so a script nobody runs in CI still fails the run that stops it compiling or linting clean (`maxon build`
# runs none of the lint rules). A program directory is a tracked directory directly under `tools/scripts/` holding a
# `.maxon` file; the set is derived so a new one is covered without anyone listing it. A directory holding a
# `compile-all.sh` compiles its own programs and is left to that script.
# Every directory is compiled even after one fails, so one run names all of them. A failure keeps
# `temp/script-programs/` with each directory's log. `MAXON=<path>` uses that compiler, as the drivers
# of `multicore-stress/` take it.
#
#   tools/scripts/script-programs.sh <build|lint>

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$repo_root"
. tools/scripts/lib/host-binaries.sh
. tools/scripts/lib/scratch-dir.sh
. tools/scripts/lib/script-programs.sh
. tools/scripts/lib/subject-loop.sh

verb="${1:-}"

case "$verb" in
	build) SubjectDone="built"; SubjectRefusal="did not build" ;;
	lint) SubjectDone="linted"; SubjectRefusal="did not lint clean" ;;
	*) echo "usage: script-programs.sh <build|lint>" >&2; exit 2 ;;
esac

compiler="${MAXON:-$(maxon_compiler_path .)}"
[ -x "$compiler" ] || { echo "script-programs.sh: no compiler at $compiler — run \`./tools/gate.sh build\` at the repo root" >&2; exit 1; }

out="temp/script-programs"
rm -rf "$out"
mkdir -p "$out"

trap 'scratch_dir_on_exit $? "$out" "script-programs.sh" 0' EXIT

programs="$(script_program_dirs)"

if [ -z "$programs" ]; then
	echo "script-programs.sh: no tracked directory under tools/scripts/ holds a .maxon file" >&2
	exit 1
fi

echo "program directories: $(printf '%s' "$programs" | tr '\n' ' ')"

SubjectScript="script-programs.sh"

for program in $programs; do
	if [ "$verb" = "build" ]; then
		subject_run "tools/scripts/$program" "$out/$program.log" "$compiler" build "tools/scripts/$program" --output="$out/$program"
	else
		subject_run "tools/scripts/$program" "$out/$program.log" "$compiler" lint "tools/scripts/$program"
	fi
done

subject_report
