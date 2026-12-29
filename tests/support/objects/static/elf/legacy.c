// A small library of numbers and texts that glue.c calls, and that calls glue.c.
#include <ctype.h>
#include <stdlib.h>
#include <string.h>
#include "by.h"
#include "legacy.h"

int N(legacy_calls);

int N(legacy_apply)(int n, int (*function)(int)) {
    int sum = 0;
    N(legacy_calls)++;
    for (int i = 0; i < n; i++) sum += function(i);
    return sum;
}

long N(legacy_total)(const char *text) {
    long total = 0;
    char *end;
    for (;;) {
        long one = strtol(text, &end, 10);
        if (end == text) return total;
        total += one;
        text = end;
    }
}

int N(legacy_words)(const char *text) {
    char *copy = strdup(text);
    if (copy == NULL) return -1;
    int count = 0;
    for (char *word = strtok(copy, " \t\n"); word != NULL; word = strtok(NULL, " \t\n")) count++;
    free(copy);
    return count;
}

int N(legacy_upper)(int letter) { return toupper((unsigned char)letter); }

int N(legacy_through_glue)(int i, int x) { return N(glue_table)(i, x) * 2; }
