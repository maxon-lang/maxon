/* The kind of program that the Universal CRT takes itself to be in, which the start of a program sets and by which a failed
 * assert writes to standard error or shows a box that waits for an answer. A program that Maxon builds is one of the
 * console. */

#include "start.h"

#define CONSOLE_APP 1

__declspec(dllimport) void __cdecl _set_app_type(int type);

static int __cdecl set_app_type(void)
{
    _set_app_type(CONSOLE_APP);
    return 0;
}

STARTUP(__maxon_app_type_initializer, set_app_type);
