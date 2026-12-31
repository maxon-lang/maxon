// Every shape of C record that a reader of debug information has to lay out, in two units: this one and shapes_other.c.
// Freestanding: no header, no libc, no floating-point arithmetic (so that a DLL links with /NODEFAULTLIB without
// _fltused). gcc, clang and MSVC (/std:c11) all build it. build.sh records every command.
//
// Each exported function takes its record by pointer and returns offsets in it, so that no compiler drops the type from
// the debug information.

#ifdef _MSC_VER
#define EXPORTED __declspec(dllexport)
#define ALIGNED_TYPE(n) __declspec(align(n))
#define ALIGNED_MEMBER(n) __declspec(align(n))
#else
#define EXPORTED __attribute__((visibility("default")))
#define ALIGNED_TYPE(n) __attribute__((aligned(n)))
#define ALIGNED_MEMBER(n) _Alignas(n)
#endif

#define AT(record, field) ((int)((char *)&(record)->field - (char *)(record)))

// ---- plain, with padding inside and at the end
struct padded { char a; int b; char c; long long d; short e; };

// ---- what the data models disagree on: long is 4 bytes on Windows and 8 elsewhere
struct data_model { char c; long l; unsigned long ul; void *p; long long ll; };

// ---- packed
#pragma pack(push, 1)
struct packed1 { char a; int b; short c; long long d; char e; };
struct packed1_bits { char a; unsigned int x : 3; unsigned int y : 30; char b; };
#pragma pack(pop)
#pragma pack(push, 2)
struct packed2 { char a; int b; char c; long long d; char e; };
#pragma pack(pop)
struct holds_packed { char a; struct packed1 p; int b; };

// ---- bit fields
struct bits_adjacent { unsigned int a : 1; unsigned int b : 2; unsigned int c : 5; unsigned int d : 8; };
struct bits_crossing { unsigned int a : 20; unsigned int b : 20; unsigned int c : 20; };
struct bits_zero { unsigned int a : 3; unsigned int : 0; unsigned int b : 4; unsigned char c : 2; unsigned char : 0; unsigned char d : 2; };
struct bits_signed { signed int s : 4; unsigned int u : 4; int plain : 4; signed char sc : 3; _Bool flag : 1; };
struct bits_after_field { char tag; int a : 4; int b : 12; short s; int c : 3; };
struct bits_wide { unsigned long long a : 40; unsigned long long b : 30; long long c : 64; unsigned long long d : 1; };
struct bits_mixed_types { unsigned char a : 4; unsigned short b : 4; unsigned int c : 4; unsigned long long d : 4; char e; };
struct bits_unnamed_gap { unsigned int a : 4; unsigned int : 7; unsigned int b : 4; };

// ---- union, nested named record, unnamed members
union value { char bytes[12]; int i; long long ll; void *p; };
struct inner { short x; int y; };
struct outer { char tag; struct inner in; struct deeper { char c; struct inner two[2]; } deep; };
struct with_anonymous {
    int kind;
    union {
        long long as_integer;
        struct { int low; int high; };
        struct { unsigned int b0 : 8; unsigned int b1 : 8; };
    };
    struct { char first; char second; };
    int last;
};
// an unnamed type that a named member has: not the same thing as an unnamed member
struct with_unnamed_type { struct { int a; int b; } pair; union { int i; char c; } either; };

// ---- arrays
struct arrays { char name[7]; int grid[3][4]; short cube[2][3][2]; struct inner records[3]; void *pointers[2]; };

// ---- enum
enum color { COLOR_RED, COLOR_GREEN = 5, COLOR_BLUE = -1 };
typedef enum { MODE_OFF, MODE_ON } mode_type;
struct with_enum { char c; enum color color; mode_type mode; enum color colors[2]; enum color narrow : 4; };

// ---- pointers, function pointers, qualifiers
struct opaque;
typedef int (*compare_fn)(const void *, const void *);
struct pointers {
    int *p;
    const char *text;
    char *const fixed;
    volatile int counter;
    const int limit;
    const volatile short status;
    void (*callback)(int, struct pointers *);
    compare_fn compare;
    struct opaque *handle;
    struct pointers *next;
    void **table;
    int (*rows)[4];
};

