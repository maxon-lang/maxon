#pragma once

#if defined(__APPLE__)
typedef int suseconds_t;
#else
typedef long suseconds_t;
#endif
