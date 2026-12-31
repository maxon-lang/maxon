/* __maxon_part_start runs what a part's C runs at its start, and has C's exit run what it runs at its end.
 *
 * The runtime calls it once for each part, when the part's words are written and its pages have their protections, from
 * the thread that opens the part. The one argument is the address of fifteen words: four pairs of the address of a list
 * and the count of its entries, a list's address not being read where its count is 0, and then the six of the type's
 * thread-local variables (thread_words), and on Linux the first of its pairs for the variables of dynamic libraries
 * (thread_pair), 0 where it has none:
 *
 *   0, 1  initializers, run first to last                           .preinit_array, .init_array
 *   2, 3  reversed initializers, run last to first, after those     .ctors
 *   4, 5  terminators, run last to first                            .fini_array
 *   6, 7  forward terminators, run first to last, after those       .dtors
 *
 * An entry is the address of a function; 0 and all ones are passed over. The words are not read after the call, the lists
 * of terminators are read at the end. An initializer gets the arguments that the system's loader gives it, a terminator
 * none. A part of macOS has its initializers in __mod_init_func and no terminators, so its other lists are empty.
 * The answer is 0; -1 where the end could not be registered; -2, on Linux, where the template of the thread-local variables
 * holds an address that the open wrote and another thread exists (threads.c); -3, on macOS, where libpthread has no key left
 * for them (macos-support/threads.c); -4, on Linux, where no dynamic library holds a variable of a pair (pairs.c). Where it
 * is not 0, nothing of C has run. The end is registered before the first initializer, so that it comes after all that the
 * initializers register with atexit. */

#include "supplied.h"

typedef unsigned long word;

typedef struct {
    const word *entries;
    word count;
} list;

typedef struct {
    list initializers;
    list reversed_initializers;
    list terminators;
    list forward_terminators;
    thread_words thread;
    thread_pair *pairs;
} start_lists;

typedef void (*terminator)(void);

#if !defined(__APPLE__)
/* The link takes pairs.c for a part that has a pair, which alone calls it. */
#pragma weak __maxon_thread_pairs
#endif

#define END_OF_LIST (~(word)0)

#if defined(__APPLE__)

/* dyld gives an initializer five: the count, the arguments, the environment, apple's strings and the program's variables.
 * A part gets one argument, the program's name, no apple strings and no variables. */
typedef void (*initializer)(int count, char **arguments, char **environment, char **apple, void *variables);

extern char **_NSGetProgname(void);
extern char ***_NSGetEnviron(void);

static char *no_apple_strings[1];

#define PROGRAM_NAME (*_NSGetProgname())
#define RUN_INITIALIZER(entry) ((initializer)(entry))(1, arguments, *_NSGetEnviron(), no_apple_strings, 0)

#else

typedef void (*initializer)(int count, char **arguments, char **environment);

extern char *program_invocation_name;
extern char **environ;

#define PROGRAM_NAME program_invocation_name
#define RUN_INITIALIZER(entry) ((initializer)(entry))(1, arguments, environ)

#endif

static list terminators;
static list forward_terminators;

/* C may keep the address of its arguments. */
static char *arguments[2];

static int is_function(word entry)
{
    return entry != 0 && entry != END_OF_LIST;
}

static void initialize(word entry)
{
    if (is_function(entry)) RUN_INITIALIZER(entry);
}

static void terminate(word entry)
{
    if (is_function(entry)) ((terminator)entry)();
}

static void end_part(void *unused)
{
    (void)unused;
    for (word left = terminators.count; left > 0; left--) terminate(terminators.entries[left - 1]);
    for (word at = 0; at < forward_terminators.count; at++) terminate(forward_terminators.entries[at]);
}

int __maxon_part_start(const start_lists *lists)
{
    list first = lists->initializers;
    list second = lists->reversed_initializers;

#if defined(__APPLE__)
    if (lists->thread.block != 0 && __maxon_thread_open(&lists->thread) != 0) return -3;
#else
    if (lists->thread.hook != 0 && __maxon_thread_open(&lists->thread) != 0) return -2;
    if (lists->pairs != 0 && __maxon_thread_pairs(lists->pairs) != 0) return -4;
#endif

    terminators = lists->terminators;
    forward_terminators = lists->forward_terminators;
    arguments[0] = PROGRAM_NAME;

    if (__cxa_atexit(end_part, 0, (void *)&__dso_handle) != 0) return -1;

    for (word at = 0; at < first.count; at++) initialize(first.entries[at]);
    for (word left = second.count; left > 0; left--) initialize(second.entries[left - 1]);
    return 0;
}
