// C++ without its runtime: build with -fno-exceptions -fno-rtti.
#include <stdlib.h>
#include "comdat.h"

using namespace N(shapes);

// Instantiated here and reached by nothing.
template long N(shapes)::twice<long>(long);

extern "C" int N(comdat_ticket_b)(void);
extern "C" int N(comdat_box)(int side);

extern "C" int N(comdat_twice)(int value) { return twice(value) + N(comdat_box)(2); }

// 101 then 102: both members count with one counter.
extern "C" int N(comdat_tickets)(void) {
    int first = next_ticket();
    int second = N(comdat_ticket_b)();
    return first * 1000 + second;
}

extern "C" int N(comdat_area)(int side) {
    const Shape shape;
    const Triangle triangle;
    const Shape *volatile shapes[] = {&shape, &triangle};
    int sum = 0;
    for (int i = 0; i < 2; i++) sum = sum * 1000 + shapes[i]->area(side) + shapes[i]->sides();
    return sum;
}
