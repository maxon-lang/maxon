// Built with -std=gnu2x, where glibc names strtol and sscanf __isoc23_strtol and __isoc23_sscanf.
#include <stdio.h>
#include <stdlib.h>
#include "by.h"

long N(fortify_number)(const char *text, int base) { return strtol(text, NULL, base); }
unsigned long N(fortify_unsigned)(const char *text, int base) { return strtoul(text, NULL, base); }

int N(fortify_scan)(const char *text) {
    int number = 0;
    return sscanf(text, "%d", &number) == 1 ? number : -1;
}
