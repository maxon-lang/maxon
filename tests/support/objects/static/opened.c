// The member of opened.lib, which says of itself what its process may do with it, and when: the protection of its code, its
// constants and its data, as VirtualQuery gives it now and gave it to an initializer, the order in which its initializers
// ran, where in the image each stands, a longjmp over frames, what is registered for the exit, and calls of a function that it is given.
// MSVC 19.52.37032, tools 14.52.37032, in this folder, whose full path stands as <folder>:
//   cl /c /O2 /MD /GS /Brepro /experimental:deterministic /pathmap:<folder>=. opened.c
//   lib /Brepro /OUT:opened.lib opened.obj

#include <setjmp.h>
#include <stdio.h>
#include <stdlib.h>

// MEMORY_BASIC_INFORMATION.
typedef struct {
    void *base;
    void *allocation;
    unsigned long first;
    size_t bytes;
    unsigned long state;
    unsigned long now;
    unsigned long kind;
} region;

__declspec(dllimport) size_t __stdcall VirtualQuery(const void *address, region *found, size_t bytes);

static int one(void) { return 1; }
static int two(void) { return 2; }
static int (*const functions[])(void) = { one, two };
static const int numbers[] = { 3, 5, 7, 11, 13, 17 };
static int counted = 1;
static volatile char zeros[3 << 12];

extern const char __ImageBase;

static char order[8];
static int ran;

static void ran_as(char name) { order[ran++] = name; }

// The code, a constant, a constant that holds an address, data, and zeros that no file holds.
static const volatile void *place(int what) {
    switch (what) {
    case 0: return (const void *)one;
    case 1: return numbers;
    case 2: return functions;
    case 3: return &counted;
    default: return zeros + 5000;
    }
}

// Where a place is from the start of the image.
int opened_place(int what) { return (int)((const volatile char *)place(what) - &__ImageBase); }

int opened_zero(int i) { return zeros[i]; }

int opened_protection(int what) {
    region found;
    VirtualQuery((const void *)place(what), &found, sizeof found);
    return found.now;
}

static int while_starting[4];

int opened_protection_at_start(int what) { return while_starting[what & 3]; }

static void __cdecl later(void) { ran_as('d'); }

static void __cdecl looks(void) {
    int what;
    ran_as('c');
    for (what = 0; what < 4; what++) while_starting[what] = opened_protection(what);
}

static void __cdecl first(void) { ran_as('b'); }

static int __cdecl gives_status(void) { ran_as('a'); return 0; }

// The initializers stand here in another order than the one in which their sections run.
#pragma section(".CRT$XCV", read)
#pragma section(".CRT$XCU", read)
#pragma section(".CRT$XCB", read)
#pragma section(".CRT$XIU", read)
__declspec(allocate(".CRT$XCV")) void (__cdecl *opened_later)(void) = later;
__declspec(allocate(".CRT$XCU")) void (__cdecl *opened_looks)(void) = looks;
__declspec(allocate(".CRT$XCB")) void (__cdecl *opened_first)(void) = first;
__declspec(allocate(".CRT$XIU")) int (__cdecl *opened_status)(void) = gives_status;
#pragma comment(linker, "/include:opened_later")
#pragma comment(linker, "/include:opened_looks")
#pragma comment(linker, "/include:opened_first")
#pragma comment(linker, "/include:opened_status")

const char *opened_order(void) { return order; }

void opened_write(int what) { *(volatile char *)place(what) = 0; }

int opened_table(int i) { return functions[i & 1]() + numbers[i % 6]; }

int opened_count(void) { return counted++; }

static jmp_buf back;

__declspec(noinline) static int deeper(int depth) {
    volatile char held[64];
    held[depth & 63] = (char)depth;
    if (depth == 0) longjmp(back, 42);
    return deeper(depth - 1) + held[depth & 63];
}

int opened_jump(int depth) {
    int came = setjmp(back);
    return came ? came : deeper(depth);
}

static void __cdecl says_the_end(void) { puts("what the library registered runs as its worker closes"); }

int opened_at_the_close(void) { return atexit(says_the_end); }

int opened_sum(int n, int (*of)(int)) {
    int i, sum = 0;
    for (i = 1; i <= n; i++) sum += of(i);
    return sum;
}

void opened_sort(int *values, size_t count, int (*by)(const void *, const void *)) {
    qsort(values, count, sizeof *values, by);
}
