/* The objects and the empty functions that compiled C and C++ name and no DLL has. cxxnames.txt gives those of C++ the
 * names by which it asks for them. */

/* std::nothrow, whose type is empty. */
const unsigned char __maxon_nothrow = 0;

/* HUGE_VAL of an older math.h: infinity. */
const unsigned long long _HUGE = 0x7FF0000000000000ULL;

/* What the destructor of an array of objects calls to free it where nothing in the program uses ::delete, so that it is
 * never to be called with an array. */
void __cdecl __maxon_empty_global_delete(void)
{
}
