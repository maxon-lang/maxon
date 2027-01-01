// The source of widgets.dll and widgets.pdb, which has the functions that widgets.winmd gives widgets.dll but for LockWidget.
// clang and lld-link 18.1.3, made in this folder:
//   clang --target=x86_64-pc-windows-msvc -c -O0 -ffreestanding -fno-stack-protector -gcodeview -g -ffile-compilation-dir=. -mno-incremental-linker-compatible -o widgets.obj widgets.c
//   lld-link /DLL /NOENTRY /NODEFAULTLIB /Brepro /NOIMPLIB /DEBUG /PDBALTPATH:%_PDB% /PDBSOURCEPATH:C:\\fixtures /OUT:widgets.dll /PDB:widgets.pdb widgets.obj

#define EXPORTED __declspec(dllexport)

typedef void *HANDLE;
typedef unsigned short WCHAR;
typedef struct GUARD {
	unsigned int length;
	void *descriptor;
	int inherit;
} GUARD;

EXPORTED HANDLE OpenWidgetW(const WCHAR *name, unsigned int access, unsigned int share, const GUARD *guard, unsigned int creation, unsigned int flags, HANDLE templated) { return guard ? guard->descriptor : templated; }
EXPORTED HANDLE OpenWidgetA(const char *name, unsigned int access, unsigned int share, const GUARD *guard, unsigned int creation, unsigned int flags, HANDLE templated) { return guard ? guard->descriptor : templated; }
EXPORTED int ReadWidget(HANDLE widget, unsigned char *buffer, unsigned int count, unsigned int *read, void *pending) { return 0; }
EXPORTED int WriteWidget(HANDLE widget, const unsigned char *buffer, unsigned int count) { return 0; }
EXPORTED int CloseWidget(HANDLE object) { return object != 0; }
EXPORTED HANDLE FindFirstWidget(const WCHAR *name) { return 0; }
EXPORTED int FindWidgetClose(HANDLE find) { return find != 0; }
EXPORTED HANDLE StartTimer(void) { return 0; }
EXPORTED int DropTimer(HANDLE timer) { return 0; }
EXPORTED long long GetWidgetSlot(HANDLE widget, int index) { return index; }
EXPORTED void GetWidgetClass(void *id) {}
EXPORTED void *GetCorners(void) { return 0; }
EXPORTED void SetGrid(const unsigned int *grid) {}
EXPORTED int FlushStore(HANDLE widget) { return 0; }
EXPORTED int FormatWidget(WCHAR *text, const WCHAR *format, ...) { return 0; }
EXPORTED int CreateWidgetObject(void **widget) { return 0; }
EXPORTED void MeasureWidget(void *amount) {}
EXPORTED int WaitWidget(HANDLE widget, void *pending) { return 0; }
EXPORTED void SetWidgetOptions(void *options) {}
