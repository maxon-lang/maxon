#include "bounded.h"

#define BLOCKS_PAST (each != 0 && count > room / each)

BOUNDED(size, fread, (void *to, size room, size each, size count, stream *from), BLOCKS_PAST, (to, each, count, from))
BOUNDED(size, fread_unlocked, (void *to, size room, size each, size count, stream *from), BLOCKS_PAST,
        (to, each, count, from))

/* Reads a line of less than `most` characters into a buffer that has room for fewer, which is no fault while the line
 * is short. The line's end is in it where `keeps_end` says so, and the answer is null where nothing was read. */
#define LINE(name, character, or_end, take)                                                                           \
    static character *name(const char *function, character *to, size room, size most, int keeps_end, stream *from)    \
    {                                                                                                                 \
        size held = 0;                                                                                                \
        int failed_before = ferror(from);                                                                             \
        or_end next = 0;                                                                                              \
                                                                                                                      \
        flockfile(from);                                                                                              \
        while (held + 1 < most && next != '\n') {                                                                     \
            next = take(from);                                                                                        \
            if (next == (or_end)END_OF_FILE) break;                                                                   \
            if (next == '\n' && !keeps_end) break;                                                                    \
            if (held + 1 >= room) __maxon_past_end(function);                                                         \
            to[held] = (character)next;                                                                               \
            held += 1;                                                                                                \
        }                                                                                                             \
        funlockfile(from);                                                                                            \
                                                                                                                      \
        if (next == (or_end)END_OF_FILE && (held == 0 || (ferror(from) && !failed_before))) return 0;                 \
        if (room == 0) __maxon_past_end(function);                                                                    \
        to[held] = 0;                                                                                                 \
        return to;                                                                                                    \
    }

LINE(line, char, int, getc)
LINE(wide_line, wide, wide_or_end, getwc)

/* __<name>_chk is the plain function where its count is within the room, and otherwise reads the line itself. */
#define READS_LINE(name, character, longer)                                                                           \
    SUPPLIED character *__##name##_chk(character *to, size room, int count, stream *from)                             \
    {                                                                                                                 \
        if (count <= 0 || (size)count <= room) return name(to, count, from);                                          \
        return longer(#name, to, room, (size)count, 1, from);                                                         \
    }

READS_LINE(fgets, char, line)
READS_LINE(fgets_unlocked, char, line)
READS_LINE(fgetws, wide, wide_line)
READS_LINE(fgetws_unlocked, wide, wide_line)

SUPPLIED char *__gets_chk(char *to, size room)
{
    return line("gets", to, room, (size)-1, 0, stdin);
}
