/* Conversions between 128-bit integers and float, double and, on x64, long double. An integer is rounded once, as the
 * thread's rounding mode says. A conversion to an integer truncates; a number that it cannot hold gives the integer's end
 * on its side, an unsigned one zero below zero, and a NaN counts by its sign. */

#include "supplied.h"

typedef unsigned long u64;
typedef unsigned __int128 u128;
typedef __int128 i128;

#define TWO_TO_63 0x1p63f
#define TWO_TO_64 0x1p64f
#define TWO_TO_MINUS_64 0x1p-64f

#define SIGNED_MAXIMUM ((i128)(~(u128)0 >> 1))
#define SIGNED_MINIMUM (-SIGNED_MAXIMUM - 1)
#define UNSIGNED_MAXIMUM (~(u128)0)

#define FLOAT_EXPONENT_BIAS 127
#define FLOAT_MANTISSA_BITS 23

/* A number as `top` * 2^`dropped`. */
typedef struct {
    long top;
    int dropped;
} narrowed;

/* A top that has lost bits holds at least 62 of the number's. Whether those lost are zero goes into its lowest one, which
 * no float or double keeps, so that rounding the top is rounding the number. */
static narrowed narrow(long top, u128 v, int dropped)
{
    u128 lost = v & (((u128)1 << dropped) - 1);
    narrowed answer = {top | (lost != 0), dropped};

    return answer;
}

static narrowed narrow_signed(i128 v)
{
    int dropped = v == (long)v ? 0 : 64 - __builtin_clrsbl((long)(v >> 64));

    return narrow((long)(v >> dropped), (u128)v, dropped);
}

static narrowed narrow_unsigned(u128 v)
{
    u64 high = (u64)(v >> 64);
    int dropped = high != 0 ? 65 - __builtin_clzl(high) : (int)((u64)v >> 63);

    return narrow((long)(v >> dropped), v, dropped);
}

static float power_of_two(int exponent)
{
    union {
        unsigned bits;
        float value;
    } parts;

    parts.bits = (unsigned)(FLOAT_EXPONENT_BIAS + exponent) << FLOAT_MANTISSA_BITS;
    return parts.value;
}

#define FROM_INTEGER(name, integer, narrowing, real)                                                                  \
    SUPPLIED real name(integer v)                                                                                     \
    {                                                                                                                 \
        narrowed parts = narrowing(v);                                                                                \
                                                                                                                      \
        return (real)parts.top * power_of_two(parts.dropped);                                                         \
    }

FROM_INTEGER(__floattisf, i128, narrow_signed, float)
FROM_INTEGER(__floattidf, i128, narrow_signed, double)
FROM_INTEGER(__floatuntisf, u128, narrow_unsigned, float)
FROM_INTEGER(__floatuntidf, u128, narrow_unsigned, double)

/* Every step on the way to an integer is exact but the last, which truncates. */
#define TO_INTEGER(real, suffix)                                                                                      \
    static u128 whole_##suffix(real size)                                                                             \
    {                                                                                                                 \
        u64 high;                                                                                                     \
                                                                                                                      \
        if (size < TWO_TO_64) return (u64)size;                                                                       \
        high = (u64)(size * TWO_TO_MINUS_64);                                                                         \
        return ((u128)high << 64) | (u64)(size - (real)high * TWO_TO_64);                                             \
    }                                                                                                                 \
                                                                                                                      \
    SUPPLIED i128 __fix##suffix##ti(real v)                                                                           \
    {                                                                                                                 \
        int negative = __builtin_signbit(v);                                                                          \
        real size = negative ? -v : v;                                                                                \
                                                                                                                      \
        if (!(size * TWO_TO_MINUS_64 < TWO_TO_63)) return negative ? SIGNED_MINIMUM : SIGNED_MAXIMUM;                 \
        return negative ? -(i128)whole_##suffix(size) : (i128)whole_##suffix(size);                                   \
    }                                                                                                                 \
                                                                                                                      \
    SUPPLIED u128 __fixuns##suffix##ti(real v)                                                                        \
    {                                                                                                                 \
        if (__builtin_signbit(v)) return 0;                                                                           \
        if (!(v * TWO_TO_MINUS_64 < TWO_TO_64)) return UNSIGNED_MAXIMUM;                                              \
        return whole_##suffix(v);                                                                                     \
    }

TO_INTEGER(float, sf)
TO_INTEGER(double, df)

#if defined(__x86_64__)

TO_INTEGER(long double, xf)

/* Each half is exact in a long double, and their sum is rounded once. */
SUPPLIED long double __floattixf(i128 v)
{
    return (long double)(long)(v >> 64) * TWO_TO_64 + (long double)(u64)v;
}

SUPPLIED long double __floatuntixf(u128 v)
{
    return (long double)(u64)(v >> 64) * TWO_TO_64 + (long double)(u64)v;
}

#endif
