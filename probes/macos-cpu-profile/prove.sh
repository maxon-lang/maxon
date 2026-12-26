#!/bin/bash
# Proofs of the instrument, 3 s each: clock shares without profiling, then steady spinning under both methods.
cd "$(dirname "$0")" || exit 2
clang -O2 -Wall -Wextra -o cprobe cprobe.c
code=$?
[ $code -eq 0 ] || exit $code
uptime
for args in "none short 3" "none long 3" "none short 3 calls" "a steady 3" "b steady 3"; do
  echo "== $args"
  ./cprobe $args
  code=$?
  echo "exit $code"
done
