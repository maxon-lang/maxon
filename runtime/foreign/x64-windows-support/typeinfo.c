/* What typeid and type_info need of the C runtime's static part: type_info's table of virtual functions, whose one entry is
 * its deleting destructor, and the list in which __std_type_info_name keeps the names that it makes. cxxnames.txt gives both
 * the names by which C++ asks for them. */

#pragma comment(linker, "/alternatename:__maxon_replaceable_delete=??3@YAXPEAX@Z")

void __cdecl __maxon_replaceable_delete(void *block);

static void *__cdecl delete_type_info(void *type_info, unsigned int flags)
{
    if (flags & 1) __maxon_replaceable_delete(type_info);
    return type_info;
}

void *const __maxon_type_info_vftable[1] = {(void *)delete_type_info};

/* An SLIST_HEADER, which starts empty, as zeros. */
__declspec(align(16)) unsigned long long __maxon_type_info_root_node[2];
