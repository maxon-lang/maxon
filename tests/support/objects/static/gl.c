// The member of gl.lib, compiled for link-time code generation and refused. MSVC 19.52.37032, in this folder, whose full
// path stands as <folder>:
//   cl /c /GL /O2 /Zl /Brepro /experimental:deterministic /pathmap:<folder>=. gl.c
//   lib /LTCG /Brepro /OUT:gl.lib gl.obj
// cl writes the paths of its passes and sources, and the time, into a /GL object: before lib, every path in gl.obj is
// overwritten with as many x, and the four bytes at offset 8 are set to 0.

int gl_only(int x) { return x + 1; }
