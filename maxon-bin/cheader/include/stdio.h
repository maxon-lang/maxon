#pragma once
#include <__maxon/vcruntime.h>
#include <__maxon/size_t.h>
#include <__maxon/null.h>
#include <__maxon/file.h>
#include <__maxon/va_list.h>
#include <__maxon/seek.h>
#if defined(_WIN32)
#include <__maxon/weof.h>
#endif
#if !defined(_WIN32)
#include <__maxon/off_t.h>
#include <__maxon/ssize_t.h>
#endif

typedef __maxon_unknown fpos_t;

#define EOF (-1)

#if defined(_WIN32)
#define BUFSIZ 512
#define FOPEN_MAX 20
#define FILENAME_MAX 260
#define L_tmpnam 260
#define TMP_MAX 2147483647
#define _IOFBF 0
#define _IOLBF 64
#define _IONBF 4
#else
#define _IOFBF 0
#define _IOLBF 1
#define _IONBF 2
#if defined(__APPLE__)
#define BUFSIZ 1024
#define FOPEN_MAX 20
#define FILENAME_MAX 1024
#define L_tmpnam 1024
#define TMP_MAX 308915776
#else
#define BUFSIZ 8192
#define FOPEN_MAX 16
#define FILENAME_MAX 4096
#define L_tmpnam 20
#define TMP_MAX 238328
#endif
#endif
