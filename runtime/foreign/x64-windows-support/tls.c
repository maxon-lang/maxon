/* The thread-local variables of a static library, in the worker of its type. The system's loader gives every thread a block
 * for the zero buffer that the image's TLS directory names. The block's first word is a mark, and the type's variables start
 * at its 16th byte. The image's stub hands the threads of the process to __maxon_thread_callback once the open has set the
 * image's hook word, and the open writes the type's template into the threads that exist by then.
 *
 * The mark keeps a thread from being written over. The callback sets it before it copies the template, so the walk of the
 * open leaves a marked block alone, whatever its thread has done since. A block that the walk writes without a mark is of a
 * thread that has not run the callback, which then writes it again before any code of C runs there, or of one that ran the
 * stub while the hook word was 0, for which the walk's copy is the only one. */

#include <intrin.h>

#include "threads.h"

#define MARK_BYTES 16
#define TEB_THREAD_LOCAL_VECTOR 0x58

#define THREAD_SUSPEND_RESUME 0x0002
#define THREAD_GET_CONTEXT 0x0008
#define THREAD_QUERY_INFORMATION 0x0040
#define THREAD_BASIC_INFORMATION 0
#define STATUS_NO_MORE_ENTRIES ((long)0x8000001AL)
#define CONTEXT_CONTROL 0x00100001
#define CONTEXT_BYTES 1232
#define CONTEXT_FLAGS_AT 0x30
#define STILL_ACTIVE 259
#define STATUS_THREAD_IS_TERMINATING ((long)0xC000004BL)

__declspec(dllimport) long __stdcall NtGetNextThread(void *process, void *thread, unsigned long access, unsigned long attributes,
                                                     unsigned long flags, void **next);
__declspec(dllimport) long __stdcall NtQueryInformationThread(void *thread, int what, void *information, unsigned long bytes,
                                                              unsigned long *given);
__declspec(dllimport) long __stdcall NtSuspendThread(void *thread, unsigned long *suspensions);
__declspec(dllimport) unsigned long __stdcall ResumeThread(void *thread);
__declspec(dllimport) int __stdcall GetThreadContext(void *thread, void *context);
__declspec(dllimport) unsigned long __stdcall GetCurrentThreadId(void);
__declspec(dllimport) int __stdcall CloseHandle(void *handle);

/* What the runtime tells of the type's thread-local variables. */
typedef struct {
    void *module;                        /* where the image starts */
    const unsigned char *image;          /* the template's held bytes */
    unsigned long long held;
    const unsigned long *index;          /* the image's index word, which the loader wrote */
    void *volatile *hook;                /* the image's hook word */
    const tls_callback *callbacks;       /* .CRT$XL* */
    unsigned long long callback_count;
    const initializer *initializers;     /* .CRT$XD* */
    unsigned long long initializer_count;
} thread_open;

typedef struct {
    long exit_status;
    unsigned char *teb;
    unsigned long long process;
    unsigned long long thread;
    unsigned long long affinity;
    long priority;
    long base_priority;
} basic_information;

/* The name by which compiled C finds its block in a thread's vector. It and the two that follow are given values, so that
 * no definition of a library's takes their place, as one takes the place of a variable without a value. */
unsigned long _tls_index = 0;

const initializer *__maxon_thread_initializers = 0;
unsigned long long __maxon_thread_initializer_count = 0;

static void *module;
static const unsigned char *image;
static unsigned long long held;
static const tls_callback *callbacks;
static unsigned long long callback_count;

/* A block of a thread of the teb, or 0 where it has no vector or no block. */
static unsigned char *block_of(const unsigned char *teb)
{
    unsigned char *volatile *vector = *(unsigned char *volatile *volatile *)(teb + TEB_THREAD_LOCAL_VECTOR);
    return vector != 0 ? vector[_tls_index] : 0;
}

static unsigned char *own_block(void)
{
    unsigned char **vector = (unsigned char **)__readgsqword(TEB_THREAD_LOCAL_VECTOR);
    return vector != 0 ? vector[_tls_index] : 0;
}

