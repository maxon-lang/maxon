// The unit of C++ that writes the types whole. build.sh records the commands.
#include "odr.h"
struct fwd { long long a; int b; };
enum class color : int { red, blue };
struct two { int a; int b; };
struct part { int a; };
struct holder { part p; long long k; };
namespace { struct hidden { int x; }; }
extern "C" int whole_pt(pt *r) { return r->x; }
extern "C" int whole_fwd(fwd *f, color c) { return f->b + static_cast<int>(c); }
extern "C" int whole_two(two *t) { return t->a; }
extern "C" int whole_holder(holder *h) { return h->p.a; }
extern "C" int whole_hidden(hidden *h) { return h->x; }
