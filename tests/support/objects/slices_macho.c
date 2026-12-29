// The source of libslices-macho-universal.dylib, whose slices for arm64 and for arm64e each have a function that the other has
// not. Made in this folder (Apple clang 21):
//   clang -arch arm64 -arch arm64e -mmacosx-version-min=11.0 -dynamiclib -g0 -Wl,-segalign,0x1000 -install_name @rpath/libslices-macho-universal.dylib -o libslices-macho-universal.dylib slices_macho.c

int in_both(int a)
{
    return a;
}

#ifdef __arm64e__
int in_signed(int a)
{
    return a;
}
#else
int in_plain(int a)
{
    return a;
}
#endif
