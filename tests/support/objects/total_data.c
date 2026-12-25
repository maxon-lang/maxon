// The source of libtotal-macho-arm64-data.dylib and libtotal-macho-arm64-data.a: functions, one of them in a section that
// the source names, beside variables of every kind. Each was made in this folder (Apple clang 21):
//   clang -arch arm64 -mmacosx-version-min=12.0 -dynamiclib -g0 -fno-asynchronous-unwind-tables -Wl,-segalign,0x1000 -install_name @rpath/libtotal-macho-arm64-data.dylib -o libtotal-macho-arm64-data.dylib total_data.c
//   clang -arch arm64 -mmacosx-version-min=11.0 -c -O1 -g0 -fno-ident -fno-asynchronous-unwind-tables total_data.c
//   libtool -static -D -o libtotal-macho-arm64-data.a total_data.o

int total(int a, int b)
{
    return a + b;
}

// The linker leaves this section without the attribute that says it holds instructions.
__attribute__((section("__TEXT,text_env"))) int total_in_env(int a)
{
    return a + 1;
}

const int total_table[4] = {1, 2, 3, 4};

int total_rows = 3;

int total_empty;

int *const total_pointer = &total_rows;

__thread int total_per_thread;
