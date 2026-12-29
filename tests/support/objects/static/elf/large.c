// Built with -mcmodel=large without -fPIC: addresses of 64 bits in the code.
#include <stdlib.h>
#include "by.h"

int N(large_value) = 3;

int N(large_number)(const char *text) { return atoi(text) + N(large_value); }
