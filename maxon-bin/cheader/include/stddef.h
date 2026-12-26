#pragma once
#include <__maxon/vcruntime.h>
#include <__maxon/size_t.h>
#include <__maxon/wchar_t.h>
#include <__maxon/null.h>

#if defined(_WIN32)
typedef long long ptrdiff_t;
#else
typedef long ptrdiff_t;
typedef __maxon_unknown max_align_t;
#endif

#define offsetof(type, member) __builtin_offsetof(type, member)
