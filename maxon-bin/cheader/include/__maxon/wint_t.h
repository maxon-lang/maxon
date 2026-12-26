#pragma once

#if defined(_WIN32)
typedef unsigned short wint_t;
#elif defined(__APPLE__)
typedef int wint_t;
#else
typedef unsigned int wint_t;
#endif
