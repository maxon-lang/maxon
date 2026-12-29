/* Division of 128-bit integers. */

#include "supplied.h"

typedef unsigned long u64;
typedef unsigned __int128 u128;
typedef __int128 i128;

/* divide_wide is the quotient of a 128-bit number by a 64-bit one that is greater than its high half. */
#if defined(__x86_64__)

/* A divisor of zero faults here, as C's division by zero does. */
static u64 divide_wide(u64 high, u64 low, u64 divisor, u64 *remainder)
{
    u64 quotient;

    __asm__("divq %4" : "=a"(quotient), "=d"(*remainder) : "0"(low), "1"(high), "rm"(divisor) : "cc");
    return quotient;
}

#else

#define HALF_BITS 32
#define HALF_MASK 0xFFFFFFFFUL

/* One digit of 32 bits of the quotient of `rest` and the next digit of the dividend by a divisor whose highest bit is
 * set, and the rest that it leaves. Dividing by the divisor's high half gives the digit or up to two more. */
static u64 next_digit(u64 *rest, u64 next, u64 divisor)
{
    u64 high = divisor >> HALF_BITS;
    u64 low = divisor & HALF_MASK;
    u64 digit = *rest / high;
    u64 over = *rest - digit * high;

    while (digit > HALF_MASK || digit * low > ((over << HALF_BITS) | next)) {
        digit -= 1;
        over += high;
        if (over > HALF_MASK) break;
    }

    *rest = ((*rest << HALF_BITS) | next) - digit * divisor;
    return digit;
}

static u64 divide_wide(u64 high, u64 low, u64 divisor, u64 *remainder)
{
    int shift = __builtin_clzl(divisor);
    u128 dividend = (((u128)high << 64) | low) << shift;
    u64 rest = (u64)(dividend >> 64);
    u64 first, second;

    divisor <<= shift;
    first = next_digit(&rest, (u64)dividend >> HALF_BITS, divisor);
    second = next_digit(&rest, (u64)dividend & HALF_MASK, divisor);
    *remainder = rest >> shift;
    return (first << HALF_BITS) | second;
}

#endif

static u128 divide(u128 n, u128 d, u128 *remainder)
{
    u64 high = (u64)(n >> 64);
    u64 divisor_high = (u64)(d >> 64);
    u64 rest;

#if defined(__aarch64__)
    /* As the processor's own division answers. */
    if (d == 0) {
        *remainder = n;
        return 0;
    }
#endif

    if (divisor_high == 0) {
        u64 divisor = (u64)d;
        u64 quotient_high = 0;
        u64 quotient_low;

        if (high >= divisor) quotient_high = divide_wide(0, high, divisor, &high);
        quotient_low = divide_wide(high, (u64)n, divisor, &rest);
        *remainder = rest;
        return ((u128)quotient_high << 64) | quotient_low;
    }

    /* The quotient has 64 bits. Dividing by the divisor's top 64 bits, taken with its highest bit set, gives it or one
     * more; half the dividend keeps that division's quotient within 64 bits. */
    {
        int shift = __builtin_clzl(divisor_high);
        u64 divisor_top = (u64)((d << shift) >> 64);
        u64 quotient = divide_wide(high >> 1, (u64)(n >> 1), divisor_top, &rest) >> (63 - shift);
        u128 left;

        if (quotient != 0) quotient -= 1;
        left = n - quotient * d;
        if (left >= d) {
            quotient += 1;
            left -= d;
        }
        *remainder = left;
        return quotient;
    }
}

static u128 magnitude(i128 v)
{
    return v < 0 ? -(u128)v : (u128)v;
}

/* The quotient truncates toward zero and the remainder has the dividend's sign, as C's do; the most negative number
 * divided by -1 wraps. */
static i128 divide_signed(i128 n, i128 d, i128 *remainder)
{
    u128 rest;
    u128 quotient = divide(magnitude(n), magnitude(d), &rest);

    *remainder = (i128)(n < 0 ? -rest : rest);
    return (i128)((n < 0) != (d < 0) ? -quotient : quotient);
}

SUPPLIED u128 __udivti3(u128 n, u128 d)
{
    u128 rest;

    return divide(n, d, &rest);
}

SUPPLIED u128 __umodti3(u128 n, u128 d)
{
    u128 rest;

    divide(n, d, &rest);
    return rest;
}

SUPPLIED u128 __udivmodti4(u128 n, u128 d, u128 *remainder)
{
    u128 rest;
    u128 quotient = divide(n, d, &rest);

    if (remainder != 0) *remainder = rest;
    return quotient;
}

SUPPLIED i128 __divti3(i128 n, i128 d)
{
    i128 rest;

    return divide_signed(n, d, &rest);
}

SUPPLIED i128 __modti3(i128 n, i128 d)
{
    i128 rest;

    divide_signed(n, d, &rest);
    return rest;
}

SUPPLIED i128 __divmodti4(i128 n, i128 d, i128 *remainder)
{
    i128 rest;
    i128 quotient = divide_signed(n, d, &rest);

    if (remainder != 0) *remainder = rest;
    return quotient;
}
