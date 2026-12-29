// Built with -fpatchable-function-entry=2: a section that follows its code (SHF_LINK_ORDER), whose name is a set's.
#include "by.h"

extern const char __start___patchable_function_entries[];
extern const char __stop___patchable_function_entries[];

int N(sets_patchable)(void) { return (__stop___patchable_function_entries - __start___patchable_function_entries) >= (long)sizeof(void *); }
