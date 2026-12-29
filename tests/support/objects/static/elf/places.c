// Says of itself what its process may do with it, and when: the pages of its code, its constants, the constants that hold
// addresses of the system's and its data, as /proc/self/maps gives them now and gave them to a constructor, the order in which its
// constructors ran, a longjmp over frames, what is registered for the exit, calls of a function that it is given, what the
// status of a file says, where each place is, what an address holds and whether a page is mapped at all.
#include <setjmp.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>
#include "by.h"

static int one(void) { return 1; }
static int two(void) { return 2; }
static int (*const functions[])(void) = {one, two};
static const int numbers[] = {3, 5, 7, 11, 13, 17};
// Addresses of names that only the system has, which the open of a part writes into its constants.
static void *const outside[] = {(void *)abs, (void *)&stdout};
static int counted = 1;
static volatile char zeros[3 << 12];

static char order[8];
static int ran;

static void ran_as(char name) { order[ran++] = name; }

// The code, a constant, a constant that holds an address, data, and zeros that no file holds.
static const volatile void *place(int what) {
    switch (what) {
    case 0: return (const void *)one;
    case 1: return numbers;
    case 2: return outside;
    case 3: return &counted;
    default: return zeros + 5000;
    }
}

int N(places_zero)(int i) { return zeros[i]; }

// What the process may do with the page of an address, as "r-xp", or "" where nothing is mapped there.
static void rights_at(uintptr_t address, char rights[5]) {
    char line[512];
    FILE *maps = fopen("/proc/self/maps", "r");
    rights[0] = 0;
    if (maps == NULL) return;
    while (fgets(line, sizeof line, maps) != NULL) {
        char *end;
        uintptr_t low = strtoul(line, &end, 16);
        uintptr_t high = strtoul(end + 1, &end, 16);
        if (address >= low && address < high) {
            memcpy(rights, end + 1, 4);
            rights[4] = 0;
            break;
        }
    }
    fclose(maps);
}

const char *N(places_rights)(int what) {
    static char rights[5];
    rights_at((uintptr_t)place(what), rights);
    return rights;
}

static char while_starting[4][5];

const char *N(places_rights_at_start)(int what) { return while_starting[what & 3]; }

__attribute__((constructor)) static void looks(void) {
    int what;
    ran_as('c');
    for (what = 0; what < 4; what++) rights_at((uintptr_t)place(what), while_starting[what]);
}

__attribute__((constructor)) static void later(void) { ran_as('d'); }
__attribute__((constructor(200))) static void second(void) { ran_as('b'); }
__attribute__((constructor(101))) static void first(void) { ran_as('a'); }

const char *N(places_order)(void) { return order; }

void N(places_write)(int what) { *(volatile char *)place(what) = 0; }

int N(places_table)(int i) {
    void *const volatile *names = outside;
    return functions[i & 1]() + numbers[i % 6] + (names[0] == (void *)abs) * 100 + (names[1] == (void *)&stdout) * 1000;
}

int N(places_count)(void) { return counted++; }

static jmp_buf back;

__attribute__((noinline)) static int deeper(int depth) {
    volatile char held[64];
    held[depth & 63] = (char)depth;
    if (depth == 0) longjmp(back, 42);
    return deeper(depth - 1) + held[depth & 63];
}

int N(places_jump)(int depth) {
    int came = setjmp(back);
    return came ? came : deeper(depth);
}

static void says_the_end(void) { puts(TEXT(BY) ": what the library registered runs as its worker closes"); }

int N(places_at_the_close)(void) { return atexit(says_the_end); }

int N(places_sum)(int n, int (*of)(int)) {
    int i, sum = 0;
    for (i = 1; i <= n; i++) sum += of(i);
    return sum;
}

void N(places_sort)(int *values, size_t count, int (*by)(const void *, const void *)) {
    qsort(values, count, sizeof *values, by);
}

// The kinds and sizes that the status of a file, by each of the calls of it, gives the same.
const char *N(places_status)(void) {
    static char said[64];
    struct stat root, self, linked, held;
    FILE *file = fopen("/proc/self/exe", "r");
    if (file == NULL || stat("/", &root) != 0 || stat("/proc/self/exe", &self) != 0 || lstat("/proc/self/exe", &linked) != 0
        || fstat(fileno(file), &held) != 0)
        return "no status";
    snprintf(said, sizeof said, "%d %d %d %d", S_ISDIR(root.st_mode), S_ISREG(self.st_mode), S_ISLNK(linked.st_mode),
             held.st_ino == self.st_ino && held.st_size == self.st_size);
    fclose(file);
    return said;
}

// A name that a shared library has too, which gcc's object alone defines.
#ifndef __clang__
int which_copy(void) { return 100; }
#endif

size_t N(places_address)(int what) { return (size_t)place(what); }

int N(places_byte)(size_t address) { return *(const volatile unsigned char *)address; }

int N(places_mapped)(size_t page) { return msync((void *)page, 1, MS_ASYNC) == 0; }
