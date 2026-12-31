// A callback of .CRT$XLB registered as an ordinary link of Windows needs it: the directive asks for the image's thread-local
// directory, which Maxon makes itself. tls_used.lib is built by clang-cl 18.1.3, in this folder:
//   clang-cl --target=x86_64-pc-windows-msvc /c /O2 /MD /GS- /Brepro tls_used.c
//   llvm-lib /out:tls_used.lib tls_used.obj

__declspec(dllimport) void *__stdcall CreateThread(void *security, unsigned long long stack, unsigned long(__stdcall *body)(void *),
                                                   void *given, unsigned long flags, unsigned long *id);
__declspec(dllimport) unsigned long __stdcall WaitForSingleObject(void *handle, unsigned long milliseconds);
__declspec(dllimport) int __stdcall CloseHandle(void *handle);

#define DLL_PROCESS_ATTACH 1
#define DLL_THREAD_ATTACH 2
#define FOREVER 0xFFFFFFFFUL

#pragma comment(linker, "/include:_tls_used")

static volatile long process_attaches;
static volatile long thread_attaches;

static void __stdcall counted(void *module, unsigned long reason, void *reserved)
{
    (void)module;
    (void)reserved;
    if (reason == DLL_PROCESS_ATTACH) process_attaches++;
    if (reason == DLL_THREAD_ATTACH) thread_attaches++;
}

#pragma section(".CRT$XLB", long, read)

__declspec(allocate(".CRT$XLB")) void(__stdcall *const tls_used_callback)(void *, unsigned long, void *) = counted;

static unsigned long __stdcall nothing(void *given)
{
    (void)given;
    return 0;
}

int tls_used_process_attaches(void) { return process_attaches; }

// The attaches of one thread that it starts and waits for.
int tls_used_thread_attaches(void)
{
    long before = thread_attaches;
    void *thread = CreateThread(0, 0, nothing, 0, 0, 0);
    if (thread == 0) return -1;
    WaitForSingleObject(thread, FOREVER);
    CloseHandle(thread);
    return thread_attaches - before;
}
