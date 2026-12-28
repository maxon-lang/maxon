// The second member of twins.lib, built as twins_a.c says.

__declspec(noinline) static int helper(int x) { return x ^ 0x5a5a; }

int twin_two(int x) { return helper(x); }
