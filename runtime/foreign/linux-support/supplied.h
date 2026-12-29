/* Weak, so that a library which defines one name of a member itself keeps its own beside the others of the member. */
#define SUPPLIED __attribute__((weak))

/* For a function that calls nothing and one that is a jump alone: nothing ever unwinds through it, so it needs no table. */
#define NEVER_UNWOUND __attribute__((nouwtable))

/* What crtbegin gives each file that a linker makes; its address stands for the file. */
extern void *const __dso_handle __attribute__((visibility("hidden")));

extern int __cxa_atexit(void (*function)(void *), void *argument, void *file);
