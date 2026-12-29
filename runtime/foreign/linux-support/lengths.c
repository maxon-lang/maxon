/* The copies that take the whole room and always end the text: musl has the two of char, glibc has each only since 2.38,
 * and musl has no wmempcpy. */

#include "libc.h"

#define COPY(name, character, length, copy)                                                                           \
    SUPPLIED size name(character *to, const character *from, size room)                                               \
    {                                                                                                                 \
        size wanted = length(from);                                                                                   \
                                                                                                                      \
        if (room != 0) {                                                                                              \
            size copied = wanted < room ? wanted : room - 1;                                                          \
                                                                                                                      \
            copy(to, from, copied);                                                                                   \
            to[copied] = 0;                                                                                           \
        }                                                                                                             \
        return wanted;                                                                                                \
    }

/* A text that fills the room already is left as it is. */
#define ADD(name, character, length_within, length, copy_name)                                                        \
    SUPPLIED size name(character *to, const character *from, size room)                                               \
    {                                                                                                                 \
        size held = length_within(to, room);                                                                          \
                                                                                                                      \
        return held == room ? held + length(from) : held + copy_name(to + held, from, room - held);                   \
    }

COPY(strlcpy, char, strlen, memcpy)
COPY(wcslcpy, wide, wcslen, wmemcpy)
ADD(strlcat, char, strnlen, strlen, strlcpy)
ADD(wcslcat, wide, wcsnlen, wcslen, wcslcpy)

SUPPLIED wide *wmempcpy(wide *to, const wide *from, size count)
{
    return wmemcpy(to, from, count) + count;
}
