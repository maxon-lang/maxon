// A constructor that writes to address 0.
static int *volatile nowhere;

__attribute__((constructor)) static void fall(void) { *nowhere = 1; }

int starts_crash(void) { return 0; }
