#pragma once

#if defined(_WIN32)
typedef __maxon_unknown va_list;
#else
#include <__maxon/gnuc_va_list.h>
typedef __gnuc_va_list va_list;
#endif
