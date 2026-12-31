// Thread-local variables of every sort that a static library has, and threads that check that each has its own of them.
// One source for every system: the command.txt of elf and of macho builds the archives, and tls_threads.lib is built by MSVC
// 19, in this folder, whose full path stands as <folder>:
//   cl /c /O2 /MD /GS /Brepro /experimental:deterministic /pathmap:<folder>=. tls_threads.c
//   lib /Brepro /OUT:tls_threads.lib tls_threads.obj

#include <stdint.h>
#include <stdlib.h>

#ifndef BY
#define BY
#endif
#include "elf/by.h"

#define THREADS 8
#define ZEROS 5000

#ifdef _WIN32
#include <windows.h>

#define THREAD_LOCAL __declspec(thread)
#define ALIGNED(bytes) __declspec(align(bytes))
// The loader takes a thread's block from the heap, which aligns no further.
#define LINE_ALIGNMENT 16
#define BODY(name) static DWORD WINAPI name(void *argument)

typedef HANDLE Thread;
typedef LPTHREAD_START_ROUTINE Body;

static Thread start(Body body, void *argument) {
    Thread thread = CreateThread(NULL, 0, body, argument, 0, NULL);
    if (thread == NULL) abort();
    return thread;
}

static void join(Thread thread) {
    WaitForSingleObject(thread, INFINITE);
    CloseHandle(thread);
}

// Returns when every one of the threads has arrived.
static void arrive(volatile long *arrived) {
    InterlockedIncrement(arrived);
    while (InterlockedCompareExchange(arrived, 0, 0) < THREADS) SwitchToThread();
}
#else
#include <pthread.h>
#include <sched.h>

#define THREAD_LOCAL __thread
#define ALIGNED(bytes) __attribute__((aligned(bytes)))
#define LINE_ALIGNMENT 64
#define PAGE_ALIGNMENT 4096
#define BODY(name) static void *name(void *argument)

typedef pthread_t Thread;
typedef void *(*Body)(void *);

static Thread start(Body body, void *argument) {
    Thread thread;
    if (pthread_create(&thread, NULL, body, argument) != 0) abort();
    return thread;
}

static void join(Thread thread) {
    if (pthread_join(thread, NULL) != 0) abort();
}

// Returns when every one of the threads has arrived.
static void arrive(volatile long *arrived) {
    __atomic_add_fetch(arrived, 1, __ATOMIC_SEQ_CST);
    while (__atomic_load_n(arrived, __ATOMIC_SEQ_CST) < THREADS) sched_yield();
}
#endif

typedef void *(*Allocate)(size_t);

static int own_value = 1234;
// What data holds for malloc, which on Windows is not what code reads for it.
static Allocate volatile first_allocator = malloc;

// Volatile, so that each read and write is one of the running thread's variable.
THREAD_LOCAL volatile int N(tls_threads_held) = 7;
static THREAD_LOCAL volatile long long wide = 7000000000;
static THREAD_LOCAL volatile char zeros[ZEROS];
static THREAD_LOCAL ALIGNED(LINE_ALIGNMENT) volatile int lined = 8;
#ifdef PAGE_ALIGNMENT
static THREAD_LOCAL ALIGNED(PAGE_ALIGNMENT) volatile int paged = 9;
#endif
static THREAD_LOCAL int *volatile own = &own_value;
static THREAD_LOCAL Allocate volatile allocator = malloc;

// What a thread's variables hold, the array by the one byte that fills it.
typedef struct {
    int number;
    long long wide;
    int lined;
    int paged;
    int fill;
    int *own;
    Allocate allocator;
} Copy;

static Copy made_copy(int number, int fill, int *points, Allocate with) {
    Copy copy = {number, number * 1000000000LL, number + 1, number + 2, fill, points, with};
    return copy;
}

static Copy first_copy(void) { return made_copy(7, 0, &own_value, first_allocator); }

static Copy read_copy(void) {
    Copy copy = {N(tls_threads_held), wide, lined, 0, zeros[0], own, allocator};
#ifdef PAGE_ALIGNMENT
    copy.paged = paged;
#endif
    return copy;
}

static void write_copy(Copy copy) {
    int at;
    N(tls_threads_held) = copy.number;
    wide = copy.wide;
    lined = copy.lined;
#ifdef PAGE_ALIGNMENT
    paged = copy.paged;
#endif
    for (at = 0; at < ZEROS; at++) zeros[at] = (char)copy.fill;
    own = copy.own;
    allocator = copy.allocator;
}

static int other_bytes(int fill) {
    int at, count = 0;
    for (at = 0; at < ZEROS; at++) count += zeros[at] != fill;
    return count;
}

