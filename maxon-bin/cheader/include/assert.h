#pragma once
#include <__maxon/features.h>
#include <__maxon/vcruntime.h>

#ifdef NDEBUG
#define assert(ignored) ((void)0)
#else
#define assert(expression) ((void)0)
#endif
#define static_assert _Static_assert
