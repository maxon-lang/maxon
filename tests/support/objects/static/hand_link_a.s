// The first member of hand_link.lib, whose members ask for one another by each way that an object has: what a link takes
// of them, and what of a member that is taken, is in link.facts. clang 21.1.5, in this folder, for each letter:
//   clang --target=x86_64-pc-windows-msvc -mno-incremental-linker-compatible -c hand_link_a.s
//   llvm-lib /OUT:hand_link.lib hand_link_a.o hand_link_b.o hand_link_c.o hand_link_d.o hand_link_e.o hand_link_f.o
// clang searches for no weak external: after assembling, the search of the one that hand_link_a.o names first, link_found,
// is set to 2 (the libraries): byte 1895 of hand_link_a.o, which is 1 before.
    .text
    .globl link_root
link_root:
    callq pick_any
    callq pick_size
    callq pick_exact
    callq pick_largest
    callq link_b_only
    callq *__imp_link_b_only(%rip)
    callq link_missing
    leaq link_common+4(%rip), %rax
    movl $1, link_cell-4(%rip)
    retq
    .weak link_found
link_found: retq
    .weak link_default
link_default: retq
    .weak link_nowhere
    .comm link_common,16,3
    .data
link_cell:
    .quad link_nowhere
    .quad link_root+1
    .quad link_common-8
    .quad link_found
    .quad link_default
    .section .text$pick,"xr",discard,pick_any
    .globl pick_any
pick_any: retq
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
pick_largest: retq
    .section .rdata$largest,"dr",associative,pick_largest
    .quad pick_largest
    .section .text$dead,"xr",one_only,link_dead
    .globl link_dead
link_dead:
    callq link_d_only
    retq
    .section .rdata$dead,"dr",associative,link_dead
    .quad link_dead
    .section .rdata$z,"dr"
    .long 26
    .section .rdata$a,"dr"
    .long 1
    .section .CRT$XCU,"dr"
    .p2align 3
    .quad link_root
    .section .CRT$XIB,"dr"
    .p2align 3
    .quad pick_any
    .section .drectve,"yn"
    .ascii " /INCLUDE:link_included /ALTERNATENAME:link_missing=link_stand_in /DEFAULTLIB:nowhere"
