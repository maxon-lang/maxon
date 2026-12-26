#pragma once
#include <__maxon/features.h>
#include <__maxon/vcruntime.h>
#include <__maxon/null.h>

struct lconv;

#if defined(_WIN32) || defined(__APPLE__)
#define LC_ALL 0
#define LC_COLLATE 1
#define LC_CTYPE 2
#define LC_MONETARY 3
#define LC_NUMERIC 4
#define LC_TIME 5
#if defined(__APPLE__)
#define LC_MESSAGES 6
#endif
#else
#define LC_CTYPE 0
#define LC_NUMERIC 1
#define LC_TIME 2
#define LC_COLLATE 3
#define LC_MONETARY 4
#define LC_MESSAGES 5
#define LC_ALL 6
#endif
