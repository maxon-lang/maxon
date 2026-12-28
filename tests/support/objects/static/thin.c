// What thin.a names: a thin archive, which holds no member's bytes, is refused. MSVC 19.52.37032 and llvm-ar 21.1.5, in this
// folder, whose full path stands as <folder>:
//   cl /c /O2 /GS- /Zl /Brepro /experimental:deterministic /pathmap:<folder>=. thin.c
//   llvm-ar --format=gnu --thin rcsD thin.a thin.obj

int thin_only(int x) { return x + 1; }
