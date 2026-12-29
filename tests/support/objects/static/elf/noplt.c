// Built with -fno-plt: every call of another object goes through the word that holds its address.
#include <stdlib.h>
#include <string.h>
#include "by.h"

int N(noplt_other)(int x);

int N(noplt_number)(const char *text) { return N(noplt_other)(atoi(text)) + (int)strlen(text); }

// A jump through the word, and the word of a function in a register.
int N(noplt_tail)(const char *text) { return atoi(text); }
void *N(noplt_address)(void) { return (void *)atoi; }
