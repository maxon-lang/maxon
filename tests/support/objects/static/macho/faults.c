// A constructor that crashes, so that no function of the library is ever called.
static int *volatile nowhere;

__attribute__((constructor)) static void fault(void) { *nowhere = 1; }

int faults_never(void) { return 1; }
