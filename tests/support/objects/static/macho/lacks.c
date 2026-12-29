// A call of a function that no library has.
int nobody_has_this(int);

int lacks_call(int x) { return nobody_has_this(x); }