// ---- typedef names and tags
typedef struct { int a; char b; } unnamed_typedef;
typedef struct tag_name { int value; unnamed_typedef nested; } typedef_name;
typedef union { int i; char c[4]; } unnamed_union_typedef;

// ---- one tag, two layouts; one tag, one layout; a tag that only the other unit defines
struct twin { int a; char b; };
struct shared_pair { int x; int y; };
struct elsewhere;

// ---- over-aligned
struct ALIGNED_TYPE(32) over_aligned { int a; char b; };
struct member_aligned { char a; ALIGNED_MEMBER(16) int b; char c; };
struct holds_over_aligned { char a; struct over_aligned o; };

// ---- flexible array member, and the smallest records that every compiler accepts
struct flexible { int count; char kind; long long items[]; };
struct smallest { char only; };
struct unnamed_bits_then_char { int : 5; char c; };

EXPORTED int use_padded(struct padded *r) { return AT(r, a) + AT(r, b) + AT(r, c) + AT(r, d) + AT(r, e); }
EXPORTED int use_data_model(struct data_model *r) { return AT(r, c) + AT(r, l) + AT(r, ul) + AT(r, p) + AT(r, ll); }
EXPORTED int use_packed1(struct packed1 *r) { return AT(r, e); }
EXPORTED int use_packed1_bits(struct packed1_bits *r) { return AT(r, b) + r->y; }
EXPORTED int use_packed2(struct packed2 *r) { return AT(r, e); }
EXPORTED int use_holds_packed(struct holds_packed *r) { return AT(r, b); }
EXPORTED int use_bits_adjacent(struct bits_adjacent *r) { return r->d; }
EXPORTED int use_bits_crossing(struct bits_crossing *r) { return r->c; }
EXPORTED int use_bits_zero(struct bits_zero *r) { return r->d; }
EXPORTED int use_bits_signed(struct bits_signed *r) { return r->s + r->plain; }
EXPORTED int use_bits_after_field(struct bits_after_field *r) { return r->c; }
EXPORTED int use_bits_wide(struct bits_wide *r) { return (int)r->d; }
EXPORTED int use_bits_mixed_types(struct bits_mixed_types *r) { return AT(r, e); }
EXPORTED int use_bits_unnamed_gap(struct bits_unnamed_gap *r) { return r->b; }
EXPORTED int use_value(union value *r) { return r->i; }
EXPORTED int use_outer(struct outer *r) { return AT(r, deep); }
EXPORTED int use_with_anonymous(struct with_anonymous *r) { return AT(r, last) + r->low; }
EXPORTED int use_with_unnamed_type(struct with_unnamed_type *r) { return AT(r, either); }
EXPORTED int use_arrays(struct arrays *r) { return AT(r, pointers); }
EXPORTED int use_with_enum(struct with_enum *r) { return AT(r, colors) + r->narrow; }
EXPORTED int use_pointers(struct pointers *r) { return AT(r, rows); }
EXPORTED struct opaque *use_opaque(struct opaque *p) { return p; }
EXPORTED int use_unnamed_typedef(unnamed_typedef *r) { return AT(r, b); }
EXPORTED int use_typedef_name(typedef_name *r) { return AT(r, nested); }
EXPORTED int use_tag_name(struct tag_name *r) { return AT(r, value); }
EXPORTED int use_unnamed_union_typedef(unnamed_union_typedef *r) { return r->i; }
EXPORTED int use_twin(struct twin *r) { return AT(r, b); }
EXPORTED int use_shared_pair(struct shared_pair *r) { return AT(r, y); }
EXPORTED struct elsewhere *use_elsewhere(struct elsewhere *p) { return p; }
EXPORTED int use_over_aligned(struct over_aligned *r) { return AT(r, b); }
EXPORTED int use_member_aligned(struct member_aligned *r) { return AT(r, c); }
EXPORTED int use_holds_over_aligned(struct holds_over_aligned *r) { return AT(r, o); }
EXPORTED int use_flexible(struct flexible *r) { return AT(r, items); }
EXPORTED int use_smallest(struct smallest *r) { return r->only; }
EXPORTED int use_unnamed_bits_then_char(struct unnamed_bits_then_char *r) { return r->c; }
