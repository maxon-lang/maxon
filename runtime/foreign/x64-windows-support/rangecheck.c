/* What a /GS function calls when an index it checks is out of its array. */

#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <intrin.h>

__declspec(noreturn) void __cdecl __report_rangecheckfailure(void)
{
    __fastfail(FAST_FAIL_RANGE_CHECK_FAILURE);
}
