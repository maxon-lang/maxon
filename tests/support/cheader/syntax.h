/* A use of each part of the preprocessor, which the tests of maxon-bin/cheader damage. */
#ifndef H
#define H 1
#pragma once
#pragma pack(push, 8)
#define STR(x) #x
#define XSTR(x) STR(x)
#define CAT(a, b) a##b
#define XCAT(a, b) CAT(a, b)
#define LOG(f, ...) print(f, ##__VA_ARGS__)
#define OPT(f, ...) f(1 __VA_OPT__(,) __VA_ARGS__)
#define LONG(a, b) \
	((a) + \
	 (b))
#if defined(H) && H >= 1 && (LONG(1, 2) == 3 || !defined HUGE)
#include <stdint.h>
#include <stddef.h>
int XCAT(a, __LINE__) = LONG(0x10u, 'a'); /* a comment
of two lines */ char s[] = XSTR(LOG("%d\n", 1));
#elif __has_include(<stdio.h>)
#include "other.h"
#else
#error no such thing
#endif
#pragma push_macro("H")
#undef H
#define H 2
#pragma pop_macro("H")
_Pragma("pack(1)") struct S { char c; int i; };
OPT(g, H, 1.5e+3f, L"wide" "text") LOG("x") LOG("x", (1, 2), [3])
#pragma pack(pop)
#line 40 "else.c"
#endif
