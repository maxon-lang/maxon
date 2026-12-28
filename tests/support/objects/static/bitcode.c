// The member of bitcode.lib, LLVM bitcode, which is refused. clang 21.1.5, in this folder:
//   clang --target=x86_64-pc-windows-msvc -mno-incremental-linker-compatible -c -O2 -flto -ffile-compilation-dir=. bitcode.c -o bitcode.o
//   llvm-lib /OUT:bitcode.lib bitcode.o

int bitcode_only(int x) { return x + 1; }
