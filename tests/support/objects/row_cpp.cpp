// The source of librow-cpp-macho-arm64.dylib, a library with a C++ function. Made in this folder (Apple clang 21):
//   clang++ -arch arm64 -mmacosx-version-min=12.0 -dynamiclib -g0 -nostdlib++ -Wl,-segalign,0x1000 -install_name @rpath/librow-cpp-macho-arm64.dylib -o librow-cpp-macho-arm64.dylib row_cpp.cpp

int total(int a, int b)
{
    return a + b;
}

extern "C" int total_of_every_row(int a)
{
    return total(a, a);
}
