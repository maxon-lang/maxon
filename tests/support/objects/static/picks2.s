// The second member of picks.lib: another copy of the functions of picks.s that a selection chooses between. That of the same size
// and that which any may stand for return another number, so that the first is seen to be taken, and the largest is longer.
// The command lines are in picks.s.
    .section .text$any,"xr",discard,pick_any
    .globl pick_any
pick_any:
    movl $-2, %eax
    retq
    .section .text$size,"xr",same_size,pick_size
    .globl pick_size
pick_size:
    movl $-3, %eax
    retq
    .section .text$exact,"xr",same_contents,pick_exact
    .globl pick_exact
pick_exact:
    movl $4, %eax
    retq
    .section .text$largest,"xr",largest,pick_largest
    .globl pick_largest
pick_largest:
    nop
    movl $5, %eax
    retq
    .text
    .globl pick_past_the_first_size
pick_past_the_first_size:
    movl $7, 4096+pick_common(%rip)
    movl 4096+pick_common(%rip), %eax
    retq
    .comm pick_common,8192,2
