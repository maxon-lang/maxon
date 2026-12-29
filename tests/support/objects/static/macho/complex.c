// Products and quotients of complex numbers. The quotients call ___divdc3 and ___divsc3, which no library of macOS has.
double complex_quotient(double a, double b, double c, double d, int part) {
    volatile _Complex double quotient = __builtin_complex(a, b) / __builtin_complex(c, d);
    return part ? __imag__ quotient : __real__ quotient;
}

double complex_product(double a, double b, double c, double d, int part) {
    volatile _Complex double product = __builtin_complex(a, b) * __builtin_complex(c, d);
    return part ? __imag__ product : __real__ product;
}

float complex_quotient_float(float a, float b, float c, float d, int part) {
    volatile _Complex float quotient = __builtin_complex(a, b) / __builtin_complex(c, d);
    return part ? __imag__ quotient : __real__ quotient;
}

float complex_product_float(float a, float b, float c, float d, int part) {
    volatile _Complex float product = __builtin_complex(a, b) * __builtin_complex(c, d);
    return part ? __imag__ product : __real__ product;
}
