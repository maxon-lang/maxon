// An allocator to be loaded before the C library (LD_PRELOAD). What it gives lies in memory of its own and is never used again, so C's own free
// cannot take it.
#include <stddef.h>
#include <string.h>

// Of glibc alone, which frees by the name of the program what its loader took by itself.
extern __attribute__((weak)) void __libc_free(void *);

#define ROOM (256UL << 20)
#define UNIT 16UL

static _Alignas(16) unsigned char room[ROOM];
static size_t taken;

// The word before each piece is its size.
void *malloc(size_t bytes) {
    if (bytes > ROOM) return NULL;
    size_t whole = UNIT + (bytes + UNIT - 1) / UNIT * UNIT;
    size_t at = __atomic_fetch_add(&taken, whole, __ATOMIC_RELAXED);
    if (at + whole > ROOM) return NULL;
    *(size_t *)(room + at) = bytes;
    return room + at + UNIT;
}

static int is_own(const void *piece) {
    return (const unsigned char *)piece >= room && (const unsigned char *)piece < room + ROOM;
}

void free(void *piece) {
    if (piece != NULL && !is_own(piece) && __libc_free) __libc_free(piece);
}

void *calloc(size_t count, size_t each) {
    size_t bytes;
    return __builtin_mul_overflow(count, each, &bytes) ? NULL : malloc(bytes);
}

void *realloc(void *piece, size_t bytes) {
    void *wider = malloc(bytes);
    if (wider == NULL || piece == NULL) return wider;
    size_t held = *(size_t *)((unsigned char *)piece - UNIT);
    return memcpy(wider, piece, held < bytes ? held : bytes);
}
