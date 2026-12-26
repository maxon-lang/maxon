# runs each many times and counts the ends
cd probe/mac; chmod +x *.exe; sysctl -n hw.ncpu machdep.cpu.brand_string
many() { # exe env runs
  seq 1 $3 | xargs -P6 -I{} sh -c "env $2 MAXON_COUNT_PREEMPTS=on ./$1 > out.{} 2> err.{}; echo \$?" | sort | uniq -c | tr '\n' ' '
  echo "ENDS $1 [$2]"; cat err.* | grep -E "^panic|^fatal|errno" | sort | uniq -c | head -5
  cat err.* | grep -oE "armed [0-9]+" | awk '{s+=$2} END {print "   armed", s}'; rm -f out.* err.*; }
many ret-old.exe MAXON_MAX_PROCS=1 60
many ret-new.exe MAXON_MAX_PROCS=1 60
for n in 509 13; do for p in 1 2 4; do
  many seed12-plain.exe "MAXON_MOVE_STACKS=$n MAXON_MAX_PROCS=$p" 60
  many seed12-fast.exe "MAXON_MOVE_STACKS=$n MAXON_MAX_PROCS=$p" 60
done; done
many seed12-fast.exe "MAXON_MAX_PROCS=2" 100
