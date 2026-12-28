/* atexit, which ucrtbase does not export: its _crt_atexit keeps the program's list and runs it at exit, last first. */

typedef void(__cdecl *leaving)(void);

__declspec(dllimport) int __cdecl _crt_atexit(leaving function);

int __cdecl atexit(leaving function)
{
    return _crt_atexit(function);
}
