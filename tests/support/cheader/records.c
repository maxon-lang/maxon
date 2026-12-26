/* Records whose layout the header reader must give as the target's compiler does, or not at all. layouts.<target>.tsv holds what
 * the compilers of each target answer to the queries below (`probes layouts`); a query that two of them answer differently is
 * one that the reader does not decide. The file includes nothing, so that any compiler reads it with no C library.
 *
 * With MAXON_LAYOUT_QUERIES each query is a constant that holds its name and its value; without it, it is nothing. */

#if defined(_MSC_VER) && !defined(__clang__)
#define CL_ONLY 1
#endif

#if defined(MAXON_LAYOUT_QUERIES)
#define MAXON_JOIN_TEXT(a, b) a##b
#define MAXON_JOIN(a, b) MAXON_JOIN_TEXT(a, b)
#define MAXON_QUERY(label, value)                                                                                               \
  const struct {                                                                                                                \
    char mark[96];                                                                                                              \
    unsigned char bytes[4];                                                                                                     \
  } MAXON_JOIN(maxon_query_, __COUNTER__) = {label,                                                                             \
                                             {(unsigned char)(value), (unsigned char)((value) >> 8),                            \
                                              (unsigned char)((value) >> 16), (unsigned char)((value) >> 24)}};
#define SIZE_OF(type) MAXON_QUERY("MXLQ|" #type "|size", sizeof(type))
#define ALIGN_OF(type) MAXON_QUERY("MXLQ|" #type "|align", _Alignof(type))
#if defined(CL_ONLY)
#define OFFSET_OF(type, member) MAXON_QUERY("MXLQ|" #type "|offset " #member, (unsigned long long)&(((type *)0)->member))
#else
#define OFFSET_OF(type, member) MAXON_QUERY("MXLQ|" #type "|offset " #member, __builtin_offsetof(type, member))
#endif
#else
#define SIZE_OF(type)
#define ALIGN_OF(type)
#define OFFSET_OF(type, member)
#endif

#define LAYOUT(type) SIZE_OF(type) ALIGN_OF(type)

/* Plain records, pointers and long and wide types. */

struct basic { char c; int i; short s; };
LAYOUT(struct basic) OFFSET_OF(struct basic, i) OFFSET_OF(struct basic, s)

struct longs { char c; long l; char d; long long q; char e; unsigned long u; };
LAYOUT(struct longs) OFFSET_OF(struct longs, l) OFFSET_OF(struct longs, q) OFFSET_OF(struct longs, u)

struct pointers { char c; void *p; int (*f)(int); const char *const *pp; char d; };
LAYOUT(struct pointers) OFFSET_OF(struct pointers, p) OFFSET_OF(struct pointers, f) OFFSET_OF(struct pointers, d)

struct floats { char c; float f; char d; double g; };
LAYOUT(struct floats) OFFSET_OF(struct floats, f) OFFSET_OF(struct floats, g)

struct long_double { char c; long double x; };
LAYOUT(struct long_double) OFFSET_OF(struct long_double, x)

struct bools { _Bool a; char c; _Bool b; int i; signed char s; unsigned short u; };
LAYOUT(struct bools) OFFSET_OF(struct bools, b) OFFSET_OF(struct bools, i) OFFSET_OF(struct bools, u)

struct arrays { char c[3]; short s[5]; int i[2][3]; char tail; };
LAYOUT(struct arrays) OFFSET_OF(struct arrays, s) OFFSET_OF(struct arrays, i) OFFSET_OF(struct arrays, tail)

struct tail { int i; char c; };
LAYOUT(struct tail) SIZE_OF(struct tail[3])

struct nested { char c; struct tail t; char d; };
LAYOUT(struct nested) OFFSET_OF(struct nested, t) OFFSET_OF(struct nested, d)

struct nested_arrays { struct tail t[3]; char c; };
LAYOUT(struct nested_arrays) OFFSET_OF(struct nested_arrays, c)

struct deep { struct nested n; struct nested_arrays a[2]; long long q; };
LAYOUT(struct deep) OFFSET_OF(struct deep, a) OFFSET_OF(struct deep, q)

