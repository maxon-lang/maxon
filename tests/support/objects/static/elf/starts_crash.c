// A constructor that writes to address 0.
#include "by.h"

static int *volatile nowhere;

__attribute__((constructor)) static void fall(void) { *nowhere = 1; }

int N(starts_crash)(void) { return 0; }
