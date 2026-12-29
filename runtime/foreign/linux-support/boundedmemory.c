#include "bounded.h"

BOUNDED(void *, memcpy, (void *to, const void *from, size count, size room), count > room, (to, from, count))
BOUNDED(void *, memmove, (void *to, const void *from, size count, size room), count > room, (to, from, count))
BOUNDED(void *, mempcpy, (void *to, const void *from, size count, size room), count > room, (to, from, count))
BOUNDED(void *, memset, (void *to, int byte, size count, size room), count > room, (to, byte, count))
BOUNDED(void, explicit_bzero, (void *to, size count, size room), count > room, (to, count))

BOUNDED(wide *, wmemcpy, (wide *to, const wide *from, size count, size room), count > room, (to, from, count))
BOUNDED(wide *, wmemmove, (wide *to, const wide *from, size count, size room), count > room, (to, from, count))
BOUNDED(wide *, wmempcpy, (wide *to, const wide *from, size count, size room), count > room, (to, from, count))
BOUNDED(wide *, wmemset, (wide *to, wide character, size count, size room), count > room, (to, character, count))
