// Every atomic operation of 1, 2, 4 and 8 bytes: on arm64 both compilers call a helper for each.
#include <stdatomic.h>
#include "by.h"

#define OPERATIONS(name, type, order)                                        \
    long N(name)(long start, long by) {                                      \
        static _Atomic type cell;                                            \
        atomic_store(&cell, (type)start);                                    \
        long sum = atomic_fetch_add_explicit(&cell, (type)by, order);        \
        sum = sum * 3 + atomic_fetch_and_explicit(&cell, (type)~by, order);  \
        sum = sum * 3 + atomic_fetch_or_explicit(&cell, (type)by, order);    \
        sum = sum * 3 + atomic_fetch_xor_explicit(&cell, (type)start, order);\
        sum = sum * 3 + atomic_exchange_explicit(&cell, (type)by, order);    \
        type expected = (type)by;                                            \
        sum = sum * 3 + atomic_compare_exchange_strong_explicit(&cell, &expected, (type)start, order, memory_order_relaxed); \
        return sum * 3 + atomic_load(&cell);                                 \
    }

OPERATIONS(atomics_byte, unsigned char, memory_order_relaxed)
OPERATIONS(atomics_half, unsigned short, memory_order_acquire)
OPERATIONS(atomics_word, unsigned int, memory_order_release)
OPERATIONS(atomics_long, unsigned long, memory_order_acq_rel)
OPERATIONS(atomics_ordered, unsigned long, memory_order_seq_cst)

int N(atomics_sync)(int start, int by) {
    static int cell;
    cell = start;
    int sum = __sync_fetch_and_add(&cell, by);
    sum += __sync_val_compare_and_swap(&cell, start + by, by);
    return sum * 100 + cell;
}
