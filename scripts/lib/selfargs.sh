# The arguments of a build of the compiler itself, as `gate selfargs` prints them, one to a line: bash, and bash 3.2 at
# that (macOS's /bin/bash), so no `mapfile`; the output is read whole first, so that a gate that fails stops the build
# instead of handing the compiler a partial line list.

# maxon_selfargs <caller> <command...> runs the command (a `gate selfargs`) and sets the array maxon_selfargs_out to the
# lines it printed.
maxon_selfargs() {
	local caller="$1" out line
	shift
	out="$("$@")" || { echo "$caller: $* failed" >&2; return 1; }
	maxon_selfargs_out=()
	while IFS= read -r line; do
		line="${line%$'\r'}"
		[ -z "$line" ] || maxon_selfargs_out+=("$line")
	done <<EOT
$out
EOT
	[ "${#maxon_selfargs_out[@]}" -gt 0 ] || { echo "$caller: $* gave no arguments" >&2; return 1; }
}
