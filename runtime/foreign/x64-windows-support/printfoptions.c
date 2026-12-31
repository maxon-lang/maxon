/* The options that the inline printf family of a library's own objects hands to the Universal CRT. Their word is the
 * library's, a static of the inline function that gives it, and the start of a program built by cl sets it: a wide
 * printf's %s is a wide string, and a number half way between two is rounded to the even one. */

#include "start.h"

#define LEGACY_WIDE_SPECIFIERS 0x04ULL
#define STANDARD_ROUNDING 0x20ULL

unsigned __int64 *__cdecl __local_stdio_printf_options(void);

static int __cdecl set_printf_options(void)
{
    *__local_stdio_printf_options() |= LEGACY_WIDE_SPECIFIERS | STANDARD_ROUNDING;
    return 0;
}

STARTUP(__maxon_printf_options_initializer, set_printf_options);
