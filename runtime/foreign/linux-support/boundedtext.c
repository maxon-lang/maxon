#include "bounded.h"

/* A text needs room for its end too, and one that is added to is itself read no further than the room. */
#define COPIED_PAST (strlen(from) >= room)
#define ADDED_PAST (strnlen(to, room) + strlen(from) >= room)
#define PART_ADDED_PAST (strnlen(to, room) + strnlen(from, count) >= room)

BOUNDED(char *, strcpy, (char *to, const char *from, size room), COPIED_PAST, (to, from))
BOUNDED(char *, stpcpy, (char *to, const char *from, size room), COPIED_PAST, (to, from))
BOUNDED(char *, strcat, (char *to, const char *from, size room), ADDED_PAST, (to, from))
BOUNDED(char *, strncat, (char *to, const char *from, size count, size room), PART_ADDED_PAST, (to, from, count))
BOUNDED(char *, strncpy, (char *to, const char *from, size count, size room), count > room, (to, from, count))
BOUNDED(char *, stpncpy, (char *to, const char *from, size count, size room), count > room, (to, from, count))
BOUNDED(size, strlcpy, (char *to, const char *from, size count, size room), count > room, (to, from, count))
BOUNDED(size, strlcat, (char *to, const char *from, size count, size room), count > room, (to, from, count))
