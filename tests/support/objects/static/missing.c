// The member of missing.lib, which wants a name that nobody has. MSVC 19.52.37032, in this folder, whose full path stands
// as <folder>:
//   cl /c /O2 /MD /GS- /Brepro /experimental:deterministic /pathmap:<folder>=. missing.c
//   lib /Brepro /OUT:missing.lib missing.obj

int nobody_has_this(int x);

int wants_missing(int x) { return nobody_has_this(x) + 1; }
