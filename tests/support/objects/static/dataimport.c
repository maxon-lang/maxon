// The member of dataimport.lib: data of a DLL of the system used without __declspec(dllimport), which the link refuses.
// MSVC 19.52.37032, in this folder, whose full path stands as <folder>:
//   cl /c /O2 /MD /GS- /Brepro /experimental:deterministic /pathmap:<folder>=. dataimport.c
//   lib /Brepro /OUT:dataimport.lib dataimport.obj

extern unsigned short NlsMbCodePageTag;

int code_page_tag(void) { return NlsMbCodePageTag; }
