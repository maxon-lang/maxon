// Reads another object's thread-local variable, or one of its own, in the way that the build's flags name.
#include "by.h"

#ifdef OWN
static __thread int variable;
static __thread int second;
int N(PASTE(tls_, MODEL))(int by) { return (variable += by) + second++; }
#else
extern __thread int N(tls_counter);
int N(PASTE(tls_, MODEL))(int by) { return N(tls_counter) += by; }
#endif
