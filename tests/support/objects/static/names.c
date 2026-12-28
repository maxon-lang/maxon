// The members of total_too.lib, calls_data.lib and zeroed.lib: a function of the name that total.dll has one of, which multiplies
// where that adds; a call of a name that msvcrt.dll has as a variable; and 600 MiB of zeros, which no file holds.
// MSVC 19.52.37032, tools 14.52.37032, in this folder, whose full path stands as <folder>:
//   cl /c /O2 /MD /GS- /Brepro /experimental:deterministic /pathmap:<folder>=. /DTOTAL_TOO /Fototal_too.obj names.c
//   cl /c /O2 /MD /GS- /Brepro /experimental:deterministic /pathmap:<folder>=. /DCALLS_DATA /Focalls_data.obj names.c
//   cl /c /O2 /MD /GS- /Brepro /experimental:deterministic /pathmap:<folder>=. /DZEROED /Fozeroed.obj names.c
//   lib /Brepro /OUT:total_too.lib total_too.obj
//   lib /Brepro /OUT:calls_data.lib calls_data.obj
//   lib /Brepro /OUT:zeroed.lib zeroed.obj

#ifdef TOTAL_TOO
int total(int a, int b) { return a * b; }
#endif

#ifdef CALLS_DATA
int _acmdln(void);
int calls_data(void) { return _acmdln() + 1; }
#endif

#ifdef ZEROED
static char zeroed[600 << 20];
int zeroed_at(int i) { return zeroed[i]++; }
#endif
