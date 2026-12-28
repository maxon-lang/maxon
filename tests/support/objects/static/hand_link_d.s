// The fourth member of hand_link.lib, which only a dead function of the first asks for: it is taken, its COMDAT is not. The
// command lines are in hand_link_a.s.
    .section .text$d,"xr",one_only,link_d_only
    .globl link_d_only
link_d_only: retq
    .section .rdata$d,"dr"
    .quad link_d_only_table
    .section .rdata$dtable,"dr",one_only,link_d_only_table
    .globl link_d_only_table
link_d_only_table: .long 4
