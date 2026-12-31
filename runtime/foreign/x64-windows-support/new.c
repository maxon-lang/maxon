/* The operator new of C++, which no DLL has, over ucrtbase's allocator. cxxnames.txt gives each function the name by which
 * C++ asks for it, weakly, so that a library's own operator takes its place; the forms that call another call it by that
 * name, so that they call a library's own too. An operator new that finds no memory and no handler that frees some throws
 * std::bad_alloc through msvcp140.dll, which the type then has to name, or std::bad_array_new_length where the size is
 * that of an array too large for any (badlength.cpp). */

#define CPP_EXCEPTION 0xE06D7363UL

/* The size that cl asks for where the bytes of an array are more than a size_t holds. */
#define NO_SIZE (~0ULL)

/* The code of the exception that a filter of __except is asked about. */
unsigned long __cdecl _exception_code(void);

__declspec(dllimport) void *__cdecl malloc(unsigned long long bytes);
__declspec(dllimport) void *__cdecl _aligned_malloc(unsigned long long bytes, unsigned long long alignment);
__declspec(dllimport) int __cdecl _callnewh(unsigned long long bytes);

/* msvcp140's std::_Xbad_alloc, and the operators that others call. */
#pragma comment(linker, "/alternatename:__maxon_throw_bad_alloc=?_Xbad_alloc@std@@YAXXZ")
#pragma comment(linker, "/alternatename:__maxon_replaceable_new=??2@YAPEAX_K@Z")
#pragma comment(linker, "/alternatename:__maxon_replaceable_new_array=??_U@YAPEAX_K@Z")
#pragma comment(linker, "/alternatename:__maxon_replaceable_new_aligned=??2@YAPEAX_KW4align_val_t@std@@@Z")
#pragma comment(linker, "/alternatename:__maxon_replaceable_new_array_aligned=??_U@YAPEAX_KW4align_val_t@std@@@Z")

__declspec(noreturn) void __cdecl __maxon_throw_bad_alloc(void);
__declspec(noreturn) void __cdecl __maxon_throw_bad_array_new_length(void);
void *__cdecl __maxon_replaceable_new(unsigned long long bytes);
void *__cdecl __maxon_replaceable_new_array(unsigned long long bytes);
void *__cdecl __maxon_replaceable_new_aligned(unsigned long long bytes, unsigned long long alignment);
void *__cdecl __maxon_replaceable_new_array_aligned(unsigned long long bytes, unsigned long long alignment);

static __declspec(noreturn) void refuse(unsigned long long bytes)
{
    if (bytes == NO_SIZE) __maxon_throw_bad_array_new_length();
    __maxon_throw_bad_alloc();
}

void *__cdecl __maxon_new(unsigned long long bytes)
{
    for (;;) {
        void *block = malloc(bytes);
        if (block != 0) return block;
        if (_callnewh(bytes) == 0) refuse(bytes);
    }
}

void *__cdecl __maxon_new_aligned(unsigned long long bytes, unsigned long long alignment)
{
    for (;;) {
        void *block = _aligned_malloc(bytes, alignment);
        if (block != 0) return block;
        if (_callnewh(bytes) == 0) refuse(bytes);
    }
}

void *__cdecl __maxon_new_array(unsigned long long bytes)
{
    return __maxon_replaceable_new(bytes);
}

void *__cdecl __maxon_new_array_aligned(unsigned long long bytes, unsigned long long alignment)
{
    return __maxon_replaceable_new_aligned(bytes, alignment);
}

/* A nothrow form gives 0 where the form that it calls throws. */
void *__cdecl __maxon_new_nothrow(unsigned long long bytes, const void *tag)
{
    (void)tag;
    __try {
        return __maxon_replaceable_new(bytes);
    } __except (_exception_code() == CPP_EXCEPTION) {
        return 0;
    }
}

void *__cdecl __maxon_new_array_nothrow(unsigned long long bytes, const void *tag)
{
    (void)tag;
    __try {
        return __maxon_replaceable_new_array(bytes);
    } __except (_exception_code() == CPP_EXCEPTION) {
        return 0;
    }
}

void *__cdecl __maxon_new_aligned_nothrow(unsigned long long bytes, unsigned long long alignment, const void *tag)
{
    (void)tag;
    __try {
        return __maxon_replaceable_new_aligned(bytes, alignment);
    } __except (_exception_code() == CPP_EXCEPTION) {
        return 0;
    }
}

void *__cdecl __maxon_new_array_aligned_nothrow(unsigned long long bytes, unsigned long long alignment, const void *tag)
{
    (void)tag;
    __try {
        return __maxon_replaceable_new_array_aligned(bytes, alignment);
    } __except (_exception_code() == CPP_EXCEPTION) {
        return 0;
    }
}
