// The source of the libraries of this folder named libhandles-* and of handles.dll: a library that makes handles, whose open
// gives one even when it fails. Each was made in this folder (Ubuntu clang and lld 18.1.3, gcc 13.3.0).
//
// libhandles-elf-x64.so (gcc 13 on x86_64 Linux):
//   gcc -shared -fPIC -nostdlib -O0 -s -fno-asynchronous-unwind-tables -Wl,--build-id=none -Wl,--hash-style=sysv -Wl,-z,noseparate-code -Wl,-z,max-page-size=0x1000 -Wl,-soname,libhandles-elf-x64.so -o libhandles-elf-x64.so handles.c
// libhandles-elf-arm64.so:
//   clang-18 --target=aarch64-linux-gnu -fuse-ld=lld -nostdlib -shared -fPIC -O0 -s -fno-asynchronous-unwind-tables -fno-ident -Wl,--build-id=none -Wl,--hash-style=gnu -Wl,-z,noseparate-code -Wl,-z,max-page-size=0x1000 -Wl,-soname,libhandles-elf-arm64.so -o libhandles-elf-arm64.so handles.c
// handles.dll:
//   clang-cl-18 --target=x86_64-pc-windows-msvc /c /GS- /Brepro handles.c
//   lld-link /DLL /NOENTRY /NODEFAULTLIB /Brepro /NOIMPLIB /OUT:handles.dll handles.obj
// libhandles-macho-arm64.dylib, which links no library: the SDK it records, the target's 12.0, is older than those whose dyld
// refuses such a library.
//   clang-18 --target=arm64-apple-macos12 -fuse-ld=lld -dynamiclib -nostdlib -g0 -Wl,-install_name,@rpath/libhandles-macho-arm64.dylib -o libhandles-macho-arm64.dylib handles.c

#ifdef _WIN32
#define EXPORTED __declspec(dllexport)
#else
#define EXPORTED
#endif

#define SLOTS 16

typedef struct mx_handle mx_handle;

struct mx_handle
{
    int open;
};

static mx_handle slots[SLOTS];

static int open_count;

EXPORTED int mx_open(int fail, mx_handle **out)
{
    for (int at = 0; at < SLOTS; at++) {
        if (!slots[at].open) {
            slots[at].open = 1;
            open_count++;
            *out = &slots[at];
            return fail;
        }
    }

    *out = 0;
    return -1;
}

EXPORTED int mx_close(mx_handle *handle)
{
    if (!handle->open)
        return -1;

    handle->open = 0;
    open_count--;
    return 0;
}

EXPORTED int mx_open_count(void)
{
    return open_count;
}
