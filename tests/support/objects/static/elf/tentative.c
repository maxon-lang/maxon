// Built with -fcommon. Neither name has a value here, so each is a common one: tentative_start starts at 21 in one other
// member, and tentative_name is a function of another.
#include "by.h"

int N(tentative_start);
int N(tentative_name);

int N(tentative_started)(void) { return N(tentative_start); }

// 0, unless the function's code is read.
int N(tentative_named)(void) { return N(tentative_name); }
