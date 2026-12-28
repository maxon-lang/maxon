// The second member of glue_md.lib and glue_mt.lib: a frame of 20 KB, which __chkstk probes, a __try whose fault is in a
// function that it calls, and a buffer that /GS guards. The command lines are in glue_a.c.

#include <string.h>
#include "glue.h"

int glue_other(int x) { return glue_mix(x) ^ 5; }

__declspec(noinline) void glue_use(char *text) { text[0]++; }

int glue_frame(int x) {
    volatile char big[20000];
    int i;
    for (i = 0; i < 20000; i += 4096) big[i] = (char)x;
    return big[x % 20000];
}

__declspec(noinline) static int glue_read(const int *from) { return *from; }

int glue_guarded(const int *from) {
    __try {
        return glue_read(from);
    } __except (1) {
        return -1;
    }
}

int glue_cookie(const char *text) {
    char copy[64];
    strcpy(copy, text);
    glue_use(copy);
    return copy[0];
}
