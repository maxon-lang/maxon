// Calls, tables, a jump table, strings, globals of each width, errno, qsort with a callback, names of the system whose address
// stands in data, and calls both ways between this and legacy.c.
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "by.h"
#include "legacy.h"

typedef int __attribute__((vector_size(16))) Quad;

int N(glue_start) = 41;
int N(glue_squares)[8];
static int calls;

static const char *const words[] = {"zero", "one", "two", "three"};

static int add(int x) { return x + 1; }
static int triple(int x) { return x * 3; }
static int negate(int x) { return -x; }
static int (*const operations[])(int) = {add, triple, negate};

static void *const constant_names[] = {(void *)malloc, (void *)&stdout};
void *N(glue_names)[] = {(void *)malloc, (void *)&stdout, (void *)strlen};

static unsigned char byte_cell = 1;
static unsigned short half_cell = 2;
static unsigned int word_cell = 3;
static unsigned long long_cell = 4;
static Quad quad_cell = {5, 6, 7, 8};

__attribute__((visibility("protected"))) int N(glue_protected)(void) { return N(glue_start) + 1; }
__attribute__((visibility("internal"))) int N(glue_internal)(int x) { return x ^ 5; }

int N(glue_table)(int i, int x) { return operations[(unsigned)i % 3](x); }

int N(glue_switch)(int k, int x) {
    calls++;
    switch (k) {
    case 0: return N(glue_table)(0, x);
    case 1: return puts("glue");
    case 2: return x * x;
    case 3: return x << 4;
    case 4: return (int)strlen(words[x & 3]);
    case 5: return x % 7;
    case 6: return abs(x) + calls;
    case 7: return x / 3;
    default: return 0;
    }
}

int N(glue_word_length)(int i) { return (int)strlen(words[(unsigned)i & 3]); }

static int by_value(const void *a, const void *b) { return *(const int *)a - *(const int *)b; }

// The smallest and the greatest of n numbers that qsort put in order, as one number.
int N(glue_sort)(int n) {
    if (n < 1 || n > 100000) return -1;
    int *values = malloc((size_t)n * sizeof *values);
    if (values == NULL) return -2;
    for (int i = 0; i < n; i++) values[i] = n - i;
    qsort(values, (size_t)n, sizeof *values, by_value);
    int answer = values[0] * 1000000 + values[n - 1];
    free(values);
    return answer;
}

// errno after a number past a long, and after one within it.
int N(glue_errno)(const char *text) {
    errno = 0;
    strtol(text, NULL, 10);
    return errno == ERANGE ? 1 : errno;
}

// 1 where the words of both tables are the names' own addresses.
int N(glue_names_are_own)(void) {
    void *(*volatile allocate)(size_t) = malloc;
    size_t (*volatile length)(const char *) = strlen;
    FILE **volatile output = &stdout;
    return constant_names[calls & 0] == (void *)allocate && constant_names[1 + (calls & 0)] == (void *)output
        && N(glue_names)[0] == (void *)allocate && N(glue_names)[1] == (void *)output && N(glue_names)[2] == (void *)length;
}

void N(glue_step)(int by) {
    byte_cell += by;
    half_cell += by;
    word_cell += by;
    long_cell += by;
    quad_cell += by;
}

long N(glue_cells)(void) {
    long sum = byte_cell + half_cell + word_cell + (long)long_cell;
    for (int i = 0; i < 4; i++) sum = sum * 10 + quad_cell[i];
    return sum;
}

static int square(int x) { return x * x; }

// The squares below n through legacy.c, which calls back, and what legacy.c has counted.
int N(glue_through_legacy)(int n) {
    int sum = N(legacy_apply)(n, square);
    return sum * 100 + N(legacy_calls);
}

long N(glue_total_of)(const char *text) { return N(legacy_total)(text) + N(glue_start); }

int N(glue_square_of)(int i) {
    for (int k = 0; k < 8; k++) N(glue_squares)[k] = k * k;
    return N(glue_squares)[(unsigned)i & 7];
}
