// Built for x64 with -mcmodel=large -fPIC: offsets from the global offset table.
#include <stdlib.h>
#include "by.h"

int N(large_pic_value) = 3;
static int own = 4;
__attribute__((noinline)) static int twice(int x) { return x * 2; }

int N(large_pic_number)(const char *text) { return twice(atoi(text)) + N(large_pic_value) + own++; }
