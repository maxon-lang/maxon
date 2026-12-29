/* __clear_cache makes instructions that a program has written the ones that it runs, by arm64's own order of steps. */

#include "supplied.h"

typedef unsigned long word;

/* The cache type register: the size of a line as a power of two of words of 4 bytes, and which steps the processor
 * does without. */
#define INSTRUCTION_LINE_AT 0
#define DATA_LINE_AT 16
#define LINE_MASK 15
#define NO_DATA_STEP ((word)1 << 28)
#define NO_INSTRUCTION_STEP ((word)1 << 29)

static word line_bytes(word type, int at)
{
    return (word)4 << ((type >> at) & LINE_MASK);
}

SUPPLIED void __clear_cache(void *start, void *end)
{
    word type;

    __asm__("mrs %0, ctr_el0" : "=r"(type));

    if (!(type & NO_DATA_STEP)) {
        word line = line_bytes(type, DATA_LINE_AT);

        for (word at = (word)start & -line; at < (word)end; at += line)
            __asm__ volatile("dc cvau, %0" : : "r"(at) : "memory");
    }
    __asm__ volatile("dsb ish" : : : "memory");

    if (!(type & NO_INSTRUCTION_STEP)) {
        word line = line_bytes(type, INSTRUCTION_LINE_AT);

        for (word at = (word)start & -line; at < (word)end; at += line)
            __asm__ volatile("ic ivau, %0" : : "r"(at) : "memory");
        __asm__ volatile("dsb ish" : : : "memory");
    }
    __asm__ volatile("isb" : : : "memory");
}
