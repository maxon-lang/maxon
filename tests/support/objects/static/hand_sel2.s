// The second member of hand_sel.lib: another copy of each section of hand_sel.s that a selection chooses between, the
// largest of them longer, a common symbol of another size and a name of its own. The command lines are in hand_sel.s.
    .section .text$b,"xr",discard,sel_any
    .globl sel_any
sel_any: retq
    .section .text$c,"xr",same_size,sel_size
    .globl sel_size
sel_size: retq
    .section .text$d,"xr",same_contents,sel_exact
    .globl sel_exact
sel_exact: retq
    .section .text$e,"xr",largest,sel_largest
    .globl sel_largest
sel_largest:
    nop
    retq
    .text
    .globl sel2_only
sel2_only: retq
    .comm sel_common,32,3
