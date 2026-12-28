// The second member of hand_link.lib: another copy of each section of hand_link_a.s that a selection chooses between, the
// largest of them longer, and a larger common symbol. The command lines are in hand_link_a.s.
    .text
    .globl link_b_only
link_b_only:
    leaq link_common(%rip), %rax
    callq pick_largest
    callq pick_any
    callq link_default
    retq
    .comm link_common,32,3
    .section .text$pick,"xr",discard,pick_any
    .globl pick_any
pick_any:
    nop
    retq
    .section .rdata$pick,"dr",associative,pick_any
    .quad pick_any
    .section .text$size,"xr",same_size,pick_size
    .globl pick_size
pick_size: retq
    .section .text$exact,"xr",same_contents,pick_exact
    .globl pick_exact
pick_exact: retq
    .section .text$largest,"xr",largest,pick_largest
    .globl pick_largest
pick_largest:
    nop
    retq
    .section .rdata$largest,"dr",associative,pick_largest
    .quad pick_largest+1
    .section .rdata$m,"dr"
    .long 13
    .section .CRT$XCA,"dr"
    .p2align 3
    .quad 0
    .section .CRT$XIA,"dr"
    .p2align 3
    .quad link_b_only