struct wide_literals { char l[sizeof(L'a')]; char u[sizeof(u'a')]; char uu[sizeof(U'a')]; char tail; };
LAYOUT(struct wide_literals) OFFSET_OF(struct wide_literals, u) OFFSET_OF(struct wide_literals, uu) OFFSET_OF(struct wide_literals, tail)

struct long_constants { char hex_long[sizeof(0xffffffffL)]; char hex[sizeof(0xffffffff)]; char decimal[sizeof(4294967295)]; };
LAYOUT(struct long_constants) OFFSET_OF(struct long_constants, hex) OFFSET_OF(struct long_constants, decimal)

#if !defined(CL_ONLY)
struct int_128 { char c; __int128 q; };
LAYOUT(struct int_128) OFFSET_OF(struct int_128, q)

struct complex_members { char c; float _Complex f; double _Complex d; };
LAYOUT(struct complex_members) OFFSET_OF(struct complex_members, f) OFFSET_OF(struct complex_members, d)

typedef int four_ints __attribute__((vector_size(16)));
struct vector_member { char c; four_ints v; };
LAYOUT(struct vector_member) OFFSET_OF(struct vector_member, v)
#endif

/* Unions and anonymous members. */

union small_union { char c[5]; int i; };
LAYOUT(union small_union)

union wide_union { long long q; char c[9]; };
LAYOUT(union wide_union)

struct has_union { char c; union small_union u; char d; };
LAYOUT(struct has_union) OFFSET_OF(struct has_union, u) OFFSET_OF(struct has_union, d)

struct anonymous_union { char c; union { int i; double d; }; char e; };
LAYOUT(struct anonymous_union) OFFSET_OF(struct anonymous_union, i) OFFSET_OF(struct anonymous_union, d) OFFSET_OF(struct anonymous_union, e)

struct anonymous_struct { char c; struct { short a; int b; }; char e; };
LAYOUT(struct anonymous_struct) OFFSET_OF(struct anonymous_struct, a) OFFSET_OF(struct anonymous_struct, b) OFFSET_OF(struct anonymous_struct, e)

struct anonymous_nested { struct { char x; union { short y; long long z; }; }; char w; };
LAYOUT(struct anonymous_nested) OFFSET_OF(struct anonymous_nested, y) OFFSET_OF(struct anonymous_nested, z) OFFSET_OF(struct anonymous_nested, w)

union anonymous_in_union { struct { char a; int b; }; double d; };
LAYOUT(union anonymous_in_union) OFFSET_OF(union anonymous_in_union, b)

struct tagged_member { struct tagged_inside { int a; }; int b; };
LAYOUT(struct tagged_member) OFFSET_OF(struct tagged_member, b)

/* Enums. */

enum small { SMALL_A, SMALL_B };
struct with_enum { char c; enum small e; };
LAYOUT(enum small) LAYOUT(struct with_enum) OFFSET_OF(struct with_enum, e)

enum negative { NEGATIVE = -1, POSITIVE = 1 };
LAYOUT(enum negative)

enum int_limit { INT_LIMIT = 0x7fffffff };
LAYOUT(enum int_limit)

enum past_int { PAST_INT = 0x80000000u };
LAYOUT(enum past_int)

enum past_32_bits { PAST_32_BITS = 0x100000000LL };
struct with_wide_enum { char c; enum past_32_bits e; char d; };
LAYOUT(enum past_32_bits) LAYOUT(struct with_wide_enum) OFFSET_OF(struct with_wide_enum, d)

#if !defined(CL_ONLY)
enum fixed_byte : unsigned char { FIXED_BYTE };
struct with_fixed_enum { char c; enum fixed_byte e; char d; };
LAYOUT(enum fixed_byte) LAYOUT(struct with_fixed_enum)

enum __attribute__((packed)) packed_enum { PACKED_ENUM = 200 };
struct with_packed_enum { char c; enum packed_enum e; char d; };
LAYOUT(enum packed_enum) LAYOUT(struct with_packed_enum)
#endif

/* Flexible ends. */

struct flexible { int n; char data[]; };
LAYOUT(struct flexible) OFFSET_OF(struct flexible, data)

struct zero_end { int n; short data[0]; };
LAYOUT(struct zero_end) OFFSET_OF(struct zero_end, data)

struct one_end { int n; char data[1]; };
LAYOUT(struct one_end) OFFSET_OF(struct one_end, data)

