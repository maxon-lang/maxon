// What runs before the first call and when the program ends. Each function writes its digit, so the number says the order:
// .preinit_array, the priorities, then what has none.
#include <stdio.h>
#include "by.h"

static long order;
static int arguments;

static void mark(int digit) { order = order * 10 + digit; }

static void first(void) { mark(9); }
__attribute__((section(".preinit_array"), used)) static void (*const before_all)(void) = first;

__attribute__((constructor(200))) static void second_priority(void) { mark(2); }
__attribute__((constructor(101))) static void first_priority(void) { mark(1); }
__attribute__((constructor)) static void plain(void) { mark(4); }

// As C starts a program, a constructor gets the arguments and the environment.
__attribute__((constructor(300))) static void third_priority(int argc, char **argv, char **envp) {
    mark(3);
    arguments = argc == 1 && argv != NULL && argv[0] != NULL && argv[1] == NULL && envp != NULL;
}

__attribute__((destructor)) static void last_plain(void) { puts(TEXT(BY) ": destructor without a priority"); }
__attribute__((destructor(101))) static void last_first(void) { puts(TEXT(BY) ": destructor 101"); }
__attribute__((destructor(200))) static void last_second(void) { puts(TEXT(BY) ": destructor 200"); }

long N(ctors_order)(void) { return order; }
int N(ctors_arguments)(void) { return arguments; }
