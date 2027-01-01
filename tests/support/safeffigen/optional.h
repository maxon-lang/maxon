#define _In_
#define _In_opt_
#define _Out_opt_
#define _Inout_opt_
#define _In_reads_opt_(n)
#define _Out_writes_opt_(n)

union value { int i; float f; };
typedef union { long long whole; double part; } large_t;
typedef struct flags { int low : 3; int high : 5; } flags_t;
typedef flags_t *flags_ref;
struct __attribute__((packed)) tight { char c; int i; };
struct point { int x; int y; };
typedef void (*seen_fn)(_In_opt_ union value *v);

int optional(_In_opt_ const union value *in, _Out_opt_ union value *out, _Inout_opt_ union value *both);
int by_typedef(const large_t *_Nullable whole, _In_opt_ flags_t *flags, _In_opt_ flags_ref ref, struct tight *_Nullable packed);
int arrays(_In_opt_ union value pair[2], _In_reads_opt_(n) const union value *many, _Out_writes_opt_(n) union value *filled, int n);
void writable(_In_opt_ const struct point *at);
void watch(seen_fn seen);
int required(_In_ union value *v);
int unsaid(union value *v);
int behind(_In_opt_ union value **v);
int required_typedef(flags_t *_Nonnull f);
int mixed(_In_opt_ union value *first, union value *second);
