// headers_b.c reads the fields, and has a record of its own by the name of the one that headers.h only declares.
#include "headers.h"
#ifdef _WIN32
#define API __declspec(dllexport)
#else
#define API
#endif
struct header_opaque {
	int own;
};
API long long read_header_pair(struct header_pair *r) { return r->y; }
API double read_header_unnamed(header_unnamed *r) { return r->value; }
API int read_header_alias(header_alias *r) { return r->inner.x; }
API int read_header_opaque(struct header_opaque *r) { return r->own; }
