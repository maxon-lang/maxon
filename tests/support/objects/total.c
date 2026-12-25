// The source of total.dll, total32.dll and their import libraries total.lib and total32.lib, and with
// a_member_with_a_long_name.c of members.lib. MSVC 19.52.37032, tools 14.52.37025, each made in this folder, whose full
// path stands as <folder>. For x64:
//   cl /c /GS- /Brepro /experimental:deterministic /pathmap:<folder>=. total.c scale.cpp a_member_with_a_long_name.c
//   link /DLL /NOENTRY /NODEFAULTLIB /Brepro /OUT:total.dll /IMPLIB:total.lib total.obj scale.obj
//   lib /Brepro /OUT:members.lib total.obj a_member_with_a_long_name.obj
// For x86:
//   cl /c /GS- /Brepro total.c
//   link /DLL /NOENTRY /NODEFAULTLIB /Brepro /OUT:total32.dll /IMPLIB:total32.lib total.obj

__declspec(dllexport) int total(int a, int b) { return a + b; }
__declspec(dllexport) int total_of_every_row(int a) { return a; }
