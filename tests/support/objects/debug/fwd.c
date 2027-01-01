// An enum that is declared and never defined, which says no width. build.sh records the commands.

struct pt { int x; long long y; };
enum fwd;
struct holds_fwd { enum fwd *e; } held;

int takes_fwd(enum fwd *p) { return p != 0; }
int use_pt(struct pt *r) { return r->x + (held.e != 0); }
