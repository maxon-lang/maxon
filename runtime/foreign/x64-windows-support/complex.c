/* The product and the quotient of two _Complex numbers, of double and of float, as clang calls them on x64 Windows:
 * the four parts are arguments, the answer of double is returned through a hidden pointer and that of float in RAX.
 * C asks more of them than the formulas give: a product or a quotient that is infinite is not lost to NaN + NaN i,
 * and neither is a zero from a finite number over an infinite one. clang calls the product only when its own formula
 * gives two NaNs; the quotient always. */

/* A product must be rounded before it is added, or an overflow is not seen. */
#pragma fp_contract(off)

typedef unsigned __int64 u64;

#define DOUBLE_SIGN (1ULL << 63)
#define DOUBLE_INFINITY_BITS 0x7FF0000000000000ULL

/* 2^1021 and 2^-968, and how far a dividend at or past them is moved. */
#define DIVIDEND_HIGH_BITS 0x7FC0000000000000ULL
#define DIVIDEND_LOW_BITS 0x0370000000000000ULL
#define DIVIDEND_HIGH_MOVE 3
#define DIVIDEND_LOW_MOVE (-64)

typedef struct {
    double re;
    double im;
} complex_double;

typedef struct {
    float re;
    float im;
} complex_float;

typedef union {
    double value;
    u64 bits;
} double_bits;

__declspec(dllimport) double __cdecl logb(double value);
__declspec(dllimport) double __cdecl scalbn(double value, int exponent);

static __inline int is_nan(double value)
{
    return value != value;
}

static __inline u64 bits_of(double value)
{
    double_bits parts;

    parts.value = value;
    return parts.bits;
}

static __inline double number_of(u64 bits)
{
    double_bits parts;

    parts.bits = bits;
    return parts.value;
}

static __inline int is_infinite(double value)
{
    return (bits_of(value) & ~DOUBLE_SIGN) == DOUBLE_INFINITY_BITS;
}

static __inline int is_finite(double value)
{
    return (bits_of(value) & ~DOUBLE_SIGN) < DOUBLE_INFINITY_BITS;
}

static __inline double with_sign_of(double value, double sign)
{
    return number_of((bits_of(value) & ~DOUBLE_SIGN) | (bits_of(sign) & DOUBLE_SIGN));
}

static __inline double absolute(double value)
{
    return number_of(bits_of(value) & ~DOUBLE_SIGN);
}

/* An infinity as a direction: 1 for an infinite part and 0 for a finite one, each with its sign. */
static __inline double toward(double part)
{
    return with_sign_of(is_infinite(part) ? 1.0 : 0.0, part);
}

static __inline double zero_for_nan(double part)
{
    return is_nan(part) ? with_sign_of(0.0, part) : part;
}

#define PRODUCT(name, real, answer_type)                                                                             \
    answer_type name(real a, real b, real c, real d)                                                                 \
    {                                                                                                                \
        real ac = a * c, bd = b * d, ad = a * d, bc = b * c;                                                         \
        real infinity = (real)number_of(DOUBLE_INFINITY_BITS);                                                       \
        answer_type product;                                                                                         \
        int again = 0;                                                                                               \
                                                                                                                     \
        product.re = ac - bd;                                                                                        \
        product.im = ad + bc;                                                                                        \
        if (!is_nan(product.re) || !is_nan(product.im)) return product;                                              \
                                                                                                                     \
        if (is_infinite(a) || is_infinite(b)) {                                                                      \
            a = (real)toward(a);                                                                                     \
            b = (real)toward(b);                                                                                     \
            c = (real)zero_for_nan(c);                                                                               \
            d = (real)zero_for_nan(d);                                                                               \
            again = 1;                                                                                               \
        }                                                                                                            \
        if (is_infinite(c) || is_infinite(d)) {                                                                      \
            c = (real)toward(c);                                                                                     \
            d = (real)toward(d);                                                                                     \
            a = (real)zero_for_nan(a);                                                                               \
            b = (real)zero_for_nan(b);                                                                               \
            again = 1;                                                                                               \
        }                                                                                                            \
        /* Finite parts whose products overflow. */                                                                  \
        if (!again && (is_infinite(ac) || is_infinite(bd) || is_infinite(ad) || is_infinite(bc))) {                  \
            a = (real)zero_for_nan(a);                                                                               \
            b = (real)zero_for_nan(b);                                                                               \
            c = (real)zero_for_nan(c);                                                                               \
            d = (real)zero_for_nan(d);                                                                               \
            again = 1;                                                                                               \
        }                                                                                                            \
        if (again) {                                                                                                 \
            product.re = infinity * (a * c - b * d);                                                                 \
            product.im = infinity * (a * d + b * c);                                                                 \
        }                                                                                                            \
        return product;                                                                                              \
    }

