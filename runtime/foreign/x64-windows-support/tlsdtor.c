/* The destructors of a thread's objects, which run last first at the thread's end. The thread that opened the type runs
 * them at the process's end, before every function that atexit registered, as the C runtime does for a program's main
 * thread. */

#include "threads.h"

typedef struct destructor {
    struct destructor *next;
    initializer destroys;
} destructor;

__declspec(dllimport) void *__cdecl malloc(unsigned long long bytes);
__declspec(dllimport) void __cdecl free(void *block);
__declspec(dllimport) void __cdecl _register_thread_local_exe_atexit_callback(tls_callback callback);

static __declspec(thread) destructor *registered;

int __cdecl __tlregdtor(initializer destroys)
{
    destructor *added = malloc(sizeof *added);
    if (added == 0) return -1;

    added->destroys = destroys;
    added->next = registered;
    registered = added;
    return 0;
}

/* One that a destructor registers runs too. */
void __stdcall __dyn_tls_dtor(void *module, unsigned long reason, void *reserved)
{
    (void)module;
    (void)reserved;
    if (reason != DLL_THREAD_DETACH && reason != DLL_PROCESS_DETACH) return;

    while (registered != 0) {
        destructor *last = registered;
        initializer destroys = last->destroys;
        registered = last->next;
        free(last);
        destroys();
    }
}

#pragma section(".CRT$XLD", long, read)

__declspec(allocate(".CRT$XLD")) const tls_callback __dyn_tls_dtor_callback = __dyn_tls_dtor;

static void __cdecl destroy_at_exit(void)
{
    _register_thread_local_exe_atexit_callback(__dyn_tls_dtor);
}

#pragma section(".CRT$XCY", long, read)

__declspec(allocate(".CRT$XCY")) const initializer __maxon_exit_destructors_initializer = destroy_at_exit;
