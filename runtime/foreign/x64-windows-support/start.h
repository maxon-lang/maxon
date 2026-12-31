/* What the members that stand for the start of a program or DLL of Visual C++ share: each holds one initializer of C in
 * .CRT$XIB, which the part runs before every initializer of the library's own, and which a link takes where a member of the
 * library asks for what it does (maxon-bin/objects/select.maxon). */

typedef int(__cdecl *status_initializer)(void);

#pragma section(".CRT$XIB", long, read)

/* The pointer to an initializer. Not static, or the compiler drops a pointer that nothing names. */
#define STARTUP(name, initializer) __declspec(allocate(".CRT$XIB")) const status_initializer name = initializer
