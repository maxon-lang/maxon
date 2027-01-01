// Functions that pass a record, for a library that states no types (-g1) and beside one written in assembly. build.sh records
// the commands.

struct pt { int x; long long y; };

int use_pt(struct pt *r) { return r->x; }
struct pt make_pt(int a) { struct pt p = { a, a }; return p; }
struct pt origin() { struct pt p = { 0, 0 }; return p; }
int knr(r) struct pt *r; { return r->x; }
int pass(struct pt r) { return r.x; }
