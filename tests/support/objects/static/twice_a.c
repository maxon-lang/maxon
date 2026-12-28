// The members of twice.lib, twice_a.c and twice_b.c, which define one name twice. MSVC 19.52.37032, in this folder, whose
// full path stands as <folder>:
//   cl /c /O2 /MD /GS- /Brepro /experimental:deterministic /pathmap:<folder>=. twice_a.c twice_b.c
//   lib /Brepro /OUT:twice.lib twice_a.obj twice_b.obj

int twice_defined(void) { return 1; }
int twice_a(void) { return 2; }
