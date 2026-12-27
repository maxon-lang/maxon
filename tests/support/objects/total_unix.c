// The source of the libraries of this folder named libtotal-*. Each was made in this folder.
//
// libtotal-macho-arm64.dylib (Apple clang 21):
//   clang -arch arm64 -mmacosx-version-min=12.0 -dynamiclib -g0 -install_name @rpath/libtotal-macho-arm64.dylib -o libtotal-macho-arm64.dylib total_unix.c
// libtotal-macho-arm64-without-every-row.dylib, the same library with one function not exported (Apple clang 21):
//   clang -arch arm64 -mmacosx-version-min=12.0 -dynamiclib -g0 -Wl,-unexported_symbol,_total_of_every_row -install_name @rpath/libtotal-macho-arm64.dylib -o libtotal-macho-arm64-without-every-row.dylib total_unix.c
// libtotal-macho-universal.dylib (Apple clang 21):
//   clang -arch arm64 -arch x86_64 -mmacosx-version-min=11.0 -dynamiclib -g0 -Wl,-segalign,0x1000 -install_name @rpath/libtotal-macho-universal.dylib -o libtotal-macho-universal.dylib total_unix.c
// libtotal-elf-x64.so (gcc 13 on x86_64 Linux):
//   gcc -shared -fPIC -nostdlib -O0 -s -fno-asynchronous-unwind-tables -Wl,--build-id=none -Wl,--hash-style=sysv -Wl,-z,noseparate-code -Wl,-z,max-page-size=0x1000 -Wl,-soname,libtotal-elf-x64.so -o libtotal-elf-x64.so total_unix.c
// libtotal-elf-arm64.so (gcc 15 on aarch64 Linux):
//   gcc -shared -fPIC -nostdlib -O0 -s -fno-asynchronous-unwind-tables -Wl,--build-id=none -Wl,--hash-style=gnu -Wl,-z,noseparate-code -Wl,-z,max-page-size=0x1000 -Wl,-soname,libtotal-elf-arm64.so -o libtotal-elf-arm64.so total_unix.c
// libtotal-elf-arm64-no-sections.so (GNU objcopy 2.46):
//   objcopy --strip-section-headers libtotal-elf-arm64.so libtotal-elf-arm64-no-sections.so
// libtotal-elf.a, with a_member_with_a_long_name.c (gcc 13 and GNU Binutils 2.42 on x86_64 Linux):
//   gcc -c -O1 -fno-asynchronous-unwind-tables -fno-pic -fno-ident total_unix.c a_member_with_a_long_name.c
//   ar rcsD libtotal-elf.a total_unix.o a_member_with_a_long_name.o
// libtotal-macho-arm64.a, with a_member_with_a_long_name.c (Apple clang 21):
//   clang -arch arm64 -mmacosx-version-min=11.0 -c -O1 -g0 -fno-ident total_unix.c a_member_with_a_long_name.c
//   libtool -static -D -o libtotal-macho-arm64.a total_unix.o a_member_with_a_long_name.o
// libtotal-macho-universal.a: that archive made as libtotal.a for arm64 and for x86_64, each in a folder of its own, then:
//   lipo -create arm64/libtotal.a x86_64/libtotal.a -output libtotal-macho-universal.a

// Not exported: static.
static int step(int a)
{
    return a + 1;
}

int total(int a, int b)
{
    return a + b;
}

int total_of_every_row(int a)
{
    return total(step(a), a);
}

__attribute__((weak)) int total_weak(int a)
{
    return a;
}

// Not exported: hidden.
__attribute__((visibility("hidden"))) int total_hidden(int a)
{
    return step(a);
}
