/* The operator delete of C++, over ucrtbase's allocator. cxxnames.txt gives each function the name by which C++ asks for
 * it, weakly; each form that calls another calls it by that name, so that it calls a library's own too. */

__declspec(dllimport) void __cdecl free(void *block);
__declspec(dllimport) void __cdecl _aligned_free(void *block);

#pragma comment(linker, "/alternatename:__maxon_replaceable_delete=??3@YAXPEAX@Z")
#pragma comment(linker, "/alternatename:__maxon_replaceable_delete_array=??_V@YAXPEAX@Z")
#pragma comment(linker, "/alternatename:__maxon_replaceable_delete_aligned=??3@YAXPEAXW4align_val_t@std@@@Z")
#pragma comment(linker, "/alternatename:__maxon_replaceable_delete_array_aligned=??_V@YAXPEAXW4align_val_t@std@@@Z")

void __cdecl __maxon_replaceable_delete(void *block);
void __cdecl __maxon_replaceable_delete_array(void *block);
void __cdecl __maxon_replaceable_delete_aligned(void *block, unsigned long long alignment);
void __cdecl __maxon_replaceable_delete_array_aligned(void *block, unsigned long long alignment);

void __cdecl __maxon_delete(void *block)
{
    free(block);
}

void __cdecl __maxon_delete_sized(void *block, unsigned long long bytes)
{
    (void)bytes;
    __maxon_replaceable_delete(block);
}

void __cdecl __maxon_delete_nothrow(void *block, const void *tag)
{
    (void)tag;
    __maxon_replaceable_delete(block);
}

void __cdecl __maxon_delete_array(void *block)
{
    __maxon_replaceable_delete(block);
}

void __cdecl __maxon_delete_array_sized(void *block, unsigned long long bytes)
{
    (void)bytes;
    __maxon_replaceable_delete_array(block);
}

void __cdecl __maxon_delete_array_nothrow(void *block, const void *tag)
{
    (void)tag;
    __maxon_replaceable_delete_array(block);
}

void __cdecl __maxon_delete_aligned(void *block, unsigned long long alignment)
{
    (void)alignment;
    _aligned_free(block);
}

void __cdecl __maxon_delete_sized_aligned(void *block, unsigned long long bytes, unsigned long long alignment)
{
    (void)bytes;
    __maxon_replaceable_delete_aligned(block, alignment);
}

void __cdecl __maxon_delete_aligned_nothrow(void *block, unsigned long long alignment, const void *tag)
{
    (void)tag;
    __maxon_replaceable_delete_aligned(block, alignment);
}

void __cdecl __maxon_delete_array_aligned(void *block, unsigned long long alignment)
{
    __maxon_replaceable_delete_aligned(block, alignment);
}

void __cdecl __maxon_delete_array_sized_aligned(void *block, unsigned long long bytes, unsigned long long alignment)
{
    (void)bytes;
    __maxon_replaceable_delete_array_aligned(block, alignment);
}

void __cdecl __maxon_delete_array_aligned_nothrow(void *block, unsigned long long alignment, const void *tag)
{
    (void)tag;
    __maxon_replaceable_delete_array_aligned(block, alignment);
}
