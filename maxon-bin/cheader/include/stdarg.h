#include <__maxon/features.h>
#if !defined(_WIN32) && defined(__need___va_list)
#include <__maxon/gnuc_va_list.h>
#undef __need___va_list
#else
#include <__maxon/stdarg.h>
#endif
