// A function by the name that alias.c gives another of its own.

struct older { int x; int y; };
int shared_name(struct older *r) { return r->y + 4; }
