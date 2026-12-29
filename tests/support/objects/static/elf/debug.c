// Built with -g, and once more with -g3 -gz: sections of debug information that no image holds. No header, whose paths
// the information would name; -ffreestanding keeps the compiler from including one of its own.
#include "by.h"

struct Point { int x, y; };

__attribute__((noinline)) static int dot(const struct Point *a, const struct Point *b) { return a->x * b->x + a->y * b->y; }

static const struct Point N(PASTE(debug_unit_, FORM)) = {1, 1};

int N(PASTE(debug_length_, FORM))(int x, int y) {
    const struct Point point = {x, y};
    return dot(&point, &point) + dot(&point, &N(PASTE(debug_unit_, FORM)));
}
