// Built with -Wa,--gsframe: a section .sframe beside .eh_frame.
#include "by.h"

__attribute__((noinline)) static int below(int x) { return x * 7; }

int N(frames_with_sframe)(int x) { return below(x) + below(x + 1); }
