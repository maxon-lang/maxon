/* The initialization of function-local statics once for all threads, as compiled C asks for it. A static's word holds 0 until
 * it is initialized, -1 while a thread initializes it, and then the epoch at which that ended. A thread has seen every
 * static whose epoch its own has reached, so compiled C calls _Init_thread_header only for one whose word is above the
 * thread's epoch. */

#define BEING_INITIALIZED (-1)
#define UNINITIALIZED 0
#define EPOCH_START (-2147483647 - 1)
#define FOREVER 0xFFFFFFFFUL

__declspec(dllimport) void __stdcall AcquireSRWLockExclusive(void **lock);
__declspec(dllimport) void __stdcall ReleaseSRWLockExclusive(void **lock);
__declspec(dllimport) int __stdcall SleepConditionVariableSRW(void **changed, void **lock, unsigned long milliseconds, unsigned long flags);
__declspec(dllimport) void __stdcall WakeAllConditionVariable(void **changed);

int _Init_global_epoch = EPOCH_START;
__declspec(thread) int _Init_thread_epoch = EPOCH_START;

static void *statics_lock;
static void *statics_changed;

/* Leaves -1 in the word for the caller to initialize the static, or has the thread know that it is initialized. */
void __cdecl _Init_thread_header(int *word)
{
    AcquireSRWLockExclusive(&statics_lock);
    while (*word == BEING_INITIALIZED) SleepConditionVariableSRW(&statics_changed, &statics_lock, FOREVER, 0);

    if (*word == UNINITIALIZED) *word = BEING_INITIALIZED;
    else _Init_thread_epoch = _Init_global_epoch;
    ReleaseSRWLockExclusive(&statics_lock);
}

void __cdecl _Init_thread_footer(int *word)
{
    AcquireSRWLockExclusive(&statics_lock);
    *word = ++_Init_global_epoch;
    _Init_thread_epoch = _Init_global_epoch;
    ReleaseSRWLockExclusive(&statics_lock);
    WakeAllConditionVariable(&statics_changed);
}

/* The initializer threw: another thread may try. */
void __cdecl _Init_thread_abort(int *word)
{
    AcquireSRWLockExclusive(&statics_lock);
    *word = UNINITIALIZED;
    ReleaseSRWLockExclusive(&statics_lock);
    WakeAllConditionVariable(&statics_changed);
}