struct flexible_aligned { char c; double d[]; };
LAYOUT(struct flexible_aligned) OFFSET_OF(struct flexible_aligned, d)

/* #pragma pack. */

#pragma pack(1)
struct pack_1 { char c; int i; short s; double d; };
#pragma pack(2)
struct pack_2 { char c; int i; short s; double d; };
#pragma pack(4)
struct pack_4 { char c; int i; short s; double d; };
#pragma pack(8)
struct pack_8 { char c; int i; long long q; };
#pragma pack(16)
struct pack_16 { char c; int i; long long q; };
#pragma pack()
struct pack_reset { char c; int i; };
LAYOUT(struct pack_1) OFFSET_OF(struct pack_1, i) OFFSET_OF(struct pack_1, d)
LAYOUT(struct pack_2) OFFSET_OF(struct pack_2, i) OFFSET_OF(struct pack_2, d)
LAYOUT(struct pack_4) OFFSET_OF(struct pack_4, d)
LAYOUT(struct pack_8) OFFSET_OF(struct pack_8, q)
LAYOUT(struct pack_16) OFFSET_OF(struct pack_16, q)
LAYOUT(struct pack_reset)

#pragma pack(push, 1)
struct pushed { char c; int i; };
#pragma pack(pop)
struct popped { char c; int i; };
LAYOUT(struct pushed) LAYOUT(struct popped)

#pragma pack(push)
#pragma pack(2)
struct pushed_bare { char c; int i; };
#pragma pack(pop)
struct popped_bare { char c; int i; };
LAYOUT(struct pushed_bare) LAYOUT(struct popped_bare)

#pragma pack(push, outer, 2)
#pragma pack(push, 1)
struct pushed_twice { char c; int i; };
#pragma pack(pop, outer)
struct popped_named { char c; int i; };
LAYOUT(struct pushed_twice) LAYOUT(struct popped_named)

#pragma pack(push, 4)
#pragma pack(push, 1)
#pragma pack(pop, unknown_name)
struct popped_unknown { char c; double d; };
#pragma pack()
#pragma pack(pop)
#pragma pack(pop)
#pragma pack()
LAYOUT(struct popped_unknown)

#pragma pack(push, 1)
#pragma pack(pop, 2)
struct popped_to_value { char c; int i; };
#pragma pack(pop)
#pragma pack()
LAYOUT(struct popped_to_value)

#pragma pack(1)
#pragma pack(0)
struct pack_zero { char c; int i; };
#pragma pack()
LAYOUT(struct pack_zero)

#pragma pack(1)
#pragma pack(3)
struct pack_three { char c; int i; };
#pragma pack()
LAYOUT(struct pack_three)

_Pragma("pack(1)")
struct pack_operator { char c; int i; };
_Pragma("pack()")
LAYOUT(struct pack_operator)

#if defined(CL_ONLY)
__pragma(pack(push, 1))
struct pack_keyword { char c; int i; };
__pragma(pack(pop))
LAYOUT(struct pack_keyword)
#endif

struct pack_inside_opens { char c;
#pragma pack(1)
  int i; };
#pragma pack()
LAYOUT(struct pack_inside_opens)

#pragma pack(1)
struct pack_inside_closes { char c; int i;
#pragma pack()
};
LAYOUT(struct pack_inside_closes)

struct unpacked_inner { char c; int i; };
#pragma pack(1)
struct packed_outer { char c; struct unpacked_inner in; char d; };
union packed_union { char c[5]; int i; };
struct packed_arrays { char c; int i[3]; void *p; };
#pragma pack()
LAYOUT(struct packed_outer) OFFSET_OF(struct packed_outer, in) OFFSET_OF(struct packed_outer, d)
LAYOUT(union packed_union)
LAYOUT(struct packed_arrays) OFFSET_OF(struct packed_arrays, i) OFFSET_OF(struct packed_arrays, p)

#pragma pack(1)
#pragma pack(32)
struct pack_thirty_two { char c; int i; };
#pragma pack()
LAYOUT(struct pack_thirty_two)

#pragma pack(2)
#pragma pack(pop)
struct popped_empty { char c; int i; };
#pragma pack()
LAYOUT(struct popped_empty)

