#pragma once
#include <__maxon/features.h>
#include <__maxon/vcruntime.h>

#if defined(_WIN32)
#if !defined(__maxon_narrowed)
#define O_RDONLY 0
#define O_WRONLY 1
#define O_RDWR 2
#define O_APPEND 8
#define O_CREAT 256
#define O_TRUNC 512
#define O_EXCL 1024
#define O_TEXT 16384
#define O_BINARY 32768
#endif
#else
#include <__maxon/off_t.h>
#include <__maxon/pid_t.h>
#include <__maxon/mode_t.h>

#define O_RDONLY 0
#define O_WRONLY 1
#define O_RDWR 2
#if defined(__APPLE__)
#define O_ACCMODE 3
#include <__maxon/seek.h>
#include <__maxon/file_types.h>
#include <__maxon/file_modes.h>
#define S_ISVTX 512
#define O_NONBLOCK 4
#define O_APPEND 8
#define O_SYNC 128
#define O_CREAT 512
#define O_TRUNC 1024
#define O_EXCL 2048
#define O_NOCTTY 131072
#if !defined(__maxon_narrowed)
#include <__maxon/file_modes_bsd.h>
#define O_NOFOLLOW 256
#define O_DIRECTORY 1048576
#define O_CLOEXEC 16777216
#endif
#else
#define O_CREAT 64
#define O_EXCL 128
#define O_NOCTTY 256
#define O_TRUNC 512
#define O_APPEND 1024
#define O_NONBLOCK 2048
#define O_ASYNC 8192
#define O_SYNC 1052672
#define F_DUPFD 0
#define F_GETFD 1
#define F_SETFD 2
#define F_GETFL 3
#define F_SETFL 4
#define FD_CLOEXEC 1
#define F_RDLCK 0
#define F_WRLCK 1
#define F_UNLCK 2
#if !defined(__maxon_narrowed)
#include <__maxon/seek.h>
#include <__maxon/access_modes.h>
#include <__maxon/file_modes.h>
#define S_ISVTX 512
#define O_CLOEXEC 524288
#if defined(__aarch64__)
#define O_DIRECTORY 16384
#define O_NOFOLLOW 32768
#else
#define O_DIRECTORY 65536
#define O_NOFOLLOW 131072
#endif
#endif
#endif
#endif
