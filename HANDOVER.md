# Handover of maxon-lang/maxon#1266 (never landed)

On main already: 87420eff, the key of lacksWithin (one function's bounds answered for the next function).

Done on this branch, waiting for its review and the last landing (`gate land --squash --completes=87420eff`, without this file):
- `ast.lacks` and `ast.partIsLacking` answer yes or no without the advice on bounds; `lacksCap` and `partLacks` (the reasons) walk only for what is refused.
- `maxon-bin/ast/reaches.maxon` answers a question once for each declaration (`answerOfParts`), for the capabilities, `holdsBorrow` and `holdsKind`.
- A lint writes the advice for a local that nothing reads alone (`isNeverNamed`).
- The knob `heldGenerics` of `gate scale`: growth of the allocations at the top pair 3.753 before, 1.993 now.

Shapes: n generic types `G<i> uses T`, each with `var own as T`, four short methods (one drops, one copies, one moves its value) and
- ring: `var h0 as Array with (G<i+1> with T)`, the last holding the first;
- ladder: two fields of `G<i+1> with T`;
- shared: eight fields of the last eight types; flat: none.

`maxon check`, seconds (26b3cdaa / a6cc0ab1 / this branch): ring-600 3.1 / 5.7 / 0.1; ladder-1200 3.9 / 6.2 / 0.2.
1500 random programs give the same diagnostics as 87420eff; `ast/reaches.maxtest` holds random graphs to a walk of the instances.
