// What only a compiler's own libraries have: arithmetic of 16-byte numbers that are not integers, atomics of 16 bytes and,
// on x64, the features of the processor.
#include "by.h"

#ifdef __aarch64__
typedef long double Quad;
#else
typedef __float128 Quad;
#endif

double N(missing_quad)(double a) {
    static volatile Quad product = 1;
    product = product * (Quad)a;
    return (double)product;
}

unsigned long N(missing_atomic16)(unsigned long by) {
    static unsigned __int128 cell __attribute__((aligned(16)));
    return (unsigned long)__atomic_fetch_add(&cell, (unsigned __int128)by, __ATOMIC_SEQ_CST);
}

#ifdef __x86_64__
int N(missing_cpu)(void) { return __builtin_cpu_supports("avx2") != 0; }
#endif
