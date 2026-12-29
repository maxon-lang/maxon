// With sets_split_more.c, one set that would stand in two segments: here in constants.
#include "by.h"

extern const long N(__start_maxon_split)[];
extern const long N(__stop_maxon_split)[];

__attribute__((section("maxon_split" TEXT(BY)), used)) static const long constant_item = 1;

long N(sets_split_more)(void);

long N(sets_split)(void) { return (N(__stop_maxon_split) - N(__start_maxon_split)) + N(sets_split_more)(); }
