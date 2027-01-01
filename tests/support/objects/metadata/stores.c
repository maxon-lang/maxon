// The source of stores.dll, which has the functions that widgets.winmd gives it. clang and lld-link 18.1.3, made in this folder:
//   clang --target=x86_64-pc-windows-msvc -c -O0 -ffreestanding -fno-stack-protector -o stores.obj stores.c
//   lld-link /DLL /NOENTRY /NODEFAULTLIB /Brepro /NOIMPLIB /OUT:stores.dll stores.obj

#define EXPORTED __declspec(dllexport)

typedef void *HSTORE;
typedef unsigned short WCHAR;

EXPORTED unsigned int OpenStoreW(HSTORE store, const WCHAR *path, unsigned int options, unsigned int access, HSTORE *opened) { return 0; }
EXPORTED unsigned int CloseStore(HSTORE store) { return 0; }
EXPORTED unsigned int QueryStoreText(HSTORE store, WCHAR **text) { return 0; }
EXPORTED void FreeStoreText(void *text) {}
EXPORTED void DiscardLabel(unsigned char *label) {}
EXPORTED unsigned int FlushStore(HSTORE store) { return 0; }
