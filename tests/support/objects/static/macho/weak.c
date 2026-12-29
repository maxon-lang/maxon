// Weak names in every state: imports that nobody has, one that another member defines, which ld takes for it, one that the
// system has, and weak definitions, one of which a strong one in weak_strong.c replaces once its member is taken.
#include <stddef.h>

extern __attribute__((weak_import)) int weak_nobody_function(int);
extern __attribute__((weak_import)) int weak_nobody_variable;
extern __attribute__((weak_import)) int weak_elsewhere(int);
extern __attribute__((weak_import)) size_t strlen(const char *);
int weak_anchor(void);

__attribute__((weak)) int weak_replaced(void) { return 1; }
__attribute__((weak)) int weak_kept(void) { return 3; }
__attribute__((weak)) int weak_value = 5;

// 3: neither name that nobody has is anywhere.
int weak_absent(void) {
    int absent = 0;
    if (&weak_nobody_variable == NULL) absent += 1;
    if (weak_nobody_function == NULL) absent += 2;
    return absent;
}

int weak_call_guarded(int x) { return weak_nobody_function ? weak_nobody_function(x) : x + 100; }

// -1 where nothing defines the name.
int weak_ask_elsewhere(int x) { return weak_elsewhere ? weak_elsewhere(x) : -1; }

int weak_length(const char *text) { return strlen ? (int)strlen(text) : -1; }

// The definitions that the program ends with, and 40 from the member that holds the strong one.
int weak_chosen(void) { return weak_replaced() * 1000 + weak_kept() * 100 + weak_value + weak_anchor(); }
