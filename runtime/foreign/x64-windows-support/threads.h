/* What the members for the thread-local variables of a static library share. */

#define DLL_PROCESS_DETACH 0
#define DLL_PROCESS_ATTACH 1
#define DLL_THREAD_ATTACH 2
#define DLL_THREAD_DETACH 3

/* A callback of .CRT$XL*, which the system runs for each thread. */
typedef void(__stdcall *tls_callback)(void *module, unsigned long reason, void *reserved);

/* A function of .CRT$XC* or .CRT$XD*, and one that destroys a thread-local object. */
typedef void(__cdecl *initializer)(void);

/* The initializers of the type's thread-local variables (.CRT$XD*), which each thread runs (tls.c). */
extern const initializer *__maxon_thread_initializers;
extern unsigned long long __maxon_thread_initializer_count;
