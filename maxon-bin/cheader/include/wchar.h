#pragma once
#include <__maxon/features.h>
#include <__maxon/vcruntime.h>
#include <__maxon/size_t.h>
#include <__maxon/wchar_t.h>
#include <__maxon/wint_t.h>
#include <__maxon/null.h>
#include <__maxon/file.h>
#include <__maxon/va_list.h>
#include <__maxon/weof.h>
#if defined(_WIN32)
#include <errno.h>
#include <sys/stat.h>
#elif defined(__APPLE__)
#include <stdarg.h>
#include <stdio.h>
#include <time.h>
#endif

typedef __maxon_unknown mbstate_t;

struct tm;

#if defined(_WIN32)
#define WCHAR_MIN 0
#define WCHAR_MAX 65535
#elif defined(__APPLE__)
#define WCHAR_MIN (-2147483647 - 1)
#define WCHAR_MAX 2147483647
#else
#if defined(__aarch64__)
#define WCHAR_MIN 0U
#define WCHAR_MAX 4294967295U
#else
#define WCHAR_MIN (-2147483647 - 1)
#define WCHAR_MAX 2147483647
#endif
#endif
