// An indirect function with a name of the link and one without.
#include "by.h"

static int one(void) { return 1; }
static int (*resolve(void))(void) { return one; }

int N(ifunc_public)(void) __attribute__((ifunc("resolve")));
static int hidden_pick(void) __attribute__((ifunc("resolve")));

int N(ifunc_ask)(void) { return N(ifunc_public)() + hidden_pick(); }
