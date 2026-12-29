// Built for arm64 with -mcmodel=tiny: instructions that reach 1 MiB.
#include <stdlib.h>
#include <string.h>
#include "by.h"

int N(tiny_value) = 9;
static const long numbers[4] = {10, 20, 30, 40};
static long own = 1;
static const int others[] = {7, 8, 9, 10};

long N(tiny_pick)(int i) {
    own += i;
    return numbers[i & 3] + own + N(tiny_value);
}

int N(tiny_length)(const char *text) { return (int)strlen(text) + others[atoi(text) & 3]; }

void *N(tiny_address)(void) { return (void *)strlen; }
