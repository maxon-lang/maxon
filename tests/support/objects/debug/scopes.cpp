// Records of one name in several scopes of one unit: a declaration is completed by none of another scope. build.sh records
// the commands.

namespace b {
struct pt { int x; int y; };
int g(pt *p) { return p->x; }
}
namespace a {
struct pt;
struct both;
struct both { long long wide; };
}
struct Outer {
	struct pt;
	struct held;
	struct held { int h; };
};
namespace {
struct hidden;
struct hidden { int q; };
}

extern "C" int use_a(a::pt *r) { return *(int *)r; }
extern "C" int use_outer(Outer::pt *r) { return *(int *)r; }
extern "C" int use_both(a::both *r, Outer::held *h, hidden *q) { return (int)r->wide + h->h + q->q; }
