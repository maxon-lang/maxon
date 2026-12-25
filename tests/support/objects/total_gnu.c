// The source of libtotal_gnu.dll.a, an import library of GNU's form, and of total_big.lib, an archive of one COFF object of
// the form for more sections than the plain one holds. Both were made in this folder, with total_gnu.def beside it
// (gcc 13 and GNU Binutils 2.42 on x86_64 Linux; objcopy makes the objects):
//   gcc -c -O1 -fno-asynchronous-unwind-tables -fno-pic -fno-ident -o total_elf.o total_gnu.c
//   objcopy -O pe-x86-64 --remove-section=.note.gnu.property --remove-section=.note.GNU-stack total_elf.o total_gnu.o
//   ld -m i386pep -shared -e 0 --no-insert-timestamp -o total_gnu.dll total_gnu.o total_gnu.def --out-implib implib.a
//   objcopy -D implib.a libtotal_gnu.dll.a
//   objcopy -O pe-bigobj-x86-64 --remove-section=.note.gnu.property --remove-section=.note.GNU-stack total_elf.o total_big.o
//   ar rcsD total_big.lib total_big.o

// Variables, which are no functions: one with a value, and a common one, which only an object file has as such.
int total_count = 1;
__attribute__((common)) int total_common;

int total(int a, int b)
{
    return a + b;
}

int total_of_every_row(int a)
{
    return a;
}
