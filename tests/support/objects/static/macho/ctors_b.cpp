// The second archive's constructors, one of a static object whose destructor the constructor registers with __cxa_atexit.
#include <stdio.h>

extern "C" void ctors_mark(int digit);

namespace {
struct Held {
    Held() { ctors_mark(7); }
    ~Held() { puts("destructor of a static object"); }
};
Held held;
}

__attribute__((constructor(101))) static void from_b() { ctors_mark(6); }

extern "C" int ctors_b(void) { return 2; }
