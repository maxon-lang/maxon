/* `strict` asks glibc to refuse a %n in a format that the program can write; the plain functions have no such check. */

#include "bounded.h"

/* musl refuses more room than an int counts, and an unknown room is more. */
#define LONGEST_PRINT 0x7FFFFFFF

static int print_all(const char *function, char *to, size room, const char *format, va_list values)
{
    int count;

    if (room > LONGEST_PRINT) return vsprintf(to, format, values);
    count = vsnprintf(to, room, format, values);
    if (count >= 0 && (size)count >= room) __maxon_past_end(function);
    return count;
}

static int print_part(const char *function, char *to, size count, size room, const char *format, va_list values)
{
    if (count > room) __maxon_past_end(function);
    return vsnprintf(to, count, format, values);
}

static int print_wide_part(const char *function, wide *to, size count, size room, const wide *format, va_list values)
{
    if (count > room) __maxon_past_end(function);
    return vswprintf(to, count, format, values);
}

/* __<listed>_chk takes its values as a list and __<variadic>_chk as arguments. Both give `call`, which may name the
 * function that the program wrote. The parameters before the format come last. */
#define PRINTS(listed, variadic, character, call, ...)                                                                \
    SUPPLIED int __##listed##_chk(__VA_ARGS__, const character *format, va_list values)                               \
    {                                                                                                                 \
        const char *function = #listed;                                                                               \
                                                                                                                      \
        (void)strict, (void)function;                                                                                 \
        return call;                                                                                                  \
    }                                                                                                                 \
                                                                                                                      \
    SUPPLIED int __##variadic##_chk(__VA_ARGS__, const character *format, ...)                                        \
    {                                                                                                                 \
        const char *function = #variadic;                                                                             \
        va_list values;                                                                                               \
        int printed;                                                                                                  \
                                                                                                                      \
        (void)strict, (void)function;                                                                                 \
        va_start(values, format);                                                                                     \
        printed = call;                                                                                               \
        va_end(values);                                                                                               \
        return printed;                                                                                               \
    }

PRINTS(vprintf, printf, char, vprintf(format, values), int strict)
PRINTS(vfprintf, fprintf, char, vfprintf(to, format, values), stream *to, int strict)
PRINTS(vdprintf, dprintf, char, vdprintf(file, format, values), int file, int strict)
PRINTS(vasprintf, asprintf, char, vasprintf(to, format, values), char **to, int strict)
PRINTS(vsprintf, sprintf, char, print_all(function, to, room, format, values), char *to, int strict, size room)
PRINTS(vsnprintf, snprintf, char, print_part(function, to, count, room, format, values), char *to, size count, int strict,
       size room)

PRINTS(vwprintf, wprintf, wide, vwprintf(format, values), int strict)
PRINTS(vfwprintf, fwprintf, wide, vfwprintf(to, format, values), stream *to, int strict)
PRINTS(vswprintf, swprintf, wide, print_wide_part(function, to, count, room, format, values), wide *to, size count,
       int strict, size room)

SUPPLIED void __vsyslog_chk(int priority, int strict, const char *format, va_list values)
{
    (void)strict;
    vsyslog(priority, format, values);
}

SUPPLIED void __syslog_chk(int priority, int strict, const char *format, ...)
{
    va_list values;

    (void)strict;
    va_start(values, format);
    vsyslog(priority, format, values);
    va_end(values);
}
