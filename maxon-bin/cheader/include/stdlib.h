#pragma once
#include <__maxon/features.h>
#include <__maxon/size_t.h>
#include <__maxon/wchar_t.h>
#include <__maxon/null.h>
#if defined(_WIN32)
#include <limits.h>
#include <stddef.h>
#define _INC_STDLIB
#elif defined(__APPLE__)
#if !defined(__maxon_narrowed)
#include <signal.h>
#include <stdint.h>
#endif
#define _STDLIB_H_
#endif

#define EXIT_SUCCESS 0
#define EXIT_FAILURE 1

#if defined(_WIN32)
#define RAND_MAX 32767
#else
#define RAND_MAX 2147483647
#endif
