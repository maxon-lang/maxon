// headers_a.c passes the records of headers.h and reads none of their fields.
#include "headers.h"
#ifdef _WIN32
#define API __declspec(dllexport)
#else
#define API
#endif
API int use_header_pair(struct header_pair *r) { return r != 0; }
API int use_header_unnamed(header_unnamed *r) { return r != 0; }
API int use_header_alias(header_alias *r) { return r != 0; }
API int use_header_opaque(struct header_opaque *r) { return r != 0; }
