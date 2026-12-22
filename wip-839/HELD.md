# Held for the maintainer, from #839 (never lands: delete `wip-839/` with the work that uses it)

| Question | Where | What is ready |
|---|---|---|
| May a store of a key, a replacement of a table or a read of a key be refused where a lend hides the owner of the table? | `keys/` | the ruling (`ruling-keys.md`, question 1, piece P5) and the programs that show the holes. Nothing of it is built |
| May `async` of a function that returns a managed place `borrowed` be refused? | branch `wip/async-borrowed` | the fix, its tests, documents and release note |
| May a constant be refused in a closure that changes it, where it is used as another array type? | `constants/` | the ruling (`ruling-consts.md`, piece 2). `m5.maxon` shows the wrong value on main. Nothing of it is built |

## With the keys' question answered

`keys/stores-through-mutating-lends.patch` brings back what was left out of the first landing: a store of a key through what a
`mutates self` method lends is proven against what was written since the lend, where main refuses each (E3057). It must not land
before piece P5: without P5 it lets `wrongOwner.maxon` (a wrapper that owns a table of the same key as the owner it holds) read past the
table. When this was written it applied to main but for one row of `tools/dupes/maxon-bin.txt`, which the ledger's step says how to
write. The generator's door for it (`keyStored` in `maxon-bin/fuzz/lends.maxon`) is in the patch; the shapes of P5 are not.

## Not held, and not done

- A second module in `fuzz --ownership`: two source texts through `loadedGenerated` and `compareNative` (`driver/fuzz.maxon`), a unit
  found by file and line (`fuzzjudge.unitAt`), and `lends.maxon` writing its declarations exported and every use qualified.
- The element type of an array that only a slot holds, for the interpreter: `CallRuntime` (`ir/ops.tsv`) takes a type for the routines that
  make arrays (its field for the routine is free there, under a flag of its own); lowering writes it (`ir/arrays.maxon`); the interpreter's
  four entries read it; `emitCallRuntime` of each back end, `opt/arrayframes.maxon`, the cache and what compares the field pass over it.
- `interp` does not see a wrong type at a byte element that a lend changes through a slot and writes back (`ir/lowerer.maxon`, WriteBack).
