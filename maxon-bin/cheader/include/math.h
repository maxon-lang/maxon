#pragma once
#include <__maxon/features.h>
#include <__maxon/vcruntime.h>

typedef float float_t;
typedef double double_t;

#if !defined(_WIN32) && !defined(__APPLE__)
#define FP_NAN 0
#define FP_INFINITE 1
#define FP_ZERO 2
#define FP_SUBNORMAL 3
#define FP_NORMAL 4
#define MATH_ERRNO 1
#define MATH_ERREXCEPT 2
#endif
