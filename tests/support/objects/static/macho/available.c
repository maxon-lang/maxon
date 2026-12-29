// What @available and __builtin_available ask at run time, which calls ___isPlatformVersionAtLeast.
int available_on_13(void) {
    if (__builtin_available(macOS 13.0, *)) return 1;
    return 0;
}

int available_on_14(void) {
    if (__builtin_available(macOS 14.4, *)) return 1;
    return 0;
}

int available_on_99(void) {
    if (__builtin_available(macOS 99.0, *)) return 1;
    return 0;
}

int available_elsewhere(void) {
    if (__builtin_available(iOS 99.0, tvOS 99.0, macOS 12.0, *)) return 1;
    return 0;
}