#pragma options align = packed
struct options_packed { char c; int i; };
#pragma options align = reset
LAYOUT(struct options_packed)

#pragma ms_struct on
struct pragma_ms_bits { char a : 1; int b : 3; };
#pragma ms_struct off
LAYOUT(struct pragma_ms_bits)

/* _Alignas. */

struct alignas_member { char c; _Alignas(16) char d; char e; };
LAYOUT(struct alignas_member) OFFSET_OF(struct alignas_member, d)

struct alignas_type { char c; _Alignas(double) char d; };
LAYOUT(struct alignas_type) OFFSET_OF(struct alignas_type, d)

/* Bit fields: the record's size and alignment, and the offset of what follows them. */

struct bits_mixed { char a : 1; int b : 3; };
LAYOUT(struct bits_mixed)

struct bits_zero_width { int a : 3; int : 0; char c; };
LAYOUT(struct bits_zero_width) OFFSET_OF(struct bits_zero_width, c)

struct bits_after_char { char c; int b : 24; };
LAYOUT(struct bits_after_char)

struct bits_shorts { short a : 9; short b : 9; char c; };
LAYOUT(struct bits_shorts) OFFSET_OF(struct bits_shorts, c)

struct bits_then_char { int a : 4; char c; };
LAYOUT(struct bits_then_char) OFFSET_OF(struct bits_then_char, c)

struct bits_wide { unsigned long long a : 40; int b : 10; };
LAYOUT(struct bits_wide)

struct bits_unnamed_zero { char c; int : 0; char d; };
LAYOUT(struct bits_unnamed_zero) OFFSET_OF(struct bits_unnamed_zero, d)

struct bits_unnamed { char c; int : 5; char d; };
LAYOUT(struct bits_unnamed) OFFSET_OF(struct bits_unnamed, d)

#pragma pack(1)
struct bits_packed { char c; int b : 12; int d : 12; };
#pragma pack()
LAYOUT(struct bits_packed)

struct holds_bits { struct bits_mixed x; char c; };
LAYOUT(struct holds_bits) OFFSET_OF(struct holds_bits, c)

/* GNU's attributes. */

#if !defined(CL_ONLY)
struct __attribute__((packed)) packed_after_struct { char c; int i; };
LAYOUT(struct packed_after_struct) OFFSET_OF(struct packed_after_struct, i)

struct packed_after_brace { char c; int i; } __attribute__((packed));
LAYOUT(struct packed_after_brace) OFFSET_OF(struct packed_after_brace, i)

struct packed_member { char c; int i __attribute__((packed)); int j; };
LAYOUT(struct packed_member) OFFSET_OF(struct packed_member, i) OFFSET_OF(struct packed_member, j)

__attribute__((packed)) struct packed_before_struct { char c; int i; };
LAYOUT(struct packed_before_struct)

typedef struct { char c; int i; } packed_on_typedef __attribute__((packed));
LAYOUT(packed_on_typedef)

struct __attribute__((aligned(16))) aligned_after_struct { char c; };
LAYOUT(struct aligned_after_struct)

struct aligned_after_brace { char c; int i; } __attribute__((aligned(8)));
LAYOUT(struct aligned_after_brace)

struct aligned_member { char c; char d __attribute__((aligned(8))); char e; };
LAYOUT(struct aligned_member) OFFSET_OF(struct aligned_member, d)

struct aligned_member_low { char c; int i __attribute__((aligned(1))); };
LAYOUT(struct aligned_member_low) OFFSET_OF(struct aligned_member_low, i)

struct __attribute__((packed, aligned(4))) packed_and_aligned { char c; int i; };
LAYOUT(struct packed_and_aligned) OFFSET_OF(struct packed_and_aligned, i)

struct aligned_greatest { char c; char d __attribute__((aligned)); };
LAYOUT(struct aligned_greatest) OFFSET_OF(struct aligned_greatest, d)

typedef int __attribute__((aligned(8))) raised_int;
struct holds_raised { char c; raised_int i; };
LAYOUT(raised_int) LAYOUT(struct holds_raised) OFFSET_OF(struct holds_raised, i)

typedef int __attribute__((aligned(1))) lowered_int;
struct holds_lowered { char c; lowered_int i; };
LAYOUT(lowered_int) LAYOUT(struct holds_lowered) OFFSET_OF(struct holds_lowered, i)

