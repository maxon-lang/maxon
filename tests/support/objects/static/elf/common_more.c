// Built with -fcommon.
#include "by.h"

int N(common_counter);
char N(common_buffer)[300];
int N(common_definite) = 7;
double N(common_aligned);

int N(common_other_buffer)(void) { return (int)sizeof N(common_buffer); }
