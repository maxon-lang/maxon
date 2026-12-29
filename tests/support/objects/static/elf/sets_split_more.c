#include "by.h"

__attribute__((section("maxon_split" TEXT(BY)), used)) static long written_item = 2;

long N(sets_split_more)(void) { return written_item++; }
