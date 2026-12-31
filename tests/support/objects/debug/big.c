// One record whose member list passes the 0xFF00 bytes that a CodeView record can hold, so that MSVC and clang split it
// into several LF_FIELDLIST records chained by LF_INDEX. 300 members with names of over 240 characters.

#ifdef _MSC_VER
#define EXPORTED __declspec(dllexport)
#else
#define EXPORTED __attribute__((visibility("default")))
#endif

#define S10 xxxxxxxxxx
#define JOIN_(a, b) a##b
#define JOIN(a, b) JOIN_(a, b)
#define S40 JOIN(JOIN(S10, S10), JOIN(S10, S10))
#define S240 JOIN(JOIN(JOIN(S40, S40), JOIN(S40, S40)), JOIN(S40, S40))
#define M(n) int JOIN(S240, n);
#define TEN(n) M(n##0) M(n##1) M(n##2) M(n##3) M(n##4) M(n##5) M(n##6) M(n##7) M(n##8) M(n##9)
#define HUNDRED(n) TEN(n##0) TEN(n##1) TEN(n##2) TEN(n##3) TEN(n##4) TEN(n##5) TEN(n##6) TEN(n##7) TEN(n##8) TEN(n##9)

struct many_members { HUNDRED(1) HUNDRED(2) HUNDRED(3) };

EXPORTED int use_many_members(struct many_members *r) { return (int)sizeof *r; }
