/* Names that glibc's headers put in place of a plain one, for the very same function on a processor of 64 bits. Each is
 * one jump, which leaves the arguments as they are, however many and of whatever types. */

#include "supplied.h"

#if defined(__x86_64__)
#define JUMP(plain) "jmp " #plain "@PLT"
#elif defined(__aarch64__)
#define JUMP(plain) "b " #plain
#else
#error "no jump for this processor"
#endif

#define SAME(name, plain)                                                                                             \
    SUPPLIED NEVER_UNWOUND __attribute__((naked)) void name(void)                                                     \
    {                                                                                                                 \
        __asm__(JUMP(plain));                                                                                         \
    }

/* What -D_FILE_OFFSET_BITS=64 and -D_LARGEFILE64_SOURCE ask for. */
SAME(__fxstat64, __fxstat)
SAME(__fxstatat64, __fxstatat)
SAME(__lxstat64, __lxstat)
SAME(__xstat64, __xstat)
SAME(aio_cancel64, aio_cancel)
SAME(aio_error64, aio_error)
SAME(aio_fsync64, aio_fsync)
SAME(aio_read64, aio_read)
SAME(aio_return64, aio_return)
SAME(aio_suspend64, aio_suspend)
SAME(aio_write64, aio_write)
SAME(alphasort64, alphasort)
SAME(creat64, creat)
SAME(fallocate64, fallocate)
SAME(fcntl64, fcntl)
SAME(fgetpos64, fgetpos)
SAME(fopen64, fopen)
SAME(freopen64, freopen)
SAME(fseeko64, fseeko)
SAME(fsetpos64, fsetpos)
SAME(fstatfs64, fstatfs)
SAME(fstatvfs64, fstatvfs)
SAME(ftello64, ftello)
SAME(ftruncate64, ftruncate)
SAME(ftw64, ftw)
SAME(getrlimit64, getrlimit)
SAME(glob64, glob)
SAME(globfree64, globfree)
SAME(lio_listio64, lio_listio)
SAME(lseek64, lseek)
SAME(mkostemp64, mkostemp)
SAME(mkostemps64, mkostemps)
SAME(mkstemp64, mkstemp)
SAME(mkstemps64, mkstemps)
SAME(mmap64, mmap)
SAME(nftw64, nftw)
SAME(open64, open)
SAME(openat64, openat)
SAME(posix_fadvise64, posix_fadvise)
SAME(posix_fallocate64, posix_fallocate)
SAME(pread64, pread)
SAME(preadv64, preadv)
SAME(preadv64v2, preadv2)
SAME(prlimit64, prlimit)
SAME(pwrite64, pwrite)
SAME(pwritev64, pwritev)
SAME(pwritev64v2, pwritev2)
SAME(readdir64, readdir)
SAME(readdir64_r, readdir_r)
SAME(scandir64, scandir)
SAME(sendfile64, sendfile)
SAME(setrlimit64, setrlimit)
SAME(statfs64, statfs)
SAME(statvfs64, statvfs)
SAME(tmpfile64, tmpfile)
SAME(truncate64, truncate)
SAME(versionsort64, versionsort)

/* What the macros SHMLBA, CLK_TCK and CPU_FREE call. */
SAME(__getpagesize, getpagesize)
SAME(__sysconf, sysconf)
SAME(__sched_cpufree, free)
