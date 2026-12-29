// Calls, tables, a jump table, strings, globals of each width, constants of 4, 8 and 16 bytes, errno, qsort with a callback
// and names of the system whose address stands in data.
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef int __attribute__((vector_size(16))) Quad;

int glue_start = 41;
int glue_squares[8];
int glue_large[0x4000];
static int calls;

static const char *const words[] = {"zero", "one", "two", "three"};

static int add(int x) { return x + 1; }
static int triple(int x) { return x * 3; }
static int negate(int x) { return -x; }
static int (*const operations[])(int) = {add, triple, negate};

static void *const constant_names[] = {(void *)malloc, (void *)&stdout};
void *glue_names[] = {(void *)malloc, (void *)&stdout, (void *)strlen};
char *glue_past = (char *)glue_squares + 100000000;
char *glue_before = (char *)&glue_start - 8;

static unsigned char byte_cell = 1;
static unsigned short half_cell = 2;
static unsigned int word_cell = 3;
static unsigned long long_cell = 4;
static Quad quad_cell = {5, 6, 7, 8};

int glue_table(int i, int x) { return operations[(unsigned)i % 3](x); }

int glue_switch(int k, int x) {
    calls++;
    switch (k) {
    case 0: return glue_table(0, x);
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

int glue_word_length(int i) { return (int)strlen(words[(unsigned)i & 3]); }

static int by_value(const void *a, const void *b) { return *(const int *)a - *(const int *)b; }

// The smallest and the greatest of n numbers that qsort put in order, as one number.
int glue_sort(int n) {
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
int glue_errno(const char *text) {
    errno = 0;
    strtol(text, NULL, 10);
    return errno == ERANGE ? 1 : errno;
}

// 1 where the words of both tables are the names' own addresses.
int glue_names_are_own(void) {
    void *(*volatile allocate)(size_t) = malloc;
    size_t (*volatile length)(const char *) = strlen;
    FILE **volatile output = &stdout;
    return constant_names[calls & 0] == (void *)allocate && constant_names[1 + (calls & 0)] == (void *)output
        && glue_names[0] == (void *)allocate && glue_names[1] == (void *)output && glue_names[2] == (void *)length;
}

void glue_step(int by) {
    byte_cell += by;
    half_cell += by;
    word_cell += by;
    long_cell += by;
    quad_cell += by;
}

long glue_cells(void) {
    long sum = byte_cell + half_cell + word_cell + (long)long_cell;
    for (int i = 0; i < 4; i++) sum = sum * 10 + quad_cell[i];
    return sum;
}

// An element far past the start, whose offset is the addend of the pair that reaches it.
int glue_far(int value) {
    glue_large[0x3000] += value;
    return glue_large[0x3000];
}

double glue_scale(double x) { return x * 3.14159265358979 + 1e300; }
float glue_scale_float(float x) { return x * 3.14159f; }

int glue_square_of(int i) {
    for (int k = 0; k < 8; k++) glue_squares[k] = k * k;
    return glue_squares[(unsigned)i & 7];
}

static int square(int x) { return x * x; }

int glue_apply(int n, int (*function)(int));

// The squares below n through a member of its own, which calls back.
int glue_through_more(int n) { return glue_apply(n, square) * 100 + glue_start; }

void glue_copy(char *to, const char *from, size_t room) {
    char buffer[64];
    strncpy(buffer, from, sizeof buffer - 1);
    buffer[sizeof buffer - 1] = 0;
    snprintf(to, room, "%s:%zu", buffer, strlen(buffer));
}

unsigned long glue_wide_quotient(unsigned long high, unsigned long low, unsigned long by) {
    unsigned __int128 value = (unsigned __int128)high << 64 | low;
    return (unsigned long)(value / by);
}
