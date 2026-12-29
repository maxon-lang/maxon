// Built with -fno-pic -fno-pie: on x64, addresses of 32 bits.
#include <stdio.h>
#include "by.h"

int N(nopic_table)[16];
static const char *const names[] = {"a", "b", "c", "d"};

int N(nopic_at)(int i) {
    switch (i) {
    case 0: return puts("zero");
    case 1: return N(nopic_table)[i];
    case 2: return names[i][0];
    case 3: return i * 9;
    case 4: return puts(names[i & 3]);
    case 5: return fflush(stdout);
    default: return N(nopic_table)[i & 15];
    }
}

int *N(nopic_address)(void) { return N(nopic_table) + 3; }
