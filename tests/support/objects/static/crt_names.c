// The first member of crt_names.lib, with crt_names_jump.asm the second: C that needs names which no DLL of Windows has. It
// is compiled with /guard:cf, so that its calls through a pointer go through the pointer of that switch, and calls the other
// pointers of the switch itself; it uses names that Microsoft's oldnames.lib stands for, as the headers declare them, as
// imports, and as a declaration of its own does; and it registers with _onexit, atexit and at_quick_exit.
// MSVC 19.52.37032, tools 14.52.37025, and LLVM 21.1.5, in this folder, whose full path stands as <folder>:
//   cl /c /O2 /MD /GS /guard:cf /Brepro /experimental:deterministic /pathmap:<folder>=. crt_names.c
//   ml64 /nologo /c /Brepro crt_names_jump.asm
//   llvm-objcopy --remove-section=.debug$S crt_names_jump.obj, and the four bytes at offset 4 of it set to 0
//   lib /Brepro /OUT:crt_names.lib crt_names.obj crt_names_jump.obj

#include <process.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// Declared without __declspec(dllimport), as C that declares it itself does.
int __cdecl access(const char *, int);

extern void (*__guard_check_icall_fptr)(uintptr_t);
extern void (*__guard_xfg_check_icall_fptr)(uintptr_t, uint64_t);

int names_jump(int (*to)(int), int x);
int names_table_jump(int (*to)(int), int x);

static int twice(int x) { return 2 * x; }
static int thrice(int x) { return 3 * x; }
static int (*volatile operations[])(int) = { twice, thrice };

// What a call through a pointer gives, as the switch makes it and as the two of /guard:xfg are made to.
int names_indirect(int which, int x) {
    __guard_check_icall_fptr((uintptr_t)twice);
    __guard_xfg_check_icall_fptr((uintptr_t)thrice, 0);
    return operations[which & 1](x) + 100 * names_jump(operations[which & 1], x) + 10000 * names_table_jump(thrice, x);
}

const char *names_posix(void) {
    static char said[64];
    char digits[16];
    char *copy = strdup("Maxon");
    int same = stricmp(copy, "mAXON") == 0;
    itoa(getpid() > 0, digits, 10);
    sprintf(said, "%s %d %d %s", strupr(copy), same, access(".", 0), digits);
    free(copy);
    return said;
}

static int __cdecl last(void) {
    puts("registered with _onexit");
    return 0;
}

static void __cdecl first(void) { puts("registered with atexit"); }

// What at_quick_exit takes runs at quick_exit alone, which ends the worker.
static void __cdecl never(void) { puts("at a quick exit"); }

// _onexit first, so that it runs last.
int names_ends(void) { return (_onexit(last) != NULL) + 2 * (atexit(first) == 0) + 4 * (at_quick_exit(never) == 0); }
