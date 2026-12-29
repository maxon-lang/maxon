#include "bounded.h"

/* A text needs room for its end too, and one that is added to is itself read no further than the room. */
#define COPIED_PAST (wcslen(from) >= room)
#define ADDED_PAST (wcsnlen(to, room) + wcslen(from) >= room)
#define PART_ADDED_PAST (wcsnlen(to, room) + wcsnlen(from, count) >= room)

BOUNDED(wide *, wcscpy, (wide *to, const wide *from, size room), COPIED_PAST, (to, from))
BOUNDED(wide *, wcpcpy, (wide *to, const wide *from, size room), COPIED_PAST, (to, from))
BOUNDED(wide *, wcscat, (wide *to, const wide *from, size room), ADDED_PAST, (to, from))
BOUNDED(wide *, wcsncat, (wide *to, const wide *from, size count, size room), PART_ADDED_PAST, (to, from, count))
BOUNDED(wide *, wcsncpy, (wide *to, const wide *from, size count, size room), count > room, (to, from, count))
BOUNDED(wide *, wcpncpy, (wide *to, const wide *from, size count, size room), count > room, (to, from, count))
BOUNDED(size, wcslcpy, (wide *to, const wide *from, size count, size room), count > room, (to, from, count))
BOUNDED(size, wcslcat, (wide *to, const wide *from, size count, size room), count > room, (to, from, count))
