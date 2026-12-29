// Built with -fexceptions: a cleanup gives the function a personality and a table of its own, which need libgcc_s.
#include <stdlib.h>
#include <string.h>
#include "by.h"

static int released;

static void release(char **held) {
    free(*held);
    released++;
}

__attribute__((noinline)) static int measure(const char *text, int (*ask)(const char *)) {
    __attribute__((cleanup(release))) char *copy = strdup(text);
    return ask(copy);
}

static int length(const char *text) { return (int)strlen(text); }

// The compiler cannot see that the call through it returns, so the cleanup has a way out by unwinding.
static int (*volatile asking)(const char *) = length;

// The length of the text times ten, and how often its copy was released.
int N(frames_released)(const char *text) {
    released = 0;
    int measured = measure(text, asking);
    return measured * 10 + released;
}
