#pragma once
#include <__maxon/vcruntime.h>
#include <__maxon/size_t.h>
#include <__maxon/ptrdiff_t.h>
#include <__maxon/wchar_t.h>
#include <__maxon/null.h>

#if !defined(_WIN32)
typedef __maxon_unknown max_align_t;
#undef offsetof
#endif

#define offsetof(type, member) __builtin_offsetof(type, member)
