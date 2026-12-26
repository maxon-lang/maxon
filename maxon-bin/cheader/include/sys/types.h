#pragma once
#include <__maxon/features.h>
#include <__maxon/vcruntime.h>
#include <__maxon/size_t.h>
#include <__maxon/time_t.h>
#include <__maxon/off_t.h>

#if defined(_WIN32)
typedef unsigned int _dev_t;
typedef unsigned int dev_t;
typedef unsigned short _ino_t;
typedef unsigned short ino_t;
#else
#include <__maxon/ssize_t.h>
#include <__maxon/pid_t.h>
#include <__maxon/uid_t.h>
#include <__maxon/gid_t.h>
#include <__maxon/mode_t.h>
#include <__maxon/file_ids.h>
#include <__maxon/block_types.h>
#include <__maxon/suseconds_t.h>
#if defined(__APPLE__)
#include <__maxon/useconds_t.h>
#endif

typedef __maxon_unknown pthread_t;
typedef __maxon_unknown pthread_mutex_t;
typedef __maxon_unknown pthread_cond_t;
typedef __maxon_unknown pthread_once_t;
#endif
