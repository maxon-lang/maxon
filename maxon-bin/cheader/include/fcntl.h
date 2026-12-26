#pragma once
#include <__maxon/vcruntime.h>

#define O_RDONLY 0
#define O_WRONLY 1
#define O_RDWR 2

#if defined(_WIN32)
#define O_APPEND 8
#define O_CREAT 256
#define O_TRUNC 512
#define O_EXCL 1024
#define O_TEXT 16384
#define O_BINARY 32768
#else
#include <__maxon/off_t.h>
#include <__maxon/pid_t.h>
#include <__maxon/mode_t.h>
#include <__maxon/seek.h>
#include <__maxon/file_modes.h>
#if defined(__APPLE__)
#include <__maxon/file_modes_bsd.h>
#else
#include <__maxon/access_modes.h>
#endif

#define O_ACCMODE 3
#if defined(__APPLE__)
#define O_NONBLOCK 4
#define O_APPEND 8
#define O_SYNC 128
#define O_NOFOLLOW 256
#define O_CREAT 512
#define O_TRUNC 1024
#define O_EXCL 2048
#define O_NOCTTY 131072
#define O_DIRECTORY 1048576
#define O_CLOEXEC 16777216
#else
#define O_CREAT 64
#define O_EXCL 128
#define O_NOCTTY 256
#define O_TRUNC 512
#define O_APPEND 1024
#define O_NONBLOCK 2048
#define O_CLOEXEC 524288
#define O_SYNC 1052672
#if defined(__aarch64__)
#define O_DIRECTORY 16384
#define O_NOFOLLOW 32768
#else
#define O_DIRECTORY 65536
#define O_NOFOLLOW 131072
#endif
#endif
#endif
