// The fifth member of hand_link.lib: the name that a directive includes, and the one that stands for link_missing, which
// nothing defines. The command lines are in hand_link_a.s.
    .section .text$e,"xr",one_only,link_stand_in
    .globl link_stand_in
link_stand_in: retq
    .section .data$e,"dw",one_only,link_included
    .globl link_included
link_included: .quad link_stand_in
