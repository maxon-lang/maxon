// Thread-local variables, which the link refuses.
__thread int tls_zero;
__thread int tls_set = 9;

int tls_next(void) { return tls_zero++ + tls_set++; }
