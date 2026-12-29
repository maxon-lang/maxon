// A function with a version for each feature of the processor, which dyld chooses between: clang lists them in
// __LD,__func_variants.
__attribute__((target_version("default"))) int variants_value(void) { return 1; }
__attribute__((target_version("aes"))) int variants_value(void) { return 2; }

int variants_call(void) { return variants_value(); }