#pragma pack(4)
struct aligned_under_pack_4 { char c; int i __attribute__((aligned(8))); };
#pragma pack(1)
struct aligned_under_pack_1 { char c; int i __attribute__((aligned(8))); };
#pragma pack()
LAYOUT(struct aligned_under_pack_4) OFFSET_OF(struct aligned_under_pack_4, i)
LAYOUT(struct aligned_under_pack_1) OFFSET_OF(struct aligned_under_pack_1, i)

struct aligned_in_specifiers { char c; int __attribute__((aligned(8))) i; char d; };
LAYOUT(struct aligned_in_specifiers) OFFSET_OF(struct aligned_in_specifiers, i) OFFSET_OF(struct aligned_in_specifiers, d)

struct aligned_before_specifiers { char c; __attribute__((aligned(8))) int i; char d; };
LAYOUT(struct aligned_before_specifiers) OFFSET_OF(struct aligned_before_specifiers, i) OFFSET_OF(struct aligned_before_specifiers, d)

struct aligned_first_declarator { char c; int a __attribute__((aligned(8))), b; };
LAYOUT(struct aligned_first_declarator) OFFSET_OF(struct aligned_first_declarator, a) OFFSET_OF(struct aligned_first_declarator, b)

__attribute__((aligned(16))) struct aligned_before_struct { char c; };
LAYOUT(struct aligned_before_struct)

typedef struct { char c; } aligned_on_typedef __attribute__((aligned(8)));
LAYOUT(aligned_on_typedef)

typedef int __attribute__((mode(DI))) doubled_int;
typedef unsigned int __attribute__((mode(word))) word_int;
typedef int __attribute__((mode(QI))) byte_int;
struct moded { char c; doubled_int d; byte_int q; word_int w; };
LAYOUT(doubled_int) LAYOUT(word_int) LAYOUT(byte_int) LAYOUT(struct moded) OFFSET_OF(struct moded, d) OFFSET_OF(struct moded, w)

struct __attribute__((ms_struct)) microsoft_bits { char a : 1; int b : 3; };
LAYOUT(struct microsoft_bits)

struct empty {};
LAYOUT(struct empty)
#endif

/* Microsoft's words. */

#if defined(CL_ONLY)
struct __declspec(align(16)) declspec_struct { char c; };
LAYOUT(struct declspec_struct)

struct declspec_member { char c; __declspec(align(8)) char d; char e; };
LAYOUT(struct declspec_member) OFFSET_OF(struct declspec_member, d)

__declspec(align(16)) struct declspec_before_struct { char c; };
LAYOUT(struct declspec_before_struct)

typedef __declspec(align(8)) int declspec_int;
struct holds_declspec_int { char c; declspec_int i; };
LAYOUT(declspec_int) LAYOUT(struct holds_declspec_int) OFFSET_OF(struct holds_declspec_int, i)

struct empty_array_only { char c; int data[]; };
LAYOUT(struct empty_array_only) OFFSET_OF(struct empty_array_only, data)

#pragma pack(4)
struct declspec_under_pack_4 { char c; __declspec(align(8)) int i; };
#pragma pack(1)
struct declspec_under_pack_1 { char c; __declspec(align(8)) int i; };
#pragma pack()
LAYOUT(struct declspec_under_pack_4) OFFSET_OF(struct declspec_under_pack_4, i)
LAYOUT(struct declspec_under_pack_1) OFFSET_OF(struct declspec_under_pack_1, i)

struct short_pointer { char c; int *__ptr32 p; };
LAYOUT(struct short_pointer) OFFSET_OF(struct short_pointer, p)

struct unaligned_pointer { char c; int __unaligned *p; };
LAYOUT(struct unaligned_pointer) OFFSET_OF(struct unaligned_pointer, p)

struct sized_integers { char c; __int64 q; __int32 i; __int16 s; __int8 b; };
LAYOUT(struct sized_integers) OFFSET_OF(struct sized_integers, q) OFFSET_OF(struct sized_integers, b)
#endif

/* No pragma above is left in force. */

struct after_the_pragmas { char c; double d; };
LAYOUT(struct after_the_pragmas) OFFSET_OF(struct after_the_pragmas, d)
