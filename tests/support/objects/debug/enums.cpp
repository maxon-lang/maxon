// Enums over C's `char`, whose sign is the target's, and over `bool`, whose bytes are a boolean's. build.sh records the
// commands.

enum ec : char { a = -1, b = 1 };
enum class bt : bool { f, t };
struct pt { ec e; };
struct pb { bt b; };

extern "C" int use_v(pt *r) { return r->e; }
extern "C" int use_b(pb *r) { return (int)r->b; }
