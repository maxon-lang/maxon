#pragma once
#include <__maxon/features.h>
#include <__maxon/vcruntime.h>
#include <__maxon/size_t.h>
#include <__maxon/null.h>
#include <__maxon/time_t.h>

#if defined(_WIN32)
typedef long clock_t;
#elif defined(__APPLE__)
typedef unsigned long clock_t;
#else
typedef long clock_t;
#endif

struct tm {
  int tm_sec;
  int tm_min;
  int tm_hour;
  int tm_mday;
  int tm_mon;
  int tm_year;
  int tm_wday;
  int tm_yday;
  int tm_isdst;
#if defined(__APPLE__)
  long tm_gmtoff;
  char *tm_zone;
#elif defined(__maxon_reserved_zone)
  long __tm_gmtoff;
  const char *__tm_zone;
#elif !defined(_WIN32)
  long tm_gmtoff;
  const char *tm_zone;
#endif
};

struct timespec {
  time_t tv_sec;
  long tv_nsec;
};

#define TIME_UTC 1

#if defined(_WIN32)
#define CLOCKS_PER_SEC ((clock_t)1000)
#elif !defined(__APPLE__)
#define CLOCKS_PER_SEC ((clock_t)1000000)
#endif
