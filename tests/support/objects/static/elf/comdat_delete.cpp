// The allocation functions of C++, over C's.
#include <stdlib.h>

__attribute__((weak)) void *operator new(size_t size) { return malloc(size); }
__attribute__((weak)) void operator delete(void *at) noexcept { free(at); }
__attribute__((weak)) void operator delete(void *at, size_t) noexcept { free(at); }