/* Byte by byte through volatile: the walk runs it while a thread is suspended, which may hold any lock, and a compiler must
 * not make a call of memcpy of it. */
static void copy_template(unsigned char *block)
{
    volatile unsigned char *to = block + MARK_BYTES;
    for (unsigned long long at = 0; at < held; at++) to[at] = image[at];
}

static void run_callbacks(void *of, unsigned long reason, void *reserved)
{
    for (unsigned long long at = 0; at < callback_count; at++)
        if (callbacks[at] != 0) callbacks[at](of, reason, reserved);
}

void __stdcall __maxon_thread_callback(void *of, unsigned long reason, void *reserved)
{
    if (reason == DLL_THREAD_ATTACH) {
        unsigned char *block = own_block();
        if (block == 0) return;

        *(volatile unsigned long long *)block = 1;
        _ReadWriteBarrier();
        copy_template(block);
    }
    run_callbacks(of, reason, reserved);
}

/* Writes the template into the block of one thread, unless it has marked it. Between NtSuspendThread and ResumeThread nothing
 * runs but system calls, loads and stores: the thread may hold any lock of the process. Gives 0 where a block that needed
 * the template could not be written. */
static int give_template(void *thread, unsigned long self, void *context)
{
    basic_information basic;
    int reached = 1;

    if (NtQueryInformationThread(thread, THREAD_BASIC_INFORMATION, &basic, sizeof basic, 0) < 0) return 0;
    if ((unsigned long)basic.thread == self) return 1;
    /* A thread that is ending takes no suspension, and runs no code of C again: the status says that it is one. */
    long suspended = NtSuspendThread(thread, 0);
    if (suspended < 0) return suspended == STATUS_THREAD_IS_TERMINATING;

    /* The suspension does not wait: the context is what the thread is known to stand still by. */
    int stands = GetThreadContext(thread, context);

    if (NtQueryInformationThread(thread, THREAD_BASIC_INFORMATION, &basic, sizeof basic, 0) < 0) {
        reached = 0;
    } else if (basic.exit_status == STILL_ACTIVE && basic.teb != 0) {
        unsigned char *block = block_of(basic.teb);
        if (block != 0 && *(volatile unsigned long long *)block == 0) {
            if (stands) copy_template(block);
            else reached = 0;
        }
    }
    ResumeThread(thread);
    return reached;
}

/* The threads of the process, which NtGetNextThread lists one after another, this one apart. */
static int give_templates(void)
{
    static __declspec(align(16)) unsigned char context[CONTEXT_BYTES];
    void *before = 0;
    void *thread = 0;
    int reached = 1;
    long status;
    unsigned long self = GetCurrentThreadId();

    *(unsigned long *)(context + CONTEXT_FLAGS_AT) = CONTEXT_CONTROL;
    for (;;) {
        status = NtGetNextThread((void *)-1, before,
                                 THREAD_SUSPEND_RESUME | THREAD_GET_CONTEXT | THREAD_QUERY_INFORMATION, 0, 0, &thread);
        if (before != 0) CloseHandle(before);
        if (status < 0) break;

        if (!give_template(thread, self, context)) reached = 0;
        before = thread;
    }
    return reached && status == STATUS_NO_MORE_ENTRIES;
}

/* The open calls it before any initializer of the part. Gives -1 where the system did not let a thread be reached. */
int __maxon_thread_open(const thread_open *words)
{
    module = words->module;
    image = words->image;
    held = words->held;
    callbacks = words->callbacks;
    callback_count = words->callback_count;
    __maxon_thread_initializers = words->initializers;
    __maxon_thread_initializer_count = words->initializer_count;
    _tls_index = *words->index;

    /* A thread that starts from here on copies the template itself, so the hook is set after all that its copy reads. */
    _InterlockedExchangePointer(words->hook, (void *)__maxon_thread_callback);

    unsigned char *block = own_block();
    if (block == 0) return -1;
    *(volatile unsigned long long *)block = 1;
    copy_template(block);

    if (!give_templates()) return -1;

    /* What Windows does for a DLL that it loads once the process has threads. */
    run_callbacks(module, DLL_PROCESS_ATTACH, 0);
    return 0;
}
