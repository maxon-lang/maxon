#pragma once

#if defined(__APPLE__)
typedef int dev_t;
typedef unsigned long long ino_t;
typedef unsigned short nlink_t;
#else
typedef unsigned long dev_t;
typedef unsigned long ino_t;
#if defined(__aarch64__)
typedef unsigned int nlink_t;
#else
typedef unsigned long nlink_t;
#endif
#endif
