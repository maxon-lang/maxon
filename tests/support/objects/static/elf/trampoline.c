// GCC's nested function whose address is taken: the object asks for a stack that runs code.
#include <stdlib.h>
#include "by.h"

int N(trampoline_sort)(int reverse) {
    int values[3] = {2, 1, 3};
    int order(const void *a, const void *b) {
        return reverse ? *(const int *)b - *(const int *)a : *(const int *)a - *(const int *)b;
    }
    qsort(values, 3, sizeof values[0], order);
    return values[0] * 100 + values[1] * 10 + values[2];
}
