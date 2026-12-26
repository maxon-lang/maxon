/* The types and values that Maxon's standard headers (maxon-bin/cheader/include) give, held by static assertions, which every
 * compiler of a target passes both with Maxon's headers and with its own: compiled with `-c` as it stands, and with ours by
 * `-nostdinc -isystem maxon-bin/cheader/include -DMAXON_HEADERS -D__maxon_unknown=int` (cl: `/X /I`). __maxon_unknown is a type
 * whose name is known and whose contents are not, so that any type stands for it here. */

#include <assert.h>
#include <ctype.h>
#include <errno.h>
#include <float.h>
#include <inttypes.h>
#include <iso646.h>
#include <limits.h>
#include <locale.h>
#include <math.h>
#include <setjmp.h>
#include <signal.h>
#include <stdalign.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdnoreturn.h>
#include <string.h>
#include <time.h>
#include <wchar.h>
#include <wctype.h>

#include <fcntl.h>
#include <sys/stat.h>
#include <sys/types.h>
#if !defined(_WIN32)
#include <sys/time.h>
#include <unistd.h>
#endif

#define TYPE(name, type) _Static_assert(_Generic((name *)0, type *: 1, default: 0), "type " #name)
#define EXISTS(name) _Static_assert(sizeof(name *) > 0, "exists " #name)
#define MEMBER(record, member, type) _Static_assert(_Generic(((record *)0)->member, type: 1, default: 0), "member " #member)
#define SIZE(record, size) _Static_assert(sizeof(record) == (size), "size " #record)
/* value, width and sign */
#define VALUE(name, value)                                                                                              \
  _Static_assert((name) == (value) && sizeof((name) + 0) == sizeof((value) + 0) &&                                      \
                     ((0 * (name) - 1) > 0) == ((0 * (value) - 1) > 0),                                                 \
                 "value " #name)
#define EQUAL(name, value) _Static_assert((name) == (value), "value " #name)

#if defined(_WIN32)
#define WINDOWS(a) a
#define POSIX(a)
#define APPLE(a)
#define LINUX(a)
#elif defined(__APPLE__)
#define WINDOWS(a)
#define POSIX(a) a
#define APPLE(a) a
#define LINUX(a)
#else
#define WINDOWS(a)
#define POSIX(a) a
#define APPLE(a)
#define LINUX(a) a
#endif

#if defined(__linux__) && defined(__aarch64__)
#define ARM_LINUX(a) a
#define NOT_ARM_LINUX(a)
#else
#define ARM_LINUX(a)
#define NOT_ARM_LINUX(a) a
#endif

/* stddef */
WINDOWS(TYPE(size_t, unsigned long long);)
POSIX(TYPE(size_t, unsigned long);)
WINDOWS(TYPE(ptrdiff_t, long long);)
POSIX(TYPE(ptrdiff_t, long);)
WINDOWS(TYPE(wchar_t, unsigned short);)
#if defined(__linux__) && defined(__aarch64__)
TYPE(wchar_t, unsigned int);
#elif !defined(_WIN32)
TYPE(wchar_t, int);
#endif
POSIX(EXISTS(max_align_t);)
_Static_assert(sizeof(NULL) == 8, "NULL");

/* stdint */
TYPE(int8_t, signed char);
TYPE(int16_t, short);
TYPE(int32_t, int);
TYPE(uint8_t, unsigned char);
TYPE(uint16_t, unsigned short);
TYPE(uint32_t, unsigned int);
TYPE(int_least8_t, signed char);
TYPE(int_least16_t, short);
TYPE(int_least32_t, int);
TYPE(uint_least8_t, unsigned char);
TYPE(uint_least16_t, unsigned short);
TYPE(uint_least32_t, unsigned int);
TYPE(int_fast8_t, signed char);
TYPE(uint_fast8_t, unsigned char);
#if defined(_WIN32)
TYPE(int64_t, long long);
TYPE(uint64_t, unsigned long long);
TYPE(int_least64_t, long long);
TYPE(uint_least64_t, unsigned long long);
TYPE(int_fast16_t, int);
TYPE(int_fast32_t, int);
TYPE(int_fast64_t, long long);
TYPE(uint_fast16_t, unsigned int);
TYPE(uint_fast32_t, unsigned int);
TYPE(uint_fast64_t, unsigned long long);
TYPE(intptr_t, long long);
TYPE(uintptr_t, unsigned long long);
TYPE(intmax_t, long long);
TYPE(uintmax_t, unsigned long long);
#elif defined(__APPLE__)
TYPE(int64_t, long long);
TYPE(uint64_t, unsigned long long);
TYPE(int_least64_t, long long);
TYPE(uint_least64_t, unsigned long long);
TYPE(int_fast16_t, short);
TYPE(int_fast32_t, int);
TYPE(int_fast64_t, long long);
TYPE(uint_fast16_t, unsigned short);
TYPE(uint_fast32_t, unsigned int);
TYPE(uint_fast64_t, unsigned long long);
TYPE(intptr_t, long);
TYPE(uintptr_t, unsigned long);
TYPE(intmax_t, long);
TYPE(uintmax_t, unsigned long);
#else
TYPE(int64_t, long);
TYPE(uint64_t, unsigned long);
TYPE(int_least64_t, long);
TYPE(uint_least64_t, unsigned long);
EXISTS(int_fast16_t);
EXISTS(int_fast32_t);
TYPE(int_fast64_t, long);
EXISTS(uint_fast16_t);
EXISTS(uint_fast32_t);
TYPE(uint_fast64_t, unsigned long);
TYPE(intptr_t, long);
TYPE(uintptr_t, unsigned long);
TYPE(intmax_t, long);
TYPE(uintmax_t, unsigned long);
#endif

VALUE(INT8_MIN, -128);
VALUE(INT8_MAX, 127);
VALUE(UINT8_MAX, 255);
VALUE(INT16_MIN, -32768);
VALUE(INT16_MAX, 32767);
VALUE(UINT16_MAX, 65535);
VALUE(INT32_MIN, -2147483647 - 1);
VALUE(INT32_MAX, 2147483647);
VALUE(UINT32_MAX, 4294967295U);
VALUE(INT64_MIN, (int64_t)(-9223372036854775807LL - 1));
VALUE(INT64_MAX, (int64_t)9223372036854775807LL);
VALUE(UINT64_MAX, (uint64_t)18446744073709551615ULL);
VALUE(INT_LEAST8_MIN, -128);
VALUE(INT_LEAST8_MAX, 127);
VALUE(UINT_LEAST8_MAX, 255);
VALUE(INT_LEAST16_MIN, -32768);
VALUE(INT_LEAST16_MAX, 32767);
VALUE(UINT_LEAST16_MAX, 65535);
VALUE(INT_LEAST32_MIN, -2147483647 - 1);
VALUE(INT_LEAST32_MAX, 2147483647);
VALUE(UINT_LEAST32_MAX, 4294967295U);
VALUE(INT_LEAST64_MIN, (int_least64_t)(-9223372036854775807LL - 1));
VALUE(INT_LEAST64_MAX, (int_least64_t)9223372036854775807LL);
VALUE(UINT_LEAST64_MAX, (uint_least64_t)18446744073709551615ULL);
VALUE(INT_FAST8_MIN, -128);
VALUE(INT_FAST8_MAX, 127);
VALUE(UINT_FAST8_MAX, 255);
#if defined(_WIN32)
VALUE(INT_FAST16_MAX, 2147483647);
VALUE(UINT_FAST16_MAX, 4294967295U);
VALUE(INT_FAST32_MAX, 2147483647);
VALUE(UINT_FAST32_MAX, 4294967295U);
EQUAL(INT_FAST16_MIN, -2147483647 - 1);
EQUAL(INT_FAST32_MIN, -2147483647 - 1);
#elif defined(__APPLE__)
EQUAL(INT_FAST16_MIN, -32768);
EQUAL(INT_FAST16_MAX, 32767);
EQUAL(UINT_FAST16_MAX, 65535);
EQUAL(INT_FAST32_MIN, -2147483647 - 1);
VALUE(INT_FAST32_MAX, 2147483647);
VALUE(UINT_FAST32_MAX, 4294967295U);
#endif
VALUE(INT_FAST64_MIN, (int_fast64_t)(-9223372036854775807LL - 1));
VALUE(INT_FAST64_MAX, (int_fast64_t)9223372036854775807LL);
VALUE(UINT_FAST64_MAX, (uint_fast64_t)18446744073709551615ULL);
VALUE(INTPTR_MIN, (intptr_t)(-9223372036854775807LL - 1));
VALUE(INTPTR_MAX, (intptr_t)9223372036854775807LL);
VALUE(UINTPTR_MAX, (uintptr_t)18446744073709551615ULL);
VALUE(INTMAX_MIN, (intmax_t)(-9223372036854775807LL - 1));
VALUE(INTMAX_MAX, (intmax_t)9223372036854775807LL);
VALUE(UINTMAX_MAX, (uintmax_t)18446744073709551615ULL);
VALUE(PTRDIFF_MIN, (ptrdiff_t)(-9223372036854775807LL - 1));
VALUE(PTRDIFF_MAX, (ptrdiff_t)9223372036854775807LL);
VALUE(SIZE_MAX, (size_t)18446744073709551615ULL);
VALUE(SIG_ATOMIC_MIN, -2147483647 - 1);
VALUE(SIG_ATOMIC_MAX, 2147483647);
#if defined(_WIN32)
EQUAL(WCHAR_MIN, 0);
EQUAL(WCHAR_MAX, 65535);
EQUAL(WINT_MIN, 0);
EQUAL(WINT_MAX, 65535);
#elif defined(__APPLE__)
EQUAL(WCHAR_MIN, -2147483647 - 1);
EQUAL(WCHAR_MAX, 2147483647);
EQUAL(WINT_MIN, -2147483647 - 1);
EQUAL(WINT_MAX, 2147483647);
#else
#if defined(__aarch64__)
VALUE(WCHAR_MIN, 0U);
VALUE(WCHAR_MAX, 4294967295U);
#else
VALUE(WCHAR_MIN, -2147483647 - 1);
VALUE(WCHAR_MAX, 2147483647);
#endif
VALUE(WINT_MAX, 4294967295U);
#endif
VALUE(INT8_C(5), 5);
VALUE(INT16_C(5), 5);
VALUE(INT32_C(5), 5);
VALUE(INT64_C(5), (int64_t)5);
VALUE(UINT8_C(5), 5);
VALUE(UINT16_C(5), 5);
VALUE(UINT32_C(5), 5U);
VALUE(UINT64_C(5), (uint64_t)5);
VALUE(INTMAX_C(5), (intmax_t)5);
VALUE(UINTMAX_C(5), (uintmax_t)5);

/* stdbool, stdalign, stdnoreturn, iso646, assert */
_Static_assert(sizeof(bool) == 1 && true == 1 && false == 0 && __bool_true_false_are_defined == 1, "bool");
_Static_assert(alignof(long long) == 8, "alignof");
struct aligned_member {
  char c;
  alignas(8) char d;
};
_Static_assert(sizeof(struct aligned_member) == 16, "alignas");
_Static_assert((1 and 1) and (0 or 1) and (not 0) and (1 not_eq 2) and ((3 bitand 1) == 1) and ((1 bitor 2) == 3) and
                   ((3 xor 1) == 2) and ((compl 0) == -1),
               "iso646");
static_assert(1, "static_assert");

/* limits */
EQUAL(CHAR_BIT, 8);
EQUAL(SCHAR_MIN, -128);
EQUAL(SCHAR_MAX, 127);
EQUAL(UCHAR_MAX, 255);
ARM_LINUX(EQUAL(CHAR_MIN, 0); EQUAL(CHAR_MAX, 255);)
NOT_ARM_LINUX(EQUAL(CHAR_MIN, -128); EQUAL(CHAR_MAX, 127);)
EQUAL(SHRT_MIN, -32768);
EQUAL(SHRT_MAX, 32767);
EQUAL(USHRT_MAX, 65535);
VALUE(INT_MIN, -2147483647 - 1);
VALUE(INT_MAX, 2147483647);
VALUE(UINT_MAX, 4294967295U);
VALUE(LLONG_MIN, -9223372036854775807LL - 1);
VALUE(LLONG_MAX, 9223372036854775807LL);
VALUE(ULLONG_MAX, 18446744073709551615ULL);
#if defined(_WIN32)
VALUE(LONG_MIN, -2147483647L - 1);
VALUE(LONG_MAX, 2147483647L);
VALUE(ULONG_MAX, 4294967295UL);
EQUAL(MB_LEN_MAX, 5);
#else
VALUE(LONG_MIN, -9223372036854775807L - 1);
VALUE(LONG_MAX, 9223372036854775807L);
VALUE(ULONG_MAX, 18446744073709551615UL);
VALUE(SSIZE_MAX, 9223372036854775807L);
EQUAL(NAME_MAX, 255);
APPLE(EQUAL(MB_LEN_MAX, 6); EQUAL(PATH_MAX, 1024); EQUAL(PIPE_BUF, 512);)
LINUX(EQUAL(PATH_MAX, 4096); EQUAL(PIPE_BUF, 4096);)
#endif

/* float */
EQUAL(FLT_RADIX, 2);
EQUAL(FLT_EVAL_METHOD, 0);
EQUAL(FLT_MANT_DIG, 24);
EQUAL(FLT_DIG, 6);
EQUAL(FLT_DECIMAL_DIG, 9);
EQUAL(FLT_MIN_EXP, -125);
EQUAL(FLT_MIN_10_EXP, -37);
EQUAL(FLT_MAX_EXP, 128);
EQUAL(FLT_MAX_10_EXP, 38);
EQUAL(FLT_HAS_SUBNORM, 1);
_Static_assert(FLT_MAX == 3.40282346638528859812e+38F && FLT_MIN == 1.17549435082228750797e-38F &&
                   FLT_EPSILON == 1.19209289550781250000e-7F && FLT_TRUE_MIN == 1.40129846432481707092e-45F &&
                   sizeof(FLT_MAX) == 4,
               "float");
EQUAL(DBL_MANT_DIG, 53);
EQUAL(DBL_DIG, 15);
EQUAL(DBL_DECIMAL_DIG, 17);
EQUAL(DBL_MIN_EXP, -1021);
EQUAL(DBL_MIN_10_EXP, -307);
EQUAL(DBL_MAX_EXP, 1024);
EQUAL(DBL_MAX_10_EXP, 308);
EQUAL(DBL_HAS_SUBNORM, 1);
_Static_assert(DBL_MAX == 1.79769313486231570815e+308 && DBL_MIN == 2.22507385850720138309e-308 &&
                   DBL_EPSILON == 2.22044604925031308085e-16 && DBL_TRUE_MIN == 4.94065645841246544177e-324 &&
                   sizeof(DBL_MAX) == 8,
               "double");
#if defined(_WIN32) || defined(__APPLE__)
EQUAL(DECIMAL_DIG, 17);
EQUAL(LDBL_MANT_DIG, 53);
EQUAL(LDBL_DIG, 15);
EQUAL(LDBL_MIN_EXP, -1021);
EQUAL(LDBL_MIN_10_EXP, -307);
EQUAL(LDBL_MAX_EXP, 1024);
EQUAL(LDBL_MAX_10_EXP, 308);
EQUAL(LDBL_HAS_SUBNORM, 1);
_Static_assert(LDBL_MAX == 1.79769313486231570815e+308L && LDBL_MIN == 2.22507385850720138309e-308L &&
                   LDBL_EPSILON == 2.22044604925031308085e-16L && LDBL_TRUE_MIN == 4.94065645841246544177e-324L &&
                   sizeof(LDBL_MAX) == 8,
               "long double");
APPLE(EQUAL(LDBL_DECIMAL_DIG, 17);)
#else
#if defined(__aarch64__)
EQUAL(DECIMAL_DIG, 36);
EQUAL(LDBL_MANT_DIG, 113);
EQUAL(LDBL_DIG, 33);
EQUAL(LDBL_DECIMAL_DIG, 36);
_Static_assert(LDBL_MAX == 1.18973149535723176508575932662800702e+4932L &&
                   LDBL_MIN == 3.36210314311209350626267781732175260e-4932L &&
                   LDBL_EPSILON == 1.92592994438723585305597794258492732e-34L &&
                   LDBL_TRUE_MIN == 6.47517511943802511092443895822764655e-4966L && sizeof(LDBL_MAX) == 16,
               "long double");
#else
EQUAL(DECIMAL_DIG, 21);
EQUAL(LDBL_MANT_DIG, 64);
EQUAL(LDBL_DIG, 18);
EQUAL(LDBL_DECIMAL_DIG, 21);
_Static_assert(LDBL_MAX == 1.18973149535723176502126385303097021e+4932L &&
                   LDBL_MIN == 3.36210314311209350626267781732175260e-4932L &&
                   LDBL_EPSILON == 1.08420217248550443400745280086994171e-19L &&
                   LDBL_TRUE_MIN == 3.64519953188247460252840593361941982e-4951L && sizeof(LDBL_MAX) == 16,
               "long double");
#endif
EQUAL(LDBL_MIN_EXP, -16381);
EQUAL(LDBL_MIN_10_EXP, -4931);
EQUAL(LDBL_MAX_EXP, 16384);
EQUAL(LDBL_MAX_10_EXP, 4932);
EQUAL(LDBL_HAS_SUBNORM, 1);
#endif

/* stdarg, stdio, stdlib */
EXISTS(va_list);
EXISTS(fpos_t);
WINDOWS(TYPE(FILE, struct _iobuf);)
APPLE(TYPE(FILE, struct __sFILE);)
LINUX(TYPE(FILE, struct _IO_FILE);)
EQUAL(EOF, -1);
EQUAL(SEEK_SET, 0);
EQUAL(SEEK_CUR, 1);
EQUAL(SEEK_END, 2);
#if defined(_WIN32)
EQUAL(BUFSIZ, 512);
EQUAL(FOPEN_MAX, 20);
EQUAL(FILENAME_MAX, 260);
EQUAL(L_tmpnam, 260);
EQUAL(TMP_MAX, 2147483647);
EQUAL(_IOFBF, 0);
EQUAL(_IOLBF, 64);
EQUAL(_IONBF, 4);
EQUAL(RAND_MAX, 32767);
#else
EQUAL(_IOFBF, 0);
EQUAL(_IOLBF, 1);
EQUAL(_IONBF, 2);
EQUAL(RAND_MAX, 2147483647);
APPLE(EQUAL(BUFSIZ, 1024); EQUAL(FOPEN_MAX, 20); EQUAL(FILENAME_MAX, 1024); EQUAL(L_tmpnam, 1024); EQUAL(TMP_MAX, 308915776);)
LINUX(EQUAL(FILENAME_MAX, 4096); EQUAL(L_tmpnam, 20);)
#endif
EQUAL(EXIT_SUCCESS, 0);
EQUAL(EXIT_FAILURE, 1);

/* math */
TYPE(float_t, float);
TYPE(double_t, double);

/* locale */
EXISTS(struct lconv);
#if defined(_WIN32) || defined(__APPLE__)
EQUAL(LC_ALL, 0);
EQUAL(LC_COLLATE, 1);
EQUAL(LC_CTYPE, 2);
EQUAL(LC_MONETARY, 3);
EQUAL(LC_NUMERIC, 4);
EQUAL(LC_TIME, 5);
APPLE(EQUAL(LC_MESSAGES, 6);)
#else
EQUAL(LC_CTYPE, 0);
EQUAL(LC_NUMERIC, 1);
EQUAL(LC_TIME, 2);
EQUAL(LC_COLLATE, 3);
EQUAL(LC_MONETARY, 4);
EQUAL(LC_MESSAGES, 5);
EQUAL(LC_ALL, 6);
#endif

/* time */
WINDOWS(TYPE(time_t, long long);)
POSIX(TYPE(time_t, long);)
WINDOWS(TYPE(clock_t, long);)
APPLE(TYPE(clock_t, unsigned long);)
LINUX(TYPE(clock_t, long);)
SIZE(struct tm, WINDOWS(36) POSIX(56));
MEMBER(struct tm, tm_sec, int);
MEMBER(struct tm, tm_min, int);
MEMBER(struct tm, tm_hour, int);
MEMBER(struct tm, tm_mday, int);
MEMBER(struct tm, tm_mon, int);
MEMBER(struct tm, tm_year, int);
MEMBER(struct tm, tm_wday, int);
MEMBER(struct tm, tm_yday, int);
MEMBER(struct tm, tm_isdst, int);
POSIX(MEMBER(struct tm, tm_gmtoff, long);)
APPLE(MEMBER(struct tm, tm_zone, char *);)
LINUX(MEMBER(struct tm, tm_zone, const char *);)
SIZE(struct timespec, 16);
MEMBER(struct timespec, tv_sec, time_t);
MEMBER(struct timespec, tv_nsec, long);
EQUAL(TIME_UTC, 1);
#if !defined(__APPLE__)
_Static_assert(sizeof(CLOCKS_PER_SEC) == sizeof(clock_t), "CLOCKS_PER_SEC");
#endif

/* wchar, wctype */
WINDOWS(TYPE(wint_t, unsigned short);)
APPLE(TYPE(wint_t, int);)
LINUX(TYPE(wint_t, unsigned int);)
EXISTS(mbstate_t);
EXISTS(struct tm);
WINDOWS(TYPE(wctype_t, unsigned short);)
APPLE(TYPE(wctype_t, unsigned int);)
LINUX(TYPE(wctype_t, unsigned long);)
WINDOWS(TYPE(wctrans_t, unsigned short);)
APPLE(TYPE(wctrans_t, int);)
LINUX(TYPE(wctrans_t, const int *);)
_Static_assert(sizeof(WEOF) == sizeof(wint_t), "WEOF");
_Static_assert(WEOF == (wint_t)-1, "WEOF value");

/* signal, setjmp */
TYPE(sig_atomic_t, int);
_Static_assert(sizeof(SIG_DFL) == 8 && sizeof(SIG_IGN) == 8 && sizeof(SIG_ERR) == 8, "handlers");
EQUAL(SIGINT, 2);
EQUAL(SIGILL, 4);
EQUAL(SIGFPE, 8);
EQUAL(SIGSEGV, 11);
EQUAL(SIGTERM, 15);
#if defined(_WIN32)
EQUAL(SIGABRT, 22);
EQUAL(SIGBREAK, 21);
#else
EXISTS(sigset_t);
EQUAL(SIGHUP, 1);
EQUAL(SIGQUIT, 3);
EQUAL(SIGTRAP, 5);
EQUAL(SIGABRT, 6);
EQUAL(SIGKILL, 9);
EQUAL(SIGPIPE, 13);
EQUAL(SIGALRM, 14);
EQUAL(SIGTTIN, 21);
EQUAL(SIGTTOU, 22);
EQUAL(SIGWINCH, 28);
APPLE(EQUAL(SIGBUS, 10); EQUAL(SIGSTOP, 17); EQUAL(SIGTSTP, 18); EQUAL(SIGCONT, 19); EQUAL(SIGCHLD, 20); EQUAL(SIGUSR1, 30);
      EQUAL(SIGUSR2, 31);)
LINUX(EQUAL(SIGBUS, 7); EQUAL(SIGUSR1, 10); EQUAL(SIGUSR2, 12); EQUAL(SIGCHLD, 17); EQUAL(SIGCONT, 18); EQUAL(SIGSTOP, 19);
      EQUAL(SIGTSTP, 20);)
LINUX(EQUAL(SIGPOLL, 29); EQUAL(SIGPROF, 27); EQUAL(SIGPWR, 30); EQUAL(SIGSTKFLT, 16); EQUAL(SIGSYS, 31);
      EQUAL(SIGURG, 23); EQUAL(SIGVTALRM, 26); EQUAL(SIGXCPU, 24); EQUAL(SIGXFSZ, 25);)
#endif
EXISTS(jmp_buf);

/* sys/types, sys/stat, sys/time */
WINDOWS(TYPE(off_t, long); TYPE(_off_t, long); TYPE(dev_t, unsigned int); TYPE(_dev_t, unsigned int);
        TYPE(ino_t, unsigned short); TYPE(_ino_t, unsigned short);)
APPLE(TYPE(off_t, long long); TYPE(dev_t, int); TYPE(ino_t, unsigned long long); TYPE(mode_t, unsigned short);
      TYPE(nlink_t, unsigned short); TYPE(blksize_t, int); TYPE(blkcnt_t, long long); TYPE(suseconds_t, int);)
LINUX(TYPE(off_t, long); TYPE(dev_t, unsigned long); TYPE(ino_t, unsigned long); TYPE(mode_t, unsigned int);
      TYPE(blkcnt_t, long); TYPE(suseconds_t, long);)
ARM_LINUX(TYPE(nlink_t, unsigned int); TYPE(blksize_t, int);)
#if defined(__linux__) && !defined(__aarch64__)
TYPE(nlink_t, unsigned long);
TYPE(blksize_t, long);
#endif
POSIX(TYPE(ssize_t, long); TYPE(pid_t, int); TYPE(uid_t, unsigned int); TYPE(gid_t, unsigned int);
      TYPE(useconds_t, unsigned int); EXISTS(pthread_t); EXISTS(pthread_mutex_t); EXISTS(pthread_cond_t);
      EXISTS(pthread_once_t);)
EXISTS(struct stat);
EQUAL(S_IFMT, 61440);
EQUAL(S_IFDIR, 16384);
EQUAL(S_IFCHR, 8192);
EQUAL(S_IFREG, 32768);
EQUAL(S_IREAD, 256);
EQUAL(S_IWRITE, 128);
EQUAL(S_IEXEC, 64);
#if !defined(_WIN32)
EQUAL(S_IFIFO, 4096);
EQUAL(S_IFBLK, 24576);
EQUAL(S_IFLNK, 40960);
EQUAL(S_IFSOCK, 49152);
EQUAL(S_ISUID, 2048);
EQUAL(S_ISGID, 1024);
EQUAL(S_ISVTX, 512);
EQUAL(S_IRWXU, 448);
EQUAL(S_IRUSR, 256);
EQUAL(S_IWUSR, 128);
EQUAL(S_IXUSR, 64);
EQUAL(S_IRWXG, 56);
EQUAL(S_IRGRP, 32);
EQUAL(S_IWGRP, 16);
EQUAL(S_IXGRP, 8);
EQUAL(S_IRWXO, 7);
EQUAL(S_IROTH, 4);
EQUAL(S_IWOTH, 2);
EQUAL(S_IXOTH, 1);
_Static_assert(S_ISBLK(24576) && S_ISCHR(8192) && S_ISDIR(16384) && S_ISFIFO(4096) && S_ISREG(32768) && S_ISLNK(40960) &&
                   S_ISSOCK(49152) && !S_ISDIR(32768),
               "file kinds");
SIZE(struct timeval, 16);
MEMBER(struct timeval, tv_sec, time_t);
MEMBER(struct timeval, tv_usec, suseconds_t);

/* unistd */
TYPE(intptr_t, long);
LINUX(TYPE(socklen_t, unsigned int);)
EQUAL(STDIN_FILENO, 0);
EQUAL(STDOUT_FILENO, 1);
EQUAL(STDERR_FILENO, 2);
EQUAL(F_OK, 0);
EQUAL(X_OK, 1);
EQUAL(W_OK, 2);
EQUAL(R_OK, 4);
#endif

/* fcntl */
EQUAL(O_RDONLY, 0);
EQUAL(O_WRONLY, 1);
EQUAL(O_RDWR, 2);
#if defined(_WIN32)
EQUAL(O_APPEND, 8);
EQUAL(O_CREAT, 256);
EQUAL(O_TRUNC, 512);
EQUAL(O_EXCL, 1024);
EQUAL(O_TEXT, 16384);
EQUAL(O_BINARY, 32768);
#else
APPLE(EQUAL(O_ACCMODE, 3); EQUAL(O_NONBLOCK, 4); EQUAL(O_APPEND, 8); EQUAL(O_SYNC, 128); EQUAL(O_NOFOLLOW, 256); EQUAL(O_CREAT, 512);
      EQUAL(O_TRUNC, 1024); EQUAL(O_EXCL, 2048); EQUAL(O_NOCTTY, 131072); EQUAL(O_DIRECTORY, 1048576);
      EQUAL(O_CLOEXEC, 16777216);)
LINUX(EQUAL(O_CREAT, 64); EQUAL(O_EXCL, 128); EQUAL(O_NOCTTY, 256); EQUAL(O_TRUNC, 512); EQUAL(O_APPEND, 1024);
      EQUAL(O_NONBLOCK, 2048); EQUAL(O_CLOEXEC, 524288); EQUAL(O_SYNC, 1052672);)
ARM_LINUX(EQUAL(O_DIRECTORY, 16384); EQUAL(O_NOFOLLOW, 32768);)
#if defined(__linux__) && !defined(__aarch64__)
EQUAL(O_DIRECTORY, 65536);
EQUAL(O_NOFOLLOW, 131072);
#endif
#endif

/* math */
LINUX(EQUAL(FP_INFINITE, 1); EQUAL(FP_NAN, 0); EQUAL(FP_NORMAL, 4); EQUAL(FP_SUBNORMAL, 3); EQUAL(FP_ZERO, 2);
      EQUAL(MATH_ERREXCEPT, 2); EQUAL(MATH_ERRNO, 1);)

/* errno */
#include "errno_values.h"

/* offsetof: cl's C has no __builtin_offsetof, which Maxon's reader reads on every target */
#if !(defined(_MSC_VER) && !defined(__clang__) && defined(MAXON_HEADERS))
_Static_assert(offsetof(struct tm, tm_min) == 4, "offsetof");
#endif

/* The format macros of inttypes.h: each is its conversion with the modifier of its type. glibc's print formats have no modifier
 * for a type narrower than int. cl compares no strings in a constant expression. */
#if !(defined(_MSC_VER) && !defined(__clang__))
#if defined(__linux__)
#define NARROW_PRINT(modifier, conversion) conversion
#else
#define NARROW_PRINT(modifier, conversion) modifier conversion
#endif
#define FORMAT(macro, type, narrow_char, narrow_short, conversion)                                                               \
  _Static_assert(_Generic((type)0,                                                                                              \
                          signed char: __builtin_strcmp(macro, narrow_char),                                                    \
                          unsigned char: __builtin_strcmp(macro, narrow_char),                                                  \
                          short: __builtin_strcmp(macro, narrow_short),                                                         \
                          unsigned short: __builtin_strcmp(macro, narrow_short),                                                \
                          int: __builtin_strcmp(macro, conversion),                                                             \
                          unsigned int: __builtin_strcmp(macro, conversion),                                                    \
                          long: __builtin_strcmp(macro, "l" conversion),                                                        \
                          unsigned long: __builtin_strcmp(macro, "l" conversion),                                               \
                          long long: __builtin_strcmp(macro, "ll" conversion),                                                  \
                          unsigned long long: __builtin_strcmp(macro, "ll" conversion)) == 0,                                   \
                 "format " #macro)
#define PRINT(macro, type, conversion)                                                                                          \
  FORMAT(macro, type, NARROW_PRINT("hh", conversion), NARROW_PRINT("h", conversion), conversion)
#define SCAN(macro, type, conversion) FORMAT(macro, type, "hh" conversion, "h" conversion, conversion)
// Apple's print and scan formats of intmax_t take j, and the others the modifier of its type.
#if defined(__APPLE__)
#define MAXIMAL_MODIFIER "j"
#elif defined(_WIN32)
#define MAXIMAL_MODIFIER "ll"
#else
#define MAXIMAL_MODIFIER "l"
#endif
#define MAXIMAL(macro, conversion) _Static_assert(__builtin_strcmp(macro, MAXIMAL_MODIFIER conversion) == 0, "format " #macro)

#if !defined(__linux__)
PRINT(PRId8, int8_t, "d");
PRINT(PRIi8, int8_t, "i");
PRINT(PRIo8, uint8_t, "o");
PRINT(PRIu8, uint8_t, "u");
PRINT(PRIx8, uint8_t, "x");
PRINT(PRIX8, uint8_t, "X");
PRINT(PRId16, int16_t, "d");
PRINT(PRIi16, int16_t, "i");
PRINT(PRIo16, uint16_t, "o");
PRINT(PRIu16, uint16_t, "u");
PRINT(PRIx16, uint16_t, "x");
PRINT(PRIX16, uint16_t, "X");
#endif
PRINT(PRId32, int32_t, "d");
PRINT(PRIi32, int32_t, "i");
PRINT(PRIo32, uint32_t, "o");
PRINT(PRIu32, uint32_t, "u");
PRINT(PRIx32, uint32_t, "x");
PRINT(PRIX32, uint32_t, "X");
PRINT(PRId64, int64_t, "d");
PRINT(PRIi64, int64_t, "i");
PRINT(PRIo64, uint64_t, "o");
PRINT(PRIu64, uint64_t, "u");
PRINT(PRIx64, uint64_t, "x");
PRINT(PRIX64, uint64_t, "X");
#if !defined(__linux__)
PRINT(PRIdLEAST8, int_least8_t, "d");
PRINT(PRIiLEAST8, int_least8_t, "i");
PRINT(PRIoLEAST8, uint_least8_t, "o");
PRINT(PRIuLEAST8, uint_least8_t, "u");
PRINT(PRIxLEAST8, uint_least8_t, "x");
PRINT(PRIXLEAST8, uint_least8_t, "X");
PRINT(PRIdLEAST16, int_least16_t, "d");
PRINT(PRIiLEAST16, int_least16_t, "i");
PRINT(PRIoLEAST16, uint_least16_t, "o");
PRINT(PRIuLEAST16, uint_least16_t, "u");
PRINT(PRIxLEAST16, uint_least16_t, "x");
PRINT(PRIXLEAST16, uint_least16_t, "X");
#endif
PRINT(PRIdLEAST32, int_least32_t, "d");
PRINT(PRIiLEAST32, int_least32_t, "i");
PRINT(PRIoLEAST32, uint_least32_t, "o");
PRINT(PRIuLEAST32, uint_least32_t, "u");
PRINT(PRIxLEAST32, uint_least32_t, "x");
PRINT(PRIXLEAST32, uint_least32_t, "X");
PRINT(PRIdLEAST64, int_least64_t, "d");
PRINT(PRIiLEAST64, int_least64_t, "i");
PRINT(PRIoLEAST64, uint_least64_t, "o");
PRINT(PRIuLEAST64, uint_least64_t, "u");
PRINT(PRIxLEAST64, uint_least64_t, "x");
PRINT(PRIXLEAST64, uint_least64_t, "X");
#if !defined(__linux__)
PRINT(PRIdFAST8, int_fast8_t, "d");
PRINT(PRIiFAST8, int_fast8_t, "i");
PRINT(PRIoFAST8, uint_fast8_t, "o");
PRINT(PRIuFAST8, uint_fast8_t, "u");
PRINT(PRIxFAST8, uint_fast8_t, "x");
PRINT(PRIXFAST8, uint_fast8_t, "X");
#endif
#if !defined(__linux__)
PRINT(PRIdFAST16, int_fast16_t, "d");
PRINT(PRIiFAST16, int_fast16_t, "i");
PRINT(PRIoFAST16, uint_fast16_t, "o");
PRINT(PRIuFAST16, uint_fast16_t, "u");
PRINT(PRIxFAST16, uint_fast16_t, "x");
PRINT(PRIXFAST16, uint_fast16_t, "X");
PRINT(PRIdFAST32, int_fast32_t, "d");
PRINT(PRIiFAST32, int_fast32_t, "i");
PRINT(PRIoFAST32, uint_fast32_t, "o");
PRINT(PRIuFAST32, uint_fast32_t, "u");
PRINT(PRIxFAST32, uint_fast32_t, "x");
PRINT(PRIXFAST32, uint_fast32_t, "X");
#endif
PRINT(PRIdFAST64, int_fast64_t, "d");
PRINT(PRIiFAST64, int_fast64_t, "i");
PRINT(PRIoFAST64, uint_fast64_t, "o");
PRINT(PRIuFAST64, uint_fast64_t, "u");
PRINT(PRIxFAST64, uint_fast64_t, "x");
PRINT(PRIXFAST64, uint_fast64_t, "X");
MAXIMAL(PRIdMAX, "d");
MAXIMAL(PRIiMAX, "i");
MAXIMAL(PRIoMAX, "o");
MAXIMAL(PRIuMAX, "u");
MAXIMAL(PRIxMAX, "x");
MAXIMAL(PRIXMAX, "X");
PRINT(PRIdPTR, intptr_t, "d");
PRINT(PRIiPTR, intptr_t, "i");
PRINT(PRIoPTR, uintptr_t, "o");
PRINT(PRIuPTR, uintptr_t, "u");
PRINT(PRIxPTR, uintptr_t, "x");
PRINT(PRIXPTR, uintptr_t, "X");
SCAN(SCNd8, int8_t, "d");
SCAN(SCNi8, int8_t, "i");
SCAN(SCNo8, uint8_t, "o");
SCAN(SCNu8, uint8_t, "u");
SCAN(SCNx8, uint8_t, "x");
SCAN(SCNd16, int16_t, "d");
SCAN(SCNi16, int16_t, "i");
SCAN(SCNo16, uint16_t, "o");
SCAN(SCNu16, uint16_t, "u");
SCAN(SCNx16, uint16_t, "x");
SCAN(SCNd32, int32_t, "d");
SCAN(SCNi32, int32_t, "i");
SCAN(SCNo32, uint32_t, "o");
SCAN(SCNu32, uint32_t, "u");
SCAN(SCNx32, uint32_t, "x");
SCAN(SCNd64, int64_t, "d");
SCAN(SCNi64, int64_t, "i");
SCAN(SCNo64, uint64_t, "o");
SCAN(SCNu64, uint64_t, "u");
SCAN(SCNx64, uint64_t, "x");
SCAN(SCNdLEAST8, int_least8_t, "d");
SCAN(SCNiLEAST8, int_least8_t, "i");
SCAN(SCNoLEAST8, uint_least8_t, "o");
SCAN(SCNuLEAST8, uint_least8_t, "u");
SCAN(SCNxLEAST8, uint_least8_t, "x");
SCAN(SCNdLEAST16, int_least16_t, "d");
SCAN(SCNiLEAST16, int_least16_t, "i");
SCAN(SCNoLEAST16, uint_least16_t, "o");
SCAN(SCNuLEAST16, uint_least16_t, "u");
SCAN(SCNxLEAST16, uint_least16_t, "x");
SCAN(SCNdLEAST32, int_least32_t, "d");
SCAN(SCNiLEAST32, int_least32_t, "i");
SCAN(SCNoLEAST32, uint_least32_t, "o");
SCAN(SCNuLEAST32, uint_least32_t, "u");
SCAN(SCNxLEAST32, uint_least32_t, "x");
SCAN(SCNdLEAST64, int_least64_t, "d");
SCAN(SCNiLEAST64, int_least64_t, "i");
SCAN(SCNoLEAST64, uint_least64_t, "o");
SCAN(SCNuLEAST64, uint_least64_t, "u");
SCAN(SCNxLEAST64, uint_least64_t, "x");
SCAN(SCNdFAST8, int_fast8_t, "d");
SCAN(SCNiFAST8, int_fast8_t, "i");
SCAN(SCNoFAST8, uint_fast8_t, "o");
SCAN(SCNuFAST8, uint_fast8_t, "u");
SCAN(SCNxFAST8, uint_fast8_t, "x");
#if !defined(__linux__)
SCAN(SCNdFAST16, int_fast16_t, "d");
SCAN(SCNiFAST16, int_fast16_t, "i");
SCAN(SCNoFAST16, uint_fast16_t, "o");
SCAN(SCNuFAST16, uint_fast16_t, "u");
SCAN(SCNxFAST16, uint_fast16_t, "x");
SCAN(SCNdFAST32, int_fast32_t, "d");
SCAN(SCNiFAST32, int_fast32_t, "i");
SCAN(SCNoFAST32, uint_fast32_t, "o");
SCAN(SCNuFAST32, uint_fast32_t, "u");
SCAN(SCNxFAST32, uint_fast32_t, "x");
#endif
SCAN(SCNdFAST64, int_fast64_t, "d");
SCAN(SCNiFAST64, int_fast64_t, "i");
SCAN(SCNoFAST64, uint_fast64_t, "o");
SCAN(SCNuFAST64, uint_fast64_t, "u");
SCAN(SCNxFAST64, uint_fast64_t, "x");
MAXIMAL(SCNdMAX, "d");
MAXIMAL(SCNiMAX, "i");
MAXIMAL(SCNoMAX, "o");
MAXIMAL(SCNuMAX, "u");
MAXIMAL(SCNxMAX, "x");
SCAN(SCNdPTR, intptr_t, "d");
SCAN(SCNiPTR, intptr_t, "i");
SCAN(SCNoPTR, uintptr_t, "o");
SCAN(SCNuPTR, uintptr_t, "u");
SCAN(SCNxPTR, uintptr_t, "x");
#endif

EQUAL(__alignas_is_defined, 1);
EQUAL(__alignof_is_defined, 1);

/* names that headers of others ask for */
#if defined(_WIN32)
#if !defined(_UCRT) || !defined(_FILE_DEFINED) || !defined(_INC_STDLIB) || !defined(stdin)
#error a name of the C library is not defined
#endif
#else
VALUE(_POSIX_THREADS, APPLE(200112L) LINUX(200809L));
VALUE(_POSIX_THREAD_SAFE_FUNCTIONS, APPLE(200112L) LINUX(200809L));
LINUX(VALUE(_XOPEN_UNIX, 1);)
LINUX(VALUE(_POSIX_JOB_CONTROL, 1); VALUE(_POSIX_NO_TRUNC, 1); VALUE(_POSIX_REGEXP, 1); VALUE(_POSIX_SAVED_IDS, 1);
      VALUE(_POSIX_SHELL, 1); VALUE(_XOPEN_ENH_I18N, 1);)
#endif
#if defined(__APPLE__) && (!defined(_STDIO_H_) || !defined(_STDLIB_H_) || !defined(stdin))
#error a name of the C library is not defined
#endif
