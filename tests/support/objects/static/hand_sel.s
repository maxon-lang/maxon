// The first member of hand_sel.lib, with hand_sel2.s the second and hand_newest.s the third: each COMDAT selection that a
// link takes, a weak external that the member defines, a weak undefined name, a common symbol and a long section name.
// clang 21.1.5, in this folder:
//   clang --target=x86_64-pc-windows-msvc -mno-incremental-linker-compatible -c hand_sel.s
//   clang --target=x86_64-pc-windows-msvc -mno-incremental-linker-compatible -c hand_sel2.s
//   clang --target=x86_64-pc-windows-msvc -mno-incremental-linker-compatible -c hand_newest.s
//   llvm-lib /OUT:hand_sel.lib hand_sel.o hand_sel2.o hand_newest.o
    .section .text$a,"xr",one_only,sel_nodup
    .globl sel_nodup
sel_nodup: retq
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
sel_largest: retq
    .section .rdata$a,"dr",associative,sel_any
    .quad sel_any
    .rva sel_any
    .secrel32 sel_any
    .secidx sel_any
    .section .rdata$hand_selected_long_name,"dr"
    .byte 1
    .text
    .globl sel_user
sel_user:
    callq sel_weak
    leaq sel_missing(%rip), %rax
    movb $1, sel_cell(%rip)
    retq
    .weak sel_weak
sel_weak: retq
    .weak sel_missing
    .comm sel_common,16,3
    .data
    .globl sel_cell
sel_cell: .long 0
