// The member of clr.lib: a .cormeta section, which an object of .NET holds, and which is refused. clang 21.1.5, in this folder:
//   clang --target=x86_64-pc-windows-msvc -mno-incremental-linker-compatible -c clr.s
//   llvm-lib /OUT:clr.lib clr.o
    .section .cormeta,"dr"
    .long 0x424A5342
    .text
    .globl clr_user
clr_user: retq
