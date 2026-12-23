#!/bin/sh
# Runs the HTTP requests/s benchmark (bench/README.md, "http"): maxon's bench/http/hello.maxon on the library's
# HttpServer, Go's net/http (bench/http/gobench serve) and the old library's HttpServer (bench/http/maxon/hello.maxon, built by
# the old compiler at MAXON), each driven by the load generator (bench/http/gobench load) on the loopback.
#
#   bench/http/rps.sh
#   ROUNDS=3 WORKERS=4 CONNS="1 8 64 256" DURATION=5s bench/http/rps.sh
#
# Each round starts each server and runs the load at each count of kept connections (CONNS), then the chunked-POST lanes on
# kept connections (CHUNKED_CONNS, -chunked: a 1 KiB body in four chunks), then the one-request-a-connection lanes
# (CLOSE_CONNS, -close), which the old server, closing after every answer, runs alone of the kept ones.
# Every server is given WORKERS processors (MAXON_MAX_PROCS, GOMAXPROCS), and the load generator CLIENT_PROCS. The
# rounds are interleaved, and the last lines are each lane's medians.
set -e
cd "$(dirname "$0")/../.."
: "${ROUNDS:=3}" "${WORKERS:=4}" "${CLIENT_PROCS:=4}" "${CONNS:=1 8 64 256}" "${CHUNKED_CONNS:=1 8 64 256}" "${CLOSE_CONNS:=1 8 64}"
: "${DURATION:=5s}" "${WARMUP:=1s}" "${COMPILER:=maxon-bin/.maxon/maxon}" "${MAXON:=$HOME/Dev/maxon/maxon-bin/.maxon/maxon}"
"$COMPILER" build bench/http/hello.maxon --no-debug-info --output=bin/http-hello < /dev/null
go -C bench build -o ../bin/http-gobench ./http/gobench
work=$(mktemp -d "${TMPDIR:-/tmp}/http-rps.XXXXXX")
servers="maxon go"
if [ -x "$MAXON" ]; then
	cp bench/http/maxon/hello.maxon "$work/main.maxon"
	(cd "$work" && "$MAXON" build main.maxon --output="$work/maxon-hello" > "$work/build.log" 2>&1 < /dev/null) || { cat "$work/build.log"; exit 1; }
	servers="$servers old-maxon"
fi

# start <server>: runs it in the background with WORKERS processors and sets pid and port.
start() {
	case $1 in
	maxon) MAXON_MAX_PROCS=$WORKERS bin/http-hello 0 < /dev/null > "$work/out" 2>&1 & ;;
	go) GOMAXPROCS=$WORKERS bin/http-gobench serve 0 < /dev/null > "$work/out" 2>&1 & ;;
	old-maxon) MAXON_MAX_PROCS=$WORKERS "$work/maxon-hello" < /dev/null > "$work/out" 2>&1 & ;;
	esac
	pid=$!
	port=
	for _ in $(seq 100); do
		port=$(awk '/^listening/ { print $2 }' "$work/out")
		[ -n "$port" ] && return
		sleep 0.05
	done
	cat "$work/out"
	exit 1
}

for round in $(seq "$ROUNDS"); do
	for server in $servers; do
		start "$server"
		if [ "$server" != old-maxon ]; then
			for c in $CONNS; do
				GOMAXPROCS=$CLIENT_PROCS bin/http-gobench load -addr "127.0.0.1:$port" -c "$c" -d "$DURATION" -warmup "$WARMUP" -pid "$pid" -label "$server" < /dev/null | tee -a "$work/results"
			done
			for c in $CHUNKED_CONNS; do
				GOMAXPROCS=$CLIENT_PROCS bin/http-gobench load -chunked -addr "127.0.0.1:$port" -c "$c" -d "$DURATION" -warmup "$WARMUP" -pid "$pid" -label "$server-chunked" < /dev/null | tee -a "$work/results"
			done
		fi
		for c in $CLOSE_CONNS; do
			GOMAXPROCS=$CLIENT_PROCS bin/http-gobench load -close -addr "127.0.0.1:$port" -c "$c" -d "$DURATION" -warmup "$WARMUP" -pid "$pid" -label "$server-close" < /dev/null | tee -a "$work/results"
		done
		kill "$pid"
		wait "$pid" 2> /dev/null || true
	done
done

echo "== medians of $ROUNDS rounds, $WORKERS server processors, $CLIENT_PROCS client processors"
awk '
function median(list,    n, v, i, j, t) {
	n = split(list, v, " ")
	for (i = 1; i <= n; i++) for (j = i + 1; j <= n; j++) if (v[j] + 0 < v[i] + 0) { t = v[i]; v[i] = v[j]; v[j] = t }
	return v[int((n + 1) / 2)]
}
{
	key = $2 " " $3
	if (!(key in seen)) order[++lanes] = key
	seen[key] = 1
	for (f = 4; f <= NF; f++) {
		split($f, kv, "=")
		if (!((key, kv[1]) in values)) names[key] = names[key] " " kv[1]
		values[key, kv[1]] = values[key, kv[1]] " " kv[2]
	}
}
END {
	for (i = 1; i <= lanes; i++) {
		k = order[i]
		line = "median " k
		n = split(names[k], field, " ")
		for (f = 1; f <= n; f++) {
			if (field[f] == "errors") { all = substr(values[k, "errors"], 2); gsub(/ /, ",", all); line = line " errors=" all }
			else line = line " " field[f] "=" median(values[k, field[f]])
		}
		print line
	}
}' "$work/results"
rm -rf "$work"
