#include "cxx.h"

extern "C" int cxx_other_ticket(void);
extern "C" const Shape *cxx_other_shape(void);
extern "C" int *cxx_other_count(void);

static Triangle triangle;

extern "C" int cxx_twice(int value) { return twice(value) + (int)twice((long)value); }

// The tickets of both members run on from one start.
extern "C" int cxx_tickets(void) {
    int first = next_ticket();
    int second = cxx_other_ticket();
    return (first - 100) * 10 + (second - 100);
}

extern "C" int cxx_area(int edge) {
    const Shape *shape = edge > 0 ? static_cast<const Shape *>(&triangle) : cxx_other_shape();
    return shape->sides() * 1000 + shape->area(edge);
}

extern "C" int cxx_shared(void) {
    Holder<int>::held++;
    return Holder<int>::held * 1000 + inline_counted + (&inline_count == cxx_other_count() ? 1 : 0);
}
