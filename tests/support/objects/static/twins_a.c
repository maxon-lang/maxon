// The members of twins.lib each have a function of one name that is its own, in a group that the link does not choose by
// that name. MSVC 19.52.37032, tools 14.52.37025, in this folder, whose full path stands as <folder>:
//   cl /c /O2 /MD /GS- /Brepro /experimental:deterministic /pathmap:<folder>=. twins_a.c twins_b.c
//   lib /Brepro /OUT:twins.lib twins_a.obj twins_b.obj

__declspec(noinline) static int helper(int x) { return x * 3; }

int twin_one(int x) { return helper(x); }
