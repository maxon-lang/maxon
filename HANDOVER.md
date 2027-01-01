# Handover of maxon-lang/maxon#1266 (never landed)

Done on this branch:
- `ast.lacks` and `ast.partIsLacking` answer yes or no without the advice on bounds; `lacksCap` and `partLacks` (the reasons) walk only for what is refused.
- `maxon-bin/ast/reaches.maxon` answers a question once for each declaration (`answerOfParts`), for the capabilities, `holdsBorrow` and `holdsKind`.

Shapes: n generic types `G<i> uses T`, each with `var own as T`, four short methods (one drops, one copies, one moves its value) and
- ring: `var h0 as Array with (G<i+1> with T)`, the last holding the first;
- ladder: two fields of `G<i+1> with T`;
- shared: eight fields of the last eight types; flat: none.

`maxon check`, seconds (26b3cdaa / main a6cc0ab1 / this branch): ring-600 3.1 / 5.7 / 1.85; ladder-600 0.83 / 1.35 / 0.64.

Left: the time is still quadratic in ring and ladder (another walk makes every instance); a knob of `gate scale`; random graphs of
generic types, old answer against new; the review; the landing.
