// Names that a library beside the archive has: libgcc_s, libc_nonshared and the runtime of C++.
#include <stdlib.h>
#include <unwind.h>
#include "by.h"

extern void *operator_new(unsigned long) __asm__("_Znwm");

static _Unwind_Reason_Code stop(struct _Unwind_Context *context, void *unused) {
    (void)context;
    (void)unused;
    return _URC_END_OF_STACK;
}

static void quick(void) {}

int N(missing_libraries)(void) {
    _Unwind_Backtrace(stop, 0);
    at_quick_exit(quick);
    return operator_new(1) != 0;
}
