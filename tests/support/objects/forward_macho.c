// The source of libforward-macho-arm64.dylib, which re-exports the whole of librow-cpp-macho-arm64.dylib and one function,
// total, of libtotal-macho-arm64.dylib under a second name. Made in this folder (Apple clang 21):
//   clang -arch arm64 -mmacosx-version-min=12.0 -dynamiclib -g0 -Wl,-segalign,0x1000 -Wl,-reexport_library,librow-cpp-macho-arm64.dylib libtotal-macho-arm64.dylib -Wl,-alias,_total,_total_again -install_name @rpath/libforward-macho-arm64.dylib -o libforward-macho-arm64.dylib forward_macho.c

int total_of_every_row_forward(int a)
{
    return a;
}
