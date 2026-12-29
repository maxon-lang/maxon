// Blocks: one that stands in data, one on the stack that captures a variable, one that is copied, and one that the system calls.
#include <Block.h>
#include <dispatch/dispatch.h>
#include <stdlib.h>

typedef int (^Step)(int);

static const Step global_step = ^(int x) { return x + 1; };

__attribute__((noinline)) static int apply(Step step, int x) { return step(x); }

int blocks_global(int x) { return apply(global_step, x); }

// The captured variable as the block leaves it, and the block's answer.
int blocks_captured(int by) {
    __block int total = by;
    Step step = ^(int x) {
        total += x;
        return total + by;
    };
    int answer = apply(step, 2);
    Step copy = Block_copy(step);
    answer += apply(copy, 3);
    Block_release(copy);
    return answer * 100 + total;
}

static dispatch_once_t once;
static int ran;

int blocks_once(void) {
    dispatch_once(&once, ^{ ran++; });
    return ran;
}

// The greatest of n numbers that the system sorted by a block.
int blocks_sorted(int n) {
    int values[64];
    if (n < 1 || n > 64) return -1;
    for (int i = 0; i < n; i++) values[i] = (i * 37) % n;
    qsort_b(values, (size_t)n, sizeof *values, ^(const void *a, const void *b) { return *(const int *)a - *(const int *)b; });
    return values[n - 1];
}
