#pragma once
#include <__maxon/features.h>
#include <__maxon/vcruntime.h>

#define CHAR_BIT 8
#define SCHAR_MIN (-128)
#define SCHAR_MAX 127
#define UCHAR_MAX 255
#if defined(__linux__) && defined(__aarch64__)
#define CHAR_MIN 0
#define CHAR_MAX UCHAR_MAX
#else
#define CHAR_MIN SCHAR_MIN
#define CHAR_MAX SCHAR_MAX
#endif
#define SHRT_MIN (-32767 - 1)
#define SHRT_MAX 32767
#define USHRT_MAX 65535
#define INT_MIN (-2147483647 - 1)
#define INT_MAX 2147483647
#define UINT_MAX 4294967295U
#define LLONG_MIN (-9223372036854775807LL - 1)
#define LLONG_MAX 9223372036854775807LL
#define ULLONG_MAX 18446744073709551615ULL

#if defined(_WIN32)
#define LONG_MIN (-2147483647L - 1)
#define LONG_MAX 2147483647L
#define ULONG_MAX 4294967295UL
#define MB_LEN_MAX 5
#include <__maxon/size_max.h>
#else
#define LONG_MIN (-9223372036854775807L - 1)
#define LONG_MAX 9223372036854775807L
#define ULONG_MAX 18446744073709551615UL
#if !defined(_LIBC_LIMITS_H_) && !defined(__maxon_narrowed)
#define SSIZE_MAX LONG_MAX
#include <__maxon/path_limits.h>
#endif
#if defined(__APPLE__)
#define MB_LEN_MAX 6
#endif
#endif
