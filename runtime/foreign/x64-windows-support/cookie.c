/* The cookie that compiled C keeps beside a buffer on the stack, and the initializer that sets it. The initializer
 * stands in .CRT$XIB, so that the part runs it before every initializer of the library's own C. No function that checks
 * the cookie may be running while it does: such a function would compare against the value it did not store. */

#define WIN32_LEAN_AND_MEAN
#include <windows.h>

/* The value until the initializer has run. The top 16 bits of a cookie are zero, so that no copy of a string can write
 * the whole of one. */
#define INITIAL_COOKIE 0x00004D61786F6E47ULL
#define COOKIE_BITS 0x0000FFFFFFFFFFFFULL

unsigned __int64 __security_cookie = INITIAL_COOKIE;

static int __cdecl set_security_cookie(void)
{
    FILETIME now;
    LARGE_INTEGER counter;
    unsigned __int64 cookie;

    GetSystemTimeAsFileTime(&now);
    cookie = ((unsigned __int64)now.dwHighDateTime << 32) | now.dwLowDateTime;
    cookie ^= GetCurrentThreadId();
    cookie ^= (unsigned __int64)GetCurrentProcessId() << 16;
    QueryPerformanceCounter(&counter);
    cookie ^= (unsigned __int64)counter.QuadPart ^ ((unsigned __int64)counter.QuadPart << 32);
    cookie ^= (unsigned __int64)&cookie;
    cookie &= COOKIE_BITS;

    if (cookie == 0 || cookie == INITIAL_COOKIE) cookie = INITIAL_COOKIE + 1;

    __security_cookie = cookie;
    return 0;
}

typedef int(__cdecl *status_initializer)(void);

#pragma section(".CRT$XIB", long, read)

/* Not static, or the compiler drops a pointer that nothing names. */
__declspec(allocate(".CRT$XIB")) const status_initializer __security_cookie_initializer = set_security_cookie;
