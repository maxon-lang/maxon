#!/bin/sh
# Stage a private copy of the tree's library with Deflater made public, for measuring.
set -e
T=/home/user/maxon-land/temp/763-smallest
rm -rf "$T/stdlib"
mkdir -p "$T"
cp /home/user/maxon-land/maxon-bin/.maxon/maxon "$T/maxon"
cp -r /home/user/maxon-land/stdlib "$T/stdlib"
[ -d "$T/runtime" ] || cp -r /home/user/maxon-land/runtime "$T/runtime"
sed -i 's/^export type Deflater/public type Deflater/; s/^\texport static function create(effort/\tpublic static function create(effort/; s/^\texport function write(/\tpublic function write(/; s/^\texport function finish(/\tpublic function finish(/' "$T/stdlib/compress/deflate/Deflater.maxon"
[ -z "$VAR" ] || cp $VAR/*.maxon "$T/stdlib/compress/deflate/"
