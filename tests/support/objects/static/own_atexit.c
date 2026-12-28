// The member of own_atexit.lib, which stands for a library of a C runtime named beside C, as msvcrt.lib: its atexit,
// at_quick_exit and _onexit need a start of that runtime which a worker never makes, so a call of any ends the process.
// The member has a function of its own too, whose caller takes the member and with it a second definition of each.
// MSVC 19.52.37032, tools 14.52.37025, in this folder, whose full path stands as <folder>:
//   cl /c /O2 /MD /GS- /Zl /Brepro /experimental:deterministic /pathmap:<folder>=. own_atexit.c
//   lib /Brepro /OUT:own_atexit.lib own_atexit.obj

#include <intrin.h>

// FAST_FAIL_FATAL_APP_EXIT.
#define NOT_STARTED 7

typedef int(__cdecl *leaving)(void);

int __cdecl atexit(void(__cdecl *function)(void)) {
    (void)function;
    __fastfail(NOT_STARTED);
}

int __cdecl at_quick_exit(void(__cdecl *function)(void)) {
    (void)function;
    __fastfail(NOT_STARTED);
}

leaving __cdecl _onexit(leaving function) {
    (void)function;
    __fastfail(NOT_STARTED);
}

int own_version(void) { return 1; }
