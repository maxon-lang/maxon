#include "bounded.h"

/* MB_LEN_MAX: the most bytes that a character has in any locale of the two libraries. */
#define CHARACTER_BYTES 16

#define NOT_A_CHARACTER ((size)-1)

BOUNDED(size, mbstowcs, (wide *to, const char *from, size count, size room), count > room, (to, from, count))
BOUNDED(size, wcstombs, (char *to, const wide *from, size count, size room), count > room, (to, from, count))
BOUNDED(size, mbsrtowcs, (wide *to, const char **from, size count, shift_state *state, size room), count > room,
        (to, from, count, state))
BOUNDED(size, wcsrtombs, (char *to, const wide **from, size count, shift_state *state, size room), count > room,
        (to, from, count, state))
BOUNDED(size, mbsnrtowcs, (wide *to, const char **from, size bytes, size count, shift_state *state, size room),
        count > room, (to, from, bytes, count, state))
BOUNDED(size, wcsnrtombs, (char *to, const wide **from, size characters, size count, shift_state *state, size room),
        count > room, (to, from, characters, count, state))

/* How many bytes one character has is known when it is converted. */
SUPPLIED size __wcrtomb_chk(char *to, wide character, shift_state *state, size room)
{
    char bytes[CHARACTER_BYTES];
    size count;

    if (to == 0) return wcrtomb(to, character, state);
    count = wcrtomb(bytes, character, state);
    if (count == NOT_A_CHARACTER) return count;
    if (count > room) __maxon_past_end("wcrtomb");
    memcpy(to, bytes, count);
    return count;
}

SUPPLIED int __wctomb_chk(char *to, wide character, size room)
{
    char bytes[CHARACTER_BYTES];
    int count;

    if (to == 0) return wctomb(to, character);
    count = wctomb(bytes, character);
    if (count < 0) return count;
    if ((size)count > room) __maxon_past_end("wctomb");
    memcpy(to, bytes, (size)count);
    return count;
}
