#!/bin/sh
# stress.sh <count> <seed> [build options]
S=/tmp/fuzz-scratch/smallest
T=/home/user/maxon-land/temp/763-smallest
n=$1; seed=$2; shift 2
sh $S/setup.sh && mkdir -p $T/stress && cp $S/stress.maxon $T/stress/main.maxon && cd $T && ./maxon build stress --output=stress.out "$@" > $S/stress-build.log 2>&1 || { head -20 $S/stress-build.log; exit 1; }
python3 -I $S/stress_gen.py $n $seed && ./stress.out $n; echo "exit $?"
python3 -I $S/stress_read.py $n
