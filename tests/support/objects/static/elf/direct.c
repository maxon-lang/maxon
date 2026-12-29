// Built without -fPIC: stdout is reached by a distance.
#include <stdio.h>
#include "by.h"

int N(direct_flush)(void) { return fflush(stdout); }
