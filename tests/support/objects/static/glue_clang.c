// The member of glue_clang.lib: a zeroed array, which clang keeps in .bss, a division of 128 bits, which calls __udivti3,
// and an initializer of .CRT$XIU that /include: keeps. clang-cl 21.1.5, in this folder:
//   clang-cl /c /O2 /MD /GS /Brepro glue_clang.c
//   llvm-lib /OUT:glue_clang.lib glue_clang.obj

int clang_zeroed[64];
static int ready;

static int __cdecl initialise(void) { ready = 1; return 0; }
#pragma section(".CRT$XIU", read)
__declspec(allocate(".CRT$XIU")) int (__cdecl *clang_initialise_entry)(void) = initialise;
#pragma comment(linker, "/include:clang_initialise_entry")

unsigned long long clang_divide(unsigned long long high, unsigned long long low, unsigned long long by) {
    unsigned __int128 value = ((unsigned __int128)high << 64) | low;
    return (unsigned long long)(value / by);
}

int clang_bump(int i) { return ++clang_zeroed[i & 63] + ready; }
