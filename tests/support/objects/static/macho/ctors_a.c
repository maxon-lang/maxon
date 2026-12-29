// The first archive's constructors and destructors: clang sorts them by priority in the object, and each destructor is
// registered by a constructor of its own.
#include <stdio.h>

void ctors_mark(int digit);

static int arguments;

__attribute__((constructor(200))) static void second_priority(void) { ctors_mark(2); }
__attribute__((constructor(101))) static void first_priority(void) { ctors_mark(1); }
__attribute__((constructor)) static void plain(void) { ctors_mark(4); }

// As C starts a program, a constructor gets the arguments, the environment and what dyld passes after them.
__attribute__((constructor(300))) static void third_priority(int argc, char **argv, char **envp, char **apple, void *vars) {
    ctors_mark(3);
    (void)vars;
    arguments = argc == 1 && argv != NULL && argv[0] != NULL && argv[1] == NULL && envp != NULL && apple != NULL;
}

__attribute__((destructor)) static void last_plain(void) { puts("destructor without a priority"); }
__attribute__((destructor(101))) static void last_first(void) { puts("destructor 101"); }

int ctors_arguments(void) { return arguments; }
