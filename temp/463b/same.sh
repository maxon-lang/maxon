#!/bin/bash
# same.sh: executables of base and new, with and without debug info, are one
cd /home/user/maxon-463-byref; D=temp/463b/same; rm -rf $D; mkdir -p $D
B=${BASE:-temp/463b/base/maxon}; N=maxon-bin/.maxon/maxon
cmpall() { # name src
  $B build $2 --output=$D/$1.b --verify-ir >/dev/null 2>$D/$1.err || { echo "$1 base fails: $(head -1 $D/$1.err)"; return; }
  $N build $2 --output=$D/$1.n --verify-ir >$D/$1.nerr 2>&1 || { echo "$1 NEW FAILS: $(grep -m2 "error\|panic\|ir" $D/$1.nerr)"; return; }
  $N build $2 --output=$D/$1.o --no-debug-info >/dev/null 2>&1
  cmp $D/$1.b $D/$1.n && cmp $D/$1.n $D/$1.o && echo "$1 same; sidecar $(stat -c %s $D/$1.b.mxdbg) -> $(stat -c %s $D/$1.n.mxdbg)"
}
for x in "$@"; do cmpall $(basename $x .maxon) $x; done
