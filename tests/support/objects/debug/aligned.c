// A record aligned past its fields, and one that cannot be, passed by value. GCC writes DW_AT_alignment only from DWARF 5
// where -gstrict-dwarf holds it to the standard. build.sh records the commands.

struct aligned_pair { long long a, b; } __attribute__((aligned(16)));
struct three { long long a, b, c; };

long long use_aligned(struct aligned_pair v) { return v.a; }
long long use_three(struct three v) { return v.a; }
struct two { int a, b; };
int use_two(struct two v) { return v.a; }
