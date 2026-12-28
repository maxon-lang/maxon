// The member of gnu_ctors.lib, as clang writes an object for GCC's linker: two constructors, one with a priority, in `.ctors`
// sections, and common variables whose alignments `-aligncomm` directives say. clang 21.1.5, in this folder:
//   clang --target=x86_64-pc-windows-gnu -c -O2 -fcommon -ffile-compilation-dir=. gnu_ctors.c
//   llvm-ar rcsD gnu_ctors.lib gnu_ctors.o

int gnu_ready;

__attribute__((constructor(101))) static void gnu_early(void) { gnu_ready = 1; }

__attribute__((constructor)) static void gnu_plain(void) { gnu_ready += 2; }

__attribute__((aligned(64))) int gnu_aligned[4];

short gnu_small;
