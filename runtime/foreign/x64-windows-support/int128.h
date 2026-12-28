/* A 128-bit integer as two words, as clang passes the address of one. */

#include <immintrin.h>
#include <intrin.h>

typedef unsigned __int64 u64;

typedef struct {
    u64 low;
    u64 high;
} u128;

static __inline u128 subtract(u128 a, u128 b)
{
    u128 difference;

    difference.low = a.low - b.low;
    difference.high = a.high - b.high - (a.low < b.low);
    return difference;
}

static __inline u128 negate(u128 a)
{
    u128 zero = {0, 0};

    return subtract(zero, a);
}

static __inline int is_negative(u128 a)
{
    return (a.high >> 63) != 0;
}

static __inline u128 magnitude(u128 a)
{
    return is_negative(a) ? negate(a) : a;
}

/* How clang takes a 128-bit answer: in XMM0. */
static __inline __m128i answer(u128 value)
{
    return _mm_set_epi64x((__int64)value.high, (__int64)value.low);
}
