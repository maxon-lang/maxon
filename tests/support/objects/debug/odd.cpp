// C++ types that C has no form for, beside a record that it has: a class with a virtual base and an enum of 16 bytes. build.sh
// records the commands.

struct pt { int x; long long y; };
struct base { int a; virtual ~base() {} };
struct derived : virtual base { int b; virtual void key(); };
enum wide : __int128 { wide_one = 1 };
struct holds_wide { wide w; };

// A class with a virtual function is described whole where its table is made, which is where its key function is.
void derived::key() {}

extern "C" int use_pt(pt *r) { return r->x; }
extern "C" int use_derived(derived *d) { return d->b; }
extern "C" int use_wide(holds_wide *h) { return (int)h->w; }
