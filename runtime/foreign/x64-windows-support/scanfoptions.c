/* The options that the inline scanf family of a library's own objects hands to the Universal CRT, as printfoptions.c says:
 * a wide scanf's %s is a wide string. */

#include "start.h"

#define LEGACY_WIDE_SPECIFIERS 0x02ULL

unsigned __int64 *__cdecl __local_stdio_scanf_options(void);

static int __cdecl set_scanf_options(void)
{
    *__local_stdio_scanf_options() |= LEGACY_WIDE_SPECIFIERS;
    return 0;
}

STARTUP(__maxon_scanf_options_initializer, set_scanf_options);
