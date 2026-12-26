#define _In_
#define _In_opt_
#define _In_z_
#define _In_reads_(n)
#define _In_reads_bytes_(n)
#define _In_reads_opt_(n)
#define _Out_
#define _Out_opt_
#define _Out_writes_(n)
#define _Out_writes_bytes_(n)
#define _Inout_
#define _Inout_updates_(n)
#define _Outptr_
#define _Outptr_result_maybenull_
#define _Ret_maybenull_
#define _Ret_z_

typedef struct db db;
typedef struct point { int x; int y; } point;

void records(_In_ const point *a, _In_opt_ const point *b, _Out_ point *c, _Inout_ point *d);
void texts(_In_z_ char *a, _In_opt_ const char *b, const char *_Nullable c, const char *_Nonnull d);
void arrays(_In_reads_(4) const int *a, _In_reads_bytes_(4) const void *b, _Out_writes_(8) int *c, _Out_writes_bytes_(8) void *d, _Out_writes_(8) char *e, _Inout_updates_(8) short *f);
void numbers(_Out_ int *a, _Inout_ double *b, _Out_opt_ int *c, _In_reads_opt_(4) const int *d);
void handles(_In_opt_ db *a, db *_Nullable b, db *_Nonnull c, _Outptr_ db **d, _Outptr_result_maybenull_ db **e, _Outptr_ void **f);
void refused(db *a, const char *b) __attribute__((nonnull));
_Ret_maybenull_ const char *title(void);
const char *_Nonnull name(void) __attribute__((returns_nonnull));
_Ret_z_ char *made(void);
db *_Nullable find(void);
db *_Nonnull root(void);
_Ret_maybenull_ const unsigned char *raw_title(void);
const unsigned char *_Nonnull raw_name(void);
