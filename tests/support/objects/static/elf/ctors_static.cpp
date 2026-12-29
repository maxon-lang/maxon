// A static object of C++, whose destructor is registered with __cxa_atexit.
#include <stdio.h>
#include <unistd.h>
#include "by.h"

namespace {
struct Guard {
    int value;
    Guard() { value = getpid() > 0 ? 42 : 0; }
    ~Guard() { puts(TEXT(BY) ": destructor of a static object"); }
} guard;
}

extern "C" int N(ctors_static)(void) { return guard.value; }
