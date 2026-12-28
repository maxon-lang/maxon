// The member of nomap.lib, an archive without a symbol map, whose map is made from its members. MSVC 19.52.37032 and
// llvm-ar 21.1.5, in this folder, whose full path stands as <folder>:
//   cl /c /O2 /MD /GS- /Brepro /experimental:deterministic /pathmap:<folder>=. nomap.c
//   llvm-ar rcSD nomap.lib nomap.obj

int nomap_value = 3;
int nomap_read(void) { return nomap_value; }
