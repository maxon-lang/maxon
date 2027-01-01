// A function of C beside a C++ overload of its name, whose symbol of CodeView is the same text. build.sh records the command.

struct pt { int x; long long y; };
extern "C" int use_pt(pt *r) { return r->x; }
int use_pt(int a) { return a + 1; }
