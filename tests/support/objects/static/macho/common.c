// Built with -fcommon. Two members have each of these names; the greater size and alignment of a common one holds, and a
// definition with a value replaces one. A name that is common here alone takes the member that defines it.
#include <string.h>

int common_counter;
char common_buffer[100];
int common_definite;
int common_pulled;
double common_aligned __attribute__((aligned(64)));
_Atomic long common_atomic;

int common_other_buffer(void);

int common_count(int by) { return common_counter += by; }

// The number that was in the buffer's last byte, of the size that the other member asks for.
int common_fill(int value) {
    memset(common_buffer, value, (size_t)common_other_buffer());
    return common_buffer[common_other_buffer() - 1];
}

// 7, from the definition of the other member, and 11 from the member that the name alone takes.
int common_value(void) { return common_definite * 100 + common_pulled; }

int common_is_aligned(void) {
    common_aligned += 1.0;
    return ((unsigned long)&common_aligned & 63) == 0;
}

long common_bump(void) { return ++common_atomic; }
