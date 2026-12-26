#pragma once
#include <__maxon/features.h>
#include <__maxon/vcruntime.h>
#include <__maxon/wint_t.h>
#include <__maxon/weof.h>

#if defined(_WIN32)
typedef unsigned short wctype_t;
typedef unsigned short wctrans_t;
#elif defined(__APPLE__)
typedef unsigned int wctype_t;
typedef int wctrans_t;
#else
typedef unsigned long wctype_t;
typedef const int *wctrans_t;
#endif
