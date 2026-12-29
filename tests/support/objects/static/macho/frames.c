// Built with -fexceptions: frames of the compact form, whose registers and stack a row alone describes, and a walk of the stack
// through them.
#include <unwind.h>

static _Unwind_Reason_Code count_frame(struct _Unwind_Context *context, void *count) {
    (void)context;
    ++*(int *)count;
    return _URC_NO_REASON;
}

// The frames of the stack from here.
__attribute__((noinline)) int frames_depth(void) {
    int count = 0;
    _Unwind_Backtrace(count_frame, &count);
    return count;
}

// The frames that the stack gains by two calls more.
__attribute__((noinline)) static int deeper(int calls) {
    if (calls == 0) return frames_depth();
    int depth = deeper(calls - 1);
    __asm__ volatile("" ::: "memory");
    return depth;
}

int frames_gained(void) { return deeper(3) - deeper(1); }

__attribute__((noinline)) static long mix(long a, long b) { return a * 31 + b; }

// Many registers saved, and a frame past a page.
long frames_greatest(long n) {
    volatile long cells[600];
    long a = n, b = n + 1, c = n + 2, d = n + 3, e = n + 4, f = n + 5, g = n + 6, h = n + 7;
    for (int i = 0; i < 600; i++) {
        cells[i] = mix(a, h);
        long next = mix(cells[i], b);
        a = b, b = c, c = d, d = e, e = f, f = g, g = h, h = next;
    }
    return a ^ b ^ c ^ d ^ e ^ f ^ g ^ h ^ cells[599];
}
