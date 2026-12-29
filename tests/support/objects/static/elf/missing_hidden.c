// A hidden name is never a name of a dynamic library.
#include "by.h"

__attribute__((visibility("hidden"))) int N(hidden_elsewhere)(void);
int N(missing_hidden)(void) { return N(hidden_elsewhere)(); }
