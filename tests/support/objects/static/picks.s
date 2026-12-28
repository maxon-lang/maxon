// The first member of picks.lib, with picks2.s the second: functions that say by the number they return which copy of them a link
// took, for each COMDAT selection, a word that holds the address of a weak name that nothing defines, and a common symbol of
// which the second member asks for more. clang 21.1.5, in this folder:
//   clang --target=x86_64-pc-windows-msvc -mno-incremental-linker-compatible -c picks.s
//   clang --target=x86_64-pc-windows-msvc -mno-incremental-linker-compatible -c picks2.s
//   llvm-lib /OUT:picks.lib picks.o picks2.o
    .section .text$own,"xr",one_only,pick_own
    .globl pick_own
pick_own:
    movl $1, %eax
    retq
    .section .text$any,"xr",discard,pick_any
    .globl pick_any
pick_any:
    movl $2, %eax
    retq
    .section .text$size,"xr",same_size,pick_size
    .globl pick_size
pick_size:
    movl $3, %eax
    retq
    .section .text$exact,"xr",same_contents,pick_exact
    .globl pick_exact
pick_exact:
    movl $4, %eax
    retq
    .section .text$largest,"xr",largest,pick_largest
    .globl pick_largest
pick_largest:
    movl $-5, %eax
    retq
    .section .rdata$beside,"dr",associative,pick_any
    .globl pick_beside
pick_beside: .long 6
    .text
    .globl pick_associated
pick_associated:
    movl pick_beside(%rip), %eax
    retq
    .globl pick_missing_is_null
pick_missing_is_null:
    xorl %eax, %eax
    cmpq $0, missing_address(%rip)
    sete %al
    retq
    .weak pick_missing
    .section .rdata,"dr"
missing_address: .quad pick_missing
    .comm pick_common,4,2
