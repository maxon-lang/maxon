# WHERE THIS HOST'S MAXON BINARIES ARE, AND WHAT EACH TARGET CALLS ITS BINARY AND ITS ARCHIVE —
# read ONCE, from `tools/scripts/targets/targets.tsv`, for every script that drives or ships one.
#
# ⛔ THE FACT THIS FILE HOLDS IS "AN EXECUTABLE IS CALLED `foo.exe` ON WINDOWS AND `foo` EVERYWHERE
#    ELSE", written ONCE so no script derives it again. A script that spells `.exe` itself works on
#    one host and silently finds nothing on the other — reporting "no compiler" about a tree holding
#    a perfectly good one, which reads as a missing build rather than a missing suffix.
#
# ⇒ Source this, use `$MAXON_EXE_EXT` or the path helpers, and never write
#   `.exe` in a script again.
#   Paths are returned, not echoed with a prefix, so a caller can `[ -x ]` them.

case "$(uname -s)" in
	MINGW*|MSYS*|CYGWIN*|Windows_NT) MAXON_EXE_EXT=".exe"; MAXON_HOST_IS_WINDOWS=1 ;;
	*)                               MAXON_EXE_EXT="";     MAXON_HOST_IS_WINDOWS=0 ;;
esac

# The compiler in <tree> — the one everything here runs. Gitignored; `./tools/gate.sh build` makes it.
maxon_compiler_path() { printf '%s/maxon-bin/.maxon/maxon%s' "$1" "$MAXON_EXE_EXT"; }

# maxon-dev beside it, the compiler's development program; `./tools/gate.sh build --dev` makes it.
maxon_development_compiler_path() { printf '%s/maxon-bin/.maxon/maxon-dev%s' "$1" "$MAXON_EXE_EXT"; }

# The directories a compiler finds by walking up from its executable and compiles every program against, which an
# archive carries beside it.
MaxonLibraryDirectories="runtime stdlib"

# ⛔ THE HOST'S `<arch>-<os>` TARGET KEY, DERIVED ONCE. Release archives, the vendored toolchain and
#    `--target=` all name a platform the same way, so the mapping from `uname` to that spelling is one
#    fact — and a second copy is how one script learns about a platform the others never hear of.
#    Prints the key; a host this project does not target is a hard failure, never a guess.
maxon_host_target() (
	host_os="$(uname -s)"
	host_cpu="$(uname -m)"

	case "$host_os" in
		MINGW*|MSYS*|CYGWIN*|Windows_NT) host_os="windows" ;;
		Darwin*)
			host_os="macos"

			# A shell under Rosetta reports x86_64 on Apple silicon; the hardware is what matters.
			if [ "$host_cpu" = "x86_64" ] && [ "$(sysctl -n hw.optional.arm64 2>/dev/null || echo 0)" = "1" ]; then
				host_cpu="arm64"
			fi ;;
		Linux*) host_os="linux" ;;
		*) host_os="$(printf '%s' "$host_os" | tr '[:upper:]' '[:lower:]')" ;;
	esac

	case "$host_cpu" in
		x86_64|amd64)  host_cpu="x64" ;;
		aarch64|arm64) host_cpu="arm64" ;;
		*)             host_cpu="$(printf '%s' "$host_cpu" | tr '[:upper:]' '[:lower:]')" ;;
	esac

	if ! maxon_is_target "$host_cpu-$host_os"; then
		echo "host-binaries.sh: unsupported host: $host_cpu-$host_os is not a Maxon target (one of: $MaxonTargets)" >&2
		return 1
	fi

	printf '%s-%s' "$host_cpu" "$host_os"
)

# The table every target is read from: TAB-separated, a header row, `-` for an empty cell, and a
# comma list in a cell that holds several values. TSV because POSIX sh and Git Bash have no JSON
# reader. Readers find a column by its header name, never its position. `docs/RELEASING.md` says what
# each column means.
#
# Relative to the repository root, because a sourced POSIX script cannot find its own path: a caller
# that runs anywhere else sets MAXON_TARGETS_TABLE first.
MAXON_TARGETS_TABLE="${MAXON_TARGETS_TABLE:-tools/scripts/targets/targets.tsv}"
TableSeparator="$(printf '\t')"
NoValue="-"

maxon_native_column() {
	[ -r "$MAXON_TARGETS_TABLE" ] || { echo "host-binaries.sh: cannot read $MAXON_TARGETS_TABLE, the table every target is read from" >&2; return 1; }

	awk -F "$TableSeparator" -v column="$1" -v target="${2-}" -v none="$NoValue" '
		function fail(message) {
			print "host-binaries.sh: " message > "/dev/stderr"
			failed = 1
			exit 1
		}

		function column_of(name) {
			if (!(name in index_of)) {
				fail("the table has no `" name "` column")
			}

			return index_of[name]
		}

		{
			sub(/\r$/, "")
		}

		NR == 1 {
			for (i = 1; i <= NF; i++) {
				index_of[$i] = i
			}

			header_width = NF

			runner_column = column_of("runner")
			target_column = column_of("target")
			output_column = column_of(column)

			next
		}

		NF == 0 {
			next
		}

		{
			if (NF != header_width) {
				fail("row " NR " has " NF " fields but the header has " header_width ": " $0)
			}

			if ($runner_column != none && (target == "" || $target_column == target)) {
				print $output_column
			}
		}

		END {
			if (!failed && NR == 0) {
				fail("the table is empty")
			}
		}
	' "$MAXON_TARGETS_TABLE"
}

MaxonTargets="$(maxon_native_column target)" || return 1
MaxonTargets="$(printf '%s' "$MaxonTargets" | tr '\n' ' ')"
[ -n "$MaxonTargets" ] || { echo "host-binaries.sh: $MAXON_TARGETS_TABLE lists no native target" >&2; return 1; }

maxon_is_target() (
	for known_target in $MaxonTargets; do
		[ "$known_target" != "$1" ] || return 0
	done

	return 1
)

maxon_archive_file() (
	maxon_is_target "$2" || { echo "host-binaries.sh: $2 is not a Maxon target (one of: $MaxonTargets)" >&2; exit 1; }

	archive_ext="$(maxon_native_column archive "$2")" || exit 1
	[ -n "$archive_ext" ] || { echo "host-binaries.sh: the table records no archive for $2" >&2; exit 1; }
	[ "$archive_ext" != "$NoValue" ] || { echo "host-binaries.sh: $2 ships no archive" >&2; exit 1; }

	printf 'maxon-%s-%s.%s' "$1" "$2" "$archive_ext"
)
