#include <__maxon/features.h>
#if !defined(_WIN32) && (defined(__need_NULL) || defined(__need_ptrdiff_t) || defined(__need_size_t) || defined(__need_wchar_t) || defined(__need_wint_t))
#if defined(__need_NULL)
#include <__maxon/null.h>
#undef __need_NULL
#endif
#if defined(__need_ptrdiff_t)
#include <__maxon/ptrdiff_t.h>
#undef __need_ptrdiff_t
#endif
#if defined(__need_size_t)
#include <__maxon/size_t.h>
#undef __need_size_t
#endif
#if defined(__need_wchar_t)
#include <__maxon/wchar_t.h>
#undef __need_wchar_t
#endif
#if defined(__need_wint_t)
#include <__maxon/wint_t.h>
#undef __need_wint_t
#endif
#else
#include <__maxon/stddef.h>
#endif
