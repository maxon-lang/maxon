// Built with -fpic: on arm64, gcc reaches the words through a table of at most 32 KiB.
#include <stdio.h>
#include <string.h>
#include "by.h"

extern int N(fpic_other);
int N(fpic_own) = 5;

int N(fpic_length)(const char *text) {
    if (fflush(stdout) != 0) return -1;
    return (int)strlen(text) + N(fpic_own) + N(fpic_other);
}
