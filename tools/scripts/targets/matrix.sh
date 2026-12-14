#!/bin/sh

set -eu

here="$(cd "$(dirname "$0")" && pwd)"
repo_root="$(cd "$here/../../.." && pwd)"
MAXON_TARGETS_TABLE="${MAXON_TARGETS_TABLE:-$repo_root/tools/scripts/targets/targets.tsv}"
export MAXON_TARGETS_TABLE

# shellcheck source=tools/scripts/lib/host-binaries.sh
. "$repo_root/tools/scripts/lib/host-binaries.sh"

usage() {
	printf '%s\n' \
		'usage: matrix.sh json [--columns A,B,...] [--with NAME=A,B ...] [--each NAME=COLUMN ...] [SELECTOR ...]' \
		'--columns A,B,... emits only these columns, in this order, before the added dimensions' \
		'--with NAME=A,B crosses every row with the listed values' \
		'--each NAME=COLUMN crosses every row with the items of its comma-list COLUMN cell: none for `-`' \
		'       matrix.sh list COLUMN [SELECTOR ...]' \
		'a SELECTOR is native, cross or COLUMN=VALUE (the cell is a comma list holding VALUE); all must hold' >&2
	exit 2
}

selected_rows() {
	selection="$(maxon_table_select "$@")" || exit 1
	[ -n "$selection" ] || { echo "matrix.sh: no row of $MAXON_TARGETS_TABLE matches: ${selectors:-every row}" >&2; exit 1; }

	printf '%s\n' "$selection"
}

dimension_name() {
	printf '%s' "$1" | sed 's/[=#].*//'
}

add_dimension() {
	option="$1"
	name="$2"

	for declared in $dimensions; do
		[ "$(dimension_name "$declared")" != "$name" ] || { echo "matrix.sh: $option \`$name\` is given twice" >&2; exit 2; }
	done

	dimensions="$dimensions $3"
	dimension_names="$dimension_names $option:$name"
}

require_column() {
	for column in $(maxon_table_header); do
		[ "$column" != "$1" ] || return 0
	done

	echo "matrix.sh: $2 \`$1\` is not a column of $MAXON_TARGETS_TABLE" >&2
	exit 2
}

