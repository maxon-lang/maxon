// A destructor that calls a function that the program gave.
#include "by.h"

static int (*kept)(int);

int N(ends_keep)(int (*function)(int)) {
    kept = function;
    return 1;
}

__attribute__((destructor)) static void call(void) {
    if (kept) kept(1);
}
