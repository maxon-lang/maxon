/* A part reaches a thread-local variable of a dynamic library by a pair that __tls_get_addr takes: the number of the module
 * whose block holds the variable, and its place in that block. The loader alone knows both. The open has looked the variable
 * up in the thread that opens, by which that thread has the block, and each module says where its block of the calling thread
 * lies. */

#include "supplied.h"

/* The head of a header of a segment of a module, and of what dl_iterate_phdr tells of a module, as both C libraries have them. */
typedef struct {
    unsigned int type;
    unsigned int flags;
    unsigned long offset;
    unsigned long address;
    unsigned long physical;
    unsigned long file_bytes;
    unsigned long memory_bytes;
    unsigned long alignment;
} segment_header;

typedef struct {
    unsigned long base;
    const char *name;
    const segment_header *headers;
    unsigned short count;
    unsigned long long added;
    unsigned long long taken;
    unsigned long module;
    const unsigned char *block; /* the module's block of the calling thread, 0 where the thread has none */
} loaded_module;

enum { THREAD_LOCAL_SEGMENT = 7 };

extern int dl_iterate_phdr(int (*each)(loaded_module *module, unsigned long bytes, void *pair), void *pair);

/* Fills the pair where the module's block holds the variable, which ends the search. */
static int filled_by(loaded_module *module, unsigned long bytes, void *argument)
{
    thread_pair *pair = argument;

    if (bytes < sizeof *module || module->block == 0) return 0;

    for (unsigned short at = 0; at < module->count; at++) {
        unsigned long place = pair->second - (unsigned long)module->block;
        if (module->headers[at].type != THREAD_LOCAL_SEGMENT || place >= module->headers[at].memory_bytes) continue;

        pair->first = module->module;
        pair->second = place;
        return 1;
    }
    return 0;
}

int __maxon_thread_pairs(thread_pair *first)
{
    for (thread_pair *next; first != 0; first = next) {
        next = (thread_pair *)first->first;
        if (dl_iterate_phdr(filled_by, first) == 0) return -4;
    }
    return 0;
}
