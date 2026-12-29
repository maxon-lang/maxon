// The second member of glue.a, which the first calls and which calls it back.
#include <ctype.h>
#include <stdlib.h>
#include <string.h>

int glue_table(int i, int x);

int glue_applied;

int glue_apply(int n, int (*function)(int)) {
    int sum = 0;
    glue_applied++;
    for (int i = 0; i < n; i++) sum += function(i);
    return sum;
}

long glue_total(const char *text) {
    long total = 0;
    char *end;
    for (;;) {
        long one = strtol(text, &end, 10);
        if (end == text) return total;
        total += one;
        text = end;
    }
}

int glue_upper(int letter) { return toupper((unsigned char)letter); }

int glue_back(int i, int x) { return glue_table(i, x) * 2; }
