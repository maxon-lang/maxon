/* Conversions between 128-bit integers and float or double as clang calls them on x64 Windows: an integer by address,
 * a float or a double in XMM0 both ways. An integer is rounded to the nearest, and to the even one of two as near. A
 * conversion to an integer truncates; a number that it cannot hold gives the integer's end on its side, an unsigned
 * one zero below zero, and a NaN counts by its sign. */

#include "int128.h"

#define DOUBLE_MANTISSA_BITS 52
#define DOUBLE_EXPONENT_BIAS 1023
#define DOUBLE_EXPONENT_MASK 0x7FF
#define FLOAT_MANTISSA_BITS 23
#define FLOAT_EXPONENT_BIAS 127
#define FLOAT_EXPONENT_MASK 0xFF

typedef union {
    double value;
    u64 bits;
} double_bits;

typedef union {
    float value;
    unsigned int bits;
} float_bits;

static u128 shift_right(u128 v, int by)
{
    u128 shifted;

    if (by >= 64) {
        shifted.low = v.high >> (by - 64);
        shifted.high = 0;
    } else {
        shifted.low = __shiftright128(v.low, v.high, (unsigned char)by);
        shifted.high = v.high >> by;
    }

    return shifted;
}

static u128 shift_left(u128 v, int by)
{
    u128 shifted;

    if (by >= 64) {
        shifted.low = 0;
        shifted.high = v.low << (by - 64);
    } else {
        shifted.low = v.low << by;
        shifted.high = __shiftleft128(v.low, v.high, (unsigned char)by);
    }

    return shifted;
}

/* The bits, without the sign, of the number of a format nearest to a magnitude. */
static u64 nearest(u128 value, int mantissa_bits, int exponent_bias)
{
    unsigned long index;
    int top;
    u64 kept;

    if (value.high != 0) {
        _BitScanReverse64(&index, value.high);
        top = 64 + (int)index;
    } else if (value.low != 0) {
        _BitScanReverse64(&index, value.low);
        top = (int)index;
    } else {
        return 0;
    }

    if (top <= mantissa_bits) {
        kept = value.low << (mantissa_bits - top);
    } else {
        int dropped = top - mantissa_bits;
        u128 below, half, one = {1, 0};

        kept = shift_right(value, dropped).low;
        below = subtract(value, shift_left(shift_right(value, dropped), dropped));
        half = shift_left(one, dropped - 1);

        if (below.high > half.high || (below.high == half.high && below.low > half.low)
            || (below.high == half.high && below.low == half.low && (kept & 1)))
            kept += 1;
    }

    /* kept holds the hidden bit, so the exponent goes in one below; a carry out of the mantissa adds one to it, and
     * past the largest exponent gives infinity. */
    return ((u64)(top + exponent_bias - 1) << mantissa_bits) + kept;
}

double __floatuntidf(const u128 *value)
{
    double_bits result;

    result.bits = nearest(*value, DOUBLE_MANTISSA_BITS, DOUBLE_EXPONENT_BIAS);
    return result.value;
}

double __floattidf(const u128 *value)
{
    double_bits result;

    result.bits = nearest(magnitude(*value), DOUBLE_MANTISSA_BITS, DOUBLE_EXPONENT_BIAS);
    result.bits |= (u64)is_negative(*value) << 63;
    return result.value;
}

float __floatuntisf(const u128 *value)
{
    float_bits result;

    result.bits = (unsigned int)nearest(*value, FLOAT_MANTISSA_BITS, FLOAT_EXPONENT_BIAS);
    return result.value;
}

float __floattisf(const u128 *value)
{
    float_bits result;

    result.bits = (unsigned int)nearest(magnitude(*value), FLOAT_MANTISSA_BITS, FLOAT_EXPONENT_BIAS);
    result.bits |= (unsigned int)is_negative(*value) << 31;
    return result.value;
}

/* The whole part of a number of a format, as a magnitude: its exponent is at least 0 and below 128. */
static u128 whole_part(u64 fraction, int exponent, int mantissa_bits)
{
    u128 significand = {0, 0};

    significand.low = fraction | (1ULL << mantissa_bits);
    if (exponent < mantissa_bits) return shift_right(significand, mantissa_bits - exponent);
    return shift_left(significand, exponent - mantissa_bits);
}

static u128 unsigned_of(int negative, int exponent, u64 fraction, int mantissa_bits)
{
    u128 zero = {0, 0};
    u128 all = {~0ULL, ~0ULL};

    if (negative || exponent < 0) return zero;
    if (exponent >= 128) return all;
    return whole_part(fraction, exponent, mantissa_bits);
}

static u128 signed_of(int negative, int exponent, u64 fraction, int mantissa_bits)
{
    u128 zero = {0, 0};
    u128 most_negative = {0, 1ULL << 63};
    u128 most_positive = {~0ULL, ~0ULL >> 1};
    u128 whole;

    if (exponent < 0) return zero;
    if (exponent >= 127) return negative ? most_negative : most_positive;
    whole = whole_part(fraction, exponent, mantissa_bits);
    return negative ? negate(whole) : whole;
}

#define DOUBLE_PARTS(v) \
    double_bits parts; \
    int negative, exponent; \
    u64 fraction; \
    parts.value = (v); \
    negative = (int)(parts.bits >> 63); \
    exponent = (int)((parts.bits >> DOUBLE_MANTISSA_BITS) & DOUBLE_EXPONENT_MASK) - DOUBLE_EXPONENT_BIAS; \
    fraction = parts.bits & ((1ULL << DOUBLE_MANTISSA_BITS) - 1)

#define FLOAT_PARTS(v) \
    float_bits parts; \
    int negative, exponent; \
    u64 fraction; \
    parts.value = (v); \
    negative = (int)(parts.bits >> 31); \
    exponent = (int)((parts.bits >> FLOAT_MANTISSA_BITS) & FLOAT_EXPONENT_MASK) - FLOAT_EXPONENT_BIAS; \
    fraction = parts.bits & ((1U << FLOAT_MANTISSA_BITS) - 1)

__m128i __fixunsdfti(double value)
{
    DOUBLE_PARTS(value);
    return answer(unsigned_of(negative, exponent, fraction, DOUBLE_MANTISSA_BITS));
}

__m128i __fixdfti(double value)
{
    DOUBLE_PARTS(value);
    return answer(signed_of(negative, exponent, fraction, DOUBLE_MANTISSA_BITS));
}

__m128i __fixunssfti(float value)
{
    FLOAT_PARTS(value);
    return answer(unsigned_of(negative, exponent, fraction, FLOAT_MANTISSA_BITS));
}

__m128i __fixsfti(float value)
{
    FLOAT_PARTS(value);
    return answer(signed_of(negative, exponent, fraction, FLOAT_MANTISSA_BITS));
}
