#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>

typedef unsigned long uLong;
typedef uLong uLongf;
typedef double real;
typedef float single;
typedef _Bool flag;
typedef int32_t id32;

void take_plain(char a, signed char b, unsigned char c, short d, unsigned short e);
void take_wide(int a, unsigned b, long c, unsigned long d, long long e, unsigned long long f);
void take_float(float a, double b, const int c);
bool take_bool(_Bool a, bool b);
void take_exact(int8_t a, uint16_t b, int32_t c, uint64_t d, size_t e, intptr_t f, uintptr_t g, ptrdiff_t h);
wchar_t take_char(wchar_t a);
uLong take_own(uLong a, uLongf b, real c, single d, flag e, id32 f);
void nothing(void);
