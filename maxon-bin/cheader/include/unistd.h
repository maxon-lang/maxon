#pragma once
#include <__maxon/features.h>
#include <__maxon/size_t.h>
#include <__maxon/ssize_t.h>
#include <__maxon/null.h>
#include <__maxon/seek.h>
#include <__maxon/off_t.h>
#include <__maxon/pid_t.h>
#include <__maxon/uid_t.h>
#include <__maxon/gid_t.h>
#include <__maxon/intptr_t.h>
#include <__maxon/useconds_t.h>
#include <__maxon/access_modes.h>

#if !defined(__APPLE__)
typedef unsigned int socklen_t;
#endif

#define STDIN_FILENO 0
#define STDOUT_FILENO 1
#define STDERR_FILENO 2

#if defined(__APPLE__)
#define _POSIX_THREADS 200112L
#define _POSIX_THREAD_SAFE_FUNCTIONS 200112L
#else
#define _POSIX_THREADS 200809L
#define _POSIX_THREAD_SAFE_FUNCTIONS 200809L
#define _POSIX_JOB_CONTROL 1
#define _POSIX_NO_TRUNC 1
#define _POSIX_REGEXP 1
#define _POSIX_SAVED_IDS 1
#define _POSIX_SHELL 1
#define _XOPEN_UNIX 1
#define _XOPEN_ENH_I18N 1
#endif
