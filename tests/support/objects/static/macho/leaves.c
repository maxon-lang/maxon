// A constructor that ends the process by C's exit, which writes out what was printed. No later constructor runs.
#include <stdio.h>
#include <stdlib.h>

__attribute__((constructor(101))) static void leave(void) {
    puts("the library will not start");
    exit(7);
}

__attribute__((constructor(102))) static void later(void) { puts("a later constructor ran"); }

int leaves_never(void) { return 1; }
