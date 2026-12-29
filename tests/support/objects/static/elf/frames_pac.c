// Built for arm64 with -mbranch-protection=pac-ret+b-key+bti: unwind entries whose augmentation is zRB.
#include "by.h"

__attribute__((noinline)) static int below(int x) { return x * 5; }

int N(frames_signed)(int x) { return below(x) + below(x + 1); }
