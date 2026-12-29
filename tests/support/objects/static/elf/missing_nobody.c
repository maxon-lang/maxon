// Each of these asks for a name that no part of a link has.
#include "by.h"

int N(nobody_has_this)(int);
int N(missing_nobody)(int x) { return N(nobody_has_this)(x); }
