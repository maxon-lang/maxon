// A record passed by value that GCC writes no alignment of under -gstrict-dwarf before DWARF 5, with a record in it whose
// alignment nothing can have raised. build.sh records the commands.

struct half { long long v; };
struct halves { struct half low, high; };

long long use_halves(struct halves v) { return v.low.v; }
