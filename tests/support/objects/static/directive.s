// The member of directive.lib: a word of .drectve that is not known, which is refused. clang 21.1.5, in this folder:
//   clang --target=x86_64-pc-windows-msvc -mno-incremental-linker-compatible -c directive.s
//   llvm-lib /OUT:directive.lib directive.o
    .section .drectve,"yn"
    .ascii " /UNKNOWNWORD:1 "
    .text
    .globl directive_user
directive_user: retq
