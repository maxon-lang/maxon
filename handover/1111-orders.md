## Summary

PAUSED. Verdict so far: time, not a hang. Nothing changed in the tree, so no WIP commit: wip/1111-orders is at
c44b26b393, clean. `./tools/gate.sh build --dev` there exited 0, and no edit followed.

- The case, by itself, MAXON_HASH_SEED=fc12cc90eb3a605a, `--no-model`: 0.92 s a run without the mode (3.1 s once,
  under load); with `--move-stacks=13` it times out at 60 s (2 runs of 2).
- It ends: a copy that differs in a 600 s deadline and in counting prints finished run 1 in the mode, 72 s wall with
  compile (19 s user, 49 s sys, 20.1M stack moves), and stopped there only on the extra output.
- Walk 1: 423 states, 35,132 ticks. Walk 2: 14,578 states, 21,662,646 ticks. At the timeout walk 1 was done and
  walk 2 unfinished (how far: not measured).
- Dear: the calls. The mode keeps every entry check, about 12 a tick, and every 13th maps a fresh stack (sys time).
  No heap allocation a tick (`testTicks` and `testTaken` have no `alloc`); two prints.
- Time or slow CI machine: 72 s here already passes 60 s, so a loaded slower one only adds to it.
- Neighbours: not timed yet.

## Cause and planned mend (not written)

`testTaken` reads of a state only owed, others, untaken, ahead and whether the last tick left a look owed; not the
lateness or what is untold. Counted outside the case, over the dumped states: 233,652 distinct (those words, tick)
against 21,662,646 ticks, 93 times fewer.

Mend: in `testNext`, drop what is not read from the state before `testTaken` (pass it those words alone, so it
cannot read the rest), and keep its result per (words, tick) in a hash table of the test's own (`keep`, 524,287
slots, key stored + 1, no extra call for a lookup). A repeat then only adds `past` and calls nothing in the
runtime. Every state found stays the same and no bound changes. Estimate, not measured: about 10 times fewer moves.

The runtime functions a tick calls read only the planted words and the planted tick record (read in
`useaccount.maxon` and `macos_cputicker.maxon`).

## Left

1. Write the mend; time it in both modes, twice or more.
2. Time the two other walks in the mode: `the-steps-of-two-foreign-sides-...-in-any-order` and
   `every-order-of-the-threads-that-take-a-foreign-worker-s-turn-...` (their helpers are their own:
   `reachedNew`/`walked`, not this case's).
3. Break a rule of the account in the runtime by hand, see the case red, put it back.
4. fmt --check, lint, `gate dupes`, one commit.

## Logs (in the scratchpad, SCRATCH/)

- orders-build.log (exit 0)
- orders-plain1.log, orders-plain2.log (exit 0)
- orders-move1.log, orders-move2.log (exit 1, timed out)
- orders-probe-move1.log (exit 1, extra output only)
- orders-count.py (the count of distinct ticks, from orders-probe-plain1.log)

The temporary probe test and temp/orders in the tree are deleted.
