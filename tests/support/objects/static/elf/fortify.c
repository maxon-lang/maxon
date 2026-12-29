// Built with -D_FORTIFY_SOURCE=3: the headers of glibc turn these into checked functions.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "by.h"

int N(fortify_join)(const char *left, const char *right) {
    char joined[64];
    strcpy(joined, left);
    strcat(joined, right);
    return (int)strlen(joined);
}

int N(fortify_format)(int number, const char *name) {
    char first[32], second[16];
    int length = sprintf(first, "%d", number);
    length = length * 100 + snprintf(second, sizeof second, "%.8s!", name);
    return length * 100 + (int)strlen(first) + (int)strlen(second);
}

int N(fortify_copy)(const char *text, int count) {
    char copy[32];
    memcpy(copy, text, (size_t)count);
    memmove(copy + 1, copy, (size_t)count);
    memset(copy + count + 1, 0, sizeof copy - (size_t)count - 1);
    return (int)strlen(copy);
}

int N(fortify_bounded)(const char *text, int count) {
    char copy[16] = {0}, rest[16];
    strncpy(copy, text, (size_t)count);
    stpcpy(rest, "ab");
    strncat(rest, copy, (size_t)count);
    return (int)strlen(rest) * 100 + (int)strlen(copy);
}

// Writes past 8 bytes where the number has 8 digits or more, which the checked function sees.
int N(fortify_small)(int number) {
    char small[8];
    sprintf(small, "%d", number);
    return (int)strlen(small);
}

int N(fortify_print)(const char *name) { return printf("fortified %s\n", name) + fprintf(stderr, "%s", ""); }
