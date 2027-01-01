// The unit of C++ that only names the types: each function passes one that it does not write whole.
#include "odr.h"
extern "C" int use_pt(pt *r) { return r == nullptr; }
extern "C" int use_fwd(fwd *f) { return f == nullptr; }
extern "C" int use_color(color *c) { return c == nullptr; }
extern "C" int use_two(two *t) { return t == nullptr; }
extern "C" int use_holder(holder *h) { return h == nullptr; }
extern "C" int use_hidden(hidden *h) { return h == nullptr; }
extern "C" int use_only_c(only_c *p) { return p == nullptr; }
