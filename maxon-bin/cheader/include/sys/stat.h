#pragma once
#include <__maxon/vcruntime.h>

#if defined(_WIN32)
#include <sys/types.h>
#else
#include <__maxon/time_t.h>
#include <__maxon/off_t.h>
#include <__maxon/uid_t.h>
#include <__maxon/gid_t.h>
#include <__maxon/mode_t.h>
#include <__maxon/file_ids.h>
#if defined(__APPLE__)
#include <__maxon/block_types.h>
#endif
#endif

struct stat;

#if defined(_WIN32)
#define S_IFMT 61440
#define S_IFDIR 16384
#define S_IFCHR 8192
#define S_IFREG 32768
#define S_IREAD 256
#define S_IWRITE 128
#define S_IEXEC 64
#else
#include <__maxon/file_modes.h>
#include <__maxon/file_modes_bsd.h>
#define S_ISBLK(mode) (((mode) & S_IFMT) == S_IFBLK)
#define S_ISCHR(mode) (((mode) & S_IFMT) == S_IFCHR)
#define S_ISDIR(mode) (((mode) & S_IFMT) == S_IFDIR)
#define S_ISFIFO(mode) (((mode) & S_IFMT) == S_IFIFO)
#define S_ISREG(mode) (((mode) & S_IFMT) == S_IFREG)
#define S_ISLNK(mode) (((mode) & S_IFMT) == S_IFLNK)
#define S_ISSOCK(mode) (((mode) & S_IFMT) == S_IFSOCK)
#endif
