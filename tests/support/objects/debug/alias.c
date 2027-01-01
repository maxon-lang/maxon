// Functions that a program calls by another name than their own: the symbols of both have one value, and the debug information has the
// function's own name alone, as glibc's `asctime` is `__GI_asctime` there. build.sh records every command.

struct point { int x; long long y; };
struct older { int x; int y; };
struct other { long long x; };

#define ALIAS(of) __attribute__((alias(of)))

int own_use(struct point *r) { return r->x; }
int use_alias(struct point *r) ALIAS("own_use");

// The library gives the name by two versions, of which a program that is linked now gets the one that is the default.
int older_use(struct older *r) { return r->y; }
int newer_use(struct point *r) { return (int)r->y; }
__asm__(".symver older_use, use_version@V1");
__asm__(".symver newer_use, use_version@@V2");

// Two functions of the same code, which the linker makes one.
int first_fold(struct point *r) { return *(int *)r + 7; }
int second_fold(struct other *r) { return *(int *)r + 7; }
int use_folded(struct point *r) ALIAS("first_fold");

// The name is that of a function which a resolver chooses: what stands at its value is the resolver.
int chosen_use(struct point *r) { return r->x + 1; }
void *resolve_use(void) { return (void *)chosen_use; }
int use_resolved(struct point *r) __attribute__((ifunc("resolve_use")));

// A name with a definition of its own needs none of another.
int use_plain(struct point *r) { return r->x + 2; }

// In assembly, which has no debug information.
__asm__(".globl use_assembly\n.type use_assembly,@function\nuse_assembly: ret\n.size use_assembly, .-use_assembly");

// A function of one file alone, whose name one of alias_other.c has too.
static int shared_name(struct point *r) { return r->x + 3; }
int use_shared(struct point *r) ALIAS("shared_name");
