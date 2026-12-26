typedef struct inner { char tag; double value; } inner;
enum kind { SMALL, LARGE };
typedef unsigned long uLong;

typedef struct outer {
	inner in;
	enum kind kind;
	uLong count;
	struct { short a; short b; } pair;
	struct { int c; };
	int row[4];
	float grid[2][3];
	inner cells[2];
	void *user;
	const char *title;
	int (*compare)(int);
	struct unknown *next;
	inner *link;
	char *names[3];
	_Bool set;
} outer;

struct empty_bits { int a : 3; int b; };
union either { int a; float b; };
struct holds_union { int kind; union { int a; float b; } value; };
struct tailed { int count; int items[]; };
#pragma pack(push, 1)
struct packed { char a; int b; };
#pragma pack(pop)
#pragma pack(push, 8)
struct packed8 { char a; int b; };
#pragma pack(pop)
#ifdef _MSC_VER
struct past { __declspec(align(16)) int a; };
#else
struct past { __attribute__((aligned(16))) int a; };
#endif
struct wide { long double x; };
struct holds { struct packed p; };
struct unread { int x; };
typedef int unnamed_by_all;

outer make(outer o);
void bits(struct empty_bits *p);
void one_of(union either *p);
void with_union(struct holds_union p);
void with_tail(struct tailed *p);
void with_pack(struct packed *p);
void with_pack8(struct packed8 p);
void with_past(struct past **p);
void with_holds(struct holds p);

struct flags { _Bool on[2]; inner rows[2][2]; };
void with_flags(struct flags f);
struct one_byte { char c; };
void with_one_byte(struct one_byte p);
