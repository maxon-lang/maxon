// The member of x86.lib, of another processor. The cl of MSVC 19.52.37032 for x86, in this folder, whose full path stands
// as <folder>:
//   cl /c /O2 /GS- /Zl /Brepro /experimental:deterministic /pathmap:<folder>=. x86.c
//   lib /Brepro /OUT:x86.lib x86.obj

int x86_only(int x) { return x + 1; }
