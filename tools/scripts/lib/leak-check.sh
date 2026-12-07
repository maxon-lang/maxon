# The leak check a harness builds its Maxon programs with, and the exit code such a program fails it with when main
# returned and a box, a behaviour or a green thread was still live (docs/COMPILER.md, "Counting allocations"). Only a
# build given the flag checks; any other exits with main's own code, so a harness that reads the code for a leak must
# build with it.
#
# POSIX sh, as the other files here.

MAXON_LEAK_CHECK_FLAG="--count-allocations"

# maxon_leak_exit_code <tree>: the code, read from the compiler's own table in <tree> so that no script spells it.
maxon_leak_exit_code() (
	table="${1:-.}/maxon-bin/backend/abi.tsv"
	code="$(awk -F'\t' '$1 == "const" && $2 == "leakExitCode" { print $3 }' "$table")"

	if [ -z "$code" ]; then
		echo "maxon_leak_exit_code: no leakExitCode row in $table" >&2
		return 1
	fi
	printf '%s' "$code"
)
