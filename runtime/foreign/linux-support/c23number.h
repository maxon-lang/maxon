/* An integer as it is read: its digits' value, held at the limit when it is greater, and whether that was so. */

#include "libc.h"

#define LONG_LIMIT 0x7FFFFFFFFFFFFFFFUL
#define UNSIGNED_LIMIT (~0UL)

typedef struct {
    unsigned long value;
    int negative;
    int too_great;
} number;

static void add_digit(number *of, unsigned long digit, unsigned long base)
{
    unsigned long value;

    of->too_great |= __builtin_mul_overflow(of->value, base, &value) || __builtin_add_overflow(value, digit, &value);
    of->value = of->too_great ? UNSIGNED_LIMIT : value;
}

static long signed_of(number read)
{
    unsigned long limit = LONG_LIMIT + (unsigned long)read.negative;

    if (read.value > limit) {
        *__errno_location() = ERANGE;
        read.value = limit;
    }
    return (long)(read.negative ? -read.value : read.value);
}

static unsigned long unsigned_of(number read)
{
    if (read.too_great) {
        *__errno_location() = ERANGE;
        return UNSIGNED_LIMIT;
    }
    return read.negative ? -read.value : read.value;
}
