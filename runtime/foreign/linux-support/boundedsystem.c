#include "bounded.h"

#define GROUP_BYTES sizeof(unsigned)

/* PATH_MAX: what realpath may write. */
#define PATH_BYTES 4096

#define IPV4 2
#define IPV4_BYTES 4
#define IPV6 10
#define IPV6_BYTES 16

BOUNDED(char *, getcwd, (char *to, size count, size room), count > room, (to, count))
BOUNDED(size, confstr, (int name, char *to, size count, size room), count > room, (name, to, count))
BOUNDED(int, gethostname, (char *to, size count, size room), count > room, (to, count))
BOUNDED(int, getdomainname, (char *to, size count, size room), count > room, (to, count))
BOUNDED(int, getlogin_r, (char *to, size count, size room), count > room, (to, count))
BOUNDED(int, ttyname_r, (int file, char *to, size count, size room), count > room, (file, to, count))
BOUNDED(int, ptsname_r, (int file, char *to, size count, size room), count > room, (file, to, count))
BOUNDED(char *, realpath, (const char *path, char *to, size room), room < PATH_BYTES, (path, to))
BOUNDED(const char *, inet_ntop, (int family, const void *address, char *to, socket_length count, size room),
        count > room, (family, address, to, count))

/* A negative count is an error that the plain function answers. */
BOUNDED(int, getgroups, (int count, unsigned *groups, size room), count > 0 && (size)count > room / GROUP_BYTES,
        (count, groups))

/* As is a family that it does not know. */
static size address_bytes(int family)
{
    return family == IPV4 ? IPV4_BYTES : family == IPV6 ? IPV6_BYTES : 0;
}

BOUNDED(int, inet_pton, (int family, const char *text, void *to, size room), address_bytes(family) > room,
        (family, text, to))
