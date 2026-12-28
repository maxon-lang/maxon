// The members of refuses.lib and faults.lib, whose initializers end their process: one gives a status that is not zero after it
// printed, and the other writes where no process has memory. MSVC 19.52.37032, tools 14.52.37032, in this folder, whose full
// path stands as <folder>:
//   cl /c /O2 /MD /GS- /Brepro /experimental:deterministic /pathmap:<folder>=. /DREFUSES /Forefuses.obj ends.c
//   cl /c /O2 /MD /GS- /Brepro /experimental:deterministic /pathmap:<folder>=. /Fofaults.obj ends.c
//   lib /Brepro /OUT:refuses.lib refuses.obj
//   lib /Brepro /OUT:faults.lib faults.obj

#include <stdio.h>

static int __cdecl ends(void) {
#ifdef REFUSES
    printf("the library will not start\n");
    return 7;
#else
    *(volatile int *)8 = 1;
    return 0;
#endif
}

#pragma section(".CRT$XIU", read)
__declspec(allocate(".CRT$XIU")) int (__cdecl *ends_entry)(void) = ends;
#pragma comment(linker, "/include:ends_entry")

static void __cdecl later(void) { puts("an initializer ran after the one that ended the start"); }

#pragma section(".CRT$XCU", read)
__declspec(allocate(".CRT$XCU")) void (__cdecl *ends_later)(void) = later;
#pragma comment(linker, "/include:ends_later")

int ends_never(void) { return 1; }
