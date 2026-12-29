// Built with -fexceptions, which gives the function with a cleanup a way out by unwinding.
#include <pthread.h>
#include <unwind.h>
#include "by.h"

int N(unreachable_beside)(int ends);

static int released;

static void release(int *held) { released += *held; }

_Unwind_Reason_Code N(unreachable_count)(struct _Unwind_Context *context, void *count) {
    (void)context;
    ++*(int *)count;
    return _URC_NO_REASON;
}

// 1 where a walk from the function beside the empty one goes one function farther than its caller's own.
int N(unreachable_walked)(void) {
    int count = 0;
    _Unwind_Backtrace(N(unreachable_count), &count);
    return N(unreachable_beside)(0) == count + 1;
}

static void *leave(void *nothing) {
    __attribute__((cleanup(release))) int held = 1;
    N(unreachable_beside)(held);
    return nothing;
}

// How often a thread that ends in the function beside the empty one released what its caller held.
int N(unreachable_released)(void) {
    pthread_t thread;
    released = 0;
    if (pthread_create(&thread, NULL, leave, NULL) != 0 || pthread_join(thread, NULL) != 0) return -1;
    return released;
}
