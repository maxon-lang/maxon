// A constructor that registers with atexit, so its handler runs before the destructors.
#include <stdio.h>
#include <stdlib.h>
#include "by.h"

static int registered;

static void at_exit(void) { puts(TEXT(BY) ": atexit handler of a constructor"); }

__attribute__((constructor)) static void register_at_start(void) { registered = atexit(at_exit) == 0; }

int N(ctors_registered)(void) { return registered; }
