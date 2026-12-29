// A constructor that ends the process, with a status of its own and what it printed still in C's buffer.
#include <stdio.h>
#include <stdlib.h>
#include "by.h"

__attribute__((constructor)) static void leave(void) {
    puts(TEXT(BY) ": leaves at the start");
    exit(7);
}

int N(starts_exit)(void) { return 7; }
