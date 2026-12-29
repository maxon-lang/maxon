// Built for x64 with -mcmodel=medium -fPIC and -fexceptions: unwind entries with distances of 64 bits.
#include <stdlib.h>
#include <string.h>
#include "by.h"

static void release(char **held) { free(*held); }

static int length(const char *text) { return (int)strlen(text); }
static int (*volatile asking)(const char *) = length;

__attribute__((noinline)) static int measure(const char *text) {
    __attribute__((cleanup(release))) char *copy = strdup(text);
    return asking(copy);
}

char N(medium_large)[100000];

int N(medium_length)(const char *text) {
    N(medium_large)[sizeof N(medium_large) - 1] = 1;
    return measure(text) + N(medium_large)[sizeof N(medium_large) - 1];
}
