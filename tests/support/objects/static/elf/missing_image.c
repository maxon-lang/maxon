// Names of the whole image.
#include "by.h"

extern char _end[];
extern void (*__init_array_start[])(void);

long N(missing_image)(void) { return (long)_end + (long)__init_array_start; }
