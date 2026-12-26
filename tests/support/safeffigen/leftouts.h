typedef struct db db;
typedef __int128 huge;
struct large { char bytes[65537]; };

int kept(int a);
int absent(int a);
inline int in_header(int a) { return a; }
static inline int in_header_too(int a) { return a; }
int no_prototype();
int log_it(const char *format, ...);
int called(int a) __attribute__((ms_abi));
int precise(long double x);
void precise_too(long double *x);
void large_in(struct large l);
struct large large_out(void);
typedef enum later later;
void incomplete(later *p);
void scoped(enum first *p);
