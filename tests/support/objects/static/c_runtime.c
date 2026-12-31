// What plain C that cl compiles takes for granted of the start of a program: the options of its printf and scanf, before
// an initializer of its own C as after, the kind of program by which a failed assert is told, and the program's arguments
// and environment. A member of cxx_runtime.lib (cxx_runtime.cpp says how it is built):
//   cl /c /O2 /MD /GS /Brepro /experimental:deterministic /pathmap:<folder>=. c_runtime.c

#include <assert.h>
#include <corecrt_startup.h>
#include <stdlib.h>

#include "runtime_formats.h"

static int early_formats;

static int __cdecl format_early(void)
{
    early_formats = formats_held();
    return 0;
}

#pragma section(".CRT$XIU", long, read)
__declspec(allocate(".CRT$XIU")) int(__cdecl *const runtime_c_early_initializer)(void) = format_early;

// What holds now, in tens, beside what held in the initializer of C.
int runtime_c_formats(void) { return formats_held() * 10 + early_formats; }

// The kind of program that a failed assert is told by: 1 is one of the console, which is told on standard error.
int runtime_c_assert(int value)
{
    assert(value > 0);
    return (int)_query_app_type();
}

// A bit for each of the arguments and the environment, narrow and then wide, that holds its first text.
int runtime_c_arguments(void)
{
    int held = 0;
    if (__argc > 0 && __argv != NULL && __argv[0] != NULL) held |= 1;
    if (_environ != NULL && _environ[0] != NULL) held |= 2;
    if (__wargv != NULL && __wargv[0] != NULL) held |= 4;
    if (_wenviron != NULL && _wenviron[0] != NULL) held |= 8;
    return held;
}
