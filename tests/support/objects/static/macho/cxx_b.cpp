#include "cxx.h"

static Shape square;

extern "C" int cxx_other_ticket(void) { return next_ticket() + twice(0); }

extern "C" const Shape *cxx_other_shape(void) { return &square; }

extern "C" int *cxx_other_count(void) {
    Holder<int>::held += inline_counted - next_start() - 1;
    return &inline_count;
}
