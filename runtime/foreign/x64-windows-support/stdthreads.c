/* What the static part of Visual C++'s standard library has of std::shared_mutex, std::this_thread::sleep_for and the
 * timed waits of std::condition_variable: the rest of its threads is in msvcp140.dll, whose objects these read. */

typedef unsigned long long u64;

__declspec(dllimport) void __stdcall AcquireSRWLockExclusive(void **lock);
__declspec(dllimport) void __stdcall AcquireSRWLockShared(void **lock);
__declspec(dllimport) unsigned char __stdcall TryAcquireSRWLockExclusive(void **lock);
__declspec(dllimport) unsigned char __stdcall TryAcquireSRWLockShared(void **lock);
__declspec(dllimport) void __stdcall ReleaseSRWLockExclusive(void **lock);
__declspec(dllimport) void __stdcall ReleaseSRWLockShared(void **lock);
__declspec(dllimport) void __stdcall Sleep(unsigned long milliseconds);
__declspec(dllimport) int __stdcall SleepConditionVariableSRW(void **variable, void **lock, unsigned long milliseconds,
                                                              unsigned long flags);
__declspec(dllimport) u64 __stdcall GetTickCount64(void);
__declspec(dllimport) unsigned long __stdcall GetCurrentThreadId(void);

/* _Thrd_result */
#define THREAD_SUCCESS 0
#define THREAD_TIMED_OUT 2

/* The mutex and the condition variable of msvcp140.dll. */
typedef struct {
    int type;
    void *unused;
    void *lock;
    unsigned char rest_of_lock[48];
    long owner;
    int count;
} standard_mutex;

typedef struct {
    void *unused;
    void *variable;
} standard_condition;

void __cdecl _Smtx_lock_exclusive(void **lock)
{
    AcquireSRWLockExclusive(lock);
}

void __cdecl _Smtx_lock_shared(void **lock)
{
    AcquireSRWLockShared(lock);
}

int __cdecl _Smtx_try_lock_exclusive(void **lock)
{
    return TryAcquireSRWLockExclusive(lock);
}

int __cdecl _Smtx_try_lock_shared(void **lock)
{
    return TryAcquireSRWLockShared(lock);
}

void __cdecl _Smtx_unlock_exclusive(void **lock)
{
    ReleaseSRWLockExclusive(lock);
}

void __cdecl _Smtx_unlock_shared(void **lock)
{
    ReleaseSRWLockShared(lock);
}

void __stdcall _Thrd_sleep_for(unsigned long milliseconds)
{
    Sleep(milliseconds);
}

/* A wait that ends early and has not lasted its time is a success, after which the caller looks again. */
static int timed_wait(standard_condition *condition, standard_mutex *mutex, unsigned long milliseconds, int checked)
{
    int result = THREAD_SUCCESS;
    u64 start = checked ? GetTickCount64() : 0;

    mutex->owner = -1;
    mutex->count--;
    if (!SleepConditionVariableSRW(&condition->variable, &mutex->lock, milliseconds, 0) &&
        (!checked || GetTickCount64() - start >= milliseconds))
        result = THREAD_TIMED_OUT;
    mutex->owner = (long)GetCurrentThreadId();
    mutex->count++;
    return result;
}

int __stdcall _Cnd_timedwait_for(standard_condition *condition, standard_mutex *mutex, unsigned int milliseconds)
{
    return timed_wait(condition, mutex, milliseconds, 1);
}

int __stdcall _Cnd_timedwait_for_unchecked(standard_condition *condition, standard_mutex *mutex,
                                           unsigned int milliseconds)
{
    return timed_wait(condition, mutex, milliseconds, 0);
}
