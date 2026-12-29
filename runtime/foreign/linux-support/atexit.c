/* glibc has atexit in no dynamic library. */

#include "supplied.h"

SUPPLIED int atexit(void (*function)(void))
{
    return __cxa_atexit((void (*)(void *))function, 0, (void *)&__dso_handle);
}
