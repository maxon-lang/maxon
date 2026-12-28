// The member of gnu_order.lib, as clang writes an object for GCC's linker: constructors in `.ctors` sections, of which the one of
// the lowest priority runs first and those of none run last, and a call of a system's function through its `__imp_` name.
// clang 21.1.5, in this folder:
//   clang --target=x86_64-pc-windows-gnu -c -O2 -ffile-compilation-dir=. gnu_order.c
//   llvm-ar rcsD gnu_order.lib gnu_order.o

static int order;

__attribute__((constructor)) static void of_none(void) { order = order * 10 + 3; }

__attribute__((constructor(200))) static void second(void) { order = order * 10 + 2; }

__attribute__((constructor(101))) static void first(void) { order = order * 10 + 1; }

__declspec(dllimport) int atoi(const char *text);

int gnu_order(const char *text) { return atoi(text) + order; }
