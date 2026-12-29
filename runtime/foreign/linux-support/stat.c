/* The functions that glibc has had in a dynamic library since 2.33 alone. The kernel's struct stat is C's on both
 * processors, and a file's offset has 64 bits, so each name with 64 is the same function. */

#include "supplied.h"

struct stat;

extern long syscall(long number, ...);
extern int *__errno_location(void);

#if defined(__x86_64__)
#define SYS_fstat 5
#define SYS_mknodat 259
#define SYS_newfstatat 262
#elif defined(__aarch64__)
#define SYS_fstat 80
#define SYS_mknodat 33
#define SYS_newfstatat 79
#else
#error "no system calls for this processor"
#endif

#define AT_FDCWD (-100)
#define AT_SYMLINK_NOFOLLOW 0x100

#define EINVAL 22

/* The kernel takes a device of 32 bits, and would drop the rest of C's 64 in silence. */
#define DEVICE_MAXIMUM 0xFFFFFFFFUL

SUPPLIED int fstatat(int directory, const char *path, struct stat *answer, int flags)
{
    return (int)syscall(SYS_newfstatat, directory, path, answer, flags);
}

SUPPLIED int stat(const char *path, struct stat *answer)
{
    return (int)syscall(SYS_newfstatat, AT_FDCWD, path, answer, 0);
}

SUPPLIED int lstat(const char *path, struct stat *answer)
{
    return (int)syscall(SYS_newfstatat, AT_FDCWD, path, answer, AT_SYMLINK_NOFOLLOW);
}

SUPPLIED int fstat(int file, struct stat *answer)
{
    return (int)syscall(SYS_fstat, file, answer);
}

SUPPLIED int fstatat64(int, const char *, struct stat *, int) __attribute__((alias("fstatat")));
SUPPLIED int stat64(const char *, struct stat *) __attribute__((alias("stat")));
SUPPLIED int lstat64(const char *, struct stat *) __attribute__((alias("lstat")));
SUPPLIED int fstat64(int, struct stat *) __attribute__((alias("fstat")));

static int make_node(int directory, const char *path, unsigned mode, unsigned long device)
{
    if (device > DEVICE_MAXIMUM) {
        *__errno_location() = EINVAL;
        return -1;
    }
    return (int)syscall(SYS_mknodat, directory, path, mode, device);
}

SUPPLIED int mknodat(int directory, const char *path, unsigned mode, unsigned long device)
{
    return make_node(directory, path, mode, device);
}

SUPPLIED int mknod(const char *path, unsigned mode, unsigned long device)
{
    return make_node(AT_FDCWD, path, mode, device);
}
