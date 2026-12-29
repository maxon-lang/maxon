// Walks its own stack, which takes the unwind entries of every function on it. Needs libgcc_s.
#include <unwind.h>
#include "by.h"

static _Unwind_Reason_Code count_one(struct _Unwind_Context *context, void *count) {
    (void)context;
    ++*(int *)count;
    return _URC_NO_REASON;
}

__attribute__((noinline)) static int walk(int depth) {
    if (depth > 0) {
        int below = walk(depth - 1);
        __asm__ volatile("");
        return below;
    }
    int count = 0;
    _Unwind_Backtrace(count_one, &count);
    return count;
}

// Each level more is one frame more.
int N(frames_counted)(int depth) { return walk(depth) - walk(0); }
