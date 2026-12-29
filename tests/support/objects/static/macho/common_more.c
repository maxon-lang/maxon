// Built with -fcommon: the other member's sizes and definitions.
int common_counter;
char common_buffer[300];
int common_definite = 7;
double common_aligned;

int common_other_buffer(void) { return (int)sizeof common_buffer; }
