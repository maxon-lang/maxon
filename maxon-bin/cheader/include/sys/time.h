#pragma once
#include <__maxon/features.h>
#include <__maxon/time_t.h>
#include <__maxon/suseconds_t.h>
#if defined(__APPLE__) && !defined(__maxon_narrowed)
#include <time.h>
#endif

struct timeval {
  time_t tv_sec;
  suseconds_t tv_usec;
};
