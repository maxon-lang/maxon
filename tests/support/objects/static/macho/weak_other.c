// A definition of a name that weak.c imports weakly, in a member that nothing else names.
int weak_elsewhere(int x) { return x * 2; }
int weak_fetch_elsewhere(void) { return 7; }
