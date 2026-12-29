// Built with -D_FORTIFY_SOURCE=3: longjmp becomes __longjmp_chk, which no wrapper over longjmp can stand for.
#include <setjmp.h>
#include "by.h"

static jmp_buf place;

__attribute__((noinline)) static void leave(int value) { longjmp(place, value); }

int N(fortify_jump)(int value) {
    int back = setjmp(place);
    if (back != 0) return back;
    leave(value);
    return 0;
}
