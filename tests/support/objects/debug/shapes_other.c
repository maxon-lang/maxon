// The second unit of shapes.c: `twin` has another layout here, `shared_pair` the same one, and `elsewhere` is defined
// only here. build.sh records every command.

#ifdef _MSC_VER
#define EXPORTED __declspec(dllexport)
#else
#define EXPORTED __attribute__((visibility("default")))
#endif

#define AT(record, field) ((int)((char *)&(record)->field - (char *)(record)))

struct twin { long long wide; char b; int a; };
struct shared_pair { int x; int y; };
struct elsewhere { char c; int found; };

EXPORTED int use_other_twin(struct twin *r) { return AT(r, a); }
EXPORTED int use_other_shared_pair(struct shared_pair *r) { return AT(r, y); }
EXPORTED int use_other_elsewhere(struct elsewhere *r) { return AT(r, found); }
