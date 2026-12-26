#pragma once
#include <__maxon/wint_t.h>

#if defined(_WIN32)
#define WEOF ((wint_t)65535)
#elif defined(__APPLE__)
#define WEOF ((wint_t)-1)
#else
#define WEOF 4294967295U
#endif
