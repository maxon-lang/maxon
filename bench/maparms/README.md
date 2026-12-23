# The Map arms

The instrument of maxon-lang/maxon#82 and #106: what the library's generic `Map` costs against a hand-specialised copy of
itself and against Go's `map`, by `Map` lookup and insert at 1,000,000, 62,500 and 1,000 entries.

```text
bench/maparms/
  strings.maxon   rows over `Map with String, Count`, keys "key{i}": lookup, insert, the keys' hash, a clone of each key
  counts.maxon    rows over `Map with Count, Count`, keys i * 2654435761: lookup and insert
  go/             the Go side: every row of both programs, each insert row also into a map made at its final size, and
                  each string lookup row also over a map whose keys are copies
```

Both programs are compiled with `bench/common/BenchProgram.maxon` (`bench/common/README.md`), as the gate's step `examples
and benchmarks` does. Every row is 1,000,000 operations: a table of 62,500 or 1,000 entries is passed over 16 or 1,000
times. An insert row clones each key, since a borrowed element cannot be moved into the map (E3900); Go's map stores the
caller's string.

`tools/scripts/bench-maparms.py` runs one session: it builds the arms, runs them interleaved with Go and prints ns per
operation by row and arm. The arms (the script's docstring has the detail):

| Arm | What it is |
|---|---|
| `G2` | the program as it is: the shared `Map`, whose `get` has two call sites, as in `bench/hash` |
| `G1` | `G2` with `get` at one call site |
| `S2`, `S1` | `G2` and `G1` over a textual copy of the library's `Map` with `Key` and `Value` written out |
| `P` | `S2` whose insert rows make their map at its final size |
| `K` | `S2` whose lookup row runs `get`'s probe in its own loop |
| `R` | `S2` over the copy of `Map.maxon` at the git revision `--base` (default `origin/main`): `R` against `S2` is what the tree's `Map` changes |

The growth arms (maxon-lang/maxon#636) are `S2` over a variant of the copy, each made by substitutions that fail unless they
match as often as the variant expects. They split the cost of a move between a table and the next.

| Arm | What it changes in `S2` |
|---|---|
| `H` | the insert rows hold every map they make until the clock is read: `C`'s control |
| `C` | `H` whose map keeps each table it drains, so their drops (the walk and the free) are not timed; a new table then never reuses a drained one's memory |
| `W` | each drained table is walked once more before its drop, clearing every slot: `W` - `S2` bounds the drop's walk from above |

The copies cannot be ordinary programs: `Map` stores its groups in `__GroupMemory`, which only a source file of the library
may name (E3185). So the script stages a copy of the compiler with copies of `stdlib/` and `runtime/` beside it, derives
each copy from that `stdlib/`'s `Map.maxon` by text substitution (failing if a generic name is left), writes it there as a
module of its own and builds the copies' arms with that compiler. The copies therefore always follow `Map`.

```bash
python3 tools/scripts/bench-maparms.py [--rounds 5] [--repeats 5] [--tier aes] [--arms G2,S2,...] [--base <rev>] [--out-dir <dir>]
                                       [--json <file>]
```

`--arms` names the kinds to build and run (every one by default); Go always runs. Every Maxon arm is built with `--hash-env`,
so that `--tier` reaches it through `MAXON_HASH_TIER`.
