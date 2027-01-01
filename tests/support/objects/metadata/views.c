// The source of views.dll, which has the functions that widgets.winmd gives it. clang and lld-link 18.1.3, made in this folder:
//   clang --target=x86_64-pc-windows-msvc -c -O0 -ffreestanding -fno-stack-protector -o views.obj views.c
//   lld-link /DLL /NOENTRY /NODEFAULTLIB /Brepro /NOIMPLIB /OUT:views.dll views.obj

#define EXPORTED __declspec(dllexport)

typedef void *HWINDOW;
typedef unsigned short WCHAR;

EXPORTED int EnumWidgetWindows(int (*callback)(HWINDOW, long long), long long param) { return 0; }
EXPORTED int ShowMessageW(HWINDOW owner, const WCHAR *text, const WCHAR *caption, unsigned int style) { return 0; }
EXPORTED int ShowMessageA(HWINDOW owner, const char *text, const char *caption, unsigned int style) { return 0; }
EXPORTED int EnumViewNames(int (*callback)(char *), const void *note) { return 0; }
EXPORTED int GetViewTitleA(HWINDOW view, char *title, int count) { return 0; }
EXPORTED char *DescribeViewA(HWINDOW view, const unsigned int *sizes, unsigned int count) { return 0; }
