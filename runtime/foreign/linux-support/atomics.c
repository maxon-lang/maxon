/* The atomic operations that gcc and clang call on arm64 rather than write (-moutline-atomics), each one the loop of
 * exclusive loads and stores that every arm64 processor has, or on macOS the instruction that every Mac of that processor
 * has. A name says the operation, the bytes and the order. Those of `sync` are for the older __sync functions, a full
 * barrier: what comes after may not move before the store, which a store with release alone lets it, so a barrier
 * follows. */

#include "supplied.h"

typedef unsigned char word1;
typedef unsigned short word2;
typedef unsigned int word4;
typedef unsigned long word8;
typedef unsigned __int128 word16;

#define NO_BARRIER
#define FULL_BARRIER __atomic_thread_fence(__ATOMIC_SEQ_CST);

#define COMPARE_AND_SWAP(size, order, on_success, on_failure, barrier)                                                \
    SUPPLIED NEVER_UNWOUND word##size __aarch64_cas##size##_##order(word##size expected, word##size desired,          \
                                                                       word##size *at)                                \
    {                                                                                                                 \
        __atomic_compare_exchange_n(at, &expected, desired, 0, on_success, on_failure);                               \
        barrier                                                                                                       \
        return expected;                                                                                              \
    }

#define CHANGE(name, operation, size, order, barrier)                                                                 \
    SUPPLIED NEVER_UNWOUND word##size __aarch64_##name##size##_##order(word##size value, word##size *at)              \
    {                                                                                                                 \
        word##size old = operation;                                                                                   \
        barrier                                                                                                       \
        return old;                                                                                                   \
    }

#define CHANGES(size, order, model, barrier)                                                                          \
    CHANGE(swp, __atomic_exchange_n(at, value, model), size, order, barrier)                                          \
    CHANGE(ldadd, __atomic_fetch_add(at, value, model), size, order, barrier)                                         \
    CHANGE(ldclr, __atomic_fetch_and(at, (word##size)~value, model), size, order, barrier)                            \
    CHANGE(ldeor, __atomic_fetch_xor(at, value, model), size, order, barrier)                                         \
    CHANGE(ldset, __atomic_fetch_or(at, value, model), size, order, barrier)

#define COMPARES_OF_SIZE(size)                                                                                        \
    COMPARE_AND_SWAP(size, relax, __ATOMIC_RELAXED, __ATOMIC_RELAXED, NO_BARRIER)                                     \
    COMPARE_AND_SWAP(size, acq, __ATOMIC_ACQUIRE, __ATOMIC_ACQUIRE, NO_BARRIER)                                       \
    COMPARE_AND_SWAP(size, rel, __ATOMIC_RELEASE, __ATOMIC_RELAXED, NO_BARRIER)                                       \
    COMPARE_AND_SWAP(size, acq_rel, __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE, NO_BARRIER)                                   \
    COMPARE_AND_SWAP(size, sync, __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE, FULL_BARRIER)

#define CHANGES_OF_SIZE(size)                                                                                         \
    CHANGES(size, relax, __ATOMIC_RELAXED, NO_BARRIER)                                                                \
    CHANGES(size, acq, __ATOMIC_ACQUIRE, NO_BARRIER)                                                                  \
    CHANGES(size, rel, __ATOMIC_RELEASE, NO_BARRIER)                                                                  \
    CHANGES(size, acq_rel, __ATOMIC_ACQ_REL, NO_BARRIER)                                                              \
    CHANGES(size, sync, __ATOMIC_ACQ_REL, FULL_BARRIER)

COMPARES_OF_SIZE(1)
COMPARES_OF_SIZE(2)
COMPARES_OF_SIZE(4)
COMPARES_OF_SIZE(8)
COMPARES_OF_SIZE(16)

CHANGES_OF_SIZE(1)
CHANGES_OF_SIZE(2)
CHANGES_OF_SIZE(4)
CHANGES_OF_SIZE(8)
