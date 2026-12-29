/* What a compiler calls to count bits where the processor's own instruction may be missing, and on arm64 the shifts and
 * the checked product of 128-bit integers. */

#include "supplied.h"

typedef unsigned long u64;
typedef unsigned __int128 u128;
typedef __int128 i128;

#define EVERY_SECOND_BIT 0x5555555555555555UL
#define EVERY_SECOND_PAIR 0x3333333333333333UL
#define EVERY_SECOND_NIBBLE 0x0F0F0F0F0F0F0F0FUL
#define ONE_IN_EACH_BYTE 0x0101010101010101UL
#define TOP_BYTE_SHIFT 56

/* Sums within pairs, nibbles and bytes; the product adds the bytes in the top one. */
static int count_bits(u64 v)
{
    v -= (v >> 1) & EVERY_SECOND_BIT;
    v = (v & EVERY_SECOND_PAIR) + ((v >> 2) & EVERY_SECOND_PAIR);
    v = (v + (v >> 4)) & EVERY_SECOND_NIBBLE;
    return (int)((v * ONE_IN_EACH_BYTE) >> TOP_BYTE_SHIFT);
}

SUPPLIED int __popcountdi2(u64 v)
{
    return count_bits(v);
}

SUPPLIED int __popcountti2(u128 v)
{
    return count_bits((u64)v) + count_bits((u64)(v >> 64));
}

SUPPLIED int __clrsbdi2(long v)
{
    return __builtin_clrsbl(v);
}

#if defined(__aarch64__)

SUPPLIED i128 __ashlti3(i128 v, int by)
{
    return (i128)((u128)v << by);
}

SUPPLIED i128 __ashrti3(i128 v, int by)
{
    return v >> by;
}

SUPPLIED i128 __lshrti3(i128 v, int by)
{
    return (i128)((u128)v >> by);
}

static u128 magnitude(i128 v)
{
    return v < 0 ? -(u128)v : (u128)v;
}

/* The magnitude of a product that fits has at most one factor of more than 64 bits, and may reach 2^127 below zero. */
SUPPLIED i128 __muloti4(i128 a, i128 b, int *overflow)
{
    u128 x = magnitude(a);
    u128 y = magnitude(b);
    int negative = (a < 0) != (b < 0);
    u128 limit = ((u128)1 << 127) - !negative;
    u64 x_high = (u64)(x >> 64);
    u64 y_high = (u64)(y >> 64);
    u128 crossed = x_high != 0 ? (u128)x_high * (u64)y : (u128)y_high * (u64)x;
    u128 low = (u128)(u64)x * (u64)y;

    *overflow = (x_high != 0 && y_high != 0) || (u64)(crossed >> 64) != 0 || (low >> 64) + crossed > limit >> 64
                || x * y > limit;
    return (i128)((u128)a * (u128)b);
}

#endif
