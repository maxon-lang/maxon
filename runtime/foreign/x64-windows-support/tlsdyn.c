/* The initializers of a thread's variables that have constructors, in .CRT$XD*. Each thread runs them once: a new thread as
 * it starts, the thread that opened the type after the part's other initializers, and a thread that had no initializers run
 * for it, at its first use of such a variable, which compiled C guards with __tls_guard. */

#include "threads.h"

__declspec(thread) unsigned char __tls_guard;

/* The name that an object with such a variable asks the linker to include. */
void __stdcall __dyn_tls_init(void *module, unsigned long reason, void *reserved)
{
    (void)module;
    (void)reserved;
    if (reason != DLL_THREAD_ATTACH || __tls_guard != 0) return;

    __tls_guard = 1;
    for (unsigned long long at = 0; at < __maxon_thread_initializer_count; at++)
        if (__maxon_thread_initializers[at] != 0) __maxon_thread_initializers[at]();
}

void __cdecl __dyn_tls_on_demand_init(void)
{
    __dyn_tls_init(0, DLL_THREAD_ATTACH, 0);
}

#pragma section(".CRT$XLC", long, read)

/* Not static, or the compiler drops a pointer that nothing names. */
__declspec(allocate(".CRT$XLC")) const tls_callback __dyn_tls_init_callback = __dyn_tls_init;

#pragma section(".CRT$XCY", long, read)

/* The thread that opened the type runs them after the part's C++ initializers, as a main thread does before main. */
__declspec(allocate(".CRT$XCY")) const initializer __maxon_opening_thread_initializer = __dyn_tls_on_demand_init;
