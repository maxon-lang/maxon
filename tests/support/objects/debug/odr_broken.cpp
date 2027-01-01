// A unit of C++ that breaks the one definition rule: its `two` and its `part` are not those of the others.
struct two { long long a; };
struct part { short a, b; };
extern "C" int broken_two(two *t) { return static_cast<int>(t->a); }
extern "C" int broken_part(part *p) { return p->a; }
