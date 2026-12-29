/* The product and the quotient of two _Complex numbers, of float, double and, on x64, long double, as gcc and clang call
 * them: the four parts are arguments. C asks more of them than the formulas give: a product or a quotient that is
 * infinite is not lost to NaN + NaN i, and neither is a zero from a finite number over an infinite one. A compiler calls
 * the product only when its own formula gives two NaNs; the quotient always. */

#include "supplied.h"

/* A product must be rounded before it is added, or an overflow is not seen. */
#pragma STDC FP_CONTRACT OFF

extern double logb(double value);
extern double scalbn(double value, int exponent);

#define INFINITE __builtin_inff()

#define is_nan(value) __builtin_isnan(value)
#define is_infinite(value) __builtin_isinf(value)
#define is_finite(value) __builtin_isfinite(value)

#define COMPLEX(real, suffix)                                                                                         \
    static _Complex real complex_##suffix(real re, real im)                                                           \
    {                                                                                                                 \
        _Complex real value;                                                                                          \
                                                                                                                      \
        __real__ value = re;                                                                                          \
        __imag__ value = im;                                                                                          \
        return value;                                                                                                 \
    }                                                                                                                 \
                                                                                                                      \
    static real with_sign_##suffix(real size, real sign)                                                              \
    {                                                                                                                 \
        return __builtin_signbit(sign) ? -size : size;                                                                \
    }                                                                                                                 \
                                                                                                                      \
    /* An infinity as a direction: 1 for an infinite part and 0 for a finite one, each with its sign. */              \
    static real toward_##suffix(real part)                                                                            \
    {                                                                                                                 \
        return with_sign_##suffix(is_infinite(part) ? 1 : 0, part);                                                   \
    }                                                                                                                 \
                                                                                                                      \
    static real zero_for_nan_##suffix(real part)                                                                      \
    {                                                                                                                 \
        return is_nan(part) ? with_sign_##suffix(0, part) : part;                                                     \
    }

#define PRODUCT(name, real, suffix)                                                                                   \
    SUPPLIED _Complex real name(real a, real b, real c, real d)                                                       \
    {                                                                                                                 \
        real ac = a * c;                                                                                              \
        real bd = b * d;                                                                                              \
        real ad = a * d;                                                                                              \
        real bc = b * c;                                                                                              \
        real re = ac - bd;                                                                                            \
        real im = ad + bc;                                                                                            \
        int again = 0;                                                                                                \
                                                                                                                      \
        if (!is_nan(re) || !is_nan(im)) return complex_##suffix(re, im);                                              \
                                                                                                                      \
        if (is_infinite(a) || is_infinite(b)) {                                                                       \
            a = toward_##suffix(a);                                                                                   \
            b = toward_##suffix(b);                                                                                   \
            c = zero_for_nan_##suffix(c);                                                                             \
            d = zero_for_nan_##suffix(d);                                                                             \
            again = 1;                                                                                                \
        }                                                                                                             \
        if (is_infinite(c) || is_infinite(d)) {                                                                       \
            c = toward_##suffix(c);                                                                                   \
            d = toward_##suffix(d);                                                                                   \
            a = zero_for_nan_##suffix(a);                                                                             \
            b = zero_for_nan_##suffix(b);                                                                             \
            again = 1;                                                                                                \
        }                                                                                                             \
        /* Finite parts whose products overflow. */                                                                   \
        if (!again && (is_infinite(ac) || is_infinite(bd) || is_infinite(ad) || is_infinite(bc))) {                   \
            a = zero_for_nan_##suffix(a);                                                                             \
            b = zero_for_nan_##suffix(b);                                                                             \
            c = zero_for_nan_##suffix(c);                                                                             \
            d = zero_for_nan_##suffix(d);                                                                             \
            again = 1;                                                                                                \
        }                                                                                                             \
        if (!again) return complex_##suffix(re, im);                                                                  \
        return complex_##suffix(INFINITE * (a * c - b * d), INFINITE * (a * d + b * c));                              \
    }

/* The quotient by the formula, divided once more by 2^`scale`: the power of two that the divisor was divided by, less the
 * one that the dividend was. */
