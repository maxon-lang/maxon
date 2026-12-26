#pragma once

#if defined(__APPLE__)
typedef unsigned short mode_t;
#else
typedef unsigned int mode_t;
#endif
