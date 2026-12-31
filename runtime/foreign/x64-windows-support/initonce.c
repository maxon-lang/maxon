/* The names by which std::call_once of MSVC's headers reaches kernel32's one-time initialization, which its static library
 * has and no DLL. */

__declspec(dllimport) int __stdcall InitOnceBeginInitialize(void **once, unsigned long flags, int *pending, void **context);
__declspec(dllimport) int __stdcall InitOnceComplete(void **once, unsigned long flags, void *context);
__declspec(dllimport) __declspec(noreturn) void __cdecl abort(void);

int __stdcall __std_init_once_begin_initialize(void **once, unsigned long flags, int *pending, void **context)
{
    return InitOnceBeginInitialize(once, flags, pending, context);
}

int __stdcall __std_init_once_complete(void **once, unsigned long flags, void *context)
{
    return InitOnceComplete(once, flags, context);
}

/* The headers call it where InitOnceBeginInitialize or InitOnceComplete fails, and count on no return. */
__declspec(noreturn) void __stdcall __std_init_once_link_alternate_names_and_abort(void)
{
    abort();
}

/* The headers call each through its import word. */
const void *const __imp___std_init_once_begin_initialize = (const void *)__std_init_once_begin_initialize;
const void *const __imp___std_init_once_complete = (const void *)__std_init_once_complete;
const void *const __imp___std_init_once_link_alternate_names_and_abort = (const void *)__std_init_once_link_alternate_names_and_abort;