#define FORMULA(real, suffix, scaled)                                                                                 \
    static _Complex real quotient_##suffix(real a, real b, real c, real d, int scale)                                 \
    {                                                                                                                 \
        real denominator = c * c + d * d;                                                                             \
        real re = scaled((a * c + b * d) / denominator, -scale);                                                      \
        real im = scaled((b * c - a * d) / denominator, -scale);                                                      \
                                                                                                                      \
        if (!is_nan(re) || !is_nan(im)) return complex_##suffix(re, im);                                              \
                                                                                                                      \
        if (denominator == 0 && (!is_nan(a) || !is_nan(b))) {                                                         \
            /* Over zero. */                                                                                          \
            re = with_sign_##suffix(INFINITE, c) * a;                                                                 \
            im = with_sign_##suffix(INFINITE, c) * b;                                                                 \
        } else if ((is_infinite(a) || is_infinite(b)) && is_finite(c) && is_finite(d)) {                              \
            a = toward_##suffix(a);                                                                                   \
            b = toward_##suffix(b);                                                                                   \
            re = INFINITE * (a * c + b * d);                                                                          \
            im = INFINITE * (b * c - a * d);                                                                          \
        } else if ((is_infinite(c) || is_infinite(d)) && is_finite(a) && is_finite(b)) {                              \
            c = toward_##suffix(c);                                                                                   \
            d = toward_##suffix(d);                                                                                   \
            re = 0 * (a * c + b * d);                                                                                 \
            im = 0 * (b * c - a * d);                                                                                 \
        }                                                                                                             \
        return complex_##suffix(re, im);                                                                              \
    }                                                                                                                 \
                                                                                                                      \
    /* The larger of the magnitudes of two parts, past a NaN among them. */                                           \
    static real larger_##suffix(real x, real y)                                                                       \
    {                                                                                                                 \
        x = with_sign_##suffix(x, x);                                                                                 \
        y = with_sign_##suffix(y, y);                                                                                 \
        return x > y || is_nan(y) ? x : y;                                                                            \
    }

/* A part of the divisor near the ends of the format's range would overflow or vanish when squared, so both are first
 * brought near 1 by the larger one's exponent. A dividend from `high` on or below `low`, multiplied by such a divisor,
 * would overflow or lose bits, so it is moved inward by a fixed power of two. */
#define QUOTIENT(name, real, suffix, exponent_of, scaled, high, high_move, low, low_move)                             \
    SUPPLIED _Complex real name(real a, real b, real c, real d)                                                       \
    {                                                                                                                 \
        real exponent = exponent_of(larger_##suffix(c, d));                                                           \
        real dividend = larger_##suffix(a, b);                                                                        \
        int scale = is_finite(exponent) ? (int)exponent : 0;                                                          \
        int moved = dividend >= high ? high_move : dividend < low ? low_move : 0;                                     \
                                                                                                                      \
        return quotient_##suffix(scaled(a, -moved), scaled(b, -moved), scaled(c, -scale), scaled(d, -scale),          \
                                 scale - moved);                                                                      \
    }

COMPLEX(float, f)
COMPLEX(double, d)

/* macOS's libSystem has the products, so there the quotients alone are supplied. */
#if !defined(__APPLE__)
PRODUCT(__mulsc3, float, f)
PRODUCT(__muldc3, double, d)
#endif

FORMULA(double, d, scalbn)
QUOTIENT(__divdc3, double, d, logb, scalbn, 0x1p1021, 3, 0x1p-968, -64)

/* Double holds the square of every float, so no part is scaled. */
SUPPLIED _Complex float __divsc3(float a, float b, float c, float d)
{
    return (_Complex float)quotient_d(a, b, c, d, 0);
}

#if defined(__x86_64__)

extern long double logbl(long double value);
extern long double scalbnl(long double value, int exponent);

COMPLEX(long double, l)
PRODUCT(__mulxc3, long double, l)
FORMULA(long double, l, scalbnl)
QUOTIENT(__divxc3, long double, l, logbl, scalbnl, 0x1p16381L, 3, 0x1p-16317L, -72)

#endif
