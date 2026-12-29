// Built with -flto: the compiler's own form in place of machine code.
#include "by.h"

int N(lto_add)(int a, int b) { return a + b; }