PRODUCT(__muldc3, double, complex_double)
PRODUCT(__mulsc3, float, complex_float)

/* The quotient in double, divided once more by 2^`scale`: the power of two that the divisor was divided by, less the
 * one that the dividend was. */
static complex_double quotient(double a, double b, double c, double d, int scale)
{
    double infinity = number_of(DOUBLE_INFINITY_BITS);
    double denominator = c * c + d * d;
    complex_double result;

    result.re = scalbn((a * c + b * d) / denominator, -scale);
    result.im = scalbn((b * c - a * d) / denominator, -scale);
    if (!is_nan(result.re) || !is_nan(result.im)) return result;

    if (denominator == 0.0 && (!is_nan(a) || !is_nan(b))) {
        /* Over zero. */
        result.re = with_sign_of(infinity, c) * a;
        result.im = with_sign_of(infinity, c) * b;
    } else if ((is_infinite(a) || is_infinite(b)) && is_finite(c) && is_finite(d)) {
        /* An infinite number over a finite one. */
        a = toward(a);
        b = toward(b);
        result.re = infinity * (a * c + b * d);
        result.im = infinity * (b * c - a * d);
    } else if ((is_infinite(c) || is_infinite(d)) && is_finite(a) && is_finite(b)) {
        /* A finite number over an infinite one. */
        c = toward(c);
        d = toward(d);
        result.re = 0.0 * (a * c + b * d);
        result.im = 0.0 * (b * c - a * d);
    }
    return result;
}

/* The larger of the magnitudes of two parts, past a NaN among them. */
static __inline double larger(double x, double y)
{
    return absolute(x) > absolute(y) || is_nan(y) ? absolute(x) : absolute(y);
}

/* A part of the divisor near the ends of double's range would overflow or vanish when squared, so both are first
 * brought near 1 by the larger one's exponent. A dividend at those ends, multiplied by such a divisor, would overflow
 * or lose bits, so it is moved inward by a fixed power of two. */
complex_double __divdc3(double a, double b, double c, double d)
{
    double exponent = logb(larger(c, d));
    double dividend = larger(a, b);
    int scale = 0;
    int moved = 0;

    if (is_finite(exponent)) {
        scale = (int)exponent;
        c = scalbn(c, -scale);
        d = scalbn(d, -scale);
    }

    if (dividend >= number_of(DIVIDEND_HIGH_BITS))
        moved = DIVIDEND_HIGH_MOVE;
    else if (dividend < number_of(DIVIDEND_LOW_BITS))
        moved = DIVIDEND_LOW_MOVE;

    return quotient(scalbn(a, -moved), scalbn(b, -moved), c, d, scale - moved);
}

/* Double holds the square of every float, so no part is scaled. */
complex_float __divsc3(float a, float b, float c, float d)
{
    complex_double wide = quotient(a, b, c, d, 0);
    complex_float result;

    result.re = (float)wide.re;
    result.im = (float)wide.im;
    return result;
}
