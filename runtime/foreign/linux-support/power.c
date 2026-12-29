/* A number to the power of an integer, as compilers write pow of a whole exponent with -ffast-math. */

#include "supplied.h"

#define POWER(name, real)                                                                                             \
    SUPPLIED real name(real base, int exponent)                                                                       \
    {                                                                                                                 \
        unsigned left = exponent < 0 ? -(unsigned)exponent : (unsigned)exponent;                                      \
        real power = 1;                                                                                               \
                                                                                                                      \
        for (;;) {                                                                                                    \
            if (left & 1) power *= base;                                                                              \
            left >>= 1;                                                                                               \
            if (left == 0) return exponent < 0 ? 1 / power : power;                                                   \
            base *= base;                                                                                             \
        }                                                                                                             \
    }

POWER(__powisf2, float)
POWER(__powidf2, double)

#if defined(__x86_64__)
POWER(__powixf2, long double)
#endif
