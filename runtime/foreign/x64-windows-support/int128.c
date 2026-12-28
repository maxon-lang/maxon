/* Division of 128-bit integers as clang calls it on x64 Windows: each operand by address, the answer in XMM0. */

#include "int128.h"

static u128 multiply(u128 a, u128 b)
{
    u128 product;

    product.low = _umul128(a.low, b.low, &product.high);
    product.high += a.low * b.high + a.high * b.low;
    return product;
}

static int reaches(u128 a, u128 b)
{
    return a.high > b.high || (a.high == b.high && a.low >= b.low);
}

/* A divisor of zero faults in the processor's own division, as C's division by zero does. */
static u128 quotient_of(u128 n, u128 d)
{
    u128 quotient;
    u64 ignored;

    if (d.high == 0) {
        quotient.high = 0;

        /* The first division keeps the second's quotient within 64 bits, which the processor asks. */
        if (n.high >= d.low) {
            quotient.high = n.high / d.low;
            n.high %= d.low;
        }

        quotient.low = _udiv128(n.high, n.low, d.low, &ignored);
        return quotient;
    }

    /* The quotient has 64 bits. Dividing by the divisor's top 64 bits, taken with its highest bit set, gives it or one
     * more; half the dividend keeps that division's quotient within 64 bits. */
    {
        unsigned long top_bit;
        unsigned char shift;
        u64 divisor_top;
        u64 estimate;

        _BitScanReverse64(&top_bit, d.high);
        shift = (unsigned char)(63 - top_bit);
        divisor_top = __shiftleft128(d.low, d.high, shift);
        estimate = _udiv128(n.high >> 1, __shiftright128(n.low, n.high, 1), divisor_top, &ignored);
        estimate >>= 63 - shift;
        if (estimate != 0) estimate -= 1;

        quotient.low = estimate;
        quotient.high = 0;
        if (reaches(subtract(n, multiply(quotient, d)), d)) quotient.low += 1;
        return quotient;
    }
}

static u128 remainder_of(u128 n, u128 d)
{
    return subtract(n, multiply(quotient_of(n, d), d));
}

__m128i __udivti3(const u128 *n, const u128 *d)
{
    return answer(quotient_of(*n, *d));
}

__m128i __umodti3(const u128 *n, const u128 *d)
{
    return answer(remainder_of(*n, *d));
}

/* The quotient truncates toward zero and the remainder has the dividend's sign, as C's do; the most negative number
 * divided by -1 wraps. */
__m128i __divti3(const u128 *n, const u128 *d)
{
    u128 quotient = quotient_of(magnitude(*n), magnitude(*d));

    return answer(is_negative(*n) != is_negative(*d) ? negate(quotient) : quotient);
}

__m128i __modti3(const u128 *n, const u128 *d)
{
    u128 remainder = remainder_of(magnitude(*n), magnitude(*d));

    return answer(is_negative(*n) ? negate(remainder) : remainder);
}
