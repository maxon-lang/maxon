// A thread-local variable with a value and one without.
#include "by.h"

__thread int N(tls_counter) = 1;
__thread char N(tls_scratch)[16];

int N(tls_next)(void) { return N(tls_counter)++; }
