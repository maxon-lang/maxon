// What the compilers call for 128-bit integers, their conversions, complex numbers and counted bits.
#include "by.h"

typedef unsigned __int128 u128;
typedef __int128 i128;

static u128 wide(unsigned long high, unsigned long low) { return (u128)high << 64 | low; }

unsigned long N(int128_quotient)(unsigned long high, unsigned long low, unsigned long by) { return (unsigned long)(wide(high, low) / by); }
unsigned long N(int128_remainder)(unsigned long high, unsigned long low, unsigned long by) { return (unsigned long)(wide(high, low) % by); }

unsigned long N(int128_both)(unsigned long high, unsigned long low, unsigned long by) {
    u128 value = wide(high, low);
    u128 divisor = wide(0, by);
    return (unsigned long)(value / divisor) * 1000 + (unsigned long)(value % divisor);
}

long N(int128_signed)(long value, long by) { return (long)((i128)value * 1000000007 / by); }
long N(int128_signed_rest)(long value, long by) { return (long)((i128)value * 1000000007 % by); }

long N(int128_signed_both)(long value, long by) {
    i128 wide_value = (i128)value * 1000000007;
    return (long)(wide_value / by) * 1000 + (long)(wide_value % by);
}

double N(int128_to_double)(long high, unsigned long low) { return (double)(i128)wide((unsigned long)high, low); }
double N(int128_unsigned_to_double)(unsigned long high, unsigned long low) { return (double)wide(high, low); }
float N(int128_to_float)(long high, unsigned long low) { return (float)(i128)wide((unsigned long)high, low); }
float N(int128_unsigned_to_float)(unsigned long high, unsigned long low) { return (float)wide(high, low); }
long N(int128_from_double)(double value) { return (long)((i128)value >> 8); }
unsigned long N(int128_unsigned_from_double)(double value) { return (unsigned long)((u128)value >> 8); }
long N(int128_from_float)(float value) { return (long)((i128)value >> 8); }
unsigned long N(int128_unsigned_from_float)(float value) { return (unsigned long)((u128)value >> 8); }

#ifdef __x86_64__
double N(int128_through_long)(long high, unsigned long low) { return (double)(long double)(i128)wide((unsigned long)high, low); }
double N(int128_unsigned_through_long)(unsigned long high, unsigned long low) { return (double)(long double)wide(high, low); }
long N(int128_from_long)(double value) { return (long)((i128)(long double)value >> 8); }
unsigned long N(int128_unsigned_from_long)(double value) { return (unsigned long)((u128)(long double)value >> 8); }

double N(int128_long_product)(double a, double b) {
    _Complex long double x = __builtin_complex((long double)a, (long double)b), y = __builtin_complex((long double)b, (long double)a);
    volatile _Complex long double product = x * y, quotient = x / y;
    return (double)(__imag__ product + __real__ quotient);
}
#endif

double N(int128_complex)(double a, double b) {
    _Complex double x = __builtin_complex(a, b), y = __builtin_complex(b, a);
    volatile _Complex double product = x * y, quotient = x / y;
    return __imag__ product + __real__ quotient;
}

float N(int128_complex_float)(float a, float b) {
    _Complex float x = __builtin_complex(a, b), y = __builtin_complex(b, a);
    volatile _Complex float product = x * y, quotient = x / y;
    return __imag__ product + __real__ quotient;
}

int N(int128_bits)(unsigned long value) { return __builtin_popcountl(value); }