json_matrix() {
	dimensions=""
	dimension_names=""
	columns=""
	selectors=""

	while [ $# -gt 0 ]; do
		case "$1" in
			--with)
				[ $# -ge 2 ] || usage

				case "$2" in
					?*=?*) ;;
					*) echo "matrix.sh: --with takes NAME=A,B, not \`$2\`" >&2; exit 2 ;;
				esac

				case ",${2#*=}," in
					*",,"*) echo "matrix.sh: --with \`$2\` holds an empty value" >&2; exit 2 ;;
				esac

				add_dimension --with "${2%%=*}" "$2"
				shift 2 ;;
			--each)
				[ $# -ge 2 ] || usage

				case "$2" in
					?*=?*) ;;
					*) echo "matrix.sh: --each takes NAME=COLUMN, not \`$2\`" >&2; exit 2 ;;
				esac

				require_column "${2#*=}" "--each \`$2\` names"
				add_dimension --each "${2%%=*}" "${2%%=*}#${2#*=}"
				shift 2 ;;
			--columns)
				[ $# -ge 2 ] || usage
				[ -z "$columns" ] || { echo "matrix.sh: --columns is given twice" >&2; exit 2; }

				case "$2" in
					""|,*|*,|*",,"*) echo "matrix.sh: --columns takes A,B,..., not \`$2\`" >&2; exit 2 ;;
				esac

				columns="$2"
				shift 2 ;;
			*) selectors="$selectors $1"; shift ;;
		esac
	done

	emitted="$(maxon_table_header | paste -s -d , -)"

	if [ -n "$columns" ]; then
		emitted=""

		for column in $(printf '%s' "$columns" | tr ',' ' '); do
			require_column "$column" "--columns"

			case ",$emitted," in
				*",$column,"*) echo "matrix.sh: --columns names \`$column\` twice" >&2; exit 2 ;;
			esac

			emitted="${emitted:+$emitted,}$column"
		done
	fi

	for declared in $dimension_names; do
		case ",$emitted," in
			*",${declared#*:},"*) echo "matrix.sh: ${declared%%:*} \`${declared#*:}\` is already a column of the matrix" >&2; exit 2 ;;
		esac
	done

	# shellcheck disable=SC2086
	rows="$(selected_rows '*' $selectors)" || exit 1
	# shellcheck disable=SC2086
	unrunnable="$(maxon_table_select target cross $selectors)" || exit 1

	if [ -n "$unrunnable" ]; then
		echo "matrix.sh: the selection holds targets with no runner, which a job cannot run on: $(printf '%s' "$unrunnable" | tr '\n' ' '). Select native targets" >&2
		exit 1
	fi

	header="$(maxon_table_header | paste -s -d "$TableSeparator" -)"

	printf '%s\n%s\n' "$header" "$rows" | awk -F "$TableSeparator" -v dimensions="$dimensions" -v emitted="$emitted" '
		function quoted(text) {
			if (text ~ /["\\]/) {
				print "matrix.sh: `" text "` holds a quote or a backslash, which this does not escape" > "/dev/stderr"
				failed = 1
				exit 1
			}

			return "\"" text "\""
		}

		BEGIN {
			dimension_count = split(dimensions, dimension, " ")
		}

		NR == 1 {
			for (i = 1; i <= NF; i++) {
				column_index[$i] = i
			}

			width = split(emitted, key, ",")

			for (i = 1; i <= width; i++) {
				source[i] = column_index[key[i]]
			}

			next
		}

		{
			object = ""

			for (i = 1; i <= width; i++) {
				object = object (i > 1 ? "," : "") quoted(key[i]) ":" quoted($(source[i]))
			}

			variants[1] = object
			variant_count = 1

			for (d = 1; d <= dimension_count; d++) {
				at = index(dimension[d], "=")

				if (at > 0) {
					name = substr(dimension[d], 1, at - 1)
					value_count = split(substr(dimension[d], at + 1), value, ",")
				} else {
					at = index(dimension[d], "#")
					name = substr(dimension[d], 1, at - 1)
					each_column = substr(dimension[d], at + 1)
					each_cell = $(column_index[each_column])

					if (each_cell == "") {
						print "matrix.sh: --each " name "=" each_column " needs a list or `-`, but " $(column_index["target"]) " holds an empty cell" > "/dev/stderr"
						failed = 1
						exit 1
					}

					value_count = each_cell == "-" ? 0 : split(each_cell, value, ",")
				}

				next_count = 0

				for (v = 1; v <= variant_count; v++) {
					for (w = 1; w <= value_count; w++) {
						next_count++
						expanded[next_count] = variants[v] "," quoted(name) ":" quoted(value[w])
					}
				}

				for (v = 1; v <= next_count; v++) {
					variants[v] = expanded[v]
				}

				variant_count = next_count
			}

			for (v = 1; v <= variant_count; v++) {
				entries[++entry_count] = "{" variants[v] "}"
			}
		}

		END {
			if (failed) {
				exit 1
			}

			line = ""

			for (e = 1; e <= entry_count; e++) {
				line = line (e > 1 ? "," : "") entries[e]
			}

			print "{\"include\":[" line "]}"
		}
	'
}

column_list() {
	[ $# -ge 1 ] || usage
	column="$1"
	shift
	selectors="$*"
	# shellcheck disable=SC2086
	selected_rows "$column" $selectors
}

[ $# -gt 0 ] || usage
mode="$1"
shift

case "$mode" in
	json) json_matrix "$@" ;;
	list) column_list "$@" ;;
	*) usage ;;
esac
