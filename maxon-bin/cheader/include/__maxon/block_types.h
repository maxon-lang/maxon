#pragma once

#if defined(__APPLE__)
typedef int blksize_t;
typedef long long blkcnt_t;
#else
typedef long blkcnt_t;
#if defined(__aarch64__)
typedef int blksize_t;
#else
typedef long blksize_t;
#endif
#endif
