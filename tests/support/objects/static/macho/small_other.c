// A second member, which calls the first and defines a common name.
int small_next(int by);

__attribute__((common)) int small_shared;

int small_twice(int by) { return small_next(by) + small_next(by) + small_shared; }
