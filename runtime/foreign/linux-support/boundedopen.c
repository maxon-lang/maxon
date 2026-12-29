/* The functions that open a file, called without a mode where the flags are not known to need one. */

#include "bounded.h"

#define O_CREAT 0100
#if defined(__x86_64__)
#define O_DIRECTORY 0200000
#elif defined(__aarch64__)
#define O_DIRECTORY 040000
#else
#error "no flags of open for this processor"
#endif

/* The kernel's own bit of O_TMPFILE, which counts beside O_DIRECTORY alone. */
#define O_TMPFILE (020000000 | O_DIRECTORY)

static int may_create(int flags)
{
    return (flags & O_CREAT) != 0 || (flags & O_TMPFILE) == O_TMPFILE;
}

#define OPENS(name, parameters, arguments)                                                                            \
    SUPPLIED int __##name##_2 parameters                                                                              \
    {                                                                                                                 \
        if (may_create(flags)) __maxon_without_mode(#name);                                                           \
        return name arguments;                                                                                        \
    }

OPENS(open, (const char *path, int flags), (path, flags))
OPENS(openat, (int directory, const char *path, int flags), (directory, path, flags))
OPENS(mq_open, (const char *name, int flags), (name, flags))

SUPPLIED int __open64_2(const char *, int) __attribute__((alias("__open_2")));
SUPPLIED int __openat64_2(int, const char *, int) __attribute__((alias("__openat_2")));
