// What asm.a writes in data alone, held to what each word is to be. Each function answers a bit for every word that is right, from
// the lowest on.
#include <stdio.h>

long asm_add(long a, long b);
long asm_flat_value(void);
extern char asm_cells[];
extern long asm_words[], asm_flat_number;
extern struct {
    int cells, add, number, past_cells, word_of_puts, length;
    long add_far, cells_far;
} asm_distances;
extern struct {
    int number, value;
    long secret;
} asm_flat_words;
extern long asm_common[];

// Addresses with addends, of the same member, of the other and of the system, and an absolute number.
int rows_words(void) {
    const long due[] = {(long)asm_add, (long)asm_add + 8, (long)asm_cells - 8, (long)asm_cells + 16, (long)&asm_flat_number, (long)puts, 42};
    int right = 0;
    for (int i = 0; i < 7; i++) right |= (asm_words[i] == due[i]) << i;
    return right;
}

static long at(const int *distance) { return (long)distance + *distance; }

// Distances of 4 and 8 bytes, the fifth to a word that holds an address.
int rows_distances(void) {
    int right = 0;
    right |= ((long)&asm_distances + asm_distances.cells == (long)asm_cells) << 0;
    right |= (at(&asm_distances.add) == (long)asm_add) << 1;
    right |= (at(&asm_distances.number) == (long)&asm_flat_number) << 2;
    right |= (at(&asm_distances.past_cells) == (long)asm_cells + 4) << 3;
    right |= (*(const long *)at(&asm_distances.word_of_puts) == (long)puts) << 4;
    right |= (asm_distances.length == sizeof asm_distances) << 5;
    right |= ((long)&asm_distances.add_far + asm_distances.add_far == (long)asm_add) << 6;
    right |= (asm_distances.cells_far == (long)asm_cells - (long)asm_words) << 7;
    return right;
}

// The words of an object that is not cut at its names, and a common name of an assembler's.
int rows_flat(void) {
    int right = 0;
    right |= ((long)&asm_flat_words + asm_flat_words.number == (long)&asm_flat_number) << 0;
    right |= ((long)&asm_flat_words + asm_flat_words.value == (long)asm_flat_value) << 1;
    right |= (asm_flat_words.secret == 43) << 2;
    right |= (asm_common[0] == 0 && asm_common[2] == 0 && ((long)asm_common & 7) == 0) << 3;
    return right;
}
