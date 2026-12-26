#pragma once

#if defined(_WIN32)
typedef unsigned short wchar_t;
#elif defined(__linux__) && defined(__aarch64__)
typedef unsigned int wchar_t;
#else
typedef int wchar_t;
#endif
