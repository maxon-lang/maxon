// The member of bigobj.lib, an object of the form for more sections than the plain one holds. MSVC 19.52.37032, in this
// folder, whose full path stands as <folder>:
//   cl /c /O2 /MD /GS- /bigobj /Brepro /experimental:deterministic /pathmap:<folder>=. bigobj.c
//   lib /Brepro /OUT:bigobj.lib bigobj.obj

__declspec(noinline) __inline int big_shared(int x) { return x * 5 + 1; }

int big_of_cl(int x) { return big_shared(x) + 1; }

static int big_twice(int x) { return x * 2; }
int (*const big_table[])(int) = { big_twice, big_of_cl };
