// Built with -fexceptions -ffunction-sections: every function a section of its own with its own unwind entry.
#include <stdlib.h>
#include "by.h"

__attribute__((noinline)) static int fold(const int *values, int count, int (*step)(int, int)) {
    int sum = 0;
    for (int i = 0; i < count; i++) sum = step(sum, values[i]);
    return sum;
}

static int add(int a, int b) { return a + b; }

__attribute__((noinline)) int N(frames_depth)(int depth) {
    int values[32];
    for (int i = 0; i < 32; i++) values[i] = depth + i;
    if (depth <= 0) return fold(values, 32, add);
    int below = N(frames_depth)(depth - 1);
    return below + fold(values, 32, add);
}

static int descending(const void *a, const void *b) { return *(const int *)b - *(const int *)a; }

int N(frames_greatest)(int count) {
    int values[64];
    if (count < 1 || count > 64) return -1;
    for (int i = 0; i < count; i++) values[i] = (i * 37) % count;
    qsort(values, (size_t)count, sizeof values[0], descending);
    return values[0];
}
