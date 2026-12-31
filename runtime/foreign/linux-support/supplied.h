/* Weak, so that a library which defines one name of a member itself keeps its own beside the others of the member. */
#define SUPPLIED __attribute__((weak))

/* For a function that calls nothing and one that is a jump alone: nothing ever unwinds through it, so it needs no table. */
#define NEVER_UNWOUND __attribute__((nouwtable))

/* What crtbegin gives each file that a linker makes; its address stands for the file. */
extern void *const __dso_handle __attribute__((visibility("hidden")));

extern int __cxa_atexit(void (*function)(void *), void *argument, void *file);

/* The words of the thread-local variables of a part's type, past the lists in __maxon_part_start's argument. */
typedef struct {
    const unsigned char *image; /* the template's held bytes; 0 where the type has no template */
    unsigned long held;
    unsigned long block;
    unsigned long alignment;
    unsigned long place;        /* on Linux, added to the thread pointer, it is where a thread's block starts */
    unsigned long hook;         /* on Linux, 1 where the template holds an address that the open writes */
} thread_words;

/* What the open does for the variables, and 0 where it could. On Linux another thread may exist, whose block may be older than
 * what the open wrote (threads.c); on macOS libpthread may have no key left (macos-support/threads.c). */
extern int __maxon_thread_open(const thread_words *thread) __attribute__((visibility("hidden")));

/* Two words of a part's data by which it reaches a thread-local variable of a dynamic library on Linux. The open leaves in them
 * the address of the next such pair, 0 in the last, and the variable's address in the calling thread. They come to hold what
 * __tls_get_addr takes. */
typedef struct {
    unsigned long first;  /* the next pair, then the number of the module whose block holds the variable */
    unsigned long second; /* the variable's address, then its place in that block */
} thread_pair;

/* 0, or -4 where no module's block holds the address of a pair (pairs.c). */
extern int __maxon_thread_pairs(thread_pair *first) __attribute__((visibility("hidden")));
