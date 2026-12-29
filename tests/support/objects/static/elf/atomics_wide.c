// A compare and swap of 16 bytes: build for x64 with -mcx16. On arm64 it is a helper of the compiler.
#include "by.h"

unsigned long N(atomics_swap16)(unsigned long start, unsigned long next) {
    static unsigned __int128 cell __attribute__((aligned(16)));
    cell = start;
    unsigned __int128 old = __sync_val_compare_and_swap(&cell, (unsigned __int128)start, (unsigned __int128)next << 64 | next);
    return (unsigned long)old * 1000 + (unsigned long)(cell >> 64);
}
