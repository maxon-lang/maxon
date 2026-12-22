#!/bin/bash
# probe.sh compiler dir name
M=$1; D=$2; N=$3
$M build $D/$N.maxon --verify-ir > $D/$N.log 2>&1; grep "^error\|panic" $D/$N.log && exit 1
L=${LINES_:-$(awk '/^function main/{exit} /^\t/{print NR}' $D/$N.maxon)}
for l in $L; do echo "$l: $(sed -n ${l}p $D/$N.maxon)"; timeout 30 $M debug --batch "--commands=break $N.maxon:$l;run;locals" $D/$N 2>&1 | python3 /home/user/maxon-463-byref/temp/463b/show.py; done
