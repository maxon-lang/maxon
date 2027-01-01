// The source of the libraries of this folder named libfields-* and of fields.dll: a record that a program sends to C, whose
// functions read its fields and report where C has them. Each was made in this folder (Ubuntu clang and lld 18.1.3).
//
// libfields-elf-x64.so:
//   clang-18 --target=x86_64-linux-gnu -fuse-ld=lld -nostdlib -shared -fPIC -O1 -s -fno-asynchronous-unwind-tables -fno-ident -Wl,--build-id=none -Wl,--hash-style=gnu -Wl,-z,noseparate-code -Wl,-z,max-page-size=0x1000 -Wl,-soname,libfields-elf-x64.so -o libfields-elf-x64.so fields.c
// libfields-elf-arm64.so:
//   clang-18 --target=aarch64-linux-gnu -fuse-ld=lld -nostdlib -shared -fPIC -O1 -s -fno-asynchronous-unwind-tables -fno-ident -Wl,--build-id=none -Wl,--hash-style=gnu -Wl,-z,noseparate-code -Wl,-z,max-page-size=0x1000 -Wl,-soname,libfields-elf-arm64.so -o libfields-elf-arm64.so fields.c
// fields.dll:
//   clang-cl-18 --target=x86_64-pc-windows-msvc /c /O1 /GS- /Brepro fields.c
//   lld-link /DLL /NOENTRY /NODEFAULTLIB /Brepro /NOIMPLIB /OUT:fields.dll fields.obj
// libfields-macho-arm64.dylib:
//   clang-18 --target=arm64-apple-macos12 -fuse-ld=lld -dynamiclib -nostdlib -O1 -g0 -fno-ident -Wl,-install_name,@rpath/libfields-macho-arm64.dylib -o libfields-macho-arm64.dylib fields.c

#ifdef _WIN32
#define EXPORTED __declspec(dllexport)
#else
#define EXPORTED
#endif

struct mx_reading
{
    signed char flag;
    int value;
};

struct mx_sample
{
    signed char tag;
    long wide;
    struct mx_reading reading;
    unsigned char name[5];
    const char *text;
    void *address;
    unsigned short last;
};

EXPORTED unsigned short mx_last(const struct mx_sample *sample) { return sample->last; }

EXPORTED int mx_reading_value(const struct mx_sample *sample) { return sample->reading.value; }

EXPORTED int mx_text_byte(const struct mx_sample *sample) { return (unsigned char)sample->text[0]; }

EXPORTED unsigned long long mx_size(void) { return sizeof(struct mx_sample); }

EXPORTED unsigned long long mx_alignment(void) { return _Alignof(struct mx_sample); }

EXPORTED unsigned long long mx_offset(int field)
{
    static const unsigned long long offsets[] = {
        __builtin_offsetof(struct mx_sample, tag),
        __builtin_offsetof(struct mx_sample, wide),
        __builtin_offsetof(struct mx_sample, reading),
        __builtin_offsetof(struct mx_sample, name),
        __builtin_offsetof(struct mx_sample, text),
        __builtin_offsetof(struct mx_sample, address),
        __builtin_offsetof(struct mx_sample, last),
    };

    return offsets[field];
}
