// An enum class that is declared with its width and never defined, behind a member's pointer. build.sh records the commands.

enum class kind : short;
struct pt { int x; long long y; kind *k; };

extern "C" int use_pt(pt *r) { return r->x; }
