/* strtol and its like as C23 has them: the older function, but that 0b or 0B before a digit of base 2 is read where the
 * base is 0 or 2. All of them have 64 bits here, so those of long, long long and intmax_t are one function. */

#include "c23number.h"

/* The end of a number in base 2 with its prefix, null where the text has none, and the number. */
#define READS_BINARY(name, character, is_space)                                                                       \
    static const character *name(const character *text, int base, number *found)                                      \
    {                                                                                                                 \
        number read = {0, 0, 0};                                                                                      \
                                                                                                                      \
        if (base != 0 && base != 2) return 0;                                                                         \
        while (is_space) text += 1;                                                                                   \
        read.negative = *text == '-';                                                                                 \
        if (*text == '-' || *text == '+') text += 1;                                                                  \
        if (text[0] != '0' || (text[1] != 'b' && text[1] != 'B') || (text[2] != '0' && text[2] != '1')) return 0;     \
                                                                                                                      \
        for (text += 2; *text == '0' || *text == '1'; text += 1) {                                                    \
            add_digit(&read, *text == '1', 2);                                                                        \
        }                                                                                                             \
        *found = read;                                                                                                \
        return text;                                                                                                  \
    }

READS_BINARY(read_binary, char, isspace((unsigned char)*text))
READS_BINARY(read_wide_binary, wide, iswspace((wide_or_end)*text))

/* __isoc23_<plain> and, with a locale, __isoc23_<plain>_l. */
#define INTEGER(answer, plain, character, reader, taken)                                                              \
    SUPPLIED answer __isoc23_##plain(const character *text, character **end, int base)                                \
    {                                                                                                                 \
        number read;                                                                                                  \
        const character *after = reader(text, base, &read);                                                           \
                                                                                                                      \
        if (after == 0) return plain(text, end, base);                                                                \
        if (end != 0) *end = (character *)after;                                                                      \
        return taken(read);                                                                                           \
    }                                                                                                                 \
                                                                                                                      \
    SUPPLIED answer __isoc23_##plain##_l(const character *text, character **end, int base, locale used)               \
    {                                                                                                                 \
        locale before = uselocale(used);                                                                              \
        answer read = __isoc23_##plain(text, end, base);                                                              \
                                                                                                                      \
        uselocale(before);                                                                                            \
        return read;                                                                                                  \
    }

INTEGER(long, strtol, char, read_binary, signed_of)
INTEGER(unsigned long, strtoul, char, read_binary, unsigned_of)
INTEGER(long, wcstol, wide, read_wide_binary, signed_of)
INTEGER(unsigned long, wcstoul, wide, read_wide_binary, unsigned_of)

/* The same functions by their other names. */
#define ALSO(answer, name, plain, character)                                                                          \
    SUPPLIED answer __isoc23_##name(const character *, character **, int) __attribute__((alias("__isoc23_" #plain)));

#define ALSO_WITH_LOCALE(answer, name, plain, character)                                                              \
    SUPPLIED answer __isoc23_##name##_l(const character *, character **, int, locale)                                 \
        __attribute__((alias("__isoc23_" #plain "_l")));

ALSO(long, strtoll, strtol, char)
ALSO(long, strtoimax, strtol, char)
ALSO(unsigned long, strtoull, strtoul, char)
ALSO(unsigned long, strtoumax, strtoul, char)
ALSO(long, wcstoll, wcstol, wide)
ALSO(long, wcstoimax, wcstol, wide)
ALSO(unsigned long, wcstoull, wcstoul, wide)
ALSO(unsigned long, wcstoumax, wcstoul, wide)

ALSO_WITH_LOCALE(long, strtoll, strtol, char)
ALSO_WITH_LOCALE(unsigned long, strtoull, strtoul, char)
ALSO_WITH_LOCALE(long, wcstoll, wcstol, wide)
ALSO_WITH_LOCALE(unsigned long, wcstoull, wcstoul, wide)
