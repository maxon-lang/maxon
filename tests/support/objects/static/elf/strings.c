// A table of texts chosen by a switch, which both compilers write as distances from the table.
#include "by.h"

__attribute__((noinline)) const char *N(strings_colour)(int k) {
    switch (k) {
    case 0: return "red";
    case 1: return "orange";
    case 2: return "yellow";
    case 3: return "green";
    case 4: return "blue";
    case 5: return "indigo";
    case 6: return "violet";
    case 7: return "white";
    default: return "none";
    }
}

int N(strings_sum)(int k) {
    int sum = 0;
    for (const char *at = N(strings_colour)(k); *at != 0; at++) sum += *at;
    return sum;
}
