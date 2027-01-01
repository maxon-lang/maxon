// The records of headers_a.c and headers_b.c: a header that gives no code.
struct header_pair {
	int x;
	long long y;
};

typedef struct {
	char tag;
	double value;
} header_unnamed;

typedef struct header_tagged
{
	short s;
	struct header_pair inner;
} header_alias;

struct header_opaque;
