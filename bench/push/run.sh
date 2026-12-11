#!/bin/sh
# Runs the push benchmark (bench/README.md, "push"): minimaxon's bench/push/push.maxon and Go's append (bench/push/gobench).
# Each lane prints a `result <lane> <ns a round> <ps an element>` line.
#
#   bench/push/run.sh
#   ROUNDS=20000 COMPILER=bin/c1 bench/push/run.sh
set -e
cd "$(dirname "$0")/../.."
: "${ROUNDS:=20000}" "${COMPILER:=maxon-bin/.maxon/maxon}"
"$COMPILER" build bench/push/push.maxon --no-debug-info --output=bin/push-bench
go -C bench build -o ../bin/push-gobench ./push/gobench
echo "== minimaxon"
bin/push-bench "$ROUNDS" < /dev/null
echo "== go"
bin/push-gobench "$ROUNDS" < /dev/null
