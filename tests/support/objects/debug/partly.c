// A unit that is compiled with no debug information and linked beside shapes_other.c, which has it: a function of a library that the
// debug information of the library does not have. build.sh records the command.

struct undescribed { int a; int b; };

__attribute__((visibility("default"))) int use_undescribed(struct undescribed *r) { return r->a + r->b; }
