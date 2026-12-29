// Built for x64: target_clones writes an indirect function.
#include "by.h"

__attribute__((target_clones("avx2", "default"))) int N(ifunc_clone)(int x) { return x * 3; }
