// Names that the library keeps to itself: hidden ones that the other member uses, static ones, and one that is marked to be
// kept though nothing names it.
__attribute__((visibility("hidden"))) int private_cell = 4;
__attribute__((visibility("hidden"))) int private_zero;

int private_other(int value);

__attribute__((visibility("hidden"))) int private_add(int value) {
    private_zero += 1;
    return value + private_cell + private_zero;
}

static int local_twice(int value) { return value * 2; }

__attribute__((used)) static int private_kept(void) { return 6; }

__attribute__((noinline)) __attribute__((cold)) static int private_seldom(int value) { return value - 1; }

int private_total(int value) { return local_twice(private_other(value)) + (value < 0 ? private_seldom(value) : 0); }
