// The source of libtotal-elf-arm64-versions.so, which was made in this folder, with total_versions.map beside it
// (gcc 15 on aarch64 Linux):
//   gcc -shared -fPIC -nostdlib -O0 -s -fno-asynchronous-unwind-tables -Wl,--build-id=none -Wl,--hash-style=gnu -Wl,-z,noseparate-code -Wl,-z,max-page-size=0x1000 -Wl,--version-script=total_versions.map -Wl,-soname,libtotal-elf-arm64-versions.so -o libtotal-elf-arm64-versions.so total_versions.c

// total_default has a default version alone, total_both a hidden one and a default one, total_old_only a hidden one alone,
// which dlsym does not find. total_table and total_per_thread are variables, total_at_zero an absolute symbol whose address
// dlsym gives as null, and total_untyped a function that assembly gives no type.
__asm__(".symver total_newest, total_default@@TOTAL_2.0");
__asm__(".symver total_both_first, total_both@TOTAL_1.0");
__asm__(".symver total_both_second, total_both@@TOTAL_2.0");
__asm__(".symver total_gone, total_old_only@TOTAL_1.0");

int total_table[4] = {1};
__thread int total_per_thread;
__asm__(".globl total_at_zero\n.set total_at_zero, 0");
__asm__(".pushsection .text\n.globl total_untyped\ntotal_untyped:\nret\n.popsection");

int total_newest(int a)
{
    return a;
}

int total_both_first(int a)
{
    return a + 1;
}

int total_both_second(int a)
{
    return a + 2;
}

int total_gone(int a)
{
    return a + 3;
}
