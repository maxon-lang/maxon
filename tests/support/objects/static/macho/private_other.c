extern __attribute__((visibility("hidden"))) int private_cell;

__attribute__((visibility("hidden"))) int private_add(int value);

__attribute__((visibility("hidden"))) int private_other(int value) { return private_add(value) + private_cell; }
