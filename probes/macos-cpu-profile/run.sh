#!/bin/bash
# run.sh idle|load [seconds]   (seconds: 30 unless given; give 2 or 3 only to try the script)
cd "$(dirname "$0")" || exit 2
mode=$1
secs=${2:-30}
case $mode in
  idle) turns="1 2" ;;
  load) turns="1" ;;
  *) echo "usage: run.sh idle|load [seconds]"; exit 2 ;;
esac

clang -O2 -Wall -Wextra -o cprobe cprobe.c
code=$?
[ $code -eq 0 ] || exit $code

out=out/$mode-$(date +%H%M%S)
mkdir -p "$out" || exit 2

burners=()
end_load() {
  if [ ${#burners[@]} -gt 0 ]; then
    kill "${burners[@]}" 2> /dev/null
    wait "${burners[@]}" 2> /dev/null
    burners=()
  fi
}
trap end_load EXIT
trap 'exit 130' INT TERM

uptime | tee "$out/uptime-before.txt"
if [ "$mode" = load ]; then
  # Each burner also ends by itself, should this script be killed outright.
  for i in $(seq 16); do
    ./cprobe burn $((secs * 20 + 300)) &
    burners+=($!)
  done
  sleep 2
fi

results=$out/results.txt
: > "$results"
one() { # turn method bursts [calls] [noread]
  local turn=$1 method=$2 bursts=$3
  shift 3
  local file
  file=$out/$(IFS=-; echo "$method-$bursts${*:+-$*}-$turn").txt
  echo "== $file"
  ./cprobe "$method" "$bursts" "$secs" "$@" > "$file" 2>&1
  local code=$?
  if [ $code -ne 0 ]; then
    echo "FAILED, exit $code"
    cat "$file"
    exit 1
  fi
  grep '^RESULT' "$file" | sed "s/^RESULT/turn=$turn/" >> "$results"
}

for turn in $turns; do
  for method in a b; do
    for bursts in short long; do
      one "$turn" "$method" "$bursts"
    done
  done
done
for turn in $turns; do
  for method in a b; do
    one "$turn" "$method" short calls
  done
done
# Control: the short runs again, with and without `calls`, without the thread-clock reads.
for turn in $turns; do
  for method in a b; do
    one "$turn" "$method" short noread
    one "$turn" "$method" short calls noread
  done
done

end_load
uptime | tee "$out/uptime-after.txt"

awk -v mode="$mode" '
function row(a, m, b, c, nr, run, f, k, cpu, s, r, sl, sk, mi, late) {
  printf "%-4s %-2s %-5s %-5s %-6s %-3s | %-18s | %-18s | %-6s %-7s %-5s | %-13s | %-7s %-6s %s\n", a, m, b, c, nr, run, f, k, cpu, s, r, sl, sk, mi, late
}
BEGIN { row("mode", "m", "burst", "calls", "noread", "run", "first% clk/mk/pc", "calls% clk/mk/pc", "cpu s", "samples", "ratio", "sleep mk/pc/rd", "skipped", "missed", "late us med/p90") }
{
  split("", v)
  for (i = 1; i <= NF; i++) { split($i, kv, "="); v[kv[1]] = kv[2] }
  b = v["method"] == "b"
  row(mode, v["method"], v["bursts"], v["calls"], v["noread"], v["turn"],
    (v["noread"] ? "-" : v["clk_first"]) "/" v["mark_first"] "/" v["pc_first"],
    v["calls"] ? (v["noread"] ? "-" : v["clk_calls"]) "/" v["mark_calls"] "/" v["pc_calls"] : "-",
    v["cpu"], v["samples"], v["ratio"], v["sleep_mark"] "/" v["sleep_pc"] "/" v["read_pc"],
    b ? v["skipped"] : "-", b ? v["missed"] : "-", b ? v["late_med"] "/" v["late_p90"] : "-")
}' "$results" | tee "$out/table.txt"
echo "outputs in $(pwd)/$out"
