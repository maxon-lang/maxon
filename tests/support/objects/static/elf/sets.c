// Sets whose names are C identifiers, whose ends the link defines. Two members put numbers in one.
#include "by.h"

extern const long N(__start_maxon_items)[];
extern const long N(__stop_maxon_items)[];
extern __attribute__((weak)) const long __start_maxon_nothing[];
extern __attribute__((weak)) const long __stop_maxon_nothing[];

#define ITEM(name, value) \
    __attribute__((section("maxon_items" TEXT(BY)), used)) static const long name = value

ITEM(first, 3);
ITEM(second, 40);

// Kept though nothing refers to it.
__attribute__((section("maxon_kept" TEXT(BY)), used, retain)) static const long kept = 9;

int N(sets_more)(void);

long N(sets_sum)(void) {
    long sum = 0;
    for (const long *at = N(__start_maxon_items); at < N(__stop_maxon_items); at++) sum += *at;
    return sum + N(sets_more)();
}

// 1: a set that nothing has is empty.
int N(sets_nothing)(void) { return __start_maxon_nothing == __stop_maxon_nothing; }
