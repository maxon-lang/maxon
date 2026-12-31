/* The blocks of a part's thread-local variables on macOS. A thread gets its block as it first reaches one of the variables
 * (tlv.s), so one that a library started before the open gets the right first values too. A process opens the part of one type
 * alone, so one key and one set of words serve.
 *
 * The block comes from mmap and not from malloc: a library may have a malloc of its own that has thread-local variables. The
 * pages are zeros, and no variable is aligned further than a page (the link refuses it). */

#include "supplied.h"

typedef unsigned long thread_key; /* pthread_key_t */

extern int pthread_key_create(thread_key *key, void (*destructor)(void *));
extern int pthread_setspecific(thread_key key, const void *value);
extern void *mmap(void *address, unsigned long length, int protection, int flags, int file, long offset);
extern int munmap(void *address, unsigned long length);
extern void abort(void) __attribute__((noreturn));

enum { PROT_READ = 1, PROT_WRITE = 2, MAP_PRIVATE = 2, MAP_ANON = 0x1000, NO_FILE = -1 };

#define MAP_FAILED ((void *)-1)

/* libpthread ends a thread in four rounds over its keys. The destructors of C++'s thread-local objects are those of dyld's
 * key, which is older than the part's and so comes before it in each round, and they are given the address of an object. An
 * object that the destructor of another key makes in one round is destroyed in the next, so a block outlives as many rounds as
 * it can: the third call frees it, which comes in the last round for a block that a destructor of the first round made. */
enum { LAST_CALL = 3 };

/* Read by tlv.s. */
thread_key __maxon_thread_key __attribute__((visibility("hidden")));

static const unsigned char *image;
static unsigned long held;
static unsigned long calls_at; /* where in a mapping, past the block, the calls of the destructor are counted */
static unsigned long mapped;

/* A variable that is reached after this has freed its block is in a new one, with its first value again. */
static void end_block(void *block)
{
    unsigned long *calls = (unsigned long *)((unsigned char *)block + calls_at);

    *calls += 1;
    if (*calls < LAST_CALL && pthread_setspecific(__maxon_thread_key, block) == 0) return;
    munmap(block, mapped);
}

int __maxon_thread_open(const thread_words *thread)
{
    image = thread->image;
    held = thread->held;
    calls_at = (thread->block + sizeof(unsigned long) - 1) & ~(sizeof(unsigned long) - 1);
    mapped = calls_at + sizeof(unsigned long);

    return pthread_key_create(&__maxon_thread_key, end_block);
}

/* The calling thread's new block. An access to a variable cannot fail, so without memory the process ends. The bytes are
 * copied one by one, so that a part gets no name of C by this. */
__attribute__((visibility("hidden"))) void *__maxon_thread_block(void)
{
    unsigned char *block = mmap(0, mapped, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, NO_FILE, 0);
    if (block == MAP_FAILED) abort();
    for (unsigned long at = 0; at < held; at++) block[at] = image[at];

    if (pthread_setspecific(__maxon_thread_key, block) != 0) abort();
    return block;
}
