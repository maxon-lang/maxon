// What the constructors of ctors_a.a and ctors_b.a ran as: each writes its digit, so the number says the order of the link.
static long order;

void ctors_mark(int digit) { order = order * 10 + digit; }

long ctors_order(void) { return order; }
