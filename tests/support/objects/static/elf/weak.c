// Weak names in every state: nobody has one, a member that is not fetched for it defines one, both C libraries have one, only
// glibc has one, and a weak definition that a strong one in weak_strong.c replaces.
#include <stddef.h>
#include "by.h"

extern __attribute__((weak)) int N(weak_nobody_function)(int);
extern __attribute__((weak)) int N(weak_nobody_variable);
extern __attribute__((weak)) int N(weak_elsewhere)(int);
extern __attribute__((weak)) size_t strlen(const char *);
extern __attribute__((weak)) const char *gnu_get_libc_version(void);
int N(weak_anchor)(void);

__attribute__((weak)) int N(weak_replaced)(void) { return 1; }
__attribute__((weak)) int N(weak_kept)(void) { return 3; }

// 3: neither name that nobody has is anywhere.
int N(weak_absent)(void) {
    int absent = 0;
    if (&N(weak_nobody_variable) == NULL) absent += 1;
    if (N(weak_nobody_function) == NULL) absent += 2;
    return absent;
}

int N(weak_call_guarded)(int x) { return N(weak_nobody_function) ? N(weak_nobody_function)(x) : x + 100; }

// -1 unless the member that defines the name is taken for another reason.
int N(weak_ask_elsewhere)(int x) { return N(weak_elsewhere) ? N(weak_elsewhere)(x) : -1; }

int N(weak_length)(const char *text) { return strlen ? (int)strlen(text) : -1; }

// 1 on glibc, 0 where the C library has no such name.
int N(weak_on_glibc)(void) { return gnu_get_libc_version != NULL; }

// 2 from the strong definition, 3 from the weak one that nothing replaces, and 40 from the member that holds the strong one.
int N(weak_chosen)(void) { return N(weak_replaced)() * 1000 + N(weak_kept)() * 100 + N(weak_anchor)(); }
