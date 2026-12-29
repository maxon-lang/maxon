/* What macros and other names of glibc's headers call, and musl has not. */

#include "libc.h"

#define WORD_BITS 64
#define WORD_BYTES 8

/* CPU_ALLOC. */
SUPPLIED void *__sched_cpualloc(size processors)
{
    return malloc((processors / WORD_BITS + (processors % WORD_BITS != 0)) * WORD_BYTES);
}

typedef struct {
    void *name;
    socket_length name_length;
    void *vectors;
    size vector_count;
    char *control;
    size control_length;
    int flags;
} message;

typedef struct {
    size length;
    int level;
    int type;
} control_head;

#define CONTROL_ALIGNMENT sizeof(size)

/* CMSG_NXTHDR: the next piece of a message's control data, null where no head of one fits after this. */
SUPPLIED control_head *__cmsg_nxthdr(message *of, control_head *piece)
{
    size left = (size)(of->control + of->control_length - (char *)piece);
    size padded = (piece->length + CONTROL_ALIGNMENT - 1) & -CONTROL_ALIGNMENT;

    if (piece->length < sizeof(control_head) || piece->length > left || padded > left) return 0;
    if (left - padded < sizeof(control_head)) return 0;
    return (control_head *)((char *)piece + padded);
}

#define SIGNAL_SET_WORDS 16
#define SIG_BLOCK 0

struct signal_set {
    unsigned long words[SIGNAL_SET_WORDS];
};

extern int sigprocmask(int how, const signal_set *asked, signal_set *before);
extern int sigdelset(signal_set *from, int signal);
extern int sigsuspend(const signal_set *mask);

/* sigpause of X/Open: waits with one signal let through. BSD's, of the same name, takes a mask. */
SUPPLIED int __xpg_sigpause(int signal)
{
    signal_set mask = {{0}};

    if (sigprocmask(SIG_BLOCK, 0, &mask) != 0 || sigdelset(&mask, signal) != 0) return -1;
    return sigsuspend(&mask);
}