// How many of the running thread's variables do not hold what the copy says.
static int wrong_copy(Copy copy) {
    int wrong = N(tls_threads_held) != copy.number;
    wrong += wide != copy.wide;
    wrong += lined != copy.lined;
#ifdef PAGE_ALIGNMENT
    wrong += paged != copy.paged;
#endif
    wrong += other_bytes(copy.fill) != 0;
    wrong += own != copy.own;
    wrong += allocator != copy.allocator;
    return wrong;
}

// The address goes through a volatile, so that the compiler cannot answer from the declaration.
static int is_off(const volatile void *address, uintptr_t alignment) {
    volatile uintptr_t at = (uintptr_t)address;
    return at % alignment != 0;
}

static int misaligned(void) {
    int count = is_off(&lined, LINE_ALIGNMENT);
#ifdef PAGE_ALIGNMENT
    count += is_off(&paged, PAGE_ALIGNMENT);
#endif
    return count;
}

#ifdef _WIN32
static volatile long thread_attaches;
static volatile long process_attaches;
static THREAD_LOCAL int attached;

static void NTAPI count_attach(PVOID module, DWORD reason, PVOID reserved) {
    (void)module;
    (void)reserved;
    if (reason == DLL_THREAD_ATTACH) {
        attached = 1;
        InterlockedIncrement(&thread_attaches);
    } else if (reason == DLL_PROCESS_ATTACH) {
        InterlockedIncrement(&process_attaches);
    }
}

#pragma section(".CRT$XLB", read)
__declspec(allocate(".CRT$XLB")) PIMAGE_TLS_CALLBACK tls_threads_attach = count_attach;
#pragma comment(linker, "/include:tls_threads_attach")

int tls_threads_thread_attaches(void) { return thread_attaches; }

int tls_threads_process_attaches(void) { return process_attaches; }
#endif

int N(tls_threads_number)(void) { return N(tls_threads_held); }

int N(tls_threads_add)(int by) { return N(tls_threads_held) += by; }

int N(tls_threads_wide)(void) { return (int)(wide / 1000000000); }

int N(tls_threads_lined)(void) { return lined; }

#ifdef PAGE_ALIGNMENT
int N(tls_threads_paged)(void) { return paged; }
#endif

int N(tls_threads_own)(void) { return own == &own_value ? *own : 0; }

int N(tls_threads_allocates)(void) {
    void *block;
    if (allocator != first_allocator) return 0;
    block = allocator(16);
    free(block);
    return block != NULL;
}

int N(tls_threads_zeros)(void) { return other_bytes(0); }

int N(tls_threads_misaligned)(void) { return misaligned(); }

// Changes every variable of the calling thread, reads each back, and puts back what it held.
int N(tls_threads_change)(void) {
    int elsewhere = 0;
    Copy kept = read_copy();
    Copy changed = made_copy(20, 2, &elsewhere, NULL);
    int wrong;
    write_copy(changed);
    wrong = wrong_copy(changed);
    write_copy(kept);
    return wrong + wrong_copy(kept);
}

typedef struct {
    int index;
    volatile long *arrived;
    int wrong;
} Apart;

BODY(keeps_apart) {
    Apart *apart = argument;
    Copy mine = made_copy(100 + apart->index, 1 + apart->index, &apart->index, NULL);
    apart->wrong = wrong_copy(first_copy()) + misaligned();
#ifdef _WIN32
    apart->wrong += attached != 1;
#endif
    write_copy(mine);
    arrive(apart->arrived);
    apart->wrong += wrong_copy(mine);
    return 0;
}

// How many wrong values the calling thread and new ones saw, each having written its own while all of them ran.
int N(tls_threads_apart)(void) {
    Thread threads[THREADS];
    Apart aparts[THREADS];
    volatile long arrived = 0;
    Copy kept = read_copy();
    Copy mine = made_copy(50, 5, &kept.number, NULL);
    int at, wrong = 0;
    write_copy(mine);
    for (at = 0; at < THREADS; at++) {
        aparts[at].index = at;
        aparts[at].arrived = &arrived;
        threads[at] = start(keeps_apart, &aparts[at]);
    }
    for (at = 0; at < THREADS; at++) {
        join(threads[at]);
        wrong += aparts[at].wrong;
    }
    wrong += wrong_copy(mine);
    write_copy(kept);
    return wrong;
}

typedef struct {
    int (*of)(int);
    int x;
    int result;
    int held;
} Call;

BODY(calls_back) {
    Call *call = argument;
    N(tls_threads_held) += call->x;
    call->result = call->of(call->x);
    call->held = N(tls_threads_held);
    return 0;
}

// Calls on a new thread, which first adds x to its own number: what the call gave times a thousand, and that number after it.
int N(tls_threads_callback)(int (*of)(int), int x) {
    Call call = {of, x, 0, 0};
    join(start(calls_back, &call));
    return call.result * 1000 + call.held;
}
