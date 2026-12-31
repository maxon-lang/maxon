/* What the open of a type does to its thread-local variables on Linux where their template holds an address that the open
 * writes. The loader gave the opening thread its block before that write, so the held bytes are copied into it again. A
 * thread that the process makes afterwards copies the written template. Any other thread that exists may hold the older
 * bytes, which nothing reaches, so the open is refused while one runs.
 *
 * The system calls are made here and the bytes copied one by one, so that a part gets no name of C by this. */

#include "supplied.h"

#if defined(__x86_64__)
enum { SYS_READ = 0, SYS_CLOSE = 3, SYS_GETDENTS64 = 217, SYS_OPENAT = 257 };
#else
enum { SYS_OPENAT = 56, SYS_CLOSE = 57, SYS_GETDENTS64 = 61, SYS_READ = 63 };
#endif

enum { AT_FDCWD = -100, READ_ONLY_CLOSED_AT_EXEC = 02000000 };
enum { NO_SUCH_FILE = -2, NO_SUCH_TASK = -3 };

/* PF_EXITING in the flags of a task's stat. */
enum { TASK_ENDING = 0x4 };

/* In a task's stat, the flags are past the seventh space after the name in parentheses. */
enum { SPACES_BEFORE_FLAGS = 7 };

typedef struct {
    unsigned long inode;
    long offset;
    unsigned short length;
    unsigned char type;
    char name[];
} directory_entry;

static long system_call(long number, long first, long second, long third)
{
#if defined(__x86_64__)
    long result;
    __asm__ volatile("syscall" : "=a"(result) : "a"(number), "D"(first), "S"(second), "d"(third) : "rcx", "r11", "memory");
    return result;
#else
    register long x8 __asm__("x8") = number;
    register long x0 __asm__("x0") = first;
    register long x1 __asm__("x1") = second;
    register long x2 __asm__("x2") = third;
    __asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2) : "memory");
    return x0;
#endif
}

static unsigned char *thread_pointer(void)
{
    unsigned char *pointer;
#if defined(__x86_64__)
    __asm__("movq %%fs:0, %0" : "=r"(pointer));
#else
    __asm__("mrs %0, tpidr_el0" : "=r"(pointer));
#endif
    return pointer;
}

/* A thread that has been joined, or has ended on its own, may be listed for a moment more: it runs no code of C again. A
 * task whose stat cannot be read for another reason than that it has gone counts as one that runs. */
static int has_ended(long tasks, const char *name)
{
    static const char suffix[] = "/stat";
    char path[32];
    char text[256];
    unsigned long length = 0;

    while (*name != 0 && length < sizeof path - sizeof suffix) path[length++] = *name++;
    for (unsigned long at = 0; at < sizeof suffix; at++) path[length + at] = suffix[at];

    long file = system_call(SYS_OPENAT, tasks, (long)path, READ_ONLY_CLOSED_AT_EXEC);
    if (file < 0) return file == NO_SUCH_FILE || file == NO_SUCH_TASK;
    long bytes = system_call(SYS_READ, file, (long)text, sizeof text);
    system_call(SYS_CLOSE, file, 0, 0);
    if (bytes < 0) return bytes == NO_SUCH_TASK;

    long at = bytes;
    while (at > 0 && text[at - 1] != ')') at--;
    for (int spaces = 0; at < bytes && spaces < SPACES_BEFORE_FLAGS; at++) spaces += text[at] == ' ';

    unsigned long flags = 0;
    while (at < bytes && text[at] >= '0' && text[at] <= '9') flags = flags * 10 + (unsigned long)(text[at++] - '0');
    return (flags & TASK_ENDING) != 0;
}

/* Whether the calling thread is the one thread of the process that runs; not where /proc does not tell. */
static int is_alone(void)
{
    _Alignas(directory_entry) char entries[512];
    long running = 0;
    long bytes;

    long tasks = system_call(SYS_OPENAT, AT_FDCWD, (long)"/proc/self/task", READ_ONLY_CLOSED_AT_EXEC);
    if (tasks < 0) return 0;

    while ((bytes = system_call(SYS_GETDENTS64, tasks, (long)entries, sizeof entries)) > 0) {
        for (long at = 0; at < bytes;) {
            const directory_entry *entry = (const directory_entry *)(entries + at);
            if (entry->name[0] != '.' && !has_ended(tasks, entry->name)) running++;
            at += entry->length;
        }
    }
    system_call(SYS_CLOSE, tasks, 0, 0);

    return bytes == 0 && running == 1;
}

__attribute__((minsize)) int __maxon_thread_open(const thread_words *thread)
{
    unsigned char *block = thread_pointer() + (long)thread->place;
    for (unsigned long at = 0; at < thread->held; at++) block[at] = thread->image[at];

    return is_alone() ? 0 : -2;
}
