// A name with a version, which .symver writes.
#include <stddef.h>
#include "by.h"

#ifdef __aarch64__
__asm__(".symver memcpy, memcpy@GLIBC_2.17");
#else
__asm__(".symver memcpy, memcpy@GLIBC_2.2.5");
#endif
void *memcpy(void *, const void *, size_t);

void *N(missing_versioned)(void *to, const void *from, size_t count) { return memcpy(to, from, count); }
