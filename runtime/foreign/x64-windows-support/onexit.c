/* _onexit and at_quick_exit, which ucrtbase does not export: _onexit registers as atexit does and gives the function
 * back. */

typedef int(__cdecl *leaving)(void);

__declspec(dllimport) int __cdecl _crt_atexit(void(__cdecl *function)(void));
__declspec(dllimport) int __cdecl _crt_at_quick_exit(void(__cdecl *function)(void));

leaving __cdecl _onexit(leaving function)
{
    return _crt_atexit((void(__cdecl *)(void))function) == 0 ? function : 0;
}

int __cdecl at_quick_exit(void(__cdecl *function)(void))
{
    return _crt_at_quick_exit(function);
}
