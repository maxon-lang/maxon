// Built with -fcommon. Two members have each of these names; the greater size and alignment of a common one holds, and a
// definition with a value replaces one.
#include <string.h>
#include "by.h"

int N(common_counter);
char N(common_buffer)[100];
int N(common_definite);
double N(common_aligned) __attribute__((aligned(64)));
_Atomic long N(common_atomic);

int N(common_other_buffer)(void);

int N(common_count)(int by) { return N(common_counter) += by; }

// The number that was in the buffer's last byte, of the size that the other member asks for.
int N(common_fill)(int value) {
    memset(N(common_buffer), value, (size_t)N(common_other_buffer)());
    return N(common_buffer)[N(common_other_buffer)() - 1];
}

// 7, from the definition of the other member.
int N(common_value)(void) { return N(common_definite); }

int N(common_is_aligned)(void) {
    N(common_aligned) += 1.0;
    return ((unsigned long)&N(common_aligned) & 63) == 0;
}

long N(common_bump)(void) { return ++N(common_atomic); }
