/* The program's arguments and environment as the Universal CRT's variables give them (__argv, _environ, _pgmptr and the
 * wide ones), which are empty until the start of a program has them made. The arguments are taken as the command line says
 * them, without the files that a wildcard would name, as a program's are unless it asks for those. */

#include "start.h"

#define UNEXPANDED_ARGUMENTS 1

__declspec(dllimport) int __cdecl _configure_narrow_argv(int mode);
__declspec(dllimport) int __cdecl _configure_wide_argv(int mode);
__declspec(dllimport) int __cdecl _initialize_narrow_environment(void);
__declspec(dllimport) int __cdecl _initialize_wide_environment(void);

static int __cdecl make_arguments(void)
{
    if (_configure_narrow_argv(UNEXPANDED_ARGUMENTS) != 0 || _configure_wide_argv(UNEXPANDED_ARGUMENTS) != 0) return -1;
    if (_initialize_narrow_environment() != 0 || _initialize_wide_environment() != 0) return -1;
    return 0;
}

STARTUP(__maxon_arguments_initializer, make_arguments);
