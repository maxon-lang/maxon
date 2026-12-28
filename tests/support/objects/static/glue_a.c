// The first member of glue_md.lib and glue_mt.lib, with glue_b.c the second: a common symbol, a constructor that /include:
// keeps, a table of function pointers in constants, a dense switch, qsort with a callback, printf and malloc.
// MSVC 19.52.37032, tools 14.52.37025, in this folder, whose full path stands as <folder>:
//   cl /c /O2 /MD /GS /Brepro /experimental:deterministic /pathmap:<folder>=. /Foglue_md_a.obj glue_a.c
//   cl /c /O2 /MD /GS /Brepro /experimental:deterministic /pathmap:<folder>=. /Foglue_md_b.obj glue_b.c
//   lib /Brepro /OUT:glue_md.lib glue_md_a.obj glue_md_b.obj
// and glue_mt.lib the same with /MT and the names glue_mt.

#include <stdio.h>
#include <stdlib.h>
#include "glue.h"

int glue_initialised = 41;
int glue_zeroed[16];
int glue_stored;
static int constructed;

static void __cdecl construct(void) { constructed = 1; }
#pragma section(".CRT$XCU", read)
__declspec(allocate(".CRT$XCU")) void (__cdecl *glue_construct_entry)(void) = construct;
#pragma comment(linker, "/include:glue_construct_entry")

static int op_add(int x) { return x + 1; }
static int op_mul(int x) { return x * 3; }
static int op_neg(int x) { return -x; }
static int (*const ops[])(int) = { op_add, op_mul, op_neg };

int glue_table(int i, int x) { return ops[i % 3](x); }

int glue_switch(int k, int x) {
    glue_stored = 1;
    switch (k) {
    case 0: return glue_other(x);
    case 1: return puts("one");
    case 2: return x * x;
    case 3: return x << 4;
    case 4: return glue_other(x + 9);
    case 5: return x % 7;
    case 6: return glue_mix(x);
    case 7: return x / 3;
    default: return 0;
    }
}

static int by_value(const void *a, const void *b) { return *(const int *)a - *(const int *)b; }

int glue_sort(int n) {
    int *values = (int *)malloc(n * sizeof *values);
    int i, first;
    for (i = 0; i < n; i++) values[i] = n - i;
    qsort(values, n, sizeof *values, by_value);
    first = values[0] + glue_mix(n) + constructed + glue_initialised + glue_zeroed[n & 15];
    printf("first %d\n", first);
    free(values);
    return first;
}
