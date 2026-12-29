// A function that has no bytes, of which the compiler still writes an unwind entry, and the one that its address is that of. The empty
// one's section comes first and is made here, before the compiler makes any, and its entry comes last.
#include <pthread.h>
#include <unwind.h>
#include "by.h"

__asm__(".section .text.ahead,\"ax\",%progbits\n.p2align 4\n.text");

_Unwind_Reason_Code N(unreachable_count)(struct _Unwind_Context *context, void *count);

// Ends its thread, or gives how many functions its stack holds.
__attribute__((section(".text.beside"), aligned(16))) int N(unreachable_beside)(int ends) {
    if (ends) pthread_exit(NULL);
    int count = 0;
    _Unwind_Backtrace(N(unreachable_count), &count);
    return count;
}

__attribute__((section(".text.ahead"))) void N(unreachable_nothing)(void) { __builtin_unreachable(); }
