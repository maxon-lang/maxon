// Every atomic operation of 1, 2, 4 and 8 bytes in every order, and of 16. Built once with the atomic instructions of the
// processors of macOS, and once with -moutline-atomics for a processor without them, so that each operation is a call of a
// helper. FORM names the copy.
#include <stdatomic.h>

#define PASTE_AGAIN(a, b) a##b
#define PASTE(a, b) PASTE_AGAIN(a, b)
#define N(name) PASTE(name, FORM)

#define OPERATIONS(name, type, order, on_failure)                                                                   \
    long name(long start, long by) {                                                                                \
        static _Atomic type cell;                                                                                   \
        atomic_store(&cell, (type)start);                                                                           \
        long sum = atomic_fetch_add_explicit(&cell, (type)by, order);                                               \
        sum = sum * 3 + atomic_fetch_and_explicit(&cell, (type)~by, order);                                         \
        sum = sum * 3 + atomic_fetch_or_explicit(&cell, (type)by, order);                                           \
        sum = sum * 3 + atomic_fetch_xor_explicit(&cell, (type)start, order);                                       \
        sum = sum * 3 + atomic_exchange_explicit(&cell, (type)by, order);                                           \
        type expected = (type)by;                                                                                   \
        sum = sum * 3 + atomic_compare_exchange_strong_explicit(&cell, &expected, (type)start, order, on_failure);  \
        return sum * 3 + atomic_load(&cell);                                                                        \
    }

OPERATIONS(N(atomics_byte), unsigned char, memory_order_relaxed, memory_order_relaxed)
OPERATIONS(N(atomics_half), unsigned short, memory_order_acquire, memory_order_acquire)
OPERATIONS(N(atomics_word), unsigned int, memory_order_release, memory_order_relaxed)
OPERATIONS(N(atomics_long), unsigned long, memory_order_acq_rel, memory_order_acquire)
OPERATIONS(N(atomics_ordered), unsigned long, memory_order_seq_cst, memory_order_seq_cst)

// The low half of 16 bytes after they are swapped in.
long N(atomics_pair)(long start, long by) {
    static _Alignas(16) _Atomic __int128 cell;
    atomic_store(&cell, start);
    __int128 expected = start;
    atomic_compare_exchange_strong(&cell, &expected, (__int128)by << 64 | (unsigned long)(start + by));
    return (long)atomic_load(&cell);
}
