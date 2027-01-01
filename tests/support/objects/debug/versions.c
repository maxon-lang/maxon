// The versions of a name by .symver, of which a program that asks for the name gets the default one: a function that the
// source calls otherwise, its own, or one of assembly. build.sh records the commands; versions.map is the version script.

struct pt { int x; long long y; };
struct old { int x; int y; };

// The source's `moved` is the old version, and the default one is another function.
int moved(struct old *r) { return r->x; }
__asm__(".symver moved,moved@V1,remove");
int moved_new(struct pt *r) { return r->x; }
__asm__(".symver moved_new,moved@@V2");

// The source's `kept` is the default one, and the old one is another function.
int kept(struct pt *r) { return r->x; }
int kept_v1(struct old *r) { return r->x; }
__asm__(".symver kept_v1,kept@V1");

// The source's `gone` is the old version, and the default one is assembly.
int gone(struct old *r) { return r->x; }
__asm__(".symver gone,gone@V1,remove");
__asm__(".text\n.globl gone_asm\n.type gone_asm,@function\ngone_asm: ret\n.size gone_asm,.-gone_asm\n.symver gone_asm,gone@@V2");
