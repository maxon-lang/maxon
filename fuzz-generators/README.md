# Generators from the reviews of deflate and gzip

The scripts as they were run, for the fuzz verb of maxon-lang/maxon#1068. They are not tidied and not tested. One thing
is changed: the scratch directory they used is spelled `/tmp/fuzz-scratch`. The paths in them must be set, and the
directories they write to (`in/`, `out/`, `rand/`) made, before they run again. Python 3 with zlib, and Go.

| Files | What they make | How they were run | Found |
|---|---|---|---|
| `review/gen.py`, `diff.maxon` | Raw deflate and gzip streams: zlib's at every level, strategy and flush, and an encoder's own (random complete codes to 15 bits, repeats over the literal/distance border, no or one distance code, empty and full stored blocks, distances to 32768), random gzip headers, joined members. About 60 % are mutated. `diff.maxon`, built beside it as `diff`, reads each through sources of random pieces, some that throw `timedOut` or give more than asked, with random `most`. `gen.py` compares content and ok/cut/bad with zlib. | `gen.py <seed> <count> <configurations> [0 raw, 1 gzip]`; 24,300 streams | No wrong byte or panic. The review it served found that a block whose one literal code ends it was refused; which run showed that was not noted. |
| `review/goref/` | Go's verdict on the same cases, and streams that Go writes | `goref compare <in> <out>`, `goref make <in> <seed> <n>` | nothing |
| `review/ranges.maxon` | `readAt` and `File.readRange` at offsets to the largest, run on the old and the new library | by hand | A pipe or a directory answered empty past any file's end instead of throwing |
| `review2/drv.maxon`, `drv.py` | The writer's driver: each content at every effort, whole and split, checked by zlib and for growth. Built as `drv/drv`. `analyze.py` takes a stream apart. | used by the four below | |
| `review2/deep_distance.py`, `deep-distances-and-shapes.maxon` | Distances with Fibonacci frequencies, so that a 15-bit distance code meets 13 extra bits. The Maxon program makes the same kind of content and reads it back itself. | `deep_distance.py <first seed> <past the last>` | The writer held 64 bits and wrote wrong data without an error: 57 of 2,100 streams. `held64-normal.bin` and `held64-smallest.bin` are two such contents. |
| `review2/edges.py`, `align2.py` | Contents against block ends, window slides, the shortest and longest matches, distances about 32768, every symbol, stored blocks at every bit alignment | `edges.py small`, `ends`, `across`, `align` or `alphabet` | nothing |
| `review2/slow.py`, `slowgo/` | Contents that make the search for repeats long, timed against Go | by hand | no quadratic time |
| `review2/nested-failing-sinks.maxon`, `past-4-gib.maxon` | Writers over a sink that fails at its nth write; content past 4 GiB (16 to 26 s) | by hand | nothing |
| `deflate-fixes/deep.py`, `tools.py`, `pack.maxon`, `held.py` | More shapes of the deep kind: rare literals, rare lengths, all at once. `held.py` gives the most bits held. It reads `review2/analyze.py`. | `deep.py <build of pack> <first seed> <count> [shape]`; 6,000 contents at each effort after the fix | Before the fix, 40 of the first 500 of the review's shape failed at `smallest`; after it, none |
| `deflate-fixes/stress.py`, `smallest/stress*`, `setup.sh`, `matcher/go/` | Seeded mixtures of runs, near and far copies, text, executable and noise, with random splits of the writes, read by the library, zlib and Go. `stress_gen.py` wants a text of about 1 MB and an executable of about 2 MB at `deflate/data/`; any will do. | `stress.sh <count> <seed>` | nothing |
