#include "bounded.h"

#define POLL_ENTRY_BYTES 8

#define DESCRIPTORS_IN_SET 1024
#define BITS_IN_WORD 64

BOUNDED(long, read, (int file, void *to, size count, size room), count > room, (file, to, count))
BOUNDED(long, pread, (int file, void *to, size count, long offset, size room), count > room, (file, to, count, offset))
SUPPLIED long __pread64_chk(int, void *, size, long, size) __attribute__((alias("__pread_chk")));
BOUNDED(long, readlink, (const char *path, char *to, size count, size room), count > room, (path, to, count))
BOUNDED(long, readlinkat, (int directory, const char *path, char *to, size count, size room), count > room,
        (directory, path, to, count))
BOUNDED(long, recv, (int socket, void *to, size count, size room, int flags), count > room, (socket, to, count, flags))
BOUNDED(long, recvfrom,
        (int socket, void *to, size count, size room, int flags, socket_address *address, socket_length *length),
        count > room, (socket, to, count, flags, address, length))
BOUNDED(int, poll, (poll_entry *entries, size count, int timeout, size room), count > room / POLL_ENTRY_BYTES,
        (entries, count, timeout))
BOUNDED(int, ppoll,
        (poll_entry *entries, size count, const time_span *timeout, const signal_set *mask, size room),
        count > room / POLL_ENTRY_BYTES, (entries, count, timeout, mask))

/* The word of a set of descriptors that holds a descriptor's bit, which FD_SET and its like ask for. */
SUPPLIED long __fdelt_chk(long descriptor)
{
    if (descriptor < 0 || descriptor >= DESCRIPTORS_IN_SET) __maxon_past_end("FD_SET");
    return descriptor / BITS_IN_WORD;
}

SUPPLIED long __fdelt_warn(long) __attribute__((alias("__fdelt_chk")));
