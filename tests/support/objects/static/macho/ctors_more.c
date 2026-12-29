// A second member of the first archive, whose constructor runs after the first member's, whatever its priority.
void ctors_mark(int digit);

__attribute__((constructor(101))) static void from_more(void) { ctors_mark(5); }

int ctors_more(void) { return 1; }
