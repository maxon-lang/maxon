/* The functions that _FORTIFY_SOURCE calls in place of the plain ones, with the room that their caller knows of. */

#include "libc.h"

/* Each writes one line to the standard error, with the name of the plain function that the compiler checked, and aborts. */
_Noreturn void __maxon_past_end(const char *function) __attribute__((visibility("hidden")));
_Noreturn void __maxon_without_mode(const char *function) __attribute__((visibility("hidden")));

/* __<name>_chk ends the program where `past` holds of its parameters, and is the plain function otherwise. */
#define BOUNDED(answer, name, parameters, past, arguments)                                                            \
    SUPPLIED answer __##name##_chk parameters                                                                         \
    {                                                                                                                 \
        if (past) __maxon_past_end(#name);                                                                            \
        return name arguments;                                                                                        \
    }
